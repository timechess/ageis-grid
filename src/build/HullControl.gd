extends RefCounted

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
	wedge_end = -1
	cut.clear()
	ignition_point = Vector2.INF

func release_arrow(f: Dictionary) -> void:
	# trace() stops the outgoing round on the expanded rim. Reusing the
	# outbound radius here can miss even a stationary target by one ULP.
	fx.beam(f.a,f.b,f.damage,"edc780",false,null,ARROW_RADIUS,100)
	lab.audio.cue("reprise")

func ignition(origin := Vector2.INF) -> void:
	ignition_point = origin if origin.is_finite() else ship.pos
	if lab.sector.intro or lab.duel.shield<=0 or not r.has(20): return
	wedge_end = now+9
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
		anchor_base = p.shield
		anchor_until = now+120
		# On the impact frame the ship centre is still one shield radius away.
		# Start the cut at the real contact surface, then follow the hull.
		var point := u.p+u.p.direction_to(ship.pos)*u.radius
		anchor(point)
	if fx.ready(91): wave(dir,old*fx.magnitude(r,91)*0.01)
	if r.has(63) and p.active(P.RAM) and lab.duel.ram_ok:
		var point := ship.pos+dir*Ship.Tuning.RAM_RADIUS
		fx.glow(point,point-dir*100,"e2c492",0,21,63)

func wave(axis: Vector2,value: float) -> void:
	fx.cooldown[91] = now+Run.DATA[91].cd
	var v := axis.normalized()
	fx.glow(ship.pos,ship.pos+v*260,"edc984",68,15,91,value)

# Test relative motion. Only a closest approach crossed during this
# step qualifies. A collision with any hull cancels the entire pass.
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
		fx.damage(u,anchor_base*fx.flight.level(108,2.10,3),point)
		fx.glow(point,point+ship.pos.direction_to(tether)*60,"ecc78f",0,12,108)

func repair() -> void:
	if not fx.flight.eligible(110) or lab.duel.armor<=0 or lab.duel.armor>=p.armor: return
	fx.flight.start(110)
	lab.duel.armor = minf(p.armor,lab.duel.armor+fx.flight.level(110,7,11))
	fx.glow(ship.pos-ship.heading*105,ship.pos,"a9e6d1",0,18,110)

func armor_hit(dir: Vector2) -> void:
	if lab.duel.armor<=0: return
	if not fx.flight.eligible(25): return
	fx.flight.start(25)
	plate_dir = dir.normalized() if not dir.is_zero_approx() else ship.heading
	plate_at = now
	var radius: float = fx.flight.level(25,210,320)
	for b: Variant in lab.duel.active:
		if b==lab.duel.contacting or b.remaining<=0 or not b.trail_blockable: continue
		if b.pos.distance_squared_to(ship.pos)>radius*radius: continue
		b.remaining = 0
	fx.glow(ship.pos,ship.pos,"91d6bb",radius,15,25)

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
	lab.duel.shield = minf(p.shield,lab.duel.shield+fx.flight.level(112,11,17))
	lab.audio.notify("ping",1.1)
	fx.glow(taken.pos,ship.pos,"87cde8",0,16,112)
