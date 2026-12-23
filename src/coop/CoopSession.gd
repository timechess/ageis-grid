extends Control

const Party := preload("Party.gd")
const Room := Party.Room
const Routes := Room.Rules
const Run := preload("res://src/campaign/DockRun.gd")
const Stacks := preload("res://src/campaign/StackReport.gd")
const Sector := preload("res://src/combat/Sector.gd")
const Front := preload("Front.gd")
const Live := preload("LiveView.gd")
const Chart := preload("res://src/ui/StarChart.gd")
const Art := preload("SquadArt.gd")
const Directory := preload("LanDirectory.gd")
const PAGE_SIZE := 4
var directory := Directory.new()
var automatic := false
var room_page := 0
var art := Art.new()
var flow: Variant
var lab: Variant
var party: Party
var front := Front.new()
var live := Live.new()
const PortView := preload("PortView.gd")
var port_view: PortView
var next_port_sync := 0
var fallen_at := {}
var distant := Live.Feedback.new()
var defeating := false
var previews: Array[Node2D] = []
var bounty_cue := preload("BountyCue.gd").new()
var input_name := LineEdit.new()
var host_port := LineEdit.new()
var input_ip := LineEdit.new()
var join_port := LineEdit.new()
var serial := -1
var local_done := false
var confirm_leave := false
var observer := false
var chosen_camera := 0
var last_frame := -1
var tail_epoch := -1
var tail_until := 0.0
var relay_left := 0
var clock := 0.0
var since := 0.0
var toast := ""
var toast_until := 0.0
var preview := -1
var pick_sent := false
var sealed := false
var zones := {}
var focus := ""
var cursor := Vector2.INF
var reconnecting := false
var receipts := 0
var clearing := false
var receipt: Stacks
var offset: Vector2:
	get: return (size-Vector2(1920,1080))/2
var state: Dictionary:
	get: return party.room.s if party else {}
var me: int:
	get: return party.self_id if party else 0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)
	live.show_behind_parent = true
	add_child(live)
	add_child(distant)
	distant.hide()
	for j in 12:
		var preview_ship := Live.Fleet.new()
		preview_ship.hide()
		previews.append(preview_ship)
		add_child(preview_ship)
	add_child(bounty_cue)
	for box: LineEdit in [input_name,host_port,input_ip,join_port]:
		box.max_length = 12 if box==input_name else (48 if box==input_ip else 10)
		box.add_theme_font_override("font",Chart.FONT)
		box.add_theme_font_size_override("font_size",28 if box==input_name else 24)
		box.add_theme_color_override("font_color",Chart.WHITE)
		box.add_theme_color_override("font_placeholder_color",Color(Chart.DIM,0.85))
		box.add_theme_color_override("caret_color",Chart.MINT)
		for k: String in ["normal","focus","read_only"]: box.add_theme_stylebox_override(k,StyleBoxEmpty.new())
		box.text_submitted.connect(_submitted)
		add_child(box)
	input_ip.text_changed.connect(_split_endpoint)
	art.c = self

func _split_endpoint(value: String) -> void:
	var parts := value.strip_edges().split(":")
	if parts.size()==2 and Party.Radio.valid_host(parts[0]):
		input_ip.text = parts[0]
		join_port.text = parts[1]
		input_ip.caret_column = input_ip.text.length()
		if parts[1].is_empty() and input_ip.has_focus(): join_port.grab_focus()

func _submitted(_text: String) -> void:
	if input_name.has_focus():
		host_port.grab_focus()
		host_port.select_all()
	elif host_port.has_focus(): execute("host")
	elif input_ip.has_focus() and not Party.Radio.parse_port(join_port.text): join_port.grab_focus()
	else: execute("join")

func open(auto_flight := false) -> void:
	automatic = auto_flight
	directory.close()
	directory.prefix = Directory.AUTO_PREFIX if automatic else Directory.PREFIX
	lab = flow.lab
	flow.hero.hide()
	flow.gate.finish()
	flow.wave_cue.finish()
	receipt = null
	clearing = false
	material = null
	input_name.text = "Pilot %02d"%randi_range(1,99)
	host_port.text = ""
	input_ip.text = ""
	join_port.text = ""
	front = Front.new()
	observer = false
	reconnecting = false
	local_done = false
	confirm_leave = false
	chosen_camera = 0
	serial = -1
	toast = ""
	clock = 0
	since = 0
	show()
	set_process(true)
	_browse()
	queue_redraw()

