extends "res://tests/coop/LocalPeers.gd"

const Party := preload("res://src/coop/Party.gd")

# The first vote is on the wire. Reject the second vote twice while the
# captain's acknowledgement is delayed, then use the real ordered channel.
class BusyRadio extends "res://src/coop/Radio.gd":
	var rejects := 2
	var handoffs := 0
	var received: Array[int] = []
	var votes: Array[bool] = []

	func send(k: int, packet: PackedByteArray, picture := false) -> bool:
		var msg := Party.Wire.unpack(packet)
		if not msg.is_empty() and msg[0]=="state" and msg[1].host!=id:
			handoffs += 1
			if handoffs<=2: return false
		if not msg.is_empty() and msg[0]=="input" and msg[5]=="ready":
			if msg[4]==2 and rejects>0:
				rejects -= 1
				return false
			received.append(msg[4])
			votes.append(msg[6][0])
		return super.send(k,packet,picture)

var a := Party.new()
var b := Party.new()
var busy := BusyRadio.new()
var departing := BusyRadio.new()
var step := 0
var start := 0

func _initialize() -> void:
	a.radio = departing
	b.radio = busy
	local_peer(a.radio)
	local_peer(b.radio)
	start = Time.get_ticks_msec()
	a.open("North")
	a.radio.invite = "127.0.0.1:%d"%a.radio.port
	b.open("South",a.radio.invite)

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if step!=1 or busy.received.size()>=4: a.pump(now)
	b.pump(now)
	select_strategy(a)
	select_strategy(b)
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
				b.action("ready",[false])
				var vote := [true]
				b.action("ready",vote)
				vote[0] = false
				b.action("ready",vote)
				b.action("ready",[true])
				if busy.rejects!=1 or busy.received!=[1]: push_error("a later command overtook a failed send")
				step += 1
		1:
			if a.room.ready() and b.pending.is_empty() and a.action("start"):
				if busy.received!=[1,2,3,4] or busy.votes!=[false,true,false,true] or b.retry_input_at: push_error("retry sent duplicate votes or changed their order or payload")
				step += 1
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
				if departing.handoffs!=3 or not a.unsent.is_empty(): push_error("only retry unaccepted handoffs")
				print("PASS WebRTC lobby, port, relay, perfect, handoff with two rejections in ",now-start,"ms")
				b.close()
				quit()
	return false
