extends RefCounted

# A small rendezvous service, embedded for LAN rooms or run behind a WSS
# reverse proxy. It never sees inputs, play states or spectator packets.
# Relay views and pilot handoffs carry in-flight ships. Mixing clients with
# the old five-ship rule could reject a valid kill after captain migration.
const PROTOCOL := "ag10-1"
const AUTO_PROTOCOL := PROTOCOL+"-auto"
const CAPACITY := 4
const MAX_CONNECTIONS := 128
const MAX_SIGNAL := 16384
const HANDSHAKE_MS := 8000
const LOBBY_MS := 1800000
var server := TCPServer.new()
var sockets: Array[Dictionary] = []
var rooms := {}
var version := ""
var limit := 0
var private_code := ""

func listen(port: int, protocol: String, capacity: int, token := "", address := "*") -> Error:
	version = protocol
	limit = capacity
	private_code = token
	return server.listen(port,address)

func stop() -> void:
	for link in sockets: link.socket.close()
	sockets.clear()
	rooms.clear()
	server.stop()

func adopt(captain: int, order: Array, at: int) -> Dictionary:
	# Reserve the exact surviving seats during a LAN lobby move. Each
	# single-use assignment goes directly to the corresponding WebRTC peer.
	var room := {"peers":{},"locked":false,"resumes":{},"host":captain,"expiry":at+LOBBY_MS}
	var keys := {}
	for id: int in order:
		var key := Crypto.new().generate_random_bytes(16).hex_encode()
		room.resumes[key] = id
		keys[id] = key
	rooms[private_code] = room
	return keys

func _write(c: Dictionary, data: Array) -> void:
	if c.socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		c.socket.send_text(JSON.stringify(data))

func _deny(c: Dictionary, why: String) -> void:
	_write(c,["error",why])
	c.socket.close(1008,why)

func _names(room: Dictionary) -> Dictionary:
	var names := {}
	for id: int in room.peers: names[str(id)] = room.peers[id].label
	return names

func _register(c: Dictionary, message: Array, at: int) -> void:
	# [hello, rules, room key, create, display name, reconnect nonce]
	if message.size()!=6 or message[0]!="hello" or message[1]!=version:
		_deny(c,"version")
		return
	if not message[2] is String or not message[3] is bool or not message[4] is String or not message[5] is String:
		_deny(c,"invalid")
		return
	var code: String = message[2]
	var create: bool = message[3]
	# A LAN listener serves just one lobby. Joining by endpoint never grants
	# permission to create it or take over an existing pilot's reserved seat.
	if not create and code.is_empty() and not private_code.is_empty(): code = private_code
	var label: String = message[4].strip_edges().left(12)
	var nonce: String = message[5]
	if code.length()!=12 or not code.is_valid_hex_number(false) or nonce.length()!=32 or not nonce.is_valid_hex_number(false) or label.is_empty() or "\n" in label or "\r" in label:
		_deny(c,"invalid")
		return
	if private_code!="" and code!=private_code:
		_deny(c,"missing")
		return
	if create:
		if rooms.has(code):
			_deny(c,"in_use")
			return
		rooms[code] = {"peers":{},"locked":false,"resumes":{},"host":1,"expiry":at+LOBBY_MS}
	if not rooms.has(code):
		_deny(c,"missing")
		return
	var r: Dictionary = rooms[code]
	var id: int = r.resumes.get(nonce,0)
	if id==0:
		if r.locked or r.resumes.size()>=limit or r.peers.size()>=limit:
			_deny(c,"closed")
			return
		id = 1
		while r.peers.has(id) or id in r.resumes.values(): id += 1
		if id>limit:
			_deny(c,"closed")
			return
	elif r.peers.has(id):
		_deny(c,"in_use")
		return
	c.key = code
	c.label = label
	c.id = id
	c.nonce = nonce
	r.resumes[nonce] = id
	_write(c,["welcome",id,r.host,_names(r)])
	for other: Dictionary in r.peers.values(): _write(other,["peer",id,label])
	r.peers[id] = c

func _message(c: Dictionary, msg: Array, at: int) -> void:
	if not c.id:
		_register(c,msg,at)
		return
	if not rooms.has(c.key) or msg.is_empty(): return
	var r: Dictionary = rooms[c.key]
	match msg[0]:
		"signal":
			if msg.size()!=3 or not msg[1] is float or not msg[2] is Array: return
			var to := int(msg[1])
			if to!=c.id and r.peers.has(to): _write(r.peers[to],["signal",c.id,msg[2]])
		"lock":
			if c.id==r.host:
				r.locked = true
				r.expiry = at+10800000
		"host":
			if c.id==r.host and msg.size()==2 and msg[1] is float and r.peers.has(int(msg[1])):
				r.host = int(msg[1])
		"bye":
			r.resumes.erase(c.nonce)
			c.socket.close()

func _remove(c: Dictionary) -> void:
	sockets.erase(c)
	if not rooms.has(c.key): return
	var r: Dictionary = rooms[c.key]
	r.peers.erase(c.id)
	if not r.locked: r.resumes.erase(c.nonce)
	if r.peers.is_empty(): rooms.erase(c.key)
	elif c.id==r.host: r.host = r.peers.keys().min()
	for other: Dictionary in r.peers.values(): _write(other,["offline",c.id])

func poll(at: int) -> void:
	while server.is_connection_available():
		var stream := server.take_connection()
		if sockets.size()>=MAX_CONNECTIONS:
			stream.disconnect_from_host()
			continue
		var socket := WebSocketPeer.new()
		socket.inbound_buffer_size = 65536
		socket.max_queued_packets = 64
		if socket.accept_stream(stream)!=OK: continue
		sockets.append({"socket":socket,"id":0,"key":"","label":"","nonce":"","until":at+HANDSHAKE_MS})
	for c: Dictionary in sockets.duplicate():
		var ws: WebSocketPeer = c.socket
		ws.poll()
		if (not c.id and at>c.until) or (rooms.has(c.key) and at>rooms[c.key].expiry):
			ws.close()
			_remove(c)
			continue
		if ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
			_remove(c)
			continue
		if ws.get_ready_state()!=WebSocketPeer.STATE_OPEN: continue
		for j in mini(ws.get_available_packet_count(),32):
			var packet := ws.get_packet()
			if packet.size()>MAX_SIGNAL or not ws.was_string_packet():
				_deny(c,"invalid")
				break
			var msg: Variant = JSON.parse_string(packet.get_string_from_utf8())
			if not msg is Array:
				_deny(c,"invalid")
				break
			_message(c,msg,at)
