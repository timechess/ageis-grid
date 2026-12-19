extends "res://tests/coop/LocalPeers.gd"

# The real lobby UI, UDP announcements and peer connections share a machine.
# Scope discovery to loopback so tests never publish games to nearby players.
const Game := preload("res://src/app/Game.gd")
const Session := preload("res://src/coop/CoopSession.gd")
const Radio := Session.Party.Radio
class LocalList extends "res://src/coop/LanDirectory.gd":
	func adapters() -> Array:
		for net: Dictionary in IP.get_local_interfaces():
			if "127.0.0.1" in net.addresses:
				return [{"name":net.name,"addresses":["127.0.0.1"]}]
		return []

var a: Session
var b: Session
var observer := LocalList.new()
var step := -1
var started := 0
var tag := ""

func _initialize() -> void:
	setup.call_deferred()

func browser(callsign: String) -> Session:
	var game := Game.new()
	game.steady = true
	root.add_child(game)
	game.set_physics_process(false)
	game.manual = false
	game.audio.muted = true
	var ui := game.flow.coop
	ui.directory = LocalList.new()
	ui.open()
	ui.input_name.text = callsign
	return ui

func setup() -> void:
	a = browser("Vega")
	b = browser("星轨")
	observer.browse()
	if not a.directory.listener or not b.directory.listener or not observer.listener:
		return finish("no loopback multicast listener")
	if Radio.parse_port("1024")!=1024 or Radio.parse_port("65535")!=65535:
		return finish("port bounds")
	for value: String in ["0","1023","65536","-2222","+2000","999a"]:
		a.host_port.text = value
		a.execute("host")
		if a.party or not a.directory.listener: return finish("invalid host port")
	b.input_ip.text = "127.0.0.1"
	b.execute("join")
	if b.party: return finish("no implicit join port")
	var key := "0123456789abcdef"
	var row := LocalList.PREFIX+key+"|1|51620|4|Vega"
	var at := Time.get_ticks_msec()
	for invalid: String in [row.replace(LocalList.PREFIX,"old|"),row.replace("51620","0"),row.replace("|4|","|5|"),row+"\nX",row.repeat(5)]:
		b.directory.receive(invalid.to_utf8_buffer(),"127.0.0.1",at)
	if not b.directory.rooms.is_empty(): return finish("invalid announcement")
	b.directory.receive(row.to_utf8_buffer(),"127.0.0.1",at)
	b.execute("room "+key)
	if b.party or b.directory.rooms.size()!=1: return finish("full room")
	b.directory.poll(at+LocalList.STALE)
	if not b.directory.rooms.is_empty(): return finish("room did not expire")
	a.host_port.clear()
	a.execute("host")
	if not a.party or a.party.radio.port<1024 or a.directory.listener: return finish("auto port")
	started = Time.get_ticks_msec()
	step = 0

func finish(issue := "") -> void:
	if issue.is_empty(): print("PASS LAN discovery, join, lobby handoff, direct IP and launch withdrawal")
	else: printerr("LAN directory step ",step,": ",issue)
	step = -1
	observer.close()
	for ui: Session in [a,b]:
		if ui: ui._return_title()
	quit(0 if issue.is_empty() else 1)

func _process(_dt: float) -> bool:
	if step<0: return false
	var now := Time.get_ticks_msec()
	observer.poll(now)
	for ui: Session in [a,b]:
		if ui.party and ui.party.radio.ice.is_empty(): local_peer(ui.party.radio)
		if ui.party and ui.party.problem!="":
			finish(ui.party.problem)
			return false
	if now-started>16000:
		finish("timeout")
		return false
	match step:
		0:
			tag = a.directory.tag
			if b.directory.rooms.has(tag) and observer.rooms.has(tag):
				var found: Dictionary = b.directory.rooms[tag]
				if found.name!="Vega" or found.port!=a.party.radio.port or found.ip!="127.0.0.1" or found.count!=1:
					finish("wrong address or player count")
					return false
				b.execute("room "+tag)
				step += 1
		1:
			if b.party and b.party.ready_links() and a.party.ready_links() and observer.rooms.get(tag,{}).get("count")==2:
				a.execute("exit")
				step += 1
		2:
			var next: Dictionary = observer.rooms.get(tag,{})
			if not a.party and b.party.captain() and b.party.ready_links() and next.get("term")==2:
				if next.name!="星轨" or next.count!=1 or next.port!=b.party.radio.port or observer.rooms.size()!=1:
					finish("stale host")
					return false
				a.open()
				a.input_ip.text = "%s:%d"%[next.ip,next.port]
				a.execute("join")
				step += 1
		3:
			if a.party and a.party.ready_links() and b.party.ready_links() and observer.rooms.get(tag,{}).get("count")==2:
				a.execute("ready")
				b.execute("ready")
				step += 1
		4:
			if b.party.room.ready():
				b.execute("start")
				started = now
				step += 1
		5:
			if a.state.stage=="dock" and b.state.stage=="dock" and observer.rooms.is_empty():
				finish("" if b.directory.senders.is_empty() and b.party.radio.locked else "open after launch")
			elif now-started>=LocalList.STALE/2: finish("missing withdrawal")
	return false
