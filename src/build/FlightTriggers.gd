extends RefCounted

# Per-sortie state for flight triggers. Port-only awards use DockRun.
# A derived beam never enters primary_hit, so it cannot start another chain.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Ship := preload("res://src/flight/FlightModel.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const WHITE := Color("fff5ce")
const CYAN := Color("71eaff")
const MINT := Color("79ffb3")
const GOLD := Color("ffd56f")
const PLUM := Color("dba6ff")
var lab: Node2D
var r: Run
var p: P
var ship: Ship
var last: Unit
var last_at := -200
var opening_hits := 0
var unsettled := 0.0
var credited := 0.0
var bell_hits := {}
var echo_position := Vector2.INF
var impression: Array[Unit] = []
var strike_index := 0
var strike_at := 0
var impression_end := -1
var actions := {}
var owed := 0.0
var due := -1
var receipts := 0
var cooldown := {}
var batch := -1
var bubbles: Array[Dictionary] = []
const BUBBLE_RADIUS := 230.0
const LONG_RANGE := 610.0
const CHORD_SPEED := 300.0
const CHORD_GAP := 220.0
var ranged_until := -1
var bubble_until := -1
var rebound_until := -1
var ring_until := -1
var reflection := 0.0
var reflect_at := 0
var petals := 0
var pressure_at := -1
var pressure_end := -1
var next_grain := -1
var reserve := 0
var pulse_id := 0
var resonant: Unit
var chord_end := -1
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

func log_action(what: String) -> void:
	if r.has(117) and actions.size()<Run.DATA[117].cap and not actions.has(what):
		actions[what] = true
		lab.fx.growth.earn(117)

func break_skill() -> void:
	lab.fx.hull.repair()

func dodge(parry: bool,point := Vector2.INF) -> void:
	lab.fx.growth.dodge(parry,point if point.is_finite() else ship.pos)
	lab.fx.hull.graze()
	if not parry: log_action("graze")
	if r.where(102,0):
		if not parry and lab.fx.ready(102): lab.fx.guns.strike_glass(point)
	elif eligible(102):
		cooldown[102] = now+120
		lab.fx.guns.glass_point = point
		lab.fx.guns.glass_at = now
		lab.fx.hull.outer(level(102,5,8),180)

func defer_damage(amount: float) -> float:
	if amount<=0 or not eligible(119) or lab.duel.pulse==0 or owed>0: return amount
	start(119)
	owed = minf(amount,level(119,18,30))
	due = now+240
	receipts = 0
	lab.fx.glow(ship.pos,ship.pos,"cea5ff",108,24)
	lab.audio.notify("ping",0.78)
	return amount-owed

func collect() -> void:
	if owed<=0 or now<due: return
	if lab.duel.armor>0:
		var old: float = lab.duel.shield+lab.duel.armor
		lab.duel.pay(owed)
		if lab.sector: lab.sector.ledger.loss(old-lab.duel.shield-lab.duel.armor,r.endless)
		lab.fx.glow(ship.pos,ship.pos,"ff8d87",92,20)
	owed = 0
	receipts = 0

func pulse() -> void:
	pulse_id += 1
	reserve = 0
	pressure_at = now
	pressure_end = now
	if not eligible(109): return
	start(109)
	bubble_until = now+int(level(109,240,360))

# Intersect consecutive hit windows with real elapsed time. Multiple targets
# on a single tick keep the clock alive but never move the hand twice.
func count_time() -> void:
	if pressure_at<0: return
	reserve = mini(300,reserve+maxi(0,mini(now,pressure_end)-pressure_at))
	pressure_at = now

func rewind() -> float:
	return reserve*level(76,25,35)/300.0

func unspool() -> void:
	count_time()
	var amount := rewind()
	reserve = 0
	pressure_at = -1
	pressure_end = -1
	if amount<=0 or not eligible(76) or lab.duel.armor<=0: return
	var gained := minf(p.shield-lab.duel.shield,amount)
	var refilled := ship.refuel(amount)
	if gained<=0 and refilled<=0: return
	start(76)
	if gained>0:
		lab.duel.shield += gained
		lab.fx.glow(ship.pos-Vector2(80,0),ship.pos,"94e4f1",gained,24,76)
	if refilled>0: lab.fx.glow(ship.pos+Vector2(80,0),ship.pos,"e1eaff",refilled,24,76)
	lab.audio.notify("ping",0.88)