func _browse() -> void:
	room_page = 0
	focus = "host"
	_fields(true)
	directory.browse()

func last_page() -> int:
	return maxi(0,(directory.rooms.size()-1)/PAGE_SIZE)

func _turn_page(delta: int) -> void:
	room_page = clampi(room_page+delta,0,last_page())
	focus = ""
	queue_redraw()

func _join_listing(key: String) -> void:
	if party or not directory.rooms.has(key): return
	var entry: Dictionary = directory.rooms[key]
	if entry.count>=Routes.CAPACITY or Time.get_ticks_msec()-entry.seen>=Directory.STALE: return
	input_ip.text = entry.ip
	join_port.text = str(entry.port)
	connect_party(false)

func _fields(value: bool) -> void:
	var boxes := [input_name,host_port,input_ip,join_port]
	for i in boxes.size():
		var box: LineEdit = boxes[i]
		box.visible = value
		if value:
			var bounds: Rect2 = Art.FIELDS[i]
			box.position = offset+bounds.position+Vector2(18,10)
			box.size = bounds.size-Vector2(36,20)
	if value:
		input_name.placeholder_text = art.tr_("呼号","Callsign")
		input_ip.placeholder_text = art.tr_("输入 IP 或粘贴 IP:端口","IP or paste IP:port")
		host_port.placeholder_text = art.tr_("自动分配","Auto")
		join_port.placeholder_text = art.tr_("端口","Port")

func connect_party(hosting := true) -> void:
	if party: return
	if not hosting:
		_split_endpoint(input_ip.text)
		if not Party.Radio.valid_host(input_ip.text.strip_edges()):
			input_ip.grab_focus()
			input_ip.select_all()
			_note(art.tr_("请输入房主的 IPv4 地址","Enter the host’s IPv4 address"))
			return
	var box := host_port if hosting else join_port
	var port := Party.Radio.parse_port(box.text)
	# Only a blank host field requests an ephemeral port. Reject a typed 0.
	if not port and not (hosting and box.text.strip_edges().is_empty()):
		box.grab_focus()
		box.select_all()
		_note(art.tr_("端口范围为 1024 至 65535","Enter a port from 1024 to 65535"))
		return
	var endpoint := "" if hosting else "%s:%d"%[input_ip.text.strip_edges(),port]
	directory.close()
	_fields(false)
	party = Party.new()
	party.open(input_name.text,endpoint,false,port,automatic)
	since = clock
	focus = ""
	toast = ""

func leave() -> void:
	directory.close()
	confirm_leave = false
	if party:
		if party.joined() and state.stage=="boss" and lab.sector and lab.sector.boss:
			combat_step(true)
		party.leave()
		lab.waiting = true
		if not party.closed: return
	_return_title()

func _return_title() -> void:
	bounty_cue.finish()
	fallen_at.clear()
	if port_view: port_view.clear_view()
	flow.comms.finish()
	directory.close()
	if party: party.close()
	party = null
	material = null
	_finish_defeat()
	live.reset(0)
	_fields(false)
	hide()
	set_process(false)
	flow.dock.arrival.finish()
	flow.dock.hide()
	flow.bans.hide()
	flow.gate.finish()
	lab.campaign = null
	lab.waiting = false
	flow.title()
	flow.selected = 11 if automatic else 10

func _exit_tree() -> void:
	directory.close()
	if party: party.close()

func _note(text_: String) -> void:
	toast = text_
	toast_until = clock+2.8

func port_locked() -> bool:
	return party and party.joined() and not party.paused and state.stage=="dock" and state.pilots[me].life>0 and (sealed or party.room.port_locked())

func _port_clock() -> void:
	if state.stage!="dock" or party.paused or state.pilots[me].life<=0:
		flow.gate.port(-1,lab.steady)
		return
	if not sealed and party.room.port_locked():
		sealed = true
		confirm_leave = false
		flow.comms.cancel()
		flow.bans.hide()
		flow.builds.close()
		flow.dock.seal_market()
		lab.audio.notify("ui_clasp")
	flow.gate.port(party.room.remaining(),lab.steady)

