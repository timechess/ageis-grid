extends RefCounted

const Room := preload("Room.gd")
const Wire := preload("Wire.gd")
const Radio := preload("Radio.gd")
const HEARTBEAT := 650
const INPUT_RETRY := 100
const MAX_PENDING := 96
const LOST := 4000
const GRACE := 30000
const EMOTE_COUNT := 18
const EMOTE_MS := 2950
const EMOTE_GAP := 520
var room := Room.new()
var radio := Radio.new()
var self_id := 0
var sent := 0
var unsent: Array[int] = []
var retry_state_at := 0
var last_state := -HEARTBEAT
var batch_rev := -1
var batch_hp := 0
var publish_at := 0
var next_volley := 0
var serial := 0
var last_beat := 0
var paused := 0
var missing := 0
var rejoin_left := 0
var viewers := {}
var dock_viewers := {}
var dock_inbox := []
var dock_sent := {}
var emotes := {}
var watching := 0
var last_watch := -1
var pending := {}
var retry_input_at := 0
var first_unsent := 0
var closing := 0
var closed := false
var now := 0
var handshake := 0
var problem := ""
var automatic := false

func open(label: String, invite := "", online := false, listen_port := Radio.AUTO_PORT,auto_flight := false) -> void:
	automatic = auto_flight
	radio.protocol = Room.Rules.AUTO_PROTOCOL if automatic else Room.Rules.PROTOCOL
	now = Time.get_ticks_msec()
	handshake = now+Radio.SIGNAL_MS
	radio.open(label,invite,online,now,listen_port)
	problem = radio.error

func joined() -> bool:
	return not room.s.is_empty() and room.s.pilots.has(self_id)

func captain() -> bool:
	return joined() and room.s.host==self_id

func _send(id: int, event: Array) -> bool:
	var packet := Wire.pack(event)
	return not packet.is_empty() and radio.send(id,packet)

# Regular hits share one clock across the room. Send just ahead of a
# publication boundary so several lanes normally fit in one update. Damage
# remains in Sector until action() succeeds, including while reconnecting.
func volley_due(damage: int, at: int) -> bool:
	if damage<=0: return false
	if room.s.stage!="boss" or room.remaining()<=Room.DAMAGE_MS or damage>=room.shell_left(): return true
	if not next_volley:
		next_volley = now+posmod(room.remaining()-Room.SEND_LEAD_MS,Room.DAMAGE_MS)
	return at>=next_volley

func _apply(id: int, seq: int, n: int, kind: String, data: Array) -> bool:
	var previous: int = room.s.core.get("hp",0)
	var phase: int = room.s.core.get("phase",0)
	var only_hits: bool = room.s.rev==sent or room.s.rev==batch_rev
	if not room.apply(id,seq,n,kind,data): return false
	# A guard kill, death, phase break, departure or result is always sent
	# immediately, including any hits that were waiting for this batch.
	if only_hits and room.remaining()>Room.DAMAGE_MS and kind=="combat" and room.s.stage=="boss" and data[0].is_empty() and not data[1] and data[4].is_empty() and phase==room.s.core.phase:
		if batch_rev!=room.s.rev-1:
			publish_at = now+room.remaining()%Room.DAMAGE_MS
			batch_hp = previous
		batch_rev = room.s.rev
	return true

func holding_damage() -> bool:
	return batch_rev==room.s.rev and now<publish_at and not paused and not closing

# Local arbitration can happen several times in one window. Do not show
# those intermediate totals on the captain's own HUD or spectator strip.
func published_hp() -> int:
	return batch_hp if holding_damage() else room.s.core.hp

func _broadcast(force := false) -> void:
	if room.s.is_empty() or (not force and sent==room.s.rev): return
	if not force and holding_damage(): return
	# A fresh snapshot supersedes any older failed write. A slow peer
	# must not make everyone else receive the same snapshot every frame.
	unsent.clear()
	for k: int in room.s.order:
		if k!=self_id: unsent.append(k)
	sent = room.s.rev
	last_state = now
	batch_rev = -1
	_deliver()

