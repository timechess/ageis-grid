extends RefCounted

# Events with the same source share one clock. Rewards never call damage,
# so a VFX, a damage echo or a pickup cannot be mistaken for a new direct hit.
const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const P := Run.P
const Event := Run.Catalog.Event
var listeners := {}
var r: Run
var lab: Node2D
var now: int:
	get: return lab.tick
var launch_until := -1
var hot_ticks := 0
var high_band := false
var first_high := false
var needs_cooling := false
var near_limit := false
var recovery_shot := false
var cold_until := -1
var cooled := 0.0
var probing := {}
var decoded := {}
var seals: Array[Dictionary] = []
var entrance := Vector2.ZERO

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	# Compile only equipped listeners. Equipment is fixed for a sortie.
	# Keep event order stable across swaps of unrelated sockets.
	for n: int in run.owners:
		var spec: Dictionary = Run.DATA[n]
		if spec.has("event") and run.effect_enabled(n):
			listeners.get_or_add(spec.event,[]).append(n)
	for group: Array in listeners.values(): group.sort()

func record(event: Event, pos := Vector2.INF, axis := Vector2.ZERO, amount := 1.0,
		counter := "", hot := false) -> void:
	if not listeners.has(event): return
	for n: int in listeners[event]:
		var spec: Dictionary = Run.DATA[n]
		if spec.has("min_fuel") and lab.ship.fuel<r.p.fuel*spec.min_fuel: continue
		if spec.has("every") and not r.tick(n,spec.every,amount,"" if n==29 else counter): continue
		earn(n,pos,axis,spec.get("hot_bonus",0) if hot else 0)

func enabled(n: int) -> bool:
	return r.flight_growth(n)

# Potential from the current loadout only. Read the same owners, recipients
# and per-wave counters as earn(), including a partner's extra charges.
func opportunities() -> Dictionary:
	var result := {}
	if r.p.lock_layers or r.endless: return result
	for n: int in r.owners:
		if not r.growth_possible(n): continue
		if n==80 and not lab.fx.ready(n): continue
		for t: int in r.stack_targets(n):
			if r.p.space_for(t)>0:
				if Run.DATA[n].has("goal"): result[Run.DATA[n].goal] = true
				break
	return result

func earn(n: int,pos := Vector2.INF,axis := Vector2.ZERO,extra := 0) -> bool:
	if not enabled(n): return false
	var prior := int(r.gains.get(n,0))
	r.award(n,1,extra)
	if r.gains.get(n,0)<=prior: return false
	if Run.DATA[n].get("hybrid",false): r.events.get_or_add("flight",{})[n] = true
	if seals.size()>=10: seals.pop_front()
	seals.append({"id":n,"tick":now,"pos":pos,"axis":axis})
	return true

func ignite(shielded: bool) -> void:
	launch_until = now+24 if shielded else -1

func dodge(parry: bool,point: Vector2) -> void:
	if launch_until>=0 and now<launch_until:
		record(Event.LAUNCH_EVADE,point)
		launch_until = -1
	if not parry and graze_heat() and lab.fx.ready(130) and earn(130,point):
		lab.fx.cooldown[130] = now+Run.DATA[130].cd

func graze_heat() -> bool:
	return lab.ship.heat>=r.p.heat*0.30

func high() -> bool:
	return not lab.ship.locked and lab.ship.energy>0 and lab.ship.heat>=r.p.heat*0.75

func drift() -> void:
	cold_until = now+180
	cooled = 0.0

func thermometer(was_locked: bool) -> void:
	var ship: Variant = lab.ship
	if was_locked and not ship.locked: recovery_shot = true
	var ratio: float = ship.heat/r.p.heat
	if high() and not high_band: first_high = true
	high_band = high()
	if not high_band: first_high = false
	if ship.locked or ship.energy<=0:
		near_limit = false
		hot_ticks = 0
		return
	if ratio>=0.9: near_limit = true
	if lab.duel.pulse>0:
		hot_ticks = 0
		return
	if ratio<=0.60:
		var natural: bool = ship.cooled>0 and (ship.heat+ship.cooled)/r.p.heat>0.60
		if natural:
			if near_limit: record(Event.DEEP_COOL)
			needs_cooling = false
		near_limit = false
	if now<=cold_until and ship.cooled>0:
		cooled += ship.cooled
		if cooled>=15.0:
			cold_until = -1
			record(Event.TURN_COOL)

func launch(info: Dictionary) -> void:
	if recovery_shot:
		info.recovery = true
		recovery_shot = false
	if info.rapid or not info.get("high",false):
		hot_ticks = 0

func hit(info: Dictionary,point: Vector2) -> void:
	record(Event.DIRECT_HIT,point,Vector2.ZERO,1.0,"",info.get("hot",false))
	if first_high and high():
		first_high = false
		record(Event.FIRST_HOT_HIT,point)
	if info.get("recovery",false): record(Event.RECOVERY_HIT,point)
	if not info.get("high",false) or info.get("rapid",false) or needs_cooling:
		hot_ticks = 0
		return
	hot_ticks += 1
	if hot_ticks==3:
		if earn(46,point): needs_cooling = true
		hot_ticks = 0

func etched(u: Unit) -> void:
	if not enabled(43) or u.etch.stacks<6 or not lab.sector._main(u): return
	var id := u.get_instance_id()
	var count := 2 if u.etch.stacks>=10 else 1
	var old := int(probing.get(id,0))
	if count<=old: return
	probing[id] = count
	for i in range(old,count): earn(43,u.p,Vector2.RIGHT*(i+1))

func decode(u: Unit) -> void:
	if not enabled(65) or u.etch.stacks<=0 or not lab.sector._main(u): return
	var id := u.get_instance_id()
	if decoded.has(id): return
	decoded[id] = true
	earn(65,u.p)

func step() -> void:
	while not seals.is_empty() and seals[0].tick+24<=now: seals.pop_front()
