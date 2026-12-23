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
var automatic := false
var incompatible := Session.Party.new()

func _initialize() -> void:
	automatic = "auto" in OS.get_cmdline_user_args()
	setup.call_deferred()

func browser(callsign: String) -> Session:
	var game := Game.new()
	game.steady = true
	root.add_child(game)
	game.set_physics_process(false)
	game.manual = automatic
	game.audio.muted = true
	var ui := game.flow.coop
	ui.directory = LocalList.new()
	ui.open(automatic)
	ui.input_name.text = callsign
	return ui

func setup() -> void:
	a = browser("Vega")
	b = browser("星轨")
	observer.prefix = a.directory.prefix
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
	var row := a.directory.prefix+key+"|1|51620|4|2|Vega"
	var other := LocalList.PREFIX if automatic else LocalList.AUTO_PREFIX
	b.directory.receive(row.replace(a.directory.prefix,other).to_utf8_buffer(),"127.0.0.1",Time.get_ticks_msec())
	if not b.directory.rooms.is_empty(): return finish("cross-mode announcement")
	var at := Time.get_ticks_msec()
	for invalid: String in [row.replace(a.directory.prefix,"old|"),row.replace("51620","0"),row.replace("|4|","|5|"),row.replace("|2|","|9|"),row+"\nX",row.repeat(5)]:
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
	local_peer(incompatible.radio)
	incompatible.open("Manual","127.0.0.1:%d"%a.party.radio.port)
	# Check an older ruleset on manual hosts and a manual pilot on auto hosts.
	if not automatic: incompatible.radio.protocol = "ag09-9"
	started = Time.get_ticks_msec()
	step = 0

func finish(issue := "") -> void:
	if issue.is_empty(): print("PASS LAN discovery, join, lobby handoff, direct IP and launch withdrawal. Auto = ",automatic)
	else: printerr("LAN directory step ",step,": ",issue)
	step = -1
	observer.close()
	incompatible.close()
	for ui: Session in [a,b]:
		if ui: ui._return_title()
	quit(0 if issue.is_empty() else 1)

func _process(_dt: float) -> bool:
	if step<0: return false
	var now := Time.get_ticks_msec()
	if incompatible.problem=="": incompatible.pump(now)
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
				if not automatic and found.difficulty!=Game.Run.Voyage.ACE:
					a.execute("difficulty 4")
					return false
				if automatic and found.difficulty!=Game.Run.Voyage.HARD:
					finish("invalid auto level")
					return false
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
				if next.difficulty!=(2 if automatic else 4) or next.name!="星轨" or next.count!=1 or next.port!=b.party.radio.port or observer.rooms.size()!=1:
					finish("stale host")
					return false
				a.open(automatic)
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
			for ui: Session in [a,b]:
				if ui.state.stage!="strategy" or ui.serial!=ui.state.seq or not ui.party.pending.is_empty(): continue
				if ui.party.room.strategy_turn()!=ui.me: continue
				if not ui.flow.bans.visible or not ui.flow.bans.selecting: return fail("missing strategy selector")
				var key := InputEventKey.new()
				key.pressed = true
				key.keycode = KEY_P if ui.party.room.can_pass(ui.me) else KEY_ENTER
				ui.flow.bans.plans.focus = 18 if ui.me==1 else 13
				ui.handle(key)
			if a.state.stage=="dock" and b.state.stage=="dock" and observer.rooms.is_empty():
				if not b.directory.senders.is_empty() or not b.party.radio.locked: return fail("open after launch")
				for ui: Session in [a,b]:
					if ui.lab.campaign.strategy!=(18 if ui.me==1 else 13) or ui.lab.campaign.defense!=Session.Run.Strategy.CARDS[ui.lab.campaign.strategy].defense: return fail("strategy mismatch")
					if ui.state.auto!=automatic or (ui.lab.campaign.mode==Session.Run.Mode.AUTO)!=automatic: return fail("changed room mode")
				if incompatible.problem!="version" or incompatible.joined(): return fail("incompatible pilot admitted")
				if not automatic:
					finish()
					return false
				a.execute("ready")
				b.execute("ready")
				step += 1
			elif now-started>=LocalList.STALE/2: finish("missing withdrawal")
		6:
			if a.state.stage!="battle" or b.state.stage!="battle": return false
			for ui: Session in [a,b]:
				if not ui.lab.pilot or ui.lab.current_plan.mode!=Session.Run.Mode.AUTO: return fail("missing pilot")
				# The only launch inputs here are the two players' ready votes.
				for j in 320:
					ui.lab.pilot.observe(ui.lab.sector,ui.lab.ship,ui.lab.tick)
					ui.lab._physics_process(1.0/60)
				if not ui.lab.hits or not ui.lab.flow.session.profile(Session.Run.Mode.AUTO).progress.is_empty(): return fail("no hits or solo save")
			finish()
	return false

func fail(issue: String) -> bool:
	finish(issue)
	return false