func _deliver() -> void:
	if unsent.is_empty(): return
	# A departing captain has already removed their own seat. Only the
	# departing guest sends "leave"; the captain sends the new term.
	var guest := closing and joined()
	var packet := Wire.pack(["leave"] if guest else ["state",room.s,room.remaining(),missing,rejoin_left])
	for k: int in unsent.duplicate():
		if radio.send(k,packet): unsent.erase(k)
	retry_state_at = now+INPUT_RETRY

func ready_links() -> bool:
	return joined() and radio.moving.is_empty() and radio.all_connected() and radio.links.size()+1==room.s.pilots.size()

func action(kind: String, data: Array = []) -> bool:
	if not joined() or paused or closing: return false
	var s := room.s
	if kind=="ready" and room.port_locked(): return false
	if s.stage=="lobby" and kind in ["start","ready"] and not ready_links(): return false
	serial += 1
	if captain():
		if not _apply(self_id,s.seq,serial,kind,data): return false
		if kind=="start": radio.seal()
		_broadcast()
		return true
	if pending.size()>=MAX_PENDING: return false
	var event := ["input",s.id,s.term,s.seq,serial,kind,data.duplicate(true)]
	var packet := Wire.pack(event)
	if packet.is_empty() or packet.size()>Radio.MAX_EVENT: return false
	pending[serial] = event
	# WebRTC orders accepted writes only. A later serial must not overtake
	# a rejected write because the captain acknowledges cumulatively.
	if not retry_input_at and not radio.send(s.host,packet):
		_retry_from(serial)
	return true

func _retry_from(n: int) -> void:
	first_unsent = n
	retry_input_at = now+INPUT_RETRY if n else 0

# A local queue stall only affects the tail. After a reconnect or handoff
# replay every unacknowledged command against the new captain's snapshot.
func _resend(first := 0) -> void:
	_retry_from(0)
	for n: int in pending.keys():
		if n<first: continue
		var msg: Array = pending[n]
		if n<=room.s.pilots[self_id].ack or msg[3]!=room.s.seq:
			pending.erase(n)
			continue
		msg[2] = room.s.term
		if captain():
			room.apply(self_id,msg[3],n,msg[5],msg[6])
			pending.erase(n)
		elif not _send(room.s.host,msg):
			_retry_from(n)
			break

func _state(k: int, msg: Array) -> void:
	if msg.size()!=5 or not msg[1] is Dictionary or not msg[2] is int or not msg[3] is int or not msg[4] is int: return
	var next: Dictionary = msg[1]
	if not Room.readable(next,self_id) or next.get("auto",false)!=automatic: return
	var handoff := false
	if room.s.is_empty():
		if k!=radio.captain or k!=next.host or next.stage!="lobby": return
	else:
		if k!=room.s.host or next.id!=room.s.id or next.rev<room.s.rev or next.seq<room.s.seq: return
		handoff = next.term==room.s.term+1 and not next.pilots.has(k)
		if not handoff and (next.term!=room.s.term or next.host!=k): return
	var was_paused := paused!=0
	if not room.s.is_empty():
		for member: int in room.s.order:
			if member not in next.order:
				radio.retired[member] = true
				_forget_viewer(member)
	var left := clampi(msg[2],0,Room.LONGEST_MS)
	# A delayed heartbeat cannot reopen a closed shop. Pausing the room
	# moves the deadline, but does not roll the last second back.
	if room.port_locked() and next.seq==room.s.seq: left = mini(left,room.remaining())
	room.restore(next,left,now)
	if room.s.stage!="lobby": radio.locked = true
	missing = msg[3]
	rejoin_left = msg[4]
	paused = now if missing else 0
	if handoff:
		radio.promoted = true
		radio.captain = next.host
		_send(k,["handoff",next.term])
		if next.stage=="lobby" and captain(): radio.relocate(next.order,now)
	if handoff or (was_paused and not paused): _resend()
	for n: int in pending.keys():
		if n<=next.pilots[self_id].ack or pending[n][3]!=next.seq: pending.erase(n)
	if pending.is_empty(): _retry_from(0)

