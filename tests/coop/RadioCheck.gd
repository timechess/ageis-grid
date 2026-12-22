extends "res://tests/coop/LocalPeers.gd"

# Exercise a stalled first negotiation without replacing the native channels.
class Radio extends "res://src/coop/Radio.gd":
	var hellos := 0
	var offers := 0
	var lose_first := false

	func _signal(msg: Array) -> void:
		if msg[0]=="hello": hellos += 1
		if msg[0]=="signal" and msg[2][0]=="offer":
			offers += 1
			if lose_first and offers==1: return
		super._signal(msg)

	func status(other: int) -> String:
		var link: Dictionary = links.get(other,{})
		return "id=%d hello=%d offers=%d retried=%s described=%s pending=%d connected=%s"%[
			id,hellos,offers,link.get("retried",false),link.get("described",false),
			link.get("pending",[]).size(),connected(other)]

var host := Radio.new()
var peer := Radio.new()
var sent := false
var started := 0
var ok := false

func _initialize() -> void:
	host.lose_first = "retry" in OS.get_cmdline_user_args()
	if host.writable(2,true) or peer.writable(1): push_error("disconnected channel writable")
	local_peer(host)
	local_peer(peer)
	started = Time.get_ticks_msec()
	host.open("A","",false,started,27864)
	if host.port!=27864 or host.invite.get_slice(":",1)!="27864" or host.invite.begins_with("AG9"):
		push_error("The host must open the selected port and expose only the direct endpoint")
		quit(1)
		return
	host.invite = "127.0.0.1:%d"%host.port
	peer.open("B",host.invite,false,started)

func _process(_dt: float) -> bool:
	if ok: return false
	var at := Time.get_ticks_msec()
	host.poll(at)
	peer.poll(at)
	if host.error!="" or peer.error!="" or at-started>20000:
		print("radio error ",host.error," / ",peer.error," after ",at-started," ms, sent=",sent)
		print("host ",host.status(2))
		print("peer ",peer.status(1))
		host.close()
		peer.close()
		ok = true
		quit(1)
	elif not sent and host.connected(2) and peer.connected(1):
		if not peer.writable(1,true) or not host.writable(2): push_error("open channels not writable")
		print("connected in ",at-started,"ms")
		sent = true
		print("accepted ",host.send(2,"X".repeat(8192).to_ascii_buffer())," ",peer.send(1,"V".repeat(5120).to_ascii_buffer(),true))
	elif peer.events.size() and host.frames.size():
		ok = true
		var valid: bool = peer.events[0][1]=="X".repeat(8192).to_ascii_buffer() and host.frames[2][0]=="V".repeat(5120).to_ascii_buffer()
		if host.hellos!=1 or peer.hellos!=1 or (host.lose_first and host.offers!=2):
			print("Unexpected handshake counts: hello ",host.hellos," / ",peer.hellos," offers ",host.offers)
			valid = false
		if valid: print("PASS control 8192 view 5120, offers ",host.offers)
		host.close()
		peer.close()
		quit(0 if valid else 1)
	return false