static func distant(origin: Vector2, contact: Vector2) -> bool:
	return origin.distance_squared_to(contact)>=LONG_RANGE*LONG_RANGE

func range_hint() -> bool:
	return r.has(106) or (r.has(24) and not r.endless and r.uses.get(24,0)<Run.DATA[24].cap)

func approach_ready() -> bool:
	return ship.vel.length_squared()>=CHORD_SPEED*CHORD_SPEED

func chord_hit(u: Unit) -> void:
	if not eligible(81) or not lab.fx.valid(u) or now<chord_end: return
	if now-bell_hits.get(u,-1000)>180:
		bell_hits[u] = now
		return
	bell_hits.clear()
	resonant = u
	echo_position = Vector2.INF
	chord_end = now+300

func clear_subject(u: Unit) -> void:
	bell_hits.erase(u)
	impression.erase(u)
	if resonant==u:
		resonant = null
		chord_end = -1
	if last==u: last = null

func approach() -> void:
	if now>=chord_end:
		resonant = null
		echo_position = Vector2.INF
		return
	if resonant and resonant.hp<=0:
		if resonant.dead:
			echo_position = resonant.p
			chord_end = mini(chord_end,now+90)
		else: chord_end = -1
		resonant = null
	if not resonant and not echo_position.is_finite(): return
	if lab.duel.shield>=p.shield or not approach_ready(): return
	if resonant and not lab.fx.valid(resonant): return
	var origin := resonant.p if resonant else echo_position
	var radius := resonant.radius+CHORD_GAP if resonant else 120.0
	if ship.pos.distance_to(origin)>radius: return
	resonant = null
	echo_position = Vector2.INF
	chord_end = -1
	start(81)
	lab.duel.shield = minf(p.shield,lab.duel.shield+level(81,24,36))
	lab.fx.glow(origin,ship.pos,"89edff",0,16,81)
	lab.audio.notify("ping",1.14)

func flip() -> void:
	if not eligible(115) or lab.sector.intro or lab.duel.shield>=p.shield*0.5: return
	start(115)
	sand = int(level(115,6,9))
	sand_end = now+int(level(115,240,300))
	next_grain = now
	lab.audio.notify("ping",0.92)

func spend_sand(rapid: bool) -> void:
	if sand<=0 or now<next_grain or now>=sand_end or rapid!=(lab.duel.pulse>0): return
	if rapid:
		if lab.duel.shield>=p.shield*0.5: return
		lab.duel.shield = minf(p.shield*0.5,lab.duel.shield+5)
	else:
		if not lab.duel.enabled or lab.duel.charge>=100: return
		lab.duel.power(4)
	next_grain = now+24
	sand -= 1
	var a := ship.pos+ship.gun.orthogonal()*96
	lab.fx.glow(a,ship.pos,"8ddfec" if rapid else "c3b6ed",0,14,115)

func count_hit(_streak: int, info: Dictionary) -> void:
	if sand>0: spend_sand(info.get("rapid",false))
	if lab.duel.pulse>0 and info.get("pulse_id",-1)==pulse_id and r.has(76):
		count_time()
		pressure_end = now+60
	if owed>0 and now<due:
		owed -= owed/(3-receipts)
		receipts += 1
		lab.fx.glow(ship.pos+ship.gun*51,ship.pos+Vector2((receipts-2)*17,86),"98cec2",0,12,119)
		if receipts==3:
			owed = 0
			lab.fx.glow(ship.pos,ship.pos,"9ee1c5",112,17,119)
			lab.audio.notify("ping",1.22)

func parry_ring(old: float) -> void:
	if not eligible(75) or old<=0: return
	start(75)
	ring_until = now+180
	reflect_at = now
	petals = 4
	reflection = maxf(3*p.base,p.ram_base(old))*level(75,1.0,1.45)

