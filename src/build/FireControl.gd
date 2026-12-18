extends RefCounted

# Trigger time is sampled once per physics step, independent of primary
# rate, multishot count, or the number of enemies hit in that step.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const REQUIRED_ANGLE := 35.0*PI/180.0
const SAVE := ["comet_end","comet_ready","echo_end","echo_power","surcharge_end","moon","moon_end",
	"moon_valid","pierce_end","voices","rest","glass_end","chip_at","glass_at","glass_point","glass_bearing"]
var lab: Node2D
var r: Run
var p: P
var ship: Model
var now: int:
	get: return lab.tick
var fx: Variant:
	get: return lab.fx

# 012. The fixed scale and the mobile scale use a continuous bearing.
var subject: Unit
var origin := Vector2.ZERO
var previous := Vector2.ZERO
var bearing := 0.0
var aim_end := -1
var mirror_end := -1
var mirror := Vector2.ZERO
var mirror_dir := Vector2.ZERO
var crossing := 0
# 035 / 041
var comet_end := -1
var comet_ready := -1
var echo_end := -1
var echo_power := 0
var surcharge_end := -1
# 051. A rolling list of paid or exempt firing ticks, never projectiles.
var moon: Array[int] = []
var moon_end := -1
var moon_valid := false
# 074
var last_hit := -1000
var star_ticks := 0
var stars := 0
var loose := 0
var wing_start := -1000
var wing_end := -1
var wing_value := 0.0
# 085 / 099 / 102
var first_hits := {}
var pierce_end := -1
var voices: Array[Vector2] = []
var rest := 0
var glass_end := -1
var glass_at := -1000
var glass_point := Vector2.ZERO
var chip_at := -1000
var glass_bearing := Vector2.RIGHT

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship

func reset_batch() -> void:
	last_hit = -1000
	star_ticks = 0
	stars = 0
	loose = 0
	wing_end = -1
	subject = null
	mirror_end = -1
	first_hits.clear()

func tier(n: int,normal: float,elite: float) -> float:
	return elite if r.quality(n)==2 else normal

func drift() -> void:
	if r.has(35): comet_end = now+int(tier(35,180,240))
	if not r.where(41,1): return
	var solo := r.alone(41,1)
	if not solo and not ship.perfect_turn: return
	echo_end = now+(120 if solo else 60)
	echo_power = r.quality(41)+int(solo)+int(solo and ship.perfect_turn)
	surcharge_end = now+60 if solo and ship.perfect_turn else -1

func surcharge() -> void:
	if now<surcharge_end and ship.paid_thrust and r.alone(41,1):
		ship.fuel = maxf(0.0,ship.fuel-12*Model.DT)
		if ship.fuel<=0: ship.sustaining = false

func strike_glass(point: Vector2) -> void:
	glass_point = point
	glass_at = now
	glass_end = now+180
	fx.cooldown[102] = now+300

func glass_loss(remaining: float,removed: float,direction: Vector2) -> float:
	if remaining<=0 or removed<=0 or not r.where(102,0): return 0.0
	chip_at = now
	glass_bearing = direction
	return minf(remaining,removed*0.25)

func clear_subject(u: Unit) -> void:
	first_hits.erase(u)
	if subject==u: subject = null

func wrap(landing: Vector2) -> void:
	# Rebase the angular measurement, never count crossing the seam as a turn.
	if subject and now<aim_end: previous = subject.p.direction_to(landing)

func _acquire(u: Unit) -> void:
	if not r.where(12,0) or p.prism>1.0 or not fx.ready(12) or not fx.valid(u): return
	if subject and now<aim_end and fx.valid(subject): return
	subject = u
	origin = u.p.direction_to(ship.pos)
	if origin.is_zero_approx(): origin = -ship.gun
	previous = origin
	aim_end = now+240
	bearing = 0.0

func _place_mirror() -> void:
	# Near an edge, rotate along the rim towards the first legal firing
	# point. Use the physical source and direction for both ray and decal.
	var edge: Vector2 = lab.sector.half_size-Vector2.ONE*7
	var range_ := 360.0
	for k in 25:
		var offset := ceili(k*0.5)*PI/12.0*(1 if k%2==1 else -1)
		var v := origin.rotated(offset)
		var start := subject.p+v*range_
		var pos := start.clamp(-edge,edge)
		if pos.distance_to(subject.p)<subject.radius+14: continue
		mirror = pos
		mirror_dir = pos.direction_to(subject.p)
		return
	mirror = subject.p.clamp(-edge,edge)
	mirror_dir = -origin

func _crossfire(active: bool) -> void:
	if subject and not fx.valid(subject): subject = null
	if subject and now>=mirror_end:
		if now>aim_end:
			subject = null
			return
		var v := subject.p.direction_to(ship.pos)
		if v.is_zero_approx(): return
		bearing += previous.angle_to(v)
		previous = v
		if absf(bearing)+0.000001<REQUIRED_ANGLE: return
		mirror_end = now+180
		aim_end = -1
		crossing = 0
		fx.cooldown[12] = now+Run.DATA[12].cd
		lab.audio.notify("ping",1.03)
	if now>=mirror_end: return
	if subject: _place_mirror()
	if not active: return
	crossing += 1
	if crossing<15: return
	crossing = 0
	fx.beam(mirror,fx.edge(mirror,mirror_dir),p.base*tier(12,0.55,0.80),"a2e5f1",true)

