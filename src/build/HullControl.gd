extends RefCounted

const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const P := Run.P
# World units. The reverse arrow has a broad head. Its catch corridor is
# separate, and only the original finite segment can return a shield.
const ARROW_RADIUS := 16.0
const CATCH_RADIUS := 72.0
const RETURN_WAIT := 24
const RETURN_AFTERGLOW := 20
# Endless continues in the same ship. Carry its resources and clocks,
# never the tether, hit list, projectiles or entities of a cleared batch.
const SAVE := ["patch","escape","token","gear_start","gear_end","extra_from",
	"scales_at","scales_max","scales_life"]
var lab: Node2D
var r: Run
var p: P
var ship: Ship
var now: int:
	get: return lab.tick
var fx: Variant:
	get: return lab.fx

var wedge_end := -1
var wedge_dir := Vector2.RIGHT
var tangent_end := -1
var dawn_end := -1
var visited := {}
var token := -1
var escape := -1
var gear_end := -1
var gear_start := -1
var extra_from := -1
var anchor_until := -1
var tether := Vector2.ZERO
var home: Unit
var anchor_base := 0.0
var armed := false
var cut := {}
var patch := false
var plate_dir := Vector2.RIGHT
var plate_at := -100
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
	tangent_end = -1
	wedge_end = -1
	visited.clear()
	dawn_end = -1
	cut.clear()
	home = null

func release_arrow(f: Dictionary) -> void:
	# trace() stops the outgoing round on the expanded rim. Reusing the
	# outbound radius here can miss even a stationary target by one ULP.
	fx.beam(f.a,f.b,f.damage,"edc780",false,null,ARROW_RADIUS,100)
	lab.audio.cue("reprise")
	var foot := Geometry2D.get_closest_point_to_segment(ship.pos,f.a,f.b)
	if ship.pos.distance_squared_to(foot)>CATCH_RADIUS*CATCH_RADIUS or lab.duel.shield>=p.shield: return
	lab.duel.shield = minf(p.shield,lab.duel.shield+(18 if r.quality(100)==2 else 12))
	fx.glow(foot,ship.pos,"99ebed",0,RETURN_AFTERGLOW,100)
	fx.rays.back().receipt = true
	lab.audio.notify("ping",1.16)

func ignition() -> void:
	if lab.sector.intro: return
	if lab.duel.shield>0 and not p.active(P.RAM):
		if r.has(20):
			wedge_end = now+9
			wedge_dir = ship.boost_dir
		if fx.ready(91): tangent_end = now+24
	var returned := 0.0
	if now<escape:
		escape = -1
		returned += ship.refuel(fx.flight.level(25,6,9))
	if now<token:
		token = -1
		returned += ship.refuel(fx.flight.level(63,8,12))
	if now<gear_end and now>gear_start and fx.flight.eligible(114):
		gear_end = -1
		fx.flight.start(114)
		returned += ship.refuel(fx.flight.level(114,6,9))
	if returned>0: fx.glow(ship.pos,ship.pos-ship.boost_dir*115,"a0dddb",returned,14,25)

func graze() -> void:
	if p.active(P.RAM) or not fx.ready(63): return
	fx.cooldown[63] = now+300
	token = now+180

func turn() -> void:
	if p.active(P.RAM) or not ship.perfect_turn or not r.has(114): return
	gear_start = now
	gear_end = now+1+int(fx.flight.level(114,45,57))

func parry(toward: Vector2,at: Vector2) -> bool:
	if now>=wedge_end or toward.dot(wedge_dir)<=0.45: return false
	wedge_end = -1
	fx.glow(at,at+wedge_dir*45,"ded5af",0,12,20)
	return true

func ram(u: Unit,old: float,dir: Vector2) -> void:
	var body: Unit = fx.hull_of(u)
	if fx.flight.eligible(108):
		fx.flight.start(108)
		home = body
		tether = ship.pos
		cut.clear()
		armed = false
		anchor_base = maxf(p.shield,p.ram_base(old))
		anchor_until = now+90
	if not p.active(P.RAM) or not lab.duel.ram_ok: return
	if r.has(20): fx.glow(ship.pos,ship.pos+dir*102,"e3d2aa",0,13,20)
	if fx.ready(91): wave(dir,maxf(old,p.ram_base(old))*fx.magnitude(r,91)*0.01)
	if not r.has(63) or not lab.sector._main(u): return
	var reward := false
	if now>=dawn_end:
		dawn_end = now+180
		visited.clear()
	elif not visited.has(u):
		reward = ship.refuel(fx.flight.level(63,4,6))>0
	visited[u] = true
	var point := ship.pos+dir*Ship.Tuning.HIT_RADIUS
	fx.glow(point,point-dir*100,"e2c492",1 if reward else 0,21,63)

