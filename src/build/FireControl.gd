extends RefCounted

# Trigger time is sampled once per physics step, independent of primary
# rate, multishot count, or the number of enemies hit in that step.
const Mod := preload("res://src/build/ModuleRules.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const SAVE := ["comet_end","comet_ready","echo_end","echo_power","pierce_end","voices","rest","glass_at","glass_point"]
var lab: Node2D
var r: Run
var p: P
var ship: Model
var now: int:
	get: return lab.tick
var fx: Variant:
	get: return lab.fx

# 035 / 041
var comet_end := -1
var comet_ready := -1
var echo_end := -1
var echo_power := 0
# 074
var star_ticks := 0
var stars := 0
var loose := 0
var wing_start := -1000
var wing_shot := -1000
var wing_end := -1
var wing_clock := 0.0
var wing_value := 0.0
# 085 / 099
var pierce_end := -1
var voices: Array[Vector2] = []
var rest := 0
var glass_at := -1000
var glass_point := Vector2.ZERO

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship

func reset_batch() -> void:
	star_ticks = 0
	stars = 0
	loose = 0
	wing_end = -1

func tier(n: int,normal: float,elite: float) -> float:
	return elite if r.quality(n)==2 else normal

func load_comet() -> void:
	if r.has(35): comet_end = now+Run.DATA[35].duration

func drift() -> void:
	load_comet()
	if not r.effect_enabled(41): return
	fx.accent("wing_hinge")
	echo_end = now+Run.DATA[41].duration
	echo_power = int(r.magnitude(41))

static func well_bonus(run: Run) -> float:
	return Mod.well_bonus(run.p,run.quality(51))

func wings() -> int:
	return maxi(0,ceili((wing_end-now)/60.0))

func _wing(trigger: bool,active: bool) -> void:
	if not r.has(74): return
	if now>=wing_end:
		if active and stars<3:
			star_ticks += 1
			if star_ticks>=48:
				stars += 1
				star_ticks = 0
				fx.accent("star_load")
		loose = 0 if trigger or not stars else loose+1
		if loose<12: return
		wing_start = now
		wing_clock = 1.0
		wing_end = now+stars*60
		wing_value = p.shot(lab.duel.pulse>0,ship.redline())*r.magnitude(74)/100.0
		stars = 0
		loose = 0
	while wing_clock>=1.0:
		wing_shot = now
		lab.star_pair(wing_value,wings())
		wing_clock -= 1.0
	wing_clock += P.BASE_HZ*p.fire_rate(lab.duel.pulse>0,ship.redline())/60.0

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
	var value: float = p.shot(true,ship.redline())*r.magnitude(99)*0.01
	var radius: float = fx.optical_radius(99)
	for i: int in [11,23,35]:
		var v: Vector2 = voices[i]
		fx.beam(a,fx.edge(a,v),value,"c1b0ec",true,null,radius,99)
	voices.clear()
	lab.audio.notify("trio_ray")

func clock(trigger: bool,active: bool) -> void:
	if lab.sector.intro: return
	_wing(trigger,active)
	_trio(trigger,active)

func stamp(info: Dictionary) -> void:
	if r.has(51) and p.active(P.FOLD):
		info.moon = p.attached*well_bonus(r)
	if now<comet_end: info.ember = true
	if now<pierce_end: info.rail = true

func _range_gain(center: Vector2) -> float:
	return clampf((ship.pos.distance_to(center)-400.0)/400.0,0.0,1.0)

func distance_bonus(point: Vector2) -> float:
	if not r.has(106): return 1.0
	return 1.0+r.magnitude(106)*_range_gain(point)

func _facet(u: Unit,point: Vector2) -> void:
	if not fx.ready(89): return
	var next: Unit = fx.nearest(point,360.0,u)
	if not next: return
	fx.damage(next,(p.base+p.attached)*fx.use(89)*0.01,point)
	fx.glow(point,next.p,"8acbfa",0,11,89)

func direct(u: Unit,point: Vector2,info: Dictionary,_part: bool) -> void:
	_facet(fx.hull_of(u),point)
	if now<comet_end and now>=comet_ready:
		comet_ready = now+Run.DATA[35].cd
		var value: float = p.trail*r.magnitude(35)*0.01
		var shell: Dictionary = fx.blast(point,260,value,"f2ab67",35)
		shell.axis = info.get("dir",ship.gun)
	if info.has("moon"):
		fx.glow(point,point,"98e4ef",34,12,51)
		fx.rays.back().axis = info.get("dir",ship.gun)
	if r.has(106):
		var range_gain := _range_gain(u.p)
		if range_gain>0:
			fx.glow(point,point,"edce8a",range_gain,12,106)
			fx.rays.back().axis = info.get("dir",ship.gun)