func toggle_ready() -> void:
	if not party or not party.joined() or port_locked(): return
	if state.stage=="dock" and not lab.campaign.pending.is_empty(): return
	var status := [not state.pilots[me].ready]
	if state.stage=="lobby" and status[0]: status.append(Run.Strategy.ribbons(flow.session.strategy_clears()))
	if party.action("ready",status): lab.audio.notify("ui_clasp")

func _port() -> void:
	flow.bans.hide()
	if not lab.campaign:
		lab.campaign = Run.new()
		lab.campaign.cooperative = true
		lab.campaign.mode = Run.Mode.AUTO if automatic else Run.Mode.STANDARD
		lab.campaign.set_bans(state.bans)
		lab.campaign.choose_strategy(state.pilots[me].strategy)
		lab.campaign.tactics.frame = state.pilots[me].frame
		lab.campaign.schedule = state.bosses.duplicate()
		lab.campaign.stock_rng.randomize()
	var run: Run = lab.campaign
	run.defense = state.pilots[me].life
	if run.wave==state.wave: return
	run.lane = state.lanes[me]
	run.bounty = state.pilots[me].pay
	var delivery: int = state.gifts.get(me,0)
	flow.rest()
	if delivery: run.reward(delivery,false)
	flow.dock.queue_redraw()
	flow.hero.hide()

func _launch() -> void:
	var run: Run = lab.campaign
	flow.bans.hide()
	flow.dock.arrival.finish()
	flow.dock.hide()
	run.finish_orders()
	run.lane = state.lanes[me]
	run.voyage = Run.Voyage.new(state.wave,run.fleet_rng,party.room.head(),null,0,0,run.lane,state.difficulty,run.mode)
	run.leave()
	front = Front.new()
	local_done = false
	flow.launch(run.voyage,true)
	last_frame = -1

func _resume() -> void:
	# A replacement pilot takes a live field with no spawn grace.
	clearing = false
	flow.wave_cue.finish()
	lab.restore_fire()
	front.enter(lab.sector,lab.ship,state)
	if automatic: lab.begin_auto_flight()
	lab.feedback.clear()
	lab.threat_layer.layer = 2
	lab.clear_rounds()
	lab.trail.clear()
	lab.wake.clear()
	lab.hull.show()
	lab.rings.show()
	lab.wake.show()
	lab.waiting = false
	lab.set_halt(false)
	lab._sync(true)
	local_done = false
	lab.audio.notify("ui_launch")
	flow.dissolve(0.15)

# The room has already closed scoring. Leave the actual flight scene
# visible until the solo game's boss-specific fragments have dispersed.
func _defeat_boss() -> void:
	defeating = true
	var d: Sector = lab.sector
	var key: String = state.core.key
	if live.visible and live.sector.boss and live.sector.boss.core.k==key:
		live.collapse()
	elif not observer and not local_done and d and d.boss and d.boss.core.k==key and state.core.names.has(me):
		live.reset(0)
		Front.shared(d,state.core)
		lab.clear_rounds()
		lab._present("win",d.sentry,-lab.ship.gun)
		lab._finish_combat()
		lab._sync(true)
		lab.discharge.hide()
		return
	else:
		# A pilot still facing guards has no local boss or body parts.
		# Play this boss's own finale over the chart without spawning one.
		live.reset(0)
		distant.position = size/2
		distant.scale = Vector2.ONE*0.68
		distant.accent = Chart.GOLD
		distant.receive("collapse",Vector2.ZERO,Vector2.LEFT,0,lab.ship.tune,false)
		var flash := distant.events.back() as Live.Feedback.Flash
		flash.encounter = key
		flash.reduced = lab.steady
		distant.show()
	lab.audio.trick("collapse",0)
	lab.audio.cue("win")

func _finish_defeat() -> void:
	defeating = false
	if live.collapsing: live.reset(0)
	distant.clear()
	distant.hide()