func reflect_round() -> void:
	if now>=ring_until or not petals or now<reflect_at: return
	for b: Variant in lab.duel.active:
		if b.remaining<=0 or not b.trail_blockable or b.velocity.is_zero_approx(): continue
		if ship.pos.distance_squared_to(b.pos)>152*152: continue
		var ray: Vector2 = -b.velocity.normalized()
		var point: Vector2 = b.pos
		b.remaining = 0
		petals -= 1
		reflect_at = now+27
		if not petals: ring_until = -1
		lab.fx.beam(point,lab.fx.edge(point,ray),reflection,"e5c28a",true,null,13,75)
		lab.audio.notify("ping",1.2)
		return

func motion_scale(b: Variant) -> float:
	if now>=bubble_until or not b.trail_blockable: return 1.0
	if b.pos.distance_squared_to(ship.pos)>BUBBLE_RADIUS*BUBBLE_RADIUS or b.velocity.is_zero_approx(): return 1.0
	return level(109,0.45,0.35)

func broken() -> void:
	if not eligible(112): return
	start(112)
	for i in 3: pickup(ship.pos,ship.heading.rotated(i*TAU/3),232,112,300)

func impact(u: Unit, old: float,dir := Vector2.ZERO) -> void:
	log_action("ram")
	rebound_until = -1
	lab.fx.hull.ram(u,old,ship.pos.direction_to(u.p) if dir.is_zero_approx() else dir)
	if r.has(114) and lab.duel.ram_ok and lab.duel.style.perfect and old>0:
		rebound_until = now+int(level(114,45,57))
		lab.duel.style.redirect = rebound_until
		lab.fx.hull.extra_from = now+lab.duel.style.RETURN_WINDOW

func redirect() -> void:
	if now>rebound_until: return
	rebound_until = -1
	if not eligible(114): return
	start(114)
	var paid := ship.refuel(level(114,10,16))
	var late: bool = lab.duel.style.redirect_press>lab.fx.hull.extra_from
	var before: float = lab.duel.charge
	if late: lab.duel.power(6)
	lab.fx.glow(ship.pos,ship.pos+ship.boost_dir*109,"e6cc96",paid,15,114,lab.duel.charge-before)

func turn() -> void:
	lab.fx.hull.turn()
	log_action("drift")
	lab.fx.exhaust.turn()

func pickup(at: Vector2, normal: Vector2, radius: float, id: int, life: int) -> void:
	var edge: Vector2 = lab.sector.half_size-Vector2.ONE*64
	var pos := at+normal*radius
	# Reflect the placement back inside narrow arenas. Do not make pickups
	# unreachable across a mirror wall or let a corner immediately collect all.
	for i in 2:
		if absf(pos[i])>edge[i]: pos[i] = signf(pos[i])*edge[i]*2-pos[i]
	bubbles.append({"pos":pos.clamp(-edge,edge),"id":id,"expires":now+life})

func wrap(landing: Vector2) -> void:
	lab.fx.hull.sever()
	log_action("wrap")
	if eligible(105):
		start(105)
		pickup(landing,ship.vel.normalized(),390,105,240)
	if ship.paid_thrust: lab.fx.growth.earn(11,landing,ship.boost_dir)
	if ship.heat>=p.heat*0.75: lab.fx.growth.earn(113,landing)

func fire(info: Dictionary) -> void:
	if r.has(76) and info.get("rapid",false): info.pulse_id = pulse_id

func carried_hit(point: Vector2, info: Dictionary) -> void:
	if r.has(103) and not lab.sector.intro and lab.sector.battle<=300 and opening_hits<4:
		opening_hits += 1
		var amount := int(level(103,7,10))
		var before: float = lab.duel.charge
		lab.duel.power(amount)
		var added: float = lab.duel.charge-before
		credited += added
		unsettled += amount-added
	if eligible(106) and lab.duel.shield<p.shield and distant(info.start,point):
		start(106)
		lab.duel.shield = minf(p.shield,lab.duel.shield+level(106,8,13))
		lab.fx.glow(point,ship.pos,"76d8ff",0,18,106)

func primary_hit(u: Unit, _dots: int, point: Vector2, info: Dictionary) -> void:
	lab.fx.exhaust.hit(u)
	carried_hit(point,info)
	lab.fx.growth.change_target(last,u)
	if eligible(104) and last and u!=last and now-last_at<=180 and (lab.fx.valid(u) or lab.fx.valid(last)):
		start(104)
		impression.assign([last,u])
		impression_end = now+180
		strike_index = 0
		strike_at = now
		imprint()
	last = u
	last_at = now