static func well_bonus(run: Run) -> float:
	var elite := run.quality(51)==2
	return (0.85 if elite else 0.55)+0.15*floori(run.p.minor(P.AIM)/(10.0 if elite else 15.0))

func _moon(active: bool) -> void:
	if not p.active(P.FOLD) or not fx.ready(51): return
	while moon and moon[0]<=now-180: moon.pop_front()
	if ship.shot: moon_valid = lab.duel.shield>0
	if not active or not moon_valid or lab.duel.shield<=0: return
	moon.append(now)
	if moon.size()<60: return
	moon.clear()
	moon_end = now+240
	fx.cooldown[51] = moon_end+Run.DATA[51].cd
	lab.audio.notify("ping",1.27)

func wings() -> int:
	return maxi(0,ceili((wing_end-now)/60.0))

func _wing(trigger: bool,active: bool) -> void:
	if not r.has(74): return
	if now>=wing_end:
		if active and now-last_hit<=90 and stars<3:
			star_ticks += 1
			if star_ticks>=48:
				stars += 1
				star_ticks = 0
				lab.audio.notify("ping",0.86+0.13*stars)
		loose = 0 if trigger or not stars else loose+1
		if loose<12: return
		wing_start = now
		wing_end = now+stars*60
		wing_value = p.shot(lab.duel.pulse>0,ship.heat>=p.heat*0.75)*tier(74,0.35,0.5)
		stars = 0
		loose = 0
	if (now-wing_start)%15==0: lab.star_pair(wing_value,wings())

func _trio(trigger: bool,active: bool) -> void:
	if not r.has(99): return
	if not lab.duel.pulse:
		voices.clear()
		rest = 0
		return
	if not trigger: rest += 1
	else: rest = 0
	if rest>30: voices.clear()
	if not active: return
	voices.append(ship.gun)
	if voices.size()<36: return
	var a: Vector2 = ship.pos+ship.gun*lab.MUZZLE_OFFSET
	var value: float = p.shot(true,ship.heat>=p.heat*0.75)*fx.magnitude(r,99)*0.01
	for i: int in [11,23,35]:
		var v: Vector2 = voices[i]
		fx.beam(a,fx.edge(a,v),value,"c1b0ec",true,null,3.0,99)
	voices.clear()
	lab.audio.notify("ping",1.12)

func clock(trigger: bool,active: bool) -> void:
	if lab.sector.intro: return
	if r.has(12): _crossfire(active)
	if r.has(51): _moon(active)
	_wing(trigger,active)
	_trio(trigger,active)

func stamp(info: Dictionary) -> void:
	if now<moon_end and lab.duel.shield>0 and p.active(P.FOLD):
		info.moon = p.attached*well_bonus(r)
	if now<glass_end:
		info.glass = info.main*tier(102,0.60,0.90)
	if now<comet_end: info.ember = true
	if now<pierce_end: info.rail = true

func _pierce(u: Unit,point: Vector2,info: Dictionary) -> void:
	if not r.has(85): return
	if fx.ready(85):
		if now-first_hits.get(u,-1000)<=180:
			pierce_end = now+210
			fx.cooldown[85] = now+Run.DATA[85].cd
			first_hits.clear()
		elif fx.valid(u): first_hits[u] = now
	if now>=pierce_end: return
	var shot := float(info.get("main",p.base))
	var rear := tier(85,0.70,1.05)+p.minor(P.AIM)*tier(85,0.015,0.02)
	fx.damage(u,shot*tier(85,0.30,0.45),point)
	fx.beam(point,fx.edge(point,info.dir),shot*rear,"84daf1",true,u,3.0,85)

func _facet(u: Unit,point: Vector2) -> void:
	if not fx.ready(89): return
	var next: Unit = fx.nearest(point,360.0,u)
	if not next: return
	fx.damage(next,(p.base+p.attached)*fx.use(89)*0.01,point)
	fx.glow(point,next.p,"8acbfa",0,11,89)

func direct(u: Unit,point: Vector2,info: Dictionary,part: bool) -> void:
	last_hit = now
	if not part:
		_acquire(u)
		_pierce(u,point,info)
	_facet(fx.hull_of(u),point)
	if info.has("glass"):
		var skip: Unit = fx.hull_of(u)
		fx.beam(point,fx.edge(point,info.dir),info.glass,"d5f6ff",true,skip,3.0,102)
	if now<comet_end and now>=comet_ready:
		comet_ready = now+Run.DATA[35].cd
		var value: float = p.trail*fx.magnitude(r,35)*0.01
		fx.blast(point,260,value,"f2ab67",35)
	if info.has("moon"): fx.glow(point,point,"98e4ef",34,12,51)
