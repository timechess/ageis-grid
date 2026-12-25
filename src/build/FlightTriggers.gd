extends RefCounted

# Per-sortie state for flight triggers. Port-only awards use DockRun.
# A derived beam never enters primary_hit, so it cannot start another chain.
const Mod := preload("ModuleRules.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Event := Run.Catalog.Event
const P := Run.P
const Ship := preload("res://src/flight/FlightModel.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const WHITE := Color("fff5ce")
const CYAN := Color("71eaff")
const GOLD := Color("ffd56f")
var lab: Node2D
var r: Run
var p: P
var ship: Ship
var last: Unit
var last_at := -200
var opening_hits := 0
var unsettled := 0.0
var credited := 0.0
var etched_once := {}
var volleys: Array[Dictionary] = []
var actions := {}
var owed := 0.0
var due := -1
var receipts := 0
var cooldown := {}
var batch := -1
var bubbles: Array[Dictionary] = []
const BUBBLE_RADIUS := 230.0
const CHORD_GAP := 220.0
var bubble_until := -1
var next_grain := -1
var deferred := 0.0
var sand := 0
var sand_end := -1
var now: int:
	get: return lab.tick

func _init(host: Node2D, run: Run) -> void:
	lab = host
	r = run
	ship = host.ship
	p = r.p

func eligible(n: int) -> bool:
	return r.has(n) and now>=int(cooldown.get(n,0))

func start(n: int) -> void:
	cooldown[n] = now+Run.DATA[n].cd

func level(n: int, standard: float, elite: float) -> float:
	return elite if r.quality(n)==2 else standard

const TRICKS := ["drift","perfect","wrap","graze","block"]

func log_action(what: String) -> void:
	if what not in TRICKS: return
	if r.has(117) and actions.size()<r.trigger_limit(117) and not actions.has(what):
		actions[what] = true
		lab.fx.growth.record(Event.NEW_TRICK)

func break_skill() -> void:
	lab.fx.hull.repair()

func dodge(parry: bool,point := Vector2.INF) -> void:
	lab.fx.growth.dodge(parry,point if point.is_finite() else ship.pos)
	if not parry: log_action("graze")

func defer_damage(amount: float) -> float:
	if amount<=0 or lab.duel.pulse<=0: return amount
	if r.has(76):
		var delayed := amount*level(76,0.5,0.75)
		deferred += delayed
		amount -= delayed
	if not eligible(119) or owed>0: return amount
	start(119)
	owed = minf(amount,level(119,18,30))
	due = now+240
	receipts = 0
	lab.fx.glow(ship.pos,ship.pos,"cea5ff",108,24,119)
	lab.fx.rays.back().first = true
	lab.fx.accent("receipt_draw")
	return amount-owed

func collect() -> void:
	if owed<=0 or now<due: return
	if lab.duel.armor>0:
		var old: float = lab.duel.shield+lab.duel.armor
		lab.duel.pay(owed)
		if lab.duel.shield+lab.duel.armor<old: lab.fx.accent("receipt_due")
		if lab.sector: lab.sector.ledger.loss(old-lab.duel.shield-lab.duel.armor,r.endless)
		lab.fx.glow(ship.pos,ship.pos,"ff8d87",92,20,119)
		lab.fx.rays.back().weak = true
		lab.fx.rays.back().slots = receipts
	owed = 0
	receipts = 0

func pulse() -> void:
	if not eligible(109): return
	start(109)
	bubble_until = now+int(level(109,240,360))
	lab.fx.accent("bubble_open")

func balance_due() -> float:
	return maxf(0.0,deferred-p.active_layers(P.COOL)*level(76,0.5,0.75))

# This is the unpaid part of hits that already passed dodge and plating.
# Settle exactly once without another roll, delay or grace window.
func unspool() -> void:
	if deferred<=0: return
	var amount := balance_due()
	deferred = 0.0
	var d: Variant = lab.duel
	if d.armor<=0: return
	var before: float = d.shield
	var armor: float = d.armor
	d.shield = maxf(0,before-amount)
	d.armor = maxf(0,armor-maxf(0,amount-before))
	if amount>0:
		d.safe_ticks = 0
		if lab.sector: lab.sector.ledger.loss(before+armor-d.shield-d.armor,r.endless)
		lab.fx.hurt(before,d.shield,null,false,Vector2.ZERO)
	lab.fx.glow(ship.pos-Vector2(80,0),ship.pos,"ff927d" if amount>0 else "94e4f1",amount,24,76)

func chord_hit(u: Unit) -> void:
	if not eligible(81) or lab.duel.shield>=p.shield: return
	if ship.pos.distance_to(u.p)>u.radius+CHORD_GAP: return
	start(81)
	var prior: float = lab.duel.shield
	lab.duel.shield = minf(p.shield,prior+level(81,24,48))
	lab.fx.glow(u.p,ship.pos,"89edff",lab.duel.shield-prior,22,81)

func clear_subject(u: Unit) -> void:
	if last==u: last = null

func flip() -> void:
	if not eligible(115) or lab.sector.intro or lab.duel.shield>=p.shield*0.5: return
	start(115)
	sand = int(level(115,6,9))
	sand_end = now+int(level(115,240,420))
	next_grain = now
	lab.fx.accent("glass_flip")

func spend_sand() -> void:
	if now<next_grain or now>=sand_end or lab.duel.shield>=p.shield: return
	var before: float = lab.duel.shield
	lab.duel.shield = minf(p.shield,lab.duel.shield+5)
	next_grain = now+24
	sand -= 1
	lab.fx.glow(ship.pos+ship.gun.orthogonal()*96,ship.pos,"8ddfec",lab.duel.shield-before,14,115)

func count_hit(_streak: int, _info: Dictionary) -> void:
	if sand>0: spend_sand()
	if owed>0 and now<due:
		owed -= owed/(3-receipts)
		receipts += 1
		lab.fx.glow(ship.pos+ship.gun*51,ship.pos+Vector2((receipts-2)*17,86),"98cec2",0,12,119)
		lab.fx.rays.back().slots = receipts
		if receipts==3:
			owed = 0
			lab.fx.glow(ship.pos,ship.pos,"9ee1c5",112,17,119)
			lab.fx.accent("receipt_close")

func shockwave(at: Vector2,impact_damage: float,axis := Vector2.RIGHT) -> void:
	if not eligible(75): return
	start(75)
	var radius := level(75,320,440)
	var cleared := PackedVector2Array()
	for b: Variant in lab.duel.active:
		if b.remaining>0 and b.trail_blockable and b.pos.distance_squared_to(at)<=radius*radius:
			b.remaining = 0
			if cleared.size()<16: cleared.append(b.pos)
	var ring: Dictionary = lab.fx.blast(at,radius,impact_damage*Mod.impact_ratio(r.quality(75)),"ffd88a",75,24)
	ring.axis = axis.normalized()
	ring.contacts = cleared
	lab.audio.notify("medal_lock")

func motion_scale(b: Variant) -> float:
	if now>=bubble_until or not b.trail_blockable: return 1.0
	if b.pos.distance_squared_to(ship.pos)>BUBBLE_RADIUS*BUBBLE_RADIUS or b.velocity.is_zero_approx(): return 1.0
	return level(109,0.45,0.35)

func broken() -> void:
	if eligible(127):
		start(127)
		lab.sector.blackout(ship.pos,int(level(127,90,180)))
	if not eligible(112): return
	start(112)
	for i in 3: place_buoy(ship.heading.rotated(i*TAU/3))

func impact(u: Unit, old: float,dir := Vector2.ZERO) -> void:
	lab.fx.hull.ram(u,old,ship.pos.direction_to(u.p) if dir.is_zero_approx() else dir)
	if eligible(114) and lab.duel.ram_ok and lab.duel.style.perfect and old>0:
		start(114)
		var paid := ship.refuel(Mod.ram_fuel(r.quality(114)))
		if paid>0: lab.fx.glow(ship.pos,ship.pos+ship.boost_dir*109,"e6cc96",paid,24,114)

func turn() -> void:
	log_action("drift")
	if ship.perfect_turn: log_action("perfect")
	lab.fx.exhaust.turn()

func place_buoy(normal: Vector2) -> void:
	var edge: Vector2 = lab.sector.half_size-Vector2.ONE*64
	var pos := ship.pos+normal*232
	# Reflect the placement back inside narrow arenas. Do not make pickups
	# unreachable across a mirror wall or let a corner immediately collect all.
	for i in 2:
		if absf(pos[i])>edge[i]: pos[i] = signf(pos[i])*edge[i]*2-pos[i]
	bubbles.append({"pos":pos.clamp(-edge,edge),"expires":now+300})

func wrap(landing: Vector2) -> void:
	lab.fx.hull.sever()
	log_action("wrap")
	if ship.sustaining: lab.fx.growth.record(Event.DASH_WRAP,landing)
	if eligible(105):
		start(105)
		var paid := ship.refuel(level(105,18,27))
		if paid>0: lab.fx.glow(landing+ship.vel.normalized()*90,landing,"a1dac1",paid,16,105)
	if ship.heat>=p.heat*0.75: lab.fx.growth.record(Event.HOT_WRAP,landing)

func carried_hit(point: Vector2, info: Dictionary) -> void:
	if r.has(103) and not lab.sector.intro and lab.sector.battle<=300 and opening_hits<Mod.OPENING_HITS:
		opening_hits += 1
		var amount := Mod.opening_charge(r.quality(103))
		var before: float = lab.duel.charge
		lab.duel.power(amount)
		var added: float = lab.duel.charge-before
		credited += added
		lab.fx.glow(point,ship.pos,"bdadff",maxf(added,0),16,103)
		lab.fx.rays.back().slots = opening_hits
		unsettled += amount-added

func primary_hit(u: Unit, _dots: int, point: Vector2, info: Dictionary) -> void:
	lab.fx.exhaust.hit(u)
	carried_hit(point,info)

func charging_seal(u: Unit) -> bool:
	return u.etch.stacks>=7 and u.etch.stacks<10 and r.has(104) and lab.sector._main(u) and not etched_once.has(u.get_instance_id())

func spread(u: Unit) -> void:
	if not r.has(104) or u.etch.stacks<10 or not lab.sector._main(u): return
	var id := u.get_instance_id()
	if etched_once.has(id): return
	etched_once[id] = true
	var targets: Array[Unit] = []
	for other: Unit in lab.sector.units:
		if other!=u and lab.sector._main(other) and lab.fx.valid(other): targets.append(other)
	if targets.is_empty(): return
	targets.sort_custom(func(a: Unit,b: Unit) -> bool: return u.p.distance_squared_to(a.p)<u.p.distance_squared_to(b.p))
	targets.resize(mini(targets.size(),2))
	var shot := p.shot(lab.duel.pulse>0,ship.redline())*r.magnitude(104)
	volleys.append({"origin":u.p,"targets":targets,"at":now,"index":0,"amount":shot,
		"radius":u.radius,"layers":clampi(roundi(p.active_layers(P.ETCH)*0.5),0,120)})

func imprint() -> void:
	for volley: Dictionary in volleys.duplicate():
		if now<volley.at: continue
		var targets: Array = volley.targets.filter(func(t: Unit) -> bool: return lab.fx.valid(t))
		if targets.is_empty():
			volleys.erase(volley)
			continue
		var target: Unit = targets[volley.index%targets.size()]
		volley.at = now+15
		volley.index += 1
		if volley.index>=4: volleys.erase(volley)
		lab.fx.glow(volley.origin,target.p,"bbf782",volley.radius,36,104)
		var ray: Dictionary = lab.fx.rays.back()
		ray.layers = volley.layers
		ray.slots = volley.index
		ray.petals = r.quality(104)
		lab.audio.notify("etch_seal" if volley.index==1 else "etch_press")
		target.etch.apply(target.p.direction_to(volley.origin),p.etch_limit())
		lab.fx.growth.etched(target)
		spread(target)
		ray.first = lab.fx.damage(target,volley.amount,volley.origin)

func begin() -> void:
	collect()

	if batch!=lab.sector.batch_id:
		batch = lab.sector.batch_id
		bubbles.clear()
		opening_hits = 0
		credited = 0
		unsettled = 0
		etched_once.clear()
		volleys.clear()
		lab.fx.reset_batch()
		last = null
		bubble_until = -1
		sand = 0
	lab.fx.heat.begin()
	lab.fx.etch.advance()
	if unsettled>0 and not lab.duel.pulse and lab.duel.charge<100 and not lab.sector.intro:
		var prior: float = lab.duel.charge
		lab.duel.power(unsettled)
		credited += lab.duel.charge-prior
		unsettled = 0

func step() -> void:
	imprint()
	if now>=sand_end: sand = 0

	lab.fx.hull.pickup(bubbles)
	lab.fx.hull.anchor()