func _announce_pick() -> void:
	var mine := party.room.current_pick()==me
	if mine and state.stage=="bounty":
		bounty_cue.begin(lab.steady)
		lab.audio.notify("ui_bounty")
	else:
		if state.draft.cursor==0: flow.dissolve(0.18)
		lab.audio.notify("ui_discovery" if mine else "ui_clasp")

func _transition() -> void:
	bounty_cue.finish()
	if port_view: port_view.clear_view()
	next_port_sync = 0
	party.dock_inbox.clear()
	party.dock_sent.clear()
	if state.stage in ["dock","lobby"]: fallen_at.clear()
	flow.builds.close()
	_clear_input()
	_finish_defeat()
	# A combat receipt may arrive before the pilot's final visual packet.
	# Use the opening fraction of the report, never the room's timer, to
	# finish drawing that impact and the zero counter for the spectator.
	tail_epoch = -1
	if live.visible and party.watching>0 and state.stage=="report" and state.report.result=="perfect":
		tail_epoch = serial
		live.finishing = true
		tail_until = clock+(live.delay+90)/1000.0
	last_frame = -1
	serial = state.seq
	party.next_volley = 0
	since = clock
	preview = -1
	pick_sent = false
	sealed = false
	focus = ""
	zones.clear()
	# Freeze growth for the entire joint defense, including pilot changes.
	# Unlock before the next draft or dock can grant any permanent rewards.
	if lab.campaign and lab.campaign.cooperative:
		lab.campaign.p.lock_layers = state.stage in ["relay_intro","relay"]
	# Freeze personal results before relay changes, the next pay cycle or
	# a terminal ranking. Never attribute a teammate's work to a spectator.
	if state.stage in ["battle","boss","lobby","strategy"]:
		receipt = null
		clearing = false
		local_done = false
	if state.stage=="end" and state.wave==15 and not state.win:
		receipt = null
		flow.last_report = null
	elif state.stage in ["relay_intro","report","end"] and lab.campaign and lab.campaign.wave==state.wave and not observer:
		if not flow.last_report: flow.capture_stacks()
		receipt = flow.last_report
	if state.stage=="dock":
		receipts = 0
		toast = ""
	if state.stage not in Room.BATTLES: confirm_leave = false
	var won: bool = state.stage in ["report","end"] and state.report.get("result","")=="boss_won"
	if won:
		if state.stage=="end" and lab.campaign and lab.campaign.cooperative:
			flow.session.profile(lab.campaign.mode).record_team(lab.campaign,state,me)
		_defeat_boss()
		if not observer: receipt = flow.last_report
		if lab.manual: flow.wave_cue.clear_field("航程完成" if state.stage=="end" else "首领击破",true,lab.steady)
		party.watching = 0
	elif tail_epoch<0:
		live.reset(0)
		party.watching = 0
	if state.stage=="lobby": return
	if state.stage=="strategy":
		flow.hero.hide()
		if not flow.bans.visible or not flow.bans.team or (not flow.bans.selecting and party.room.strategy_turn()==me):
			flow.dissolve(0.18)
		flow.bans.open_team(state)
		lab.waiting = true
		lab.audio.notify("ui_discovery" if party.room.strategy_turn()==me else "ui_clasp")
		return
	if state.stage=="relay_intro":
		if not clearing: flow.dissolve()
		lab.audio.notify("ui_chart")
	if state.stage in Room.PICKS: _announce_pick()
	if state.stage=="report" and tail_epoch<0 and state.report.get("result","") in ["perfect","clear"]:
		lab.audio.notify("upgrade")
		if not local_done and lab.manual: _team_clear()
	if state.stage in ["report","end"] and not clearing and not defeating and tail_epoch<0: flow.dissolve()
	if state.pilots[me].life>0:
		match state.stage:
			"dock": _port()
			"battle","boss": _launch()
			"relay":
				if state.pilot==me: _resume()
	else:
		flow.dock.hide()
		flow.bans.hide()
	if not party.room.playing(me):
		lab.waiting = true
		lab.audio.stop_engines()
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _clear_input() -> void:
	if lab.pilot: lab.pilot.release()
	lab.clear_flight_input()

