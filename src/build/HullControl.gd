extends RefCounted

const Bow := preload("BowWave.gd")
const Mod := preload("ModuleRules.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const P := Run.P
const ARROW_RADIUS := 16.0
const RETURN_WAIT := 24
const RETURN_AFTERGLOW := 20
# Endless continues in the same ship. Carry its resources and clocks,
# never the tether, hit list, projectiles or entities of a cleared batch.
const SAVE := ["scales_at","scales_max","scales_life"]
var lab: Node2D
var r: Run
var p: P
var ship: Ship
var now: int:
	get: return lab.tick
var fx: Variant:
	get: return lab.fx

var wedge_end := -1
var blocks := 0
var anchor_until := -1
var tether := Vector2.ZERO
var ignition_point := Vector2.INF
var anchor_base := 0.0
var cut := {}
var scales_at := -100
var scales_max := 0.0
var scales_life := 0
var last_pick := -1

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship

func reset_batch() -> void:
	anchor_until = -1
	wedge_end = -1
	cut.clear()
	ignition_point = Vector2.INF

func release_arrow(f: Dictionary) -> void:
	# trace() stops the outgoing round on the expanded rim. Reusing the
	# outbound radius here can miss even a stationary target by one ULP.
	if f.has("seam"):
		fx.beam(f.a,f.seam[1],f.damage,"edc780",false,null,ARROW_RADIUS,100)
		fx.beam(f.seam[0],f.b,f.damage,"edc780",false,null,ARROW_RADIUS,100)
	else: fx.beam(f.a,f.b,f.damage,"edc780",false,null,ARROW_RADIUS,100)
	fx.accent("arrow_return")

func ignition(origin := Vector2.INF) -> void:
	ignition_point = origin if origin.is_finite() else ship.pos
	if lab.sector.intro or lab.duel.shield<=0 or not r.has(20): return
	wedge_end = now+18
	blocks = r.quality(20)

func parry(toward: Vector2,at: Vector2) -> bool:
	if now>=wedge_end or blocks<=0: return false
	blocks -= 1
	fx.glow(at,at+toward*45,"ded5af",0,12,20)
	return true

func ram(u: Unit,old: float,dir: Vector2) -> void:
	if fx.flight.eligible(108) and ignition_point.is_finite():
		fx.flight.start(108)
		tether = ignition_point
		cut.clear()
		fx.accent("tow_tension")
		anchor_base = p.shield
		anchor_until = now+120
		# On the impact frame the ship centre is still one shield radius away.
		# Start the cut at the real contact surface, then follow the hull.
		var point := u.p+u.p.direction_to(ship.pos)*u.radius
		anchor(point)
	if fx.ready(91): wave(dir,old*r.magnitude(91)*0.01)
	if r.has(63) and p.active(P.RAM) and lab.duel.ram_ok:
		var point := ship.pos+dir*Ship.Tuning.RAM_RADIUS
		fx.glow(point,point-dir*100,"e2c492",0,21,63)

func wave(axis: Vector2,value: float) -> void:
	fx.cooldown[91] = now+Run.DATA[91].cd
	var v := axis.normalized()
	var stacks := clampi(p.active_layers(P.RAM),0,240)
	fx.glow(ship.pos,ship.pos+v*Bow.reach(stacks),"edc984",Bow.half_span(stacks),Bow.travel(stacks)+Bow.FADE,91,value)
	var ray: Dictionary = fx.rays.back()
	ray.petals = r.quality(91)
	ray.contacts = []
	ray.cuts = []
	lab.audio.notify("bow_shear")

func front(ray: Dictionary) -> void:
	var age: int = now-ray.end+ray.life
	if age>ray.life-Bow.FADE: return
	var stacks := Bow.layers(ray.radius)
	var axis: Vector2 = ray.a.direction_to(ray.b)
	var side := axis.orthogonal()
	for u: Unit in lab.sector.units:
		if not fx.valid(u): continue
		var body: Unit = fx.hull_of(u)
		if ray.seen.has(body): continue
		var d: Vector2 = u.p-ray.a
		var hit := Bow.contact(Vector2(d.dot(axis),d.dot(side)),u.radius,stacks,age)
		if not hit.is_finite(): continue
		ray.seen[body] = true
		var at: Vector2 = ray.a+axis*hit.x+side*hit.y
		if fx.damage(u,ray.damage,at) and ray.contacts.size()<12:
			ray.contacts.append(at)
			ray.cuts.append(Vector2(age,0))

func sever() -> void:
	if now<anchor_until:
		var v := ship.pos.direction_to(tether)
		fx.glow(tether,tether-v*44,"ebc591",0,12,108)
	anchor_until = -1
	ignition_point = Vector2.INF
	cut.clear()

func anchor(endpoint := Vector2.INF) -> void:
	if now>=anchor_until: return
	if not endpoint.is_finite(): endpoint = ship.pos
	for u: Unit in lab.sector.units:
		if not fx.valid(u) or not (lab.sector._main(u) or u.parent or u.owner): continue
		var body: Unit = fx.hull_of(u)
		if cut.has(body): continue
		var point := Geometry2D.get_closest_point_to_segment(u.p,tether,endpoint)
		if point.distance_to(u.p)>u.radius+9: continue
		cut[body] = true
		fx.damage(u,anchor_base*Mod.anchor_ratio(r.quality(108)),point)
		fx.glow(point,point+ship.pos.direction_to(tether)*60,"ecc78f",0,12,108)

func repair() -> void:
	if not fx.flight.eligible(110) or lab.duel.armor<=0 or lab.duel.armor>=p.armor: return
	fx.flight.start(110)
	var prior: float = lab.duel.armor
	lab.duel.armor = minf(p.armor,prior+fx.flight.level(110,7,14))
	fx.glow(ship.pos-ship.heading*105,ship.pos,"a9e6d1",lab.duel.armor-prior,23,110)

func outer(size: float,duration: int) -> void:
	if now>=fx.until: fx.outer = 0
	fx.outer = maxf(fx.outer,size)
	fx.until = maxi(fx.until,now+duration)
	scales_at = now
	scales_max = fx.outer
	scales_life = fx.until-now

func pickup(drops: Array[Dictionary]) -> void:
	var best := -1
	for i in range(drops.size()-1,-1,-1):
		var drop := drops[i]
		if drop.expires<=now:
			drops.remove_at(i)
			if best>=0: best -= 1
			continue
		if now==last_pick or ship.pos.distance_squared_to(drop.pos)>92*92: continue
		if lab.duel.shield>=p.shield: continue
		if best<0 or drop.expires<=drops[best].expires: best = i
	if best<0: return
	var taken := drops[best]
	drops.remove_at(best)
	last_pick = now
	var prior: float = lab.duel.shield
	lab.duel.shield = minf(p.shield,prior+fx.flight.level(112,11,17))
	fx.glow(taken.pos,ship.pos,"87cde8",lab.duel.shield-prior,16,112)
