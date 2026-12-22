extends "res://tests/coop/LocalPeers.gd"

# A LAN invite embeds the listener's address. When the captain leaves in
# the lobby, the next captain must be able to admit a replacement pilot.
const Party := preload("res://src/coop/Party.gd")
var a := Party.new()
var b := Party.new()
var c := Party.new()
var replacement := Party.new()
var stage := 0
var start := 0
var code := ""

func _initialize() -> void:
	for member: Party in [a,b,c,replacement]: local_peer(member.radio)
	start = Time.get_ticks_msec()
	a.open("A")
	a.radio.invite = "127.0.0.1:%d"%a.radio.port
	code = a.radio.invite
	b.open("B",code)

func finish(ok: bool) -> void:
	if ok: print("PASS LAN lobby migration, new invitation, seat reuse and launch")
	else:
		printerr("Lobby failure at ",stage)
		for p: Party in [a,b,c,replacement]:
			print(p.radio.label," ",p.self_id," ",p.problem," ",p.room.s.get("order",[])," links ",p.radio.links.keys()," ready ",p.ready_links())
	for p: Party in [a,b,c,replacement]: p.close()
	quit(0 if ok else 1)

func _process(_dt: float) -> bool:
	var now := Time.get_ticks_msec()
	for p: Party in [a,b,c,replacement]:
		if not p.radio.label.is_empty(): p.pump(now)
		select_strategy(p)
		if p.problem!="" or now-start>18000:
			finish(false)
			return false
	match stage:
		0:
			if b.joined():
				c.open("C",code)
				stage += 1
		1:
			if c.ready_links() and b.ready_links() and a.room.s.order.size()==3:
				a.leave()
				stage += 1
		2:
			if a.closed and b.captain() and b.ready_links() and c.ready_links() and b.radio.invite!=code and b.radio.invite==c.radio.invite:
				replacement.open("D",b.radio.invite)
				stage += 1
		3:
			if replacement.ready_links() and b.ready_links() and c.ready_links() and b.room.s.order==[2,3,1]:
				for p: Party in [b,c,replacement]: p.action("ready",[true])
				stage += 1
		4:
			if b.room.ready() and b.action("start"): stage += 1
		5:
			if c.room.s.stage=="dock" and replacement.room.s.stage=="dock":
				finish(c.room.s.host==2 and replacement.self_id==1 and b.room.s.pilots[1].name=="D")
	return false
