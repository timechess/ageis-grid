extends RefCounted

const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const P := Run.P
# No projectile references survive a batch change.
const SAVE := ["arc","rail_wait","anneal_blocked","anneal_end","beam_end","beam_at","beam_count",
	"thunder_end","thunder_at","thunder_base"]
var lab: Node2D
var r: Run
var p: P
var ship: Ship
var now: int:
	get: return lab.tick
var fx: Variant:
	get: return lab.fx
var red: bool:
	get: return p.active(P.HEAT)

var arc := -1
var vents := -1000
var rail_wait := 0
var last_round := {}
var anneal_blocked := false
var anneal_end := -1
var beam_end := -1
var beam_at := -1
var beam_count := 0
var beam_live := false
var piston := -100
var thunder_end := -1
var thunder_at := -1
var thunder_base := 0.0
var last_sparks := -100
var warm := false

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship

func tier(n: int,a: float,b: float) -> float:
	return b if r.quality(n)==2 else a

func stop_fire() -> void:
	beam_live = false

func reset_batch() -> void:
	stop_fire()
	last_round = {}

func loss(broken: bool) -> void:
	if broken and fx.ready(86):
		var duration := roundi(60*fx.use(86))
		arc = now+duration
		lab.duel.protected_ticks = maxi(lab.duel.protected_ticks,duration)
	if not fx.ready(98) or now<thunder_end: return
	fx.cooldown[98] = now+Run.DATA[98].cd
	thunder_base = p.shield
	thunder_end = now+180
	thunder_at = now
	lab.audio.notify("ping",0.83)

func peak() -> void:
	if not fx.ready(92): return
	ship.energy = p.heat*fx.use(92)/100.0
	ship.locked = false
	ship.quiet = 0
	ship.heat_elapsed = 0
	ship.heat_idle = 0
	fx.at_limit = false
	vents = now
	lab.audio.cue("vent")

func temperature(fraction: float) -> void:
	# A same-step frost vent releases the gun but the lock already
	# interrupted this cool-down. Require a new crossing afterwards.
	if lab.duel.pulse or ship.locked or (not red and vents==now):
		anneal_end = -1
		anneal_blocked = true
	elif fraction<0.75:
		anneal_blocked = false
	warm = ship.overloaded()
	if not warm:
		rail_wait = 0
		last_round = {}

func anneal() -> void:
	if r.has(101) and now>=beam_end:
		anneal_end = now+240
		lab.audio.notify("ping",1.18)

func begin() -> void:
	if ship.locked: stop_fire()

func clock(held: bool,live: bool,hot: bool) -> void:
	var permitted := held and not ship.locked
	if red and hot and live and rail_wait>0: rail_wait -= 1
	beam_live = permitted and now<beam_end
	if beam_live: sweep()

func sweep() -> void:
	if now<beam_at or beam_count>=12: return
	beam_at = now+15
	beam_count += 1
	var start: Vector2 = ship.pos+ship.gun*lab.MUZZLE_OFFSET
	var value := p.shot(false,red)*tier(101,0.8,1.2)
	fx.beam(start,fx.edge(start,ship.gun),value,"9fdef1",false,null,3,101)
	if beam_count%4==1: lab.audio.notify("ping",1.21)

func launch(info: Dictionary) -> void:
	if now<anneal_end and not ship.locked and not lab.duel.pulse:
		anneal_end = -1
		beam_end = now+180
		beam_at = now
		beam_count = 0
		beam_live = true
		sweep()
	if info.hot and p.sparks(true):
		last_sparks = now
	if not r.has(96): return
	if red and info.hot:
		last_round = info
		info.path = true
		if not rail_wait: engrave()

# Hold the last real shot for the next interval. It may still be flying,
# or it may already have reached a target between samples.
func engrave() -> void:
	if last_round.is_empty(): return
	var info := last_round
	last_round = {}
	var ratio: float = fx.magnitude(r,96)*0.01
	info.track = info.main*ratio
	rail_wait = 39
	if info.has("endpoint"): trace(info,info.endpoint)

func trace(info: Dictionary,endpoint: Vector2) -> void:
	if not info.has("path"): return
	if info.track<=0:
		info.endpoint = endpoint
		return
	if info.start.distance_squared_to(endpoint)<1: return
	fx.glow(info.start,endpoint,"efab73",6,60,96,info.track)
	fx.rays.back().cuts = []
	info.erase("path")

func step() -> void:
	if not rail_wait and not last_round.is_empty() and not ship.locked: engrave()

func rail(ray: Dictionary) -> void:
	var targets: Array[Unit] = []
	for u: Unit in lab.sector.units:
		if ray.seen.has(u) or not fx.valid(u): continue
		var at := Geometry2D.get_closest_point_to_segment(u.p,ray.a,ray.b)
		if at.distance_to(u.p)>u.radius+ray.radius: continue
		ray.seen[u] = true
		targets.append(u)
		ray.cuts.append(at)
	fx.area_damage(targets,ray.damage,ray.a)

func impact(u: Unit,point: Vector2,info: Dictionary) -> void:
	if now<thunder_end and now>=thunder_at and fx.valid(u):
		thunder_at = now+24
		fx.damage(u,thunder_base*tier(98,0.45,0.70),point)
		fx.glow(ship.pos+ship.gun*26,point,"a0d7fc",u.radius,14,98)
	# Count real gun hits. Damage from the blast never calls impact().
	if red and info.get("hot",false) and r.tick(107,10):
		piston = now
		fx.blast(point,220,info.main*tier(107,4.5,6.75),"efab72",107)
