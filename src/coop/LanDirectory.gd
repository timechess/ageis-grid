extends RefCounted

# Presence only. A browser never probes addresses or opens a peer connection.
# Use an application-specific, locally scoped group. Separate receive ports
# let up to four desktop clients on the same machine browse simultaneously.
const Radio := preload("Radio.gd")
const Rules := preload("Routes.gd")
const GROUP := "239.255.43.9"
const FIRST_PORT := 41790
const PERIOD := 1500
const STALE := 5500
const LIMIT := 32
const PREFIX := "AegisLAN1|"+Rules.PROTOCOL+"|"
const AUTO_PREFIX := "AegisLAN1|"+Rules.AUTO_PROTOCOL+"|"
var prefix := PREFIX
var listener: PacketPeerUDP
var rooms := {}
var senders: Array[PacketPeerUDP] = []
var tag := ""
var term := 0
var port := 0
var count := 0
var difficulty := Rules.Voyage.HARD
var due := 0
var name := ""

func adapters() -> Array:
	return IP.get_local_interfaces()

func browse() -> void:
	close()
	if OS.has_feature("web"): return
	var peer := PacketPeerUDP.new()
	for offset in Rules.CAPACITY:
		if peer.bind(FIRST_PORT+offset,"0.0.0.0")==OK: break
	if not peer.is_bound(): return
	for net: Dictionary in adapters():
		for address: String in net.addresses:
			if not Radio.usable_address(address): continue
			if peer.join_multicast_group(GROUP,net.name)==OK: listener = peer
			break
	if not listener: peer.close()

func poll(now: int) -> void:
	if not listener: return
	for key: String in rooms.keys():
		if now-rooms[key].seen>=STALE: rooms.erase(key)
	for i in mini(listener.get_available_packet_count(),32):
		var packet := listener.get_packet()
		receive(packet,listener.get_packet_ip(),now)

func receive(packet: PackedByteArray,source: String,now: int) -> void:
	if packet.size()>112 or packet.size()<prefix.length()+24 or packet.has(0): return
	var text := packet.get_string_from_utf8()
	if not text.begins_with(prefix) or not Radio.valid_host(source): return
	# The endpoint always uses the actual source IP. No URL, IP address,
	# room code or reconnect ticket is accepted from an announcement.
	var fields := text.substr(prefix.length()).split("|",true,5)
	if fields.size()!=6: return
	var key := fields[0]
	if key.length()!=16 or not key.is_valid_hex_number(false): return
	for i in range(1,5):
		if fields[i].length()>5 or not fields[i].is_valid_int() or str(fields[i].to_int())!=fields[i]: return
	var generation := fields[1].to_int()
	var remote_port := Radio.parse_port(fields[2])
	var seats := fields[3].to_int()
	var level := fields[4].to_int()
	if level<Rules.Voyage.HARD or level>(Rules.Voyage.HARD if prefix==AUTO_PREFIX else Rules.Voyage.ACE): return
	var label := fields[5].strip_edges()
	if generation<1 or not remote_port or seats<0 or seats>Rules.CAPACITY: return
	if label.is_empty() or label.length()>12 or label!=label.strip_escapes(): return
	var previous: Dictionary = rooms.get(key,{})
	if not previous.is_empty():
		if generation<previous.term: return
		if generation==previous.term:
			if remote_port!=previous.port: return
			# A multihomed host is one entry. Prefer loopback for local peers.
			if source!=previous.ip and source!="127.0.0.1" and now-previous.seen<PERIOD*2: return
	elif rooms.size()>=LIMIT: return
	if not seats:
		rooms.erase(key)
		return
	rooms[key] = {"term":generation,"seen":now,"ip":source,"port":remote_port,"count":seats,"name":label,"difficulty":level}

func advertise(state: Dictionary,host_port: int,now: int) -> void:
	if tag.is_empty():
		# Expose a stable public label across lobby handoff, separate from
		# the private signaling token and the game session identifier.
		tag = str(state.id).sha256_text().left(16)
		term = state.term
		port = host_port
		name = str(state.pilots[state.host].name).strip_escapes().strip_edges().left(12)
		if name.is_empty(): name = "Pilot"
		for net: Dictionary in adapters():
			for ip: String in net.addresses:
				if not Radio.valid_host(ip): continue
				var socket := PacketPeerUDP.new()
				if socket.bind(0,ip)==OK:
					senders.append(socket)
					break
	if now<due and count==state.order.size() and difficulty==state.difficulty: return
	difficulty = state.difficulty
	due = now+PERIOD
	count = state.order.size()
	_publish(count)

func _publish(seats: int) -> void:
	var data := (prefix+"%s|%d|%d|%d|%d|%s"%[tag,term,port,seats,difficulty,name]).to_utf8_buffer()
	for sender in senders:
		for offset in Rules.CAPACITY:
			if sender.set_dest_address(GROUP,FIRST_PORT+offset)==OK: sender.put_packet(data)

func close() -> void:
	if listener:
		listener.close()
		listener = null
	rooms.clear()
	if tag.is_empty(): return
	_publish(0)
	for sender in senders: sender.close()
	senders.clear()
	tag = ""
	count = 0
	due = 0
