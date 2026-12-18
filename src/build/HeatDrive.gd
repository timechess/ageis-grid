extends RefCounted

const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const P := Run.P
# No projectile references survive a batch change.
const SAVE := ["arc","rail_left","rail_wait","rail_armed","anneal_blocked","anneal_end","beam_end","beam_at","beam_count",
	"thunder_end","thunder_at","charged","spent","spent_max","thunder_base"]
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
var crown_hits := PackedInt32Array([-99,-99,-99,-99,-99])
var vents := -1000
var frost_gain := false
var rail_left := 0
var rail_wait := 0
var rail_armed := true
var last_round := {}
var anneal_blocked := false
var anneal_end := -1
var beam_end := -1
var beam_at := -1
var beam_count := 0
var beam_live := false
var primed := false
var hammer_armed := true
var hammer_left := 0
var burst_at := -1
var piston := -100
var thunder_end := -1
var thunder_at := -1
var charged := false
var spent := 0.0
var spent_max := 0.0
var thunder_base := 0.0
var released := 0
var firing := false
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
	released = 0
	firing = false
	beam_live = false

func reset_batch() -> void:
	stop_fire()
	last_round = {}
	primed = false
	hammer_left = 0
	hammer_armed = ship.energy>0
	burst_at = -1

func loss(broken: bool) -> void:
	if broken and fx.ready(86): arc = now+roundi(60*fx.use(86))
	if not fx.ready(98) or now<thunder_end: return
	fx.cooldown[98] = now+Run.DATA[98].cd
	thunder_base = p.shield
	spent = 0
	spent_max = thunder_base*tier(98,3.50,5.50)
	charged = false
	released = 0
	thunder_end = now+210
	thunder_at = now
	lab.audio.notify("ping",0.83)

func crown() -> void:
	if now>=arc: return
	for b: Variant in lab.duel.active:
		if b.remaining<=0 or not b.trail_blockable: continue
		var delta: Vector2 = b.pos-ship.pos
		if delta.dot(ship.heading)<=0 or delta.length()>=94+b.radius: continue
		b.remaining = 0
		var i := clampi(floori((ship.heading.angle_to(delta)+PI/2)*5/PI),0,4)
		crown_hits[i] = now
		fx.glow(b.pos,b.pos+ship.heading*18,"f3dcb3",0,9,86)

func peak() -> void:
	if r.has(107) and hammer_armed and not hammer_left:
		primed = true
		hammer_armed = false
	if not fx.ready(92): return
	var vent: float = fx.use(92)
	vents = now
	frost_gain = false
	if red:
		frost_gain = lab.duel.shield<p.shield
		lab.duel.shield = minf(p.shield,lab.duel.shield+tier(92,10,15))
	else:
		ship.energy = p.heat*vent/100.0
		ship.locked = false
		ship.quiet = 0
		fx.at_limit = false
	lab.audio.cue("vent")

func temperature(fraction: float) -> void:
	if fraction<0.75 and not primed and not hammer_left: hammer_armed = true
	# A same-step frost vent releases the gun but the lock already
	# interrupted this cool-down. Require a new crossing afterwards.
	if lab.duel.pulse or ship.locked or (not red and vents==now):
		anneal_end = -1
		anneal_blocked = true
	elif fraction<0.75:
		anneal_blocked = false
	if not r.has(96): return
	if red:
		warm = fraction>=0.75
		if not warm:
			rail_wait = 0
			last_round = {}
	elif fraction<0.45: rail_armed = true
	elif fraction>=0.75 and rail_armed:
		rail_armed = false
		if not rail_left:
			rail_left = 180
			rail_wait = 0

func anneal() -> void:
	if r.has(101) and now>=beam_end:
		anneal_end = now+240
		lab.audio.notify("ping",1.18)

# Step before the new trigger sample. The hammer freezes under lock.
# The annealed beam ages by wall-clock simulation ticks even when released.
func begin() -> void:
	if ship.locked:
		stop_fire()
		return
	if hammer_left: hammer_left -= 1
	if not red and rail_left:
		rail_left -= 1
		if rail_wait: rail_wait -= 1
		if not rail_left: last_round = {}

func clock(held: bool,live: bool,hot: bool) -> void:
	var permitted := held and not ship.locked
	if not permitted and firing and not ship.locked and now<thunder_end:
		released = 18
	if held or ship.locked: released = 0
	elif released>0 and now<thunder_end:
		released -= 1
		if not released and not charged:
			charged = true
			lab.audio.notify("ping",1.24)
	firing = live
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
	if primed and not ship.locked:
		primed = false
		hammer_left = 210
		burst_at = now
	if hammer_left: piston = now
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
	if (red and info.hot) or (not red and rail_left>0):
		last_round = info
		info.path = true
		if not rail_wait: engrave()

# Hold the last real shot for the next interval. It may still be flying,
# or it may already have reached a target between samples.
func engrave() -> void:
	if last_round.is_empty(): return
	var info := last_round
	last_round = {}
	var ratio: float = fx.magnitude(r,96)*0.01 if red else tier(96,1,1.5)
	info.track = info.main*ratio
	rail_wait = 39 if red else 45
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
	crown()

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
	if now<thunder_end and now>=thunder_at and spent<spent_max and fx.valid(u):
		var ratio := tier(98,0.70,1.10) if charged else tier(98,0.45,0.70)
		var next := minf(spent_max,spent+thunder_base*ratio)
		# Round the cumulative raw payout so half units cannot exceed the cap.
		fx.damage(u,roundi(next)-roundi(spent),point)
		spent = next
		thunder_at = now+24
		fx.glow(point,u.p,"a0d7fc",u.radius,14,98)
		if spent>=spent_max: thunder_end = now
	if hammer_left and now>=burst_at and not ship.locked:
		burst_at = now+24
		var power := maxf(info.main,p.shot(false,true))*tier(107,1.30,1.95)
		fx.blast(point,220,power,"efab72",107)