func imprint() -> void:
	if not impression: return
	if now>=impression_end:
		impression.clear()
		return
	if strike_index>=4 or now<strike_at: return
	var marks := strike_index%2==0
	strike_index += 1
	strike_at += 45
	var first := Vector2.INF
	for u: Unit in impression.duplicate():
		if not lab.fx.valid(u): continue
		var amount := p.base*level(104,0.50,0.70)
		if marks: amount += u.etch.stacks*p.tick_damage()
		if first.is_finite(): lab.fx.glow(first,u.p,"ac9cde",0,9,104)
		else: first = u.p
		lab.fx.glow(u.p,u.p,"c9b9eb",u.radius+10,15,104)
		if marks: lab.fx.etch.strike(u,amount,104)
		else: lab.fx.damage(u,amount,u.p)

func begin() -> void:
	collect()
	count_time()
	if batch!=lab.sector.batch_id:
		batch = lab.sector.batch_id
		bubbles.clear()
		opening_hits = 0
		credited = 0
		unsettled = 0
		bell_hits.clear()
		chord_end = -1
		echo_position = Vector2.INF
		impression.clear()
		lab.fx.reset_batch()
		last = null
		bubble_until = -1
		ring_until = -1
		resonant = null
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
	approach()
	reflect_round()
	lab.fx.hull.pickup(bubbles)
	lab.fx.hull.anchor()

func draw(c: Node2D) -> void:
	if lab.duel.shield<p.shield:
		for entity: Unit in bell_hits:
			if not lab.fx.valid(entity) or now-bell_hits[entity]>180: continue
			var center := entity.at(lab.fraction)+Vector2.UP*(entity.radius+14)
			c.draw_arc(center,8,PI,TAU,10,MINT,3.1,true)
		if echo_position.is_finite() and now<chord_end:
			var ratio := (chord_end-now)/90.0
			c.draw_arc(echo_position,120,-PI/2,TAU*ratio-PI/2,55,Color(MINT,0.47),2.5,true)
			for side: int in [-1,1]:
				var tilt := 0.22 if approach_ready() else 0.0
				var tip := echo_position+Vector2.UP.rotated(side*tilt)*15
				c.draw_line(tip,echo_position+Vector2(side*13,12),CYAN,4.3,true)
	if resonant and resonant.hp>0 and now<chord_end and lab.duel.shield<p.shield:
		var at := resonant.at(lab.fraction)
		var radius := resonant.radius+CHORD_GAP
		var direction := at.angle_to_point(ship.pos)
		var ready := approach_ready() and not resonant.guard
		var ink := MINT if ready else CYAN
		# The broken ring marks hull edge + 220. Only the near arc contains
		# speed chevrons so it cannot be mistaken for a circular hostile AoE.
		for j in 18:
			var angle := direction+TAU*j/18
			if j in [0,1,17]: continue
			c.draw_arc(at,radius,angle-0.09,angle+0.09,6,Color(ink,0.34 if ready else 0.18),1.8,true)
		c.draw_arc(at,radius,direction-0.55,direction+0.55,36,Color(ink,0.85 if ready else 0.46),3,true)
		for i in 3:
			var v := Vector2.from_angle(direction+(i-1)*0.28)
			var a := at+v*radius
			var wing := v.orthogonal()*10
			c.draw_polyline(PackedVector2Array([a+wing,a-v*(13 if ready else 3),a-wing]),WHITE if ready else CYAN,2.4,true)
	if owed>0:
		var f := clampf((due-now)/240.0,0,1)
		var hue := PLUM if f>0.27 else Color("ff8d87")
		c.draw_arc(ship.pos,83,-PI/2,-PI/2+TAU*f*(3-receipts)/3.0,48,hue,3,true)
		for i in 3:
			var point := ship.pos+Vector2((i-1)*17,86)
			c.draw_circle(point,6,Color("181128"))
			c.draw_arc(point,6,0,TAU,16,MINT if i<receipts else hue,2,true)
			if i<receipts: c.draw_circle(point,3,MINT)