# Called at the end of a real physics tick, even when that tick ended the
# local battle. Every main hull and every effective boss hit has one origin.
func combat_step(flush := false) -> void:
	if not party or not party.joined() or local_done or not party.room.playing(me): return
	var d: Sector = lab.sector
	var at := Time.get_ticks_msec()
	var sync_hulls := d.relay and at-front.last_update>=200
	var damage := d.shared_damage+(d.boss.part_total if d.boss else 0)
	if d.defeated.is_empty() and not d.finished and not sync_hulls:
		if not damage: return
		if not flush and not (d.boss and d.boss.part_lethal) and not party.volley_due(damage,at): return
	var kills := d.defeated.duplicate()
	var shell := d.boss.phase if d.boss else 0
	var wounds := Front.hulls(d) if d.relay else (d.boss.part_hits if d.boss else {})
	if d.finished or (d.relay and not kills.is_empty()): _transmit(at,true)
	if not party.action("combat",[kills,d.armor<=0,shell,d.shared_damage,wounds]): return
	party.next_volley = 0
	d.shared_damage = 0
	if d.boss: d.boss.clear_hits()
	d.defeated.clear()
	for uid: int in kills: front.sent[uid] = true
	if d.relay:
		front.last_update = at
		if party.room.playing(me): front.sync(d,lab.ship,state)
	if d.finished:
		if not d.relay: receipt = flow.last_report
		if lab.manual and d.armor>0 and not d.boss:
			var label := "联防成功" if d.relay else "防区肃清"
			flow.wave_cue.clear_field(label,false,lab.steady)
			clearing = true
		elif not d.boss: flow.dissolve()
		local_done = true
		lab.waiting = true
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _progress() -> void:
	if receipts<state.paid.size() and (receipts==0 or clock>toast_until):
		var payment: Dictionary = state.paid[receipts]
		var line := art.tr_("%s 完成 %s 的增援    ·    下港赏金 +%d","%s cleared %s's group    ·    +%d at next port")
		_note(line%[payment.by,payment["for"],payment.value])
		toast_until = clock+1.65
		receipts += 1

func _team_clear() -> void:
	var label := "联防成功" if state.report.result=="perfect" else "本波肃清"
	flow.wave_cue.clear_field(label,false,lab.steady)
	clearing = true

func _spectate() -> void:
	if tail_epoch>=0:
		if clock<tail_until:
			_receive(party.watching,tail_epoch)
			return
		tail_epoch = -1
		lab.audio.notify("upgrade")
		live.retire_fire()
		if lab.manual: _team_clear()
	# Keep the winning pilot's final frame behind the crest. The dissolve
	# captures it before live.reset() returns to the report.
	if clearing and state.stage=="report": return
	var target := 0
	if state.stage=="relay" and state.pilot!=me: target = state.pilot
	elif state.stage in ["battle","boss"] and (observer or state.stage=="boss"):
		for id: int in state.order:
			if not party.room.playing(id) or id==me: continue
			if target==0 or chosen_camera==id: target = id
	elif state.stage=="dock" and observer and state.pilots[me].life==0:
		for id: int in party.room.active():
			if target==0 or chosen_camera==id: target = id
	if party.watching!=target:
		party.watching = target
		live.reset(0 if state.stage=="dock" else target)
		if port_view: port_view.clear_view()
	if state.stage=="dock": _dock_view(target)
	elif target>0: _receive(target,state.seq)

func publish_port() -> void:
	if not party or not party.joined() or party.dock_viewers.is_empty() or party.paused: return
	if state.stage!="dock" or state.pilots[me].life<=0 or not lab.campaign or lab.campaign.wave!=state.wave: return
	party.publish_dock(PortView.snapshot(lab.campaign))

func _dock_view(target: int) -> void:
	if state.pilots[me].life>0:
		if not party.dock_viewers.is_empty() and party.now>=next_port_sync:
			next_port_sync = party.now+200
			publish_port()
		return
	if not target: return
	if not port_view:
		port_view = PortView.new()
		add_child(port_view)
		port_view.size = Vector2(1920,1080)
		port_view.scale = Vector2.ONE*0.9
	while not party.dock_inbox.is_empty() and Time.get_ticks_msec()>=port_view.choice_until:
		var entry: Array = party.dock_inbox.pop_front()
		if entry[0]==target: port_view.accept(entry[1],state,target)
	port_view.position = offset+Vector2(96,104)
	port_view.visible = port_view.r!=null and not confirm_leave
	if port_view.change and Time.get_ticks_msec()>=port_view.changed_until:
		port_view.change = ""
		port_view.queue_redraw()

