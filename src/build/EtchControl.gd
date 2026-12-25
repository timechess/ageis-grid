extends RefCounted

const Mod := preload("ModuleRules.gd")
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
var quake_shot := 0.0
var shake_at := -1

func _init(host: Node2D,run: Run) -> void:
	lab = host
	ship = host.ship
	r = run
	p = r.p

func shed(u: Unit) -> void:
	if hub==u: hub = null

func reset_batch() -> void:
	hub = null
	origin = Vector2.INF
	tremors = 0

# The cast is separate from an ordinary impact and cannot plant a fresh mark.
func strike(u: Unit,amount: float,id: int) -> int:
	if not fx.valid(u): return 0
	var hp := u.hp
	var side := ship.pos if id==116 else u.p
	lab.sector.hit_unit(u,side,Vector2.ZERO,true,amount,P.Source.SIDE,true,0.0,true)
	var loss := maxi(0,hp-u.hp)
	return loss

func colony(u: Unit) -> void:
	if not u.etch.stacks or not r.has(71) or now<u.colony_ready_at or not fx.valid(u): return
	u.colony_ready_at = now+Run.DATA[71].cd
	var count := u.etch.stacks
	var petals := 8*r.quality(71)
	var loss := strike(u,count*p.tick_damage()*petals,71)
	fx.glow(u.p,u.p,"bbf782",u.radius,29,71,loss)
	fx.rays.back().merge({"target":u,"petals":petals,"slots":count,"axis":u.etch.axis})

func primary(u: Unit,main := 0.0) -> void:
	if not fx.valid(u) or not lab.sector._main(u): return
	if tremors or fx.ready(90):
		if not tremors:
			fx.cooldown[90] = now+Run.DATA[90].cd
			tremors = 6
			shake_at = now+30
		quake_shot = main
		hub = u
		origin = u.p
	if u.etch.stacks>=P.ETCH_LIMIT and p.active(P.ETCH) and fx.flight.eligible(116):
		fx.flight.start(116)
		var count := u.etch.stacks
		var axis := u.etch.axis
		var loss := strike(u,p.tick_damage()*count*Mod.etch_repeats(r.quality(116)),116)
		fx.glow(u.p,u.p,"d4aff6",u.radius,22,116,loss)
		fx.rays.back().merge({"target":u,"axis":axis,"first":true})

static func quake_value(run: Run,marks: int,main := 0.0) -> float:
	var base := (main if main>0 else run.p.base)*(0.90 if run.quality(90)==2 else 0.60)
	return base*2 if marks>=P.ETCH_LIMIT else base

func advance() -> void:
	if not tremors: return
	if hub and hub.hp>0: origin = hub.p
	else: hub = null
	if now<shake_at: return
	shake_at += 30
	tremors -= 1
	var marks := hub.etch.stacks if hub else 0
	var value := quake_value(r,marks,quake_shot)
	var targets: Array[Unit] = []
	for u: Unit in lab.sector.units:
		if not fx.valid(u) or u.p.distance_to(origin)>180+u.radius: continue
		targets.append(u)
	var receipts := {}
	for u in targets:
		if (u.parent and u.parent in targets) or (u.k=="scale" and u.owner in targets): continue
		receipts[u] = strike(u,value,90)
	fx.glow(origin,origin,"bbf782",180,25,90)
	fx.rays.back().slots = mini(marks,P.ETCH_LIMIT)
	fx.rays.back().first = marks>=P.ETCH_LIMIT
	fx.rays.back().receipts = receipts
	if not receipts.is_empty(): fx.accent("etch_thump")
	if not tremors: hub = null
