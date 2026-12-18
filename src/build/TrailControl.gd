extends RefCounted

const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const P := Run.P
var lab: Node2D
var r: Run
var p: P
var ship: Ship
var now: int:
	get: return lab.tick
var fx: Variant:
	get: return lab.fx
var relock := false
var guide_end := -1
var assign_at := 0
var assigned := false
var sail_at := -100
var sail_origin := Vector2.ZERO
var sail_dir := Vector2.RIGHT
var rings: Array[Dictionary] = []
var charges: Array[Dictionary] = []

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship
	relock = r.where(87,1) and r.partner(87)>=0 and P.AIM in r.tags(r.partner(87))

func reset_batch() -> void:
	rings.clear()
	charges.clear()
	guide_end = -1
	assigned = false

func shed(u: Unit) -> void:
	for f in rings:
		if f.target==u: f.target = null
	for f in charges:
		if f.host==u:
			f.pos = u.p
			f.host = null

func turn() -> void:
	if fx.ready(87):
		rings.append({"pos":ship.pos,"end":now+240,"left":-1,"target":null,"power":fx.use(87)})
	if fx.flight.eligible(120):
		guide_end = now+int(fx.flight.level(120,180,240))
		assigned = false
		assign_at = now
	if not ship.perfect_turn or not fx.flight.eligible(111) or ship.vel.is_zero_approx(): return
	var axis := ship.vel.normalized()
	var radius: float = fx.flight.level(111,320,430)
	var removed := false
	for b: Variant in lab.duel.active:
		if b.remaining<=0 or not b.trail_blockable: continue
		var delta: Vector2 = b.pos-ship.pos
		if delta.dot(axis)<0 or delta.length_squared()>radius*radius: continue
		b.remaining = 0
		removed = true
		fx.glow(b.pos,b.pos+axis*41,"d1edf1",0,10,111)
	if removed:
		sail_origin = ship.pos
		sail_dir = axis
		sail_at = now
		fx.flight.start(111)

func depart() -> Dictionary:
	var earliest := {}
	for f in rings:
		if f.left<0 and ship.pos.distance_squared_to(f.pos)>140*140: f.left = now
		if f.left<0 or now>=f.end: continue
		if earliest.is_empty() or f.left<earliest.left: earliest = f
	return earliest

func hit(u: Unit) -> void:
	if not fx.valid(u) or not lab.sector._main(u): return
	if relock and not rings.is_empty():
		var ring := depart()
		if not ring.is_empty(): ring.target = u
	if now>=guide_end or now<assign_at: return
	if not lab.trail.guide_to(u,int(fx.flight.level(120,60,90))): return
	if not assigned:
		fx.flight.start(120)
		assigned = true
	assign_at = now+18
	fx.glow(u.p,u.p,"edd19b",u.radius,10,120)

func recover() -> void:
	if rings.is_empty(): return
	var first := depart()
	for i in range(rings.size()-1,-1,-1):
		if now>=rings[i].end: rings.remove_at(i)
	if first.is_empty() or ship.pos.distance_squared_to(first.pos)>140*140: return
	var target: Unit = first.target if relock else fx.nearest(ship.pos)
	if not fx.valid(target): target = null
	if not target and not relock: return
	var at: Vector2 = target.p if target else first.pos
	rings.erase(first)
	if target: fx.glow(first.pos,at,"9cd4c9",0,14,87)
	var index: int = fx.rays.size()
	fx.blast(at,290,p.trail*first.power*(1.0 if target else 0.5),"83cfc1",87)
	fx.rays[index].weak = not target
	lab.audio.notify("ping",0.92)

func intercept(point: Vector2,dir: Vector2) -> void:
	if not fx.ready(93): return
	if not r.tick(93,3):
		fx.glow(point,point+dir*43,"eab677",0,13,93)
		return
	var u: Unit = fx.nearest(point)
	var to := point.direction_to(u.p) if u else dir
	fx.beam(point,fx.edge(point,to),p.trail*fx.use(93)*0.01,"f1bc7c",true,null,3,93)

static func nova_damage(run: Run) -> float:
	var elite := run.quality(97)==2
	var base := run.p.trail*(6 if elite else 4)
	if not run.p.active(P.FLAME): return base
	var factor := (1.30 if elite else 0.80)+run.p.minor(P.ASH)*(0.03 if elite else 0.02)
	return maxf(base,run.p.layers[P.FLAME]*factor)

func prime(u: Unit) -> void:
	if not fx.ready(97): return
	fx.cooldown[97] = now+Run.DATA[97].cd
	charges.append({"pos":u.p,"host":u,"end":now+36,"value":nova_damage(r)})

func step() -> void:
	recover()
	for i in range(charges.size()-1,-1,-1):
		var f := charges[i]
		if f.host:
			f.pos = f.host.p
			if f.host.hp<=0: f.host = null
		if now<f.end: continue
		charges.remove_at(i)
		var targets: Array[Unit] = []
		var bodies := 0
		for u: Unit in lab.sector.units:
			if not fx.valid(u) or u.p.distance_to(f.pos)>165+u.radius: continue
			targets.append(u)
			if lab.sector._main(u): bodies += 1
		fx.area_damage(targets,f.value,f.pos,1.25 if bodies>1 else 1.0)
		fx.glow(f.pos,f.pos,"e9af70",165,17,97)
		fx.rays.back().linked = bodies>1
