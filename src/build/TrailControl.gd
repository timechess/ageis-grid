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
var guide_end := -1
var assign_at := 0
var assigned := false
var rings: Array[Dictionary] = []
var charges: Array[Dictionary] = []
const WINDUP := 12
const AFTERGLOW := 48
var ember := {}
var ember_power := 0.0

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship

func reset_batch() -> void:
	rings.clear()
	if not ember.is_empty():
		fx.rays.erase(ember)
		ember = {}
	for f in charges: fx.rays.erase(f.mark)
	charges.clear()
	guide_end = -1
	assigned = false

func shed(u: Unit) -> void:
	for f in charges:
		if f.host==u:
			f.pos = u.p
			f.mark.a = u.p
			f.mark.b = u.p
			f.host = null

func turn() -> void:
	if fx.ready(87):
		rings.append({"pos":ship.pos,"end":now+240,"left":-1,"power":fx.use(87)})
	if fx.flight.eligible(120):
		guide_end = now+int(fx.flight.level(120,180,240))
		assigned = false
		assign_at = now

func returned_ring() -> Dictionary:
	var earliest := {}
	for f in rings:
		if ship.pos.distance_squared_to(f.pos)>140*140:
			if f.left<0: f.left = now
			continue
		if f.left<0 or now>=f.end: continue
		if earliest.is_empty() or f.left<earliest.left: earliest = f
	return earliest

func hit(u: Unit) -> void:
	if not fx.valid(u) or not lab.sector._main(u): return
	if now>=guide_end or now<assign_at: return
	if not lab.trail.guide_to(u,int(fx.flight.level(120,60,90))): return
	if not assigned:
		fx.flight.start(120)
		assigned = true
	assign_at = now+18
	fx.glow(u.p,u.p,"edd19b",u.radius,10,120)

func recover() -> void:
	if rings.is_empty(): return
	var first := returned_ring()
	for i in range(rings.size()-1,-1,-1):
		if now>=rings[i].end: rings.remove_at(i)
	if first.is_empty(): return
	var target: Unit = fx.nearest(ship.pos)
	if not target: return
	rings.erase(first)
	fx.glow(first.pos,target.p,"9cd4c9",0,23,87)
	fx.blast(target.p,290,p.trail*first.power,"83cfc1",87,32)
	lab.audio.notify("ping",0.92)

# ViewFrame transmits integer effect parameters in [0,128].
func _ember_style(id: int) -> Dictionary:
	var ray: Dictionary = fx.rays.back()
	ray.layers = clampi(roundi(p.active_layers(P.FLAME)*0.5),0,120)
	ray.weak = r.quality(id)!=2
	return ray

func intercept(point: Vector2,dir: Vector2) -> void:
	if not fx.ready(93): return
	if not r.tick(93,3):
		fx.glow(point,point+dir*43,"eab677",0,13,93)
		_ember_style(93)
		return
	# Start cooldown and sample power at interception. Aim only on release.
	ember_power = p.trail*fx.use(93)*0.01
	fx.glow(point,point,"ffbc69",96,WINDUP,93)
	ember = _ember_style(93)
	ember.axis = dir

func _release_ember() -> void:
	var seed_ray := ember
	ember = {}
	var point: Vector2 = seed_ray.a
	var u: Unit = fx.nearest(point)
	var to: Vector2 = point.direction_to(u.p) if u else seed_ray.axis
	var power := ember_power
	# At the target centre there is no direction to extend to the arena edge.
	var hit := false
	var end: Vector2 = fx.edge(point,to) if not to.is_zero_approx() else point
	if point.is_equal_approx(end):
		if u and to.is_zero_approx():
			fx.damage(u,power,point)
			hit = true
		fx.glow(point,point,"f1bc7c",0,13,93)
	else:
		hit = fx.beam(point,end,power,"f1bc7c",true,null,3,93)
	var ray: Dictionary = fx.rays.back()
	ray.axis = seed_ray.axis if to.is_zero_approx() else to
	ray.layers = seed_ray.layers
	ray.weak = seed_ray.weak
	ray.life = AFTERGLOW
	ray.end = now+AFTERGLOW
	ray.first = true
	if hit: ray.contacts = [ray.b]
	lab.audio.notify("ember_ray")

static func nova_damage(run: Run) -> float:
	var elite := run.quality(97)==2
	var base := run.p.trail*(8 if elite else 4)
	return base+run.p.active_layers(P.FLAME)*(1.30 if elite else 0.80)

func prime(u: Unit) -> void:
	if not fx.ready(97): return
	fx.cooldown[97] = now+Run.DATA[97].cd
	fx.glow(u.p,u.p,"e9af70",0,36,97)
	charges.append({"pos":u.p,"host":u,"end":now+36,"value":nova_damage(r),"mark":_ember_style(97)})
	lab.audio.notify("nova_arm")

func step() -> void:
	if not ember.is_empty() and now>=ember.end: _release_ember()
	recover()
	for i in range(charges.size()-1,-1,-1):
		var f := charges[i]
		if f.host:
			f.pos = f.host.p
			if f.host.hp<=0: f.host = null
			f.mark.a = f.pos
			f.mark.b = f.pos
		if now<f.end: continue
		charges.remove_at(i)
		var targets: Array[Unit] = []
		var bodies := 0
		for u: Unit in lab.sector.units:
			if not fx.valid(u) or u.p.distance_to(f.pos)>165+u.radius: continue
			targets.append(u)
			if lab.sector._main(u): bodies += 1
		fx.area_damage(targets,f.value,f.pos)
		fx.glow(f.pos,f.pos,"e9af70",165,17,97)
		var burst := _ember_style(97)
		burst.layers = f.mark.layers
		burst.linked = bodies>1
		lab.audio.notify("nova_burst")
