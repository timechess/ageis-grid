extends RefCounted

# Test-only equipment for comparable single-target measurements.
const Run := preload("res://src/campaign/DockRun.gd")
const STAGES := Run.Voyage.BOSS
const KEYS := Run.Voyage.Stats.BOSSES
const RECOMMENDED := [0,1,2,3,2,1,2]

const EARLY := [
	[1,85,0,0,0,0,92,19], [0,0,20,32,2,91], [88,0,33,0,0,0,3,103],
	[16,104,34,10,90], [35,0,5,105,0,0,87,39], [30,89,0,0,6,106]]
const MID := [
	[46,96,23,15,86,112,92,19],[91,23,32,20,2,86,54,112],
	[15,48,23,109,86,112,3,88],[16,104,34,10,86,112,43,123],
	[35,39,44,93,86,112,10,71],[30,169,89,23,45,106,86,112]]
const LATE := [
	[19,72,46,96,126,112,85,92],[91,20,69,63,2,114,86,112],
	[64,99,109,88,147,101,38,52],[43,55,34,90,146,126,116,10],
	[60,120,78,97,86,126,35,93],[169,51,30,89,79,98,146,126]]

static func loadout(index: int, faction: int, setting := -1) -> Run:
	var run := Run.new()
	var power: int = RECOMMENDED[index] if setting<0 else setting
	var id: int = STAGES[power]
	run.wave = id
	run.tier = [3,4,6,6][power]
	run.fleet_rng.seed = 4210+id
	var key: String = KEYS[index]
	run.voyage = Run.Voyage.new(id,run.fleet_rng,key)
	run.voyage.groups = PackedStringArray([key])
	run.voyage.total = run.voyage.hp(key)
	var list: Array = [EARLY,MID,LATE,LATE][power][faction]
	for i in list.size():
		var n: int = list[i]
		if not n: continue
		var elite := power>=2 and i in [0,4]
		run.slots[i] = run.card(n,elite)
	run.rebuild()
	for t in Run.P.NAMES.size():
		if not run.p.active(t) or t in [Run.P.SEAT,Run.P.SOLO]: continue
		run.p.layers[t] = [3,12,150,200][power] if t==faction else [0,8,25,40][power]
	run.p.compile_stats()
	run.leave()
	return run

static func launch(lab: Node, index: int, faction: int, stage := 3) -> void:
	lab.campaign = loadout(index,faction,stage)
	lab.flow.launch(lab.campaign.voyage)

# Tests that exercise an isolated boss explicitly provide that formation.
static func plan(id: int, isolated := true) -> Run.Voyage:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7317+id
	var slot := STAGES.find(id)
	var boss: String = KEYS[slot] if slot>=0 else ""
	var wave := Run.Voyage.new(id,rng,boss)
	if isolated and slot>=0:
		wave.groups = PackedStringArray([boss])
		wave.total = wave.hp(boss)
	return wave

# Routing tests skip combat but must still pass through every scheduled entry.
const Field := preload("res://src/combat/Sector.gd")
static func clear_stream(d: Field) -> int:
	var deployed := 0
	if not d.stream: return deployed
	for tick in 2000:
		for u in d.units:
			if d._main(u) and u.hp>0:
				deployed += 1
				d.kill(u)
		if not d.stream.remaining(): break
		d.stream.step(d)
	return deployed
