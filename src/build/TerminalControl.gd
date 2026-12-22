extends RefCounted

# Docks grant permanent layers. These effects only read active layers,
# spend real resources, and emit combat events through the normal sector.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Unit := preload("res://src/enemies/FleetUnit.gd")
# Timers share the simulated frame clock. Target references, rounds in
# flight and expired trail ids belong to the previous formation.
const SAVE := ["frost","reserve","shield_cash","organ_warm","organ_until",
	"organ_rounds","auto_until","shield_hits","bursts","shots"]
const Ship := preload("res://src/flight/FlightModel.gd")
var lab: Node2D
var r: Run
var ship: Ship
var p: P
var fx: Variant:
	get: return lab.fx
var now: int:
	get: return lab.tick
var first_etch := {}
var segments := {}
var seekers: Array[Dictionary] = []
var frost := 0.0
var reserve := 0.0
var shield_cash := 0.0
var organ_warm := false
var organ_until := -1
var organ_rounds := 0
var auto_until := -1
var shield_hits := 0
var bursts := 0
var next_barrier := 0
var direct_multiplier := 1.0
var is_furnace := false
var is_salvage := false
var is_delivery := false
var is_analysis := false
var is_forecast := false
var is_prism := false
var shots := {}
var barrier := false
var turret := false

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship
	direct_multiplier += r.actions.direct_bonus()
	var hook := r.actions.battle_hook()
	barrier = hook==&"barrier"
	turret = hook==&"turret"
	is_furnace = hook==&"furnace"
	is_salvage = hook==&"salvage"
	is_delivery = hook==&"delivery"
	is_analysis = hook==&"analysis"
	is_forecast = hook==&"forecast"
	is_prism = hook==&"prism"

func start() -> void:
	if not lab.sector or ((r.endless or r.rush) and not r.transition.is_empty()): return
	lab.duel.charge = minf(100.0,lab.duel.charge+r.actions.cross_charge())

func level(n: int,normal: float,elite: float) -> float:
	return elite if r.quality(n)==2 else normal

func trigger(n: int) -> void:
	shots[n] = int(shots.get(n,0))+1
	if n>0: fx.cooldown[n] = now+Run.DATA[n].cd

func bonus(hot: bool) -> float:
	return direct_multiplier*(1.25 if hot and is_furnace else 1.0)

func overdrive() -> void:
	if not is_delivery or bursts>=2: return
	bursts += 1
	lab.duel.pulse += 120
	lab.duel.bridge_ticks += 120
	fx.glow(ship.pos,ship.pos,"e3bcff",101,27,181)

func paid(amount: float) -> void:
	if not fx.ready(169): return
	shield_cash += amount
	if shield_cash+0.00001<6.0: return
	shield_cash -= 6
	trigger(169)
	restore(level(169,3,5))

func restore(amount: float) -> void:
	lab.duel.shield = minf(p.shield,lab.duel.shield+amount)
	fx.glow(ship.pos,ship.pos,"68e4f7",52,16)

func ignition() -> void:
	if not p.active(P.FUEL) or not r.has(151) or reserve<20.0: return
	reserve -= 20.0
	trigger(151)
	var damage := p.base*(level(151,5,7.5)+level(151,0.18,0.27)*p.layers[P.FUEL])
	fx.beam(ship.pos,ship.pos+ship.boost_dir*540,damage,"ff9b58",false,null,23,151)

func flight_step() -> void:
	# The newly paid ignition can fund the next jet, never itself.
	if r.has(151) and p.active(P.FUEL): reserve = minf(40.0,reserve+ship.fuel_spent)
	if r.has(150) and p.active(P.COOL):
		frost = minf(60.0,frost+ship.cooled+2.0*ship.heat_waivers)
	var fraction := ship.heat/p.heat
	if ship.locked:
		organ_warm = false
		return
	if fraction>=0.65: organ_warm = true
	var prior := (ship.heat+ship.cooled)/p.heat
	if fraction<=0.45 and organ_warm:
		organ_warm = false
		if prior>0.45 and fx.ready(164) and p.active(P.VOLLEY):
			trigger(164)
			organ_until = now+180
			organ_rounds = 6

func fire(at: Vector2,dir: Vector2) -> void:
	if organ_rounds>0 and organ_until>now:
		organ_rounds -= 1
		var stacks := p.active_layers(P.COOL)
		var force := p.base*(level(164,2.4,3.6)+level(164,0.08,0.12)*stacks)
		fx.beam(at,fx.edge(at,dir),force,"9dc9ff",false,null,6,164)
	if p.active(P.VOLLEY) and r.tick(147,10) and fx.ready(147):
		var u: Unit = fx.nearest(at)
		if not u: return
		trigger(147)
		var force := p.base*(level(147,1.3,1.9)+level(147,0.025,0.038)*p.layers[P.VOLLEY])
		for j in 4: seek(u,at,dir.rotated((j-1.5)*0.5),force,147)

func seek(u: Unit,at: Vector2,dir: Vector2,amount: float,n: int) -> void:
	seekers.append({"target":u,"at":at,"dir":dir,"amount":amount,"expires":now+130,"id":n})