func wave(axis: Vector2,value: float) -> void:
	tangent_end = -1
	fx.cooldown[91] = now+Run.DATA[91].cd
	var v := axis.normalized()
	fx.glow(ship.pos,ship.pos+v*260,"edc984",68,15,91,value)

# Test relative motion. Only a closest approach crossed during this
# step qualifies. A collision with any hull cancels the entire pass.
func tangent(start: Vector2) -> void:
	if now>=tangent_end: return
	var delta := ship.pos-start
	if delta.length_squared()<0.0001: return
	var pass_by := false
	for u: Unit in lab.sector.units:
		if not fx.valid(u): continue
		var base := start-u.prev
		var travel := delta-u.p+u.prev
		var norm := travel.length_squared()
		var at := -base.dot(travel)/norm if norm>0.0001 else -1.0
		var gap := (base+travel*clampf(at,0,1)).length()-u.radius-Ship.Tuning.HIT_RADIUS
		if gap<=0.0001:
			tangent_end = -1
			return
		if lab.sector._main(u) and gap<=60.0 and at>0 and at<=1: pass_by = true
	if pass_by and lab.duel.shield>0 and fx.ready(91):
		wave(delta,lab.duel.shield*fx.flight.level(91,0.8,1.2))

func front(ray: Dictionary,t: float) -> void:
	var v: Vector2 = ray.a.lerp(ray.b,t)
	for u: Unit in lab.sector.units:
		if not fx.valid(u): continue
		var body: Unit = fx.hull_of(u)
		if ray.seen.has(body) or v.distance_to(u.p)>u.radius+ray.radius: continue
		ray.seen[body] = true
		fx.damage(u,ray.damage,v)

func sever() -> void:
	if now<anchor_until:
		var v := ship.pos.direction_to(tether)
		fx.glow(tether,tether-v*44,"ebc591",0,12,108)
	anchor_until = -1
	tangent_end = -1
	home = null
	cut.clear()

func anchor() -> void:
	if now>=anchor_until: return
	var reach := ship.pos.distance_squared_to(tether)
	if reach>=320*320 and cut.is_empty(): armed = true
	for u: Unit in lab.sector.units:
		if not fx.valid(u) or not (lab.sector._main(u) or u.parent or u.owner): continue
		var body: Unit = fx.hull_of(u)
		if home==body or cut.has(body): continue
		var point := Geometry2D.get_closest_point_to_segment(u.p,tether,ship.pos)
		if point.distance_to(u.p)>u.radius+9: continue
		cut[body] = true
		armed = false
		fx.damage(u,anchor_base*fx.flight.level(108,2.10,3),point)
		fx.glow(point,point+ship.pos.direction_to(tether)*60,"ecc78f",0,12,108)
	if not armed or reach>72*72 or not fx.valid(home) or not lab.sector._main(home): return
	fx.glow(tether,home.p,"eedab7",1,17,108)
	fx.damage(home,anchor_base*fx.flight.level(108,1.10,1.60),tether)
	anchor_until = -1

func repair() -> void:
	if not fx.flight.eligible(110) or lab.duel.armor<=0: return
	if lab.duel.armor>=p.armor:
		if patch: return
		patch = true
	else:
		mend()
	fx.flight.start(110)

func mend() -> void:
	lab.duel.armor = minf(p.armor,lab.duel.armor+fx.flight.level(110,7,11))
	fx.glow(ship.pos-ship.heading*105,ship.pos,"a9e6d1",0,18,110)

func armor_hit(dir: Vector2) -> void:
	if lab.duel.armor<=0: return
	if patch:
		mend()
		patch = false
	if not fx.flight.eligible(25): return
	fx.flight.start(25)
	plate_dir = dir.normalized() if not dir.is_zero_approx() else ship.heading
	plate_at = now
	for b: Variant in lab.duel.active:
		if b==lab.duel.contacting or b.remaining<=0 or not b.trail_blockable: continue
		if b.pos.distance_squared_to(ship.pos)>180*180: continue
		b.remaining = 0
		escape = now+72
	lab.duel.shield = minf(p.shield,lab.duel.shield+fx.flight.level(25,6,10))
	fx.glow(ship.pos,ship.pos,"91d6bb",180,15,25)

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
		if drop.id==105:
			if ship.fuel>=p.fuel and ship.fuel_debt<=0: continue
		elif lab.duel.shield>=p.shield: continue
		if best<0 or drop.expires<=drops[best].expires: best = i
	if best<0: return
	var taken := drops[best]
	drops.remove_at(best)
	last_pick = now
	var fuel: bool = taken.id==105
	if fuel: ship.refuel(fx.flight.level(105,24,36))
	else: lab.duel.shield = minf(p.shield,lab.duel.shield+fx.flight.level(112,11,17))
	lab.audio.notify("ping",1.1)
	fx.glow(taken.pos,ship.pos,"a1dac1" if fuel else "87cde8",0,16,taken.id)
