extends "res://tests/coop/LocalPeers.gd"

const Party := preload("res://src/coop/Party.gd")
var a := Party.new()
var b := Party.new()
var step := 0
var start := 0

func _initialize() -> void:
	local_peer(a.radio)
	local_peer(b.radio)
	start = Time.get_ticks_msec()
	a.open("North")
	a.radio.invite = "127.0.0.1:%d"%a.radio.port
	b.open("South",a.radio.invite)

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	a.pump(now)
	b.pump(now)
	if now-start>15000 or a.problem!="" or b.problem!="":
		print("Party step ",step," failed after ",now-start,"ms")
		for p: Party in [a,b]:
			print(p.radio.label," id=",p.self_id," joined=",p.joined()," stage=",p.room.s.get("stage","-")," error=",p.problem)
			for k: int in p.radio.links:
				var link: Dictionary = p.radio.links[k]
				print("peer ",k," retry=",link.retried," state=",link.pc.get_connection_state()," channels=",link.control.get_ready_state(),"/",link.view.get_ready_state())
		a.close()
		b.close()
		quit(1)
		return false
	match step:
		0:
			if a.joined() and b.joined():
				a.action("ready",[true])
				b.action("ready",[true])
				step += 1
		1:
			if a.room.ready() and a.action("start"): step += 1
		2:
			if b.room.s.stage=="dock":
				a.action("ready",[true])
				b.action("ready",[true])
				step += 1
		3:
			if b.room.s.stage=="battle":
				b.action("combat",[[200,210,211],false,0,0,{}])
				a.action("combat",[[],true,0,0,{}])
				step += 1
		4:
			if b.room.s.stage=="relay" and b.room.s.pilot==2:
				b.action("combat",[[100,110,111],false,0,0,{}])
				step += 1
		5:
			if b.room.s.stage=="report" and b.room.s.report.result=="perfect":
				a.leave()
				step += 1
		6:
			if a.closed and b.captain() and b.room.s.wave==2 and b.room.s.stage=="dock":
				print("PASS WebRTC lobby, port, relay, perfect, handoff in ",now-start,"ms")
				b.close()
				quit()
	return false