func step() -> void:
	if lab.sector.intro>0: return
	if barrier and lab.sector.boss and lab.sector.battle>=next_barrier:
		next_barrier = lab.sector.battle+900
		fx.hull.outer(10,480)
		fx.glow(ship.pos,ship.pos,"a6fff4",76,26,178)
	for j in range(seekers.size()-1,-1,-1):
		var m := seekers[j]
		if now>=m.expires or not fx.valid(m.target):
			seekers.remove_at(j)
			continue
		var u: Unit = m.target
		var old: Vector2 = m.at
		var axis := old.direction_to(u.p)
		m.dir = Vector2.from_angle(rotate_toward(m.dir.angle(),axis.angle(),0.22))
		m.at = old+m.dir*32
		var contact := old.distance_to(u.p)<=u.radius+32.0
		fx.glow(old,u.p if contact else m.at,"ffc16d" if m.id==149 else "9de4ff",0,4,m.id)
		if contact:
			fx.damage(u,m.amount,old)
			seekers.remove_at(j)

func hammer() -> void:
	if not fx.ready(148) or not p.active(P.REPAIR): return
	var targets: Array[Unit] = []
	for other: Unit in lab.sector.units:
		if not fx.valid(other) or other.p.distance_to(ship.pos)>360+other.radius: continue
		if ship.heading.dot(ship.pos.direction_to(other.p))>=0.5: targets.append(other)
	if targets.is_empty(): return
	trigger(148)
	var amount := p.armor*level(148,0.35,0.52)+level(148,0.7,1.05)*p.layers[P.REPAIR]
	fx.glow(ship.pos,ship.pos+ship.heading*360,"ffc596",360,16,148)
	fx.area_damage(targets,amount,ship.pos)

func begin_etch(u: Unit,side: Vector2) -> void:
	if not r.has(166) or u.etch.stacks or int(first_etch.get(u.get_instance_id(),0))>now: return
	first_etch[u.get_instance_id()] = now+360
	for i in 1+r.quality(166): u.etch.apply(side,p.etch_limit())
	fx.glow(u.p,u.p,"cf9efc",u.radius+28,16)

func primary(u: Unit,point: Vector2,info: Dictionary,count: int,shielded: bool) -> void:
	if is_prism and shielded:
		shield_hits += 1
		if shield_hits%6==0:
			trigger(-r.strategy)
			restore(4)
			fx.glow(ship.pos,point,"77f7d6",0,17,184)
			if fx.valid(u): fx.damage(u,p.attached+float(info.get("moon",0.0)),point)
	if count%4==0 and p.active(P.AIM) and fx.ready(146):
		trigger(146)
		var value := p.base*(level(146,1.6,2.4)+level(146,0.065,0.095)*p.layers[P.AIM])
		var origin: Vector2 = info.get("start",ship.pos)
		var axis := origin.direction_to(point)
		if axis.is_zero_approx(): axis = info.dir
		fx.beam(origin,fx.edge(origin,axis),value,"ffdf80",false,null,8,146)
	hammer()
	if frost>=30 and p.active(P.COOL) and r.has(150):
		frost -= 30
		trigger(150)
		fx.blast(point,180,p.base*(level(150,5,7.5)+level(150,0.18,0.27)*p.layers[P.COOL]),"97ecff",150)
	if fx.ready(154) and p.active(P.WAVE) and lab.duel.shield>=12 and fx.valid(u):
		trigger(154)
		lab.duel.shield -= 6
		lab.duel.safe_ticks = 0
		fx.observe_shield(lab.duel.shield)
		fx.glow(ship.pos,point,"46ddee",0,14,154)
		fx.damage(u,p.shield*level(154,0.6,0.9)+level(154,1.2,1.8)*p.layers[P.WAVE],ship.pos)
	if is_analysis and u.etch.stacks>=p.etch_limit() and fx.valid(u):
		fx.etch.strike(u,p.tick_damage()*u.etch.stacks*2,116)
		fx.glow(point,u.p,"e4b6ff",u.radius,12,182)

func trail_contact(key: int,point: Vector2,u: Unit = null) -> void:
	if not (r.has(149) or turret): return
	if not segments.has(key) and segments.size()>=48: segments.erase(segments.keys()[0])
	var seen: Dictionary = segments.get_or_add(key,{})
	if not seen.has(149) and fx.ready(149) and p.active(P.ASH):
		var target: Unit = fx.nearest(point)
		if target:
			seen[149] = true
			trigger(149)
			seek(target,point,point.direction_to(target.p),p.base*(level(149,4,6)+level(149,0.15,0.22)*p.layers[P.ASH]),149)
	if not u or not lab.sector._main(u): return
	if not turret or seen.has("turret"): return
	seen.turret = true
	if now<auto_until or not fx.valid(u): return
	auto_until = now+120
	var dir := ship.pos.direction_to(u.p)
	var value := p.shot(lab.duel.pulse>0,ship.redline())
	var info := {"dir":dir,"start":ship.pos,"shield":lab.duel.shield>0,"main":value,"rapid":false,"hot":false,"auto":true}
	fx.glow(ship.pos,point,"ffe1a0",0,12,177)
	if lab.sector.hit_unit(u,point,-dir,true,value,P.Source.MAIN):
		fx.hit(u,u.etch.stacks,point,info)