# Reactions travel directly between seats. They never take a command
# number, advance a stage, or get replayed with a captain's snapshot.
func _emote(id: int, frame: int) -> bool:
	if not joined() or closing or closed or problem!="" or not room.s.pilots.has(id): return false
	if frame<0 or frame>=EMOTE_COUNT: return false
	# A late packet can arrive just ahead of the next allowed send.
	var gap := EMOTE_GAP if id==self_id else EMOTE_GAP/2
	if emotes.has(id) and now-emotes[id].at<gap: return false
	emotes[id] = {"frame":frame,"at":now}
	return true

func emote(frame: int) -> bool:
	if not _emote(self_id,frame): return false
	var packet := Wire.pack(["emote",room.s.id,frame])
	for k: int in room.s.order:
		if k!=self_id: radio.send(k,packet)
	return true

func _message(k: int, msg: Array) -> void:
	if msg.is_empty(): return
	match msg[0]:
		"emote":
			if msg.size()==3 and k!=self_id and msg[1] is String and msg[2] is int and joined() and msg[1]==room.s.id:
				_emote(k,msg[2])
		"watch":
			if msg.size()==3 and msg[1] is int and msg[2] is int:
				viewers[k] = msg[1]
				if msg[1]==self_id and msg[2]>=0 and joined() and room.s.stage=="dock" and msg[2]==room.s.seq and room.s.pilots.has(k) and room.s.pilots[k].life==0:
					dock_viewers[k] = msg[2]
				else:
					dock_viewers.erase(k)
					dock_sent.erase(k)
		"dock_view":
			if not joined() or room.s.stage!="dock" or watching!=k or room.s.pilots[self_id].life!=0: return
			if not room.s.pilots.has(k) or room.s.pilots[k].life<=0: return
			if msg.size()==3 and msg[1] is int and msg[1]==room.s.seq and msg[2] is Array and dock_inbox.size()<8:
				dock_inbox.append([k,msg[2]])
		"state": _state(k,msg)
		"relocate":
			if joined() and k==room.s.host and room.s.stage=="lobby" and msg.size()==4 and msg[1]==room.s.term and msg[2] is String and msg[3] is String:
				radio.follow(msg[2],msg[3],now)
		"input":
			if not captain() or msg.size()!=7 or paused: return
			if msg[1]!=room.s.id or msg[2]!=room.s.term or not msg[3] is int or not msg[4] is int or not msg[5] is String or not msg[6] is Array: return
			if msg[5]=="start": return
			_apply(k,msg[3],msg[4],msg[5],msg[6])
		"leave":
			if captain() and room.s.pilots.has(k):
				radio.retired[k] = true
				_forget_viewer(k)
				room.leave(k)
				_send(k,["bye"])
		"bye":
			if closing and joined() and k==room.s.host: close()
		"handoff":
			if closing and unsent.is_empty() and not room.s.is_empty() and k==room.s.host: closing = mini(closing,now+120)

func _lobby() -> void:
	if not radio.moving.is_empty() and radio.service.rooms.has(radio.token):
		var lobby: Dictionary = radio.service.rooms[radio.token]
		for k: int in radio.moving.keys():
			if k not in room.s.order:
				lobby.resumes.erase(radio.moving[k])
				radio.moving.erase(k)
			elif lobby.peers.has(k): radio.moving.erase(k)
			elif k!=self_id and now-last_beat>=HEARTBEAT:
				_send(k,["relocate",room.s.term,radio.invite,radio.moving[k]])
	for k: int in radio.links:
		if room.s.pilots.has(k) or radio.retired.has(k) or not radio.connected(k): continue
		room.add(k,radio.names[k])
	for k: int in room.s.order.duplicate():
		if k!=self_id and not radio.links.has(k): room.leave(k)

func _silent(k: int) -> bool:
	return k!=self_id and (not radio.connected(k) or now-radio.links[k].heard>LOST)

