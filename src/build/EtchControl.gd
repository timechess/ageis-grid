extends RefCounted

const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const P := Run.P
var lab: Node2D
var ship: Ship
var r: Run
var p: P
var fx: Variant:
	get: return lab.fx
var now: int:
	get: return lab.tick
var hub: Unit
var origin := Vector2.INF
var tremors := 0
var shake_at := -1
var subject: Unit
var deadline := -1
var firing := false
var relaxed := 0
var plate: Unit
var beats := 0
var beat_at := -1

func _init(host: Node2D,run: Run) -> void:
	lab = host
	ship = host.ship
	r = run
	p = r.p

func stop_fire() -> void:
	firing = false
	relaxed = 0

func shed(u: Unit) -> void:
	if u==plate:
		plate = null
		beats = 0
	if u==subject: subject = null

func reset_batch() -> void:
	stop_fire()
	hub = null
	origin = Vector2.INF
	tremors = 0
	subject = null
	plate = null
	beats = 0

# The cast is separate from an ordinary impact and cannot plant a fresh mark.
func strike(u: Unit,amount: float,id: int) -> int:
	if not fx.valid(u): return 0
	var hp := u.hp
	var side := ship.pos if id==116 else u.p
	var id_ink := u.etch
	lab.sector.hit_unit(u,side,Vector2.ZERO,true,amount,P.Source.SIDE,true,0.0,true)
	var loss := maxi(0,hp-u.hp)
	if loss and id==104 and id_ink.stacks: id_ink.contact(id_ink.stacks)
	return loss

func colony(u: Unit) -> void:
	if not u.etch.stacks or not fx.ready(71) or not fx.valid(u): return
	fx.cooldown[71] = now+Run.DATA[71].cd
	var count := u.etch.stacks
	var petals := 2*r.quality(71)
	var loss := strike(u,count*p.tick_damage()*petals,71)
	fx.glow(u.p,u.p,"b7a6f3",u.radius,17,71,loss)
	fx.rays.back().merge({"target":u,"petals":petals,"slots":count,"axis":u.etch.axis})

func primary(u: Unit) -> void:
	if not fx.valid(u) or not lab.sector._main(u): return
	if tremors or fx.ready(90):
		if not tremors:
			fx.cooldown[90] = now+Run.DATA[90].cd
			tremors = 6
			shake_at = now+30
		hub = u
		origin = u.p
	if u.etch.stacks==P.ETCH_LIMIT and p.active(P.ETCH) and fx.flight.eligible(116):
		subject = u
		deadline = now+240

func aligned() -> bool:
	if not subject or not fx.valid(subject) or subject.etch.stacks!=P.ETCH_LIMIT: return false
	var delta := subject.p-ship.pos
	return delta.length_squared()<=subject.radius*subject.radius or (delta.dot(ship.gun)>0 and absf(delta.cross(ship.gun))<=subject.radius)

func trigger(held: bool,live: bool) -> void:
	if not r.has(116) or not p.active(P.ETCH): return
	if ship.locked or lab.sector.intro:
		stop_fire()
		return
	if held:
		firing = live
		relaxed = 0
		return
	if firing:
		firing = false
		relaxed = 18
	if not relaxed: return
	relaxed -= 1
	if relaxed or not aligned() or not fx.flight.eligible(116): return
	plate = subject
	subject = null
	fx.flight.start(116)
	plate.etch.stacks -= 6
	plate.etch.last_stacks = mini(4,plate.etch.last_stacks)
	beats = 4
	beat_at = now
	press()

func press() -> void:
	if not plate or not beats or now<beat_at: return
	if not fx.valid(plate):
		beats = 0
		plate = null
		return
	var target := plate
	var first := beats==4
	beats -= 1
	beat_at = now+30
	var at := target.p
	var axis := target.etch.axis
	var layers := 4 if r.quality(116)==2 else 2
	var loss := strike(target,p.tick_damage()*6*(3 if layers==4 else 2),116)
	fx.glow(at,at,"d4aff6",target.radius,22,116,loss)
	fx.rays.back().merge({"target":target,"axis":axis,"first":first})
	lab.audio.notify("ping",0.92+(3-beats)*0.12)
	if first:
		for other: Unit in lab.sector.units:
			if other==target or not fx.valid(other) or not lab.sector._main(other): continue
			if other.p.distance_squared_to(at)>420*420: continue
			for i in layers: other.etch.apply(other.p.direction_to(at))
			fx.growth.etched(other)
			fx.glow(at,other.p,"b4a3e1",0,17,116)
			fx.rays.back().merge({"target":other,"layers":layers})
	if not beats: plate = null

static func quake_value(run: Run,marks: int) -> float:
	var elite := run.quality(90)==2
	var base := run.p.base*(0.90 if elite else 0.60)
	var bonus := (0.15 if elite else 0.10)+0.003*run.p.minor(P.ASH)
	return base+marks*run.p.tick_damage()*bonus*(2 if marks==P.ETCH_LIMIT else 1)

func advance() -> void:
	if subject and (now>=deadline or subject.hp<=0 or subject.etch.stacks<P.ETCH_LIMIT): subject = null
	press()
	if not tremors: return
	if hub and hub.hp>0: origin = hub.p
	else: hub = null
	if now<shake_at: return
	shake_at += 30
	tremors -= 1
	var value := quake_value(r,hub.etch.stacks if hub else 0)
	var targets: Array[Unit] = []
	for u: Unit in lab.sector.units:
		if not fx.valid(u) or u.p.distance_to(origin)>180+u.radius: continue
		targets.append(u)
	var receipts := {}
	for u in targets:
		if (u.parent and u.parent in targets) or (u.k=="scale" and u.owner in targets): continue
		receipts[u] = strike(u,value,90)
	fx.glow(origin,origin,"e2aa73",180,15,90)
	fx.rays.back().receipts = receipts
	if not tremors: hub = null
