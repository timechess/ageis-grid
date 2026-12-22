extends SceneTree

# Same-machine WebRTC tests need a route even when the runner has no
# usable LAN candidate. Answer STUN Binding on loopback only. The actual
# ICE checks and both data channels still go directly between native peers.
const COOKIE := [0x21,0x12,0xa4,0x42]
var _binding := PacketPeerUDP.new()
var _url := ""

# Ordinary room commands on the real channel. Avoid retries while another
# input is waiting for the captain to acknowledge it.
func select_strategy(p: Variant) -> void:
	if not p.joined() or p.paused or p.room.s.stage!="strategy": return
	if p.room.strategy_turn()==p.self_id and p.pending.is_empty():
		p.action("strategy",[[0,1,7,10,14][p.self_id]])

func local_peer(radio: RefCounted) -> void:
	if not _binding.is_bound():
		if _binding.bind(0,"127.0.0.1")!=OK:
			push_error("Cannot start the local WebRTC test binding")
			quit(1)
			return
		_url = "stun:127.0.0.1:%d"%_binding.get_local_port()
		process_frame.connect(_answer_bindings)
	radio.ice.append({"urls":[_url]})

func _answer_bindings() -> void:
	while _binding.get_available_packet_count():
		var query := _binding.get_packet()
		if _binding.get_packet_ip()!="127.0.0.1" or query.size()<20: continue
		if query[0]!=0 or query[1]!=1 or query.slice(4,8)!=PackedByteArray(COOKIE): continue
		if (query[2]<<8)+query[3]!=query.size()-20: continue
		var source := _binding.get_packet_port()
		# RFC 8489. Echo the transaction ID and report the sender's own
		# IPv4 address and UDP port in the XOR-MAPPED-ADDRESS attribute.
		var reply := PackedByteArray([1,1,0,12])
		reply.append_array(query.slice(4,20))
		reply.append_array(PackedByteArray([0,0x20,0,8,0,1,
			(source>>8)^COOKIE[0],(source&255)^COOKIE[1],
			127^COOKIE[0],COOKIE[1],COOKIE[2],1^COOKIE[3]]))
		_binding.set_dest_address("127.0.0.1",source)
		_binding.put_packet(reply)
