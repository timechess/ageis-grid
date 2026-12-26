extends "res://tests/coop/LocalPeers.gd"

# Private short-code rendezvous over a real WebSocket + twelve directed
# WebRTC paths. Drive only the clients' normal Party API, except when
# intentionally dropping a connection or advancing the grace clock.
const Party := preload("res://src/coop/Party.gd")
const Rules := Party.Room.Rules
const Beacon := Party.Radio.Beacon
var service := Beacon.new()
var fleet: Array[Party] = []
var late := Party.new()
var next := 0
var started := 0
var ticket := ""
var left := 0
var freeze := 0
var switched := 0
var failed := false
var offset := 0
var life_before_disconnect := 0

func _initialize() -> void:
	Engine.max_fps = 120
	started = Time.get_ticks_msec()
	if service.listen(0,Rules.PROTOCOL,Rules.CAPACITY,"","127.0.0.1")!=OK:
		finish("listener")
		return
	OS.set_environment("AEGIS_SIGNAL_URL","ws://127.0.0.1:%d"%service.server.get_local_port())
	var bad := Party.new()
	bad.open("Invalid","AG9-127.0.0.1:0-000000000000")
	if bad.problem!="invalid": finish("address validation")
	bad.close()
	var captain := Party.new()
	local_peer(captain.radio)
	captain.open("A","",true)
	fleet.append(captain)
	ticket = captain.radio.invite
	if ticket.length()!=16: finish("short code")

func finish(why := "") -> void:
	if failed: return
	failed = true
	for pilot in fleet: pilot.close()
	late.close()
	service.stop()
	OS.unset_environment("AEGIS_SIGNAL_URL")
	if why!="":
		printerr("Failure at step ",next," / ",why)
		quit(1)
	else:
		print("PASS short code, lobby rejoin, launch lock, WebRTC recovery, relay transfer, withdrawal, host timeout")
		quit()

func onboard() -> void:
	var pilot := Party.new()
	local_peer(pilot.radio)
	pilot.open("ABCD"[fleet.size()],ticket)
	fleet.append(pilot)

func together(stage: String, members: Array) -> bool:
	for id: int in members:
		var p := fleet[id-1]
		if not p.joined() or p.paused or p.room.s.stage!=stage or p.room.s.order!=members: return false
		if stage=="lobby" and not p.ready_links(): return false
	return true

func _process(_delta: float) -> bool:
	if failed: return false
	var now := Time.get_ticks_msec()+offset
	if now-offset-started>32000: finish("timeout")
	service.poll(now)
	for entry in fleet:
		entry.pump(now)
		select_strategy(entry)
		if not entry.problem.is_empty():
			finish(entry.problem)
			return false
	var a := fleet[0]
	var crew := [1,2,3,4]
	if next==0:
		if together("lobby",crew.slice(0,fleet.size())):
			if fleet.size()<4: onboard()
			else:
				fleet[3].leave()
				next += 1
		return false
	var b := fleet[1]
	var c := fleet[2]
	var d := fleet[3]
	match next:
		1:
			if d.closed and together("lobby",[1,2,3]):
				fleet.pop_back()
				onboard()
				next += 1
		2:
			if together("lobby",crew):
				for pilot in fleet: pilot.action("ready",[true])
				next += 1
		3:
			if a.room.ready() and a.action("start"): next += 1
		4:
			if together("dock",crew):
				late.open("Late",ticket)
				next += 1
		5:
			late.pump(now)
			if late.problem!="":
				if late.problem!="closed":
					finish("late join "+late.problem)
					return false
				late.close()
				left = a.room.remaining()
				a.radio.links[2].pc.close()
				next += 1
		6:
			if a.paused and c.paused:
				freeze = now
				next += 1
		7:
			if together("dock",crew) and a.radio.connected(2) and b.radio.connected(1):
				if now-freeze<2000 or absi(a.room.remaining()-left)>400: finish("clock moved during loss")
				for pilot in fleet: pilot.action("ready",[true])
				next += 1
		8:
			if together("battle",crew):
				a.action("combat",[[100,110,111],false,0,0,{}])
				b.action("combat",[[200,210,211],false,0,0,{}])
				c.action("combat",[[],true,0,0,{}])
				d.action("combat",[[],true,0,0,{}])
				next += 1
		9:
			if together("relay",crew):
				if a.room.s.pilot!=1 or a.room.s.field.size()!=6: finish("relay formation")
				a.action("combat",[[300],false,0,0,{400:[10,0,0,10,25,30,1],310:[2,1,41],410:[3,3,14]}])
				switched = now
				next += 1
		10:
			if now-switched>400:
				a.leave()
				next += 1
		11:
			if a.closed and b.captain() and together("relay",[2,3,4]):
				if b.room.s.pilot!=2 or b.room.s.wounds[400][0]!=10 or b.room.remaining()>119700: finish("handoff state")
				if b.room.s.wounds.get(310)!=[2,1,41] or b.room.s.wounds.get(410)!=[3,3,14]: finish("inbound handoff")
				c.leave()
				next += 1
		12:
			if c.closed and together("relay",[2,4]):
				if b.room.s.field.size()!=3 or b.room.count(3)>0: finish("withdrawal")
				if b.room.s.wounds.has(310) or b.room.s.wounds.get(410)!=[3,3,14]: finish("withdraw incoming")
				b.action("combat",[[400,410,411],false,0,0,{}])
				next += 1
		13:
			if together("report",[2,4]):
				if b.room.s.report.result!="perfect": finish("defense")
				next += 1
		14:
			if together("dock",[2,4]) and b.room.s.wave==2:
				life_before_disconnect = d.room.s.pilots[4].life
				b.close()
				offset += Party.LOST+5
				next += 1
		15:
			if d.paused:
				offset += Party.GRACE+5
				next += 1
		16:
			if d.captain() and d.room.active()==[4]:
				if d.room.s.pilots[4].life!=life_before_disconnect or d.room.s.wave!=2: finish("grace mutated progress")
				elif d.room.remaining()<Rules.PORT_MS-2000: finish("grace consumed port time")
				else: finish()
	return false
