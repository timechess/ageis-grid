extends "res://tests/coop/LocalPeers.gd"

# Check what actually crosses the reliable channel. The guest only sees
# confirmed HP, even when both pilots fire around a heartbeat boundary.
const Party := preload("res://src/coop/Party.gd")
const HITS := 120
var host := Party.new()
var guest := Party.new()
var start := 0
var step := 0
var firing := 0
var ticks := 0
var pending := [0,0]
var last_hp := 0
var changes := 0
var first := 0
var last_local := 0
var local_changes := 0

func _initialize() -> void:
	Engine.max_fps = 120
	local_peer(host.radio)
	local_peer(guest.radio)
	start = Time.get_ticks_msec()
	host.open("Wind")
	host.radio.invite = "127.0.0.1:%d"%host.radio.port
	guest.open("Tide",host.radio.invite)

func finish(error := "") -> void:
	host.close()
	guest.close()
	if error!="":
		printerr("Volley check ",step,": ",error)
		quit(1)
	else:
		print("PASS WebRTC ",2*HITS," hits in ",changes," guest / ",local_changes," captain HP updates, final hits flushed on death")
		quit()

func guards(p: Party) -> Array:
	var kills := []
	for uid: int in p.room.s.ships:
		if p.room.s.ships[uid].owner==p.self_id: kills.append(uid)
	return kills

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	host.pump(now)
	guest.pump(now)
	if now-start>15000 or host.problem!="" or guest.problem!="":
		finish("connection or timeout "+host.problem+" "+guest.problem)
		return false
	match step:
		0:
			if host.ready_links() and guest.ready_links():
				host.action("ready",[true])
				guest.action("ready",[true])
				step += 1
		1:
			if host.room.ready() and host.action("start"):
				# Jump only the fixture to wave four. Ready, combat and report
				# use the same network messages as a normal room.
				host.room.s.wave = 3
				host.room._port()
				host.room._commit()
				step += 1
		2:
			if guest.room.s.stage=="dock" and guest.room.s.wave==4:
				for p: Party in [host,guest]: p.action("ready",[true])
				step += 1
		3:
			if guest.room.s.stage=="boss":
				for p: Party in [host,guest]: p.action("combat",[guards(p),false,0,0,{}])
				step += 1
		4:
			if guest.room.s.pilots[2].status=="core" and guest.room.s.pilots[1].status=="core":
				first = guest.room.s.core.hp
				last_hp = first
				last_local = first
				firing = now
				step += 1
		5:
			var hp := guest.published_hp()
			if host.published_hp()!=last_local:
				last_local = host.published_hp()
				local_changes += 1
			if hp!=last_hp:
				if hp>=last_hp:
					finish("HP rolled back")
					return false
				last_hp = hp
				changes += 1
			var count := mini(HITS,1+floori((now-firing)*0.06))
			for p: Party in [host,guest]:
				var i := p.self_id-1
				pending[i] += count-ticks
				if not p.volley_due(pending[i],now): continue
				if p.action("combat",[[],false,1,pending[i],{}]):
					p.next_volley = 0
					pending[i] = 0
			ticks = count
			if hp==first-2*HITS and guest.pending.is_empty():
				if changes<5 or changes>10 or local_changes<5 or local_changes>10 or last_local!=hp:
					finish("unexpected number of batches "+str(changes))
					return false
				guest.action("combat",[[],true,1,7,{}])
				step += 1
		6:
			if host.room.s.pilots[2].status=="down":
				host.action("combat",[[],true,1,3,{}])
				step += 1
		7:
			if guest.room.s.stage=="report":
				var s := guest.room.s
				if s.report.result!="boss_lost" or s.core.hp!=first-2*HITS-10 or s.core.damage!={1:HITS+3,2:HITS+7}:
					finish("lost final volley")
				elif guest.room.ranking()!=host.room.ranking() or guest.room.ranking()[0].seat!=2:
					finish("inconsistent standings")
				else: finish()
	return false