func _receive(target: int, epoch: int) -> void:
	live.steady = lab.steady
	live.audio = lab.audio
	var now := Time.get_ticks_msec()
	for packet: PackedByteArray in party.radio.frames.get(target,[]):
		live.accept(packet,epoch,now,size)

func _transmit(at: int, urgent := false) -> void:
	if last_frame==lab.tick or (not urgent and last_frame>=0 and lab.tick-last_frame<Live.PERIOD): return
	var frame := PackedByteArray()
	for k: int in party.viewers:
		if party.viewers[k]!=me or k not in state.pilots: continue
		if frame.is_empty():
			if not party.radio.writable(k,true): continue
			frame = Live.capture(lab,state.seq,at,front.tally(lab.sector,state))
			last_frame = lab.tick
			if frame.is_empty(): return
		party.radio.send(k,frame,true)

func _process(dt: float) -> void:
	if not visible: return
	clock += dt
	queue_redraw()
	var at := Time.get_ticks_msec()
	if not party:
		directory.poll(at)
		room_page = mini(room_page,last_page())
		_fields(true)
		return
	party.pump(at)
	if party.captain() and party.radio.service and state.stage=="lobby" and not party.closing and party.problem=="" and not party.radio.locked:
		directory.advertise(state,party.radio.port,at)
	elif not directory.tag.is_empty() or directory.listener:
		directory.close()
	if party.closed:
		_return_title()
		return
	if port_view and (party.problem!="" or party.closing or party.paused or not party.joined()): port_view.hide()
	if party.problem!="" or party.closing or not party.joined():
		bounty_cue.finish()
		flow.gate.port(-1,lab.steady)
		flow.builds.close()
		flow.approach.finish()
		return
	if serial!=state.seq: _transition()
	_port_clock()
	for id: int in state.order:
		if state.pilots[id].get("fallen",false) and not fallen_at.has(id): fallen_at[id] = clock
	if party.paused:
		bounty_cue.finish()
		flow.builds.close()
		flow.approach.finish()
	else: flow.approach.follow(party.room)
	if defeating:
		if (clock-since)*1000>=Room.BREAK_MS:
			_finish_defeat()
			flow.dissolve()
		elif distant.visible:
			distant.position = size/2
			distant.advance_fx(dt,Vector2.ZERO)
	if clearing and not flow.wave_cue.clearing:
		clearing = false
		if state.stage=="relay_intro": since = clock
		flow.dissolve()
	if state.stage=="relay": relay_left = party.room.remaining()
	if state.stage=="dock": flow.dock.queue_redraw()
	if state.stage=="strategy": flow.bans.queue_redraw()
	var flying := party.room.playing(me) and not local_done
	material = lab.instruments.material if flying and not confirm_leave and not party.paused else null
	var pause: bool = party.paused!=0
	if pause!=reconnecting:
		reconnecting = pause
		lab.waiting = pause or not flying
	if not pause:
		_progress()
		if flying:
			if state.stage=="relay": front.sync(lab.sector,lab.ship,state)
			if state.stage=="boss": Front.shared(lab.sector,state.core,party.published_hp())
			_transmit(at)
		else: _spectate()
	party.radio.frames.clear()

func _key_at(pos: Vector2) -> String:
	for key: String in zones:
		if zones[key].has_point(pos-offset): return key
	return ""