func _connection() -> void:
	var s := room.s
	var lost := 0
	for k: int in s.order:
		if _silent(k): radio.repair(k,now)
	if captain():
		for k: int in s.order:
			if _silent(k):
				lost = k
				break
	elif _silent(s.host): lost = s.host
	else: return # The captain's snapshot alone can lift a remote freeze.
	if not lost:
		if paused:
			paused = 0
			missing = 0
			rejoin_left = 0
			_broadcast(true)
		return
	if paused==0 or missing!=lost:
		paused = now
		missing = lost
	rejoin_left = maxi(0,paused+GRACE-now)
	if rejoin_left==0:
		# Full mesh is already live between survivors. Seat order breaks ties.
		radio.retired[lost] = true
		radio._drop(lost)
		_forget_viewer(lost)
		room.leave(lost)
		paused = 0
		missing = 0
		radio.promoted = true
		radio.captain = room.s.host
		_resend()

func _forget_viewer(id: int) -> void:
	viewers.erase(id)
	dock_viewers.erase(id)
	dock_sent.erase(id)

# Reliable, atomic shop results. Re-send after a subscription or reconnection.
func publish_dock(snapshot: Array) -> void:
	for id: int in dock_viewers:
		if dock_viewers[id]!=room.s.seq or not room.s.pilots.has(id) or room.s.pilots[id].life!=0: continue
		if dock_sent.has(id) and dock_sent[id][0]==snapshot and now-dock_sent[id][1]<2000: continue
		if _send(id,["dock_view",room.s.seq,snapshot]): dock_sent[id] = [snapshot,now]

func _pulse() -> void:
	var heartbeat := now-last_beat>=HEARTBEAT
	if not heartbeat and watching==last_watch: return
	if heartbeat: last_beat = now
	last_watch = watching
	var epoch: int = room.s.seq if joined() and room.s.stage=="dock" else -1
	for k: int in radio.links:
		if not radio.retired.has(k): _send(k,["watch",watching,epoch])
	if heartbeat and captain() and not holding_damage() and (paused or now-last_state>=HEARTBEAT): _broadcast(true)

func pump(at: int) -> void:
	if closed or problem!="": return
	var elapsed := maxi(0,at-now)
	var frozen := paused!=0
	# Move the previous deadline before consuming packets. The frame that
	# reconnects or transfers the room is still part of the grace period.
	if frozen and room.due: room.due += elapsed
	now = at
	radio.poll(now)
	if radio.error!="" and not closing:
		problem = radio.error
		return
	if self_id==0 and radio.id:
		self_id = radio.id
		if radio.creating:
			room.create(Crypto.new().generate_random_bytes(8).hex_encode(),self_id,radio.label,randi(),automatic)
	room.now = now
	for item in radio.events:
		_message(item[0],Wire.unpack(item[1]))
		if closed: return
	radio.events.clear()
	if closing:
		if now>=closing: close()
		elif now>=retry_state_at: _deliver()
		return
	if not joined():
		if now>=handshake: problem = "timeout"
		return
	if room.s.stage=="lobby":
		if captain(): _lobby()
		elif not radio.links.has(room.s.host): problem = "closed"
	elif room.s.stage!="end":
		_connection()
		if not frozen and paused and room.due: room.due += elapsed
		if captain() and not paused: room.step(now)
	if retry_input_at and now>=retry_input_at and not paused: _resend(first_unsent)
	if emotes:
		for id: int in emotes.keys():
			if not room.s.pilots.has(id) or now-emotes[id].at>=EMOTE_MS: emotes.erase(id)
	if captain():
		_broadcast()
		if not unsent.is_empty() and now>=retry_state_at and not holding_damage(): _deliver()
	_pulse()

func leave() -> void:
	if closing or closed: return
	if not joined() or room.s.order.size()<=1:
		close()
		return
	closing = now+1200
	if captain():
		room.leave(self_id)
		radio._signal(["host",room.s.host])
		_broadcast(true)
	else:
		unsent.assign([room.s.host])
		_deliver()

func close() -> void:
	unsent.clear()
	pending.clear()
	_retry_from(0)
	emotes.clear()
	radio.close()
	closed = true