func execute(key: String) -> void:
	if key=="" or port_locked(): return
	lab.audio.notify("ui_detent")
	var index := key.get_slice(" ",1).to_int()
	match key.get_slice(" ",0):
		"host": connect_party()
		"join": connect_party(false)
		"room": _join_listing(key.get_slice(" ",1))
		"earlier": _turn_page(-1)
		"later": _turn_page(1)
		"back":
			if party:
				party.close()
				party = null
				serial = -1
				_browse()
			else:
				_return_title()
				if automatic: flow.modes.options(Run.Mode.AUTO,&"crew")
		"copy":
			DisplayServer.clipboard_set(party.radio.invite)
			_note(art.tr_("已复制 IP 和端口","IP and port copied"))
		"difficulty":
			if party and party.captain() and not automatic: party.action("difficulty",[index])
		"ready": toggle_ready()
		"start": party.action("start")
		"pick","inspect":
			if not party or not party.joined() or state.stage not in Room.PICKS or serial!=state.seq: return
			if pick_sent or party.paused or party.room.remaining()<=0 or index<0 or index>=state.draft.cards.size(): return
			if preview==index and party.room.current_pick()==me and not state.draft.cards[index].taken:
				pick_sent = party.action("pick",[index])
			else:
				bounty_cue.finish()
				preview = index
				focus = key
		"watch": observer = true
		"switch":
			chosen_camera = index
		"exit": leave()
		"confirm","cancel":
			confirm_leave = key=="confirm"
			cover_flight(confirm_leave)
	queue_redraw()

func hands_off() -> bool:
	return confirm_leave or flow.builds.visible

func cover_flight(covered: bool) -> void:
	if not party or not party.joined() or not party.room.playing(me) or local_done: return
	if not automatic: _clear_input()
	lab.threat_layer.layer = 0 if covered else 2
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if automatic or covered else Input.CURSOR_CROSS)

func _escape() -> void:
	if not party or party.problem!="" or not party.joined():
		execute("back")
	elif state.stage=="end" and defeating:
		# The end screen is already committed, but its result is still hidden.
		return
	elif state.stage in ["lobby","end"]: leave()
	elif lab.campaign and state.pilots[me].life>0 and not confirm_leave and not party.paused:
		flow.builds.open()
	else:
		confirm_leave = not confirm_leave
		cover_flight(confirm_leave)

func handle(event: InputEvent) -> bool:
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo: key = event.keycode
	if port_locked() or (party and party.closing): return true
	# A local captain may commit a new stage on mouse down. Consume its
	# release and any repeat input until that stage has initialized its UI.
	if party and party.joined() and serial!=state.seq: return true
	if party and party.joined() and not confirm_leave and not party.paused and state.stage=="strategy":
		flow.bans.handle(event)
		return true
	if party and party.joined() and not confirm_leave and not party.paused and state.stage=="dock" and state.pilots[me].life>0:
		if flow.bans.visible: flow.bans.handle(event)
		elif not state.pilots[me].ready: flow.dock.handle(event)
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: toggle_ready()
		else:
			if key==KEY_ESCAPE: _escape()
			elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				execute(_key_at(event.position))
		return true
	if port_view and port_view.visible and not confirm_leave and not party.paused and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var pt: Vector2 = (event.position-port_view.position)/port_view.scale
		if Rect2(Vector2.ZERO,port_view.size).has_point(pt):
			port_view.inspect_at(pt)
			return true
	if key==KEY_ESCAPE:
		_escape()
		return true
	if party and party.joined() and party.room.playing(me) and not local_done and not confirm_leave and not party.paused:
		return false
	if not party and event is InputEventMouseButton and event.pressed and event.position.x>size.x/2:
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			_turn_page(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
	if event is InputEventMouseMotion:
		if cursor!=event.position:
			cursor = event.position
			focus = _key_at(cursor)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		execute(_key_at(event.position))
	elif input_ip.has_focus() or input_name.has_focus() or host_port.has_focus() or join_port.has_focus(): return true
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and zones.has(focus):
		execute(focus)
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP,KEY_TAB] and not zones.is_empty():
		var step := -1 if key in [KEY_LEFT,KEY_UP] else 1
		var actions := zones.keys()
		focus = actions[posmod(actions.find(focus)+step,actions.size())]
	elif key>=KEY_1 and key<=KEY_6:
		for action: String in ["pick","inspect"]:
			var target := "%s %d"%[action,key-KEY_1]
			if zones.has(target): execute(target)
	return true

func _draw() -> void:
	if not visible: return
	if party and party.joined() and serial!=state.seq and not party.closing: return
	zones.clear()
	art.draw()
