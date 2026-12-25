extends RefCounted

const Pacts := preload("res://src/build/Pacts.gd")
const Source := Pacts.Source
var pacts := Pacts.new()
var mods: Variant = null
var contacting: Threat
var dummy := false
var meter := Pacts.Meter.new()
var etch := Pacts.Etching.new()
var style := preload("res://src/flight/FlightStyle.gd").new()
var craft: Model
var contact_id := 0
var ram_ok := false
var ramming := false
var sustaining_time := false
var borrowed_ticks := 0

func equip(build: Pacts) -> void:
	pacts = build
	shield = build.shield
	armor = build.armor

func pay(amount: float) -> void:
	if amount<=0: return
	armor = maxf(minf(1.0,armor),armor-maxf(0,amount-shield))
	shield = maxf(0,shield-amount)
	# Keep the evasive streak, but do not refund a cost while it is being paid.
	draw_ticks = 60

func fire_cost(ship: Model) -> float:
	if ship.spent>0:
		pay(ship.spent)
		# Remove only floating-point residue at whole-number boundaries.
		# The HUD rounds up and the exact half-shield threshold is strict.
		if absf(shield-roundf(shield))<0.00000001: shield = roundf(shield)
		if absf(armor-roundf(armor))<0.00000001 and armor>=1: armor = roundf(armor)
		safe_ticks = 0
	# Only the shield paid for actual Fold rounds counts towards Blue Flame.
	if pulse>0 or not pacts.active(Pacts.FOLD): return 0.0
	var prior := shield
	for i in ship.salvo.size():
		if pacts.advanced(Pacts.FOLD) and shield<pacts.shield*Pacts.FOLD_FREE_BELOW: break
		shield = maxf(0,shield-Pacts.FOLD_COST)
		safe_ticks = 0
	return prior-shield

func amount_for(base: float, kind: int) -> float:
	if kind!=Source.MAIN: return base
	return base*(2 if pacts.roll(pacts.crit) else 1)+pacts.attached

func damage_target(amount: float, kind: int) -> void:
	if dummy:
		var extra := pacts.attached if kind==Source.MAIN else 0.0
		meter.record(amount-extra,kind)
		if extra>0: meter.record(extra,Source.SHIELD)
	else:
		health = maxi(0,health-maxi(1,roundi(amount)))

func ram_target(amount: float) -> bool:
	damage_target(amount,Source.IMPACT)
	return true

func shock(at: Vector2, _id: int) -> void:
	for b in active:
		if not b.trail_blockable: continue
		var offset: Vector2 = b.pos-at
		if offset.dot(style.normal)>0 and offset.length_squared()<120*120: b.remaining = 0

# Three successful damage ticks in a rolling 2 s. No splash / DoT feedback.
class HeatLoad:
	const WINDOW := 120
	const HITS := 3
	var times: Array[int] = []
	func level(now: int) -> int:
		while not times.is_empty() and now-times[0]>WINDOW: times.pop_front()
		return times.size()
	func feed(now: int) -> bool:
		level(now)
		times.append(now)
		if times.size()<HITS: return false
		times.clear()
		return true

var scorch := HeatLoad.new()

func ignition(load_state: HeatLoad, at: Vector2, axis: Vector2) -> bool:
	if not pacts.active(Pacts.FLAME): return false
	if not load_state.feed(style.now):
		style.effect.emit("heat%d"%load_state.times.size(),at,axis)
		return false
	style.add("尾迹聚爆",220)
	style.effect.emit("nova",at,axis)
	return true

const Model := preload("res://src/flight/FlightModel.gd")
const HIT_RADIUS := Model.Tuning.HIT_RADIUS
const RAM_RADIUS := Model.Tuning.RAM_RADIUS
const TARGET := Vector2(300,0)
const BODY := 42.0
const HEALTH := 1000
const SHOT_DAMAGE := 10
const WARNING := 54
const LOCK := 21
const MOVE_SPEED := 500.0
const POST_SHOT_TICKS := 120
const PULSE := Pacts.BASE_PULSE
const DRIFT_CHARGE := 5
const HIT_CHARGE := 1
const DIRECT_SPEED := 1150.0
const ROW_SPEED := 930.0
enum Kind { DIRECT, ROW, RUSH, FIELD, CONTACT }

const TrailRules := preload("TrailRules.gd")
signal trail_blocked(point: Vector2, cost: int)
signal round_retired(id: int)

class Threat:
	var trail_cost := 0
	var trail_blockable: bool:
		get: return trail_cost>0
	var id: int
	var kind: int
	var pos: Vector2
	var previous: Vector2
	var velocity: Vector2
	var departure: Vector2
	var radius: float
	var remaining: int
	var lifetime: int
	var damage: float
	var end: Vector2
	var touching := false
	var grazed := false
	var seeking := false
	var wake := PackedVector2Array()
	var curve := 0.0
	var age := 0
	var pattern := 0
	var motif := 0

var single_hull := true
var mirror := false
var active: Array[Threat] = []
var recycled: Array[Threat] = []
class Strike:
	var tone := "hit"
	var time: float
	var point: Vector2
	var normal: Vector2
	var rapid: bool
	var derived := false
	var amount := 10.0
	var source := Source.MAIN

var strikes: Array[Strike] = []
var impacts: Array[Strike] = []
var serial := 0
var health := HEALTH
var armor := Pacts.ARMOR
var shield := Pacts.SHIELD
var protected_ticks := 0
var safe_ticks := 0
var draw_ticks := 0
var charge := 0.0
var pulse := 0
var pulse_duration := PULSE
var base_ticks := 0
var bridge_ticks := 0
var sentry := TARGET
var old_sentry := TARGET
# Nonzero only in a fixed-view arena. Only the player's shield repeats.
var arena_size := Vector2.ZERO
var chasing := false
var lost := false
var slow_ticks := 0
var hold_ticks := 0
var relocating := false
var destination := TARGET
var rng := RandomNumberGenerator.new()
var pulse_ticks := 0
var enabled := true
var taken := 0
var damage_kind := Kind.DIRECT
var hit_angle := 0.0
var hit_fx := 0
var damage_fx := ""
var armor_struck := false
var strike_fx := 0
var until_fire := -1
var aim := Vector2.LEFT
var row := false
var gap := 1
var cues: Array[String] = []
var finished := false

func spawn(kind: int, start: Vector2, velocity: Vector2, radius: float, damage: float, lifetime: int, pierces_trail := false, trail_cost := -1) -> Threat:
	serial += 1
	var b: Threat = Threat.new() if recycled.is_empty() else recycled.pop_back()
	# Pooled rounds must always reset their interception cost.
	b.trail_cost = 0
	if not pierces_trail and kind in [Kind.DIRECT,Kind.ROW]:
		var base := TrailRules.DIRECT if kind==Kind.DIRECT else TrailRules.ROW
		b.trail_cost = base if trail_cost<0 else trail_cost
	b.touching = false
	b.grazed = false
	if b.seeking: b.wake.clear()
	b.seeking = false
	b.curve = 0.0
	b.age = 0
	b.pattern = 0
	b.motif = 0
	b.end = Vector2.ZERO
	b.id = serial
	b.kind = kind
	b.pos = start
	b.previous = start
	b.velocity = velocity
	b.departure = velocity
	b.radius = radius
	b.lifetime = lifetime
	b.remaining = lifetime
	b.damage = damage
	active.append(b)
	return b

# First contact in one relative displacement. INF means no contact on the segment.
static func contact(r: Vector2, delta: Vector2, radius: float) -> float:
	var c := r.length_squared()-radius*radius
	if c<=0: return 0
	var a := delta.length_squared()
	var b := r.dot(delta)
	if a<0.0000001 or b>=0: return INF
	var disc := b*b-a*c
	if disc<0: return INF
	var t := c/(-b+sqrt(disc))
	return minf(1,t) if t<=1.000001 else INF

func power(points: float) -> void:
	if not enabled or pulse>0 or charge==100: return
	charge = minf(100,charge+points)
	if charge==100:
		cues.append("ready")

func strike_target(_pos: Vector2, rapid := false, base := Pacts.CANNON, kind := Source.MAIN, derived := false) -> void:
	if health<=0: return
	damage_target(base,kind)
	if (kind==Source.MAIN and pacts.active(Pacts.ETCH)) or (kind==Source.TRAIL and not derived and pacts.advanced(Pacts.ETCH)):
		etch.apply(sentry.direction_to(_pos),pacts.etch_limit())
	if kind==Source.SIDE: return
	strike_fx = 8
	cues.append("hit")
	# Rapid rounds can arrive after overdrive ends. They must never self-charge.
	if rapid or not enabled or pulse>0 or charge==100: return
	power(hit_charge())

func hit_charge() -> int:
	return Pacts.TIME_PER_HIT if pacts.active(Pacts.TIME) else HIT_CHARGE

func _timers(ship: Model, activate: bool) -> void:
	craft = ship
	cues.clear()
	impacts.clear()
	hit_fx = maxi(0,hit_fx-1)
	strike_fx = maxi(0,strike_fx-1)
	protected_ticks = maxi(0,protected_ticks-1)
	safe_ticks += 1
	if safe_ticks>180 and draw_ticks==0 and not ship.full_heat():
		shield = minf(pacts.shield,shield+pacts.shield_regen*Model.DT)
	draw_ticks = maxi(0,draw_ticks-1)
	if armor>0: armor = minf(pacts.armor,armor+pacts.armor_regen*Model.DT)
	if dummy: meter.step()
	var seen := etch.stacks
	var dot := etch.advance(pacts)
	if dot>0:
		damage_target(dot,Source.DOT)
		etch.contact(seen)
	if pulse>0 and activate and pacts.advanced(Pacts.TIME):
		# The previous simulation step already used one tick of the displayed
		# duration. Keep fractional charge so toggling cannot create free ticks.
		charge = mini(pulse-1,base_ticks)*100.0/pulse_duration
		pulse = 1
		activate = false
	elif pulse==1 and pacts.advanced(Pacts.TIME) and borrowed_ticks<Pacts.TIME_LIMIT and shield+armor>=1.0+Pacts.TIME_DRAIN*Model.DT:
		pay(Pacts.TIME_DRAIN*Model.DT)
		borrowed_ticks += 1
		sustaining_time = true
		pulse += 1
	if pulse>0:
		pulse -= 1
		if pulse==0:
			sustaining_time = false
			cues.append("cool")
	if activate and ship.can_overdrive() and enabled and (charge==100 or (charge>=Pacts.TIME_MIN and pacts.advanced(Pacts.TIME))) and pulse==0:
		borrowed_ticks = 0
		pulse_duration = pacts.duration
		pulse = roundi(charge*0.01*pulse_duration)
		base_ticks = roundi(charge*0.01*pulse_duration)
		bridge_ticks = pulse-base_ticks
		# A full tank can fire instantly. Toggling partial charge cannot
		# repeatedly bypass the interval between two main shots.
		if charge==100: ship.fire_cd = 0
		charge = 0
		ship.locked = false
		cues.append("pulse")
	if pulse>0: pulse_ticks += 1
	ship.budget = heat_budget()

func heat_budget() -> float:
	return shield+maxf(0.0,armor-1.0)

func lanes() -> PackedInt32Array:
	var list := PackedInt32Array()
	if not row:
		list.append(0)
	else:
		for i in range(-6,7):
			if i!=gap and i!=2*gap: list.append(i)
	return list

func emitter(lane: int) -> Vector2:
	# At hull contact the central shot still starts outside the player's shield.
	return sentry+aim*30+aim.orthogonal()*lane*58

func _choose_point(center: Vector2, half: Vector2, player: Vector2) -> void:
	var bounds := (half-Vector2(110,110)).max(Vector2(80,80))
	var best := -INF
	for i in 32:
		var point := center+Vector2(rng.randf_range(-bounds.x,bounds.x),rng.randf_range(-bounds.y,bounds.y))
		var travel := sentry.distance_to(point)
		var clearance := Geometry2D.get_closest_point_to_segment(player,sentry,point).distance_to(player)
		var score := minf(travel,point.distance_to(player))+minf(200,clearance)
		if score>best:
			best = score
			destination = point
		if travel>=380 and travel<=1200 and point.distance_to(player)>=400 and clearance>=145:
			destination = point
			break
	hold_ticks = POST_SHOT_TICKS

func _pattern(position: Vector2, center: Vector2, half: Vector2) -> void:
	if relocating:
		until_fire = -1
		aim = sentry.direction_to(destination)
		sentry = sentry.move_toward(destination,MOVE_SPEED*Model.DT)
		if sentry!=destination: return
		relocating = false
		if row: gap = -gap
		row = not row
	until_fire = WARNING if until_fire<0 else until_fire-1
	if until_fire>=LOCK:
		aim = sentry.direction_to(position)
	if until_fire==WARNING: cues.append("warn")
	if until_fire==LOCK: cues.append("pin")
	if until_fire==0:
		cues.append("launch")
		for lane in lanes():
			if row: spawn(Kind.ROW,emitter(lane),aim*ROW_SPEED,8,16,220)
			else: spawn(Kind.DIRECT,emitter(0),aim*DIRECT_SPEED,10,22,180)
		_choose_point(center,half,position)

func rebase(delta: Vector2) -> void:
	destination -= delta
	sentry -= delta
	old_sentry -= delta
	for b in active:
		b.pos -= delta
		b.previous -= delta
		if b.seeking:
			for i in b.wake.size(): b.wake[i] -= delta
		if b.kind==Kind.FIELD: b.end -= delta

# Let a fast player disengage. Catch up only while the pilot is slowing.
# Relocation skips empty off-screen space and must never sweep through the player.
func _pursue(ship: Model, center: Vector2, half: Vector2) -> void:
	var rel := (sentry-center).abs()
	var outside := rel.x>half.x+84 or rel.y>half.y+84
	if outside and not chasing:
		lost = true
		until_fire = -1
		var speed := ship.vel.length()
		if speed<420: slow_ticks += 1
		elif speed>510: slow_ticks = 0
		if slow_ticks<7: return
		var dir := center.direction_to(sentry)
		var border := 1.0/maxf(absf(dir.x)/(half.x+130),absf(dir.y)/(half.y+130))
		if center.distance_to(sentry)>border:
			sentry = center+dir*border
			old_sentry = sentry
		chasing = true
		slow_ticks = 0
	if not lost: return
	if chasing:
		if outside and ship.vel.length()>750:
			chasing = false
			return
		var direction := sentry.direction_to(ship.pos)
		aim = direction
		var gap_left := sentry.distance_to(ship.pos)-minf(580,half.y*0.76)
		if gap_left>24 or outside:
			sentry += direction*minf(maxf(gap_left,0),Model.DT*clampf(380+gap_left*3.4,380,1740))
			return
	if outside: return
	# On re-entry the next salvo always starts with its complete telegraph.
	lost = false
	chasing = false
	slow_ticks = 0
	relocating = false
	until_fire = -1

func begin(ship: Model, tick: int, activate: bool, center := Vector2.ZERO, half := Vector2.ZERO) -> void:
	_timers(ship,activate)
	old_sentry = sentry
	if dummy: return
	if tick>0 and hold_ticks>0:
		until_fire = -1
		hold_ticks -= 1
		if hold_ticks==0: relocating = true
		return
	if half!=Vector2.ZERO: _pursue(ship,center,half)
	if tick>0 and not lost:
		var bounds := arena_size*0.5 if arena_size!=Vector2.ZERO else half
		if bounds==Vector2.ZERO: bounds = Vector2(1120,630)
		_pattern(ship.pos,center,bounds)

func _contact_feedback(effect: String,direction: Vector2,through: bool) -> void:
	hit_angle = direction.angle()
	hit_fx = 18
	damage_fx = effect
	armor_struck = through
	cues.append(effect)

func hurt(amount: float, kind: int, direction: Vector2) -> bool:
	ram_ok = false
	var offensive := kind==Kind.CONTACT and shield>0 and pacts.active(Pacts.RAM)
	if armor<=0 or (protected_ticks>0 and not (ramming and offensive)): return false
	if offensive:
		if craft and not style.can_hit(contact_id): return false
		ram_ok = style.impact(self,craft,contact_id,direction) if craft else ram_target(pacts.ram(shield))
		if ram_ok and ramming and style.now-style.last_repair>=48:
			style.last_repair = style.now
			var repair := Pacts.PRECISE_REPAIR if style.perfect else Pacts.RAM_REPAIR
			shield = minf(pacts.shield,shield+pacts.shield*repair)
		amount *= 0.0 if ramming else 1.0-pacts.ram_resistance()
	if offensive and ramming:
		if ram_ok: protected_ticks = maxi(protected_ticks,24)
		return true
	if shield>0 and pacts.roll(pacts.immune): amount = 0
	if mods and amount>0:
		var outer_hit: bool = mods.now<mods.until and mods.outer>0
		amount = mods.absorb(amount)
		# Outer plating is a visible shield too. Evasion, parries and a
		# fully deferred payment have no loss and produce no wound cue.
		if outer_hit and amount<=0: _contact_feedback("shield",direction,false)
	if amount<=0:
		protected_ticks = 24
		return true
	var before := shield
	shield = maxf(0,shield-amount)
	if amount>before:
		armor = maxf(0,armor-(amount-before)*(0.5 if before>0 else 1.0))
	damage_kind = kind
	_contact_feedback("armor" if before==0 else ("break" if shield==0 else "shield"),direction,amount>before)
	safe_ticks = 0
	protected_ticks = 24
	taken += 1
	return true

# Store t and world coordinates in arrival order. Equal times retain shot order.
func queue_strike(t: float, at: Vector2, normal := Vector2.LEFT, rapid := false, base := Pacts.CANNON, kind := Source.MAIN, derived := false) -> void:
	var info := Strike.new()
	info.time = t
	info.point = at
	info.normal = normal
	info.rapid = rapid
	info.derived = derived
	info.amount = amount_for(base,kind)
	info.source = kind
	var index := strikes.size()
	while index>0 and strikes[index-1].time>t: index -= 1
	strikes.insert(index,info)

# Sweep against the two end caps and both sides of the static segment.
static func field_entry(start: Vector2, motion: Vector2, b: Threat) -> float:
	var radius := HIT_RADIUS+b.radius
	var span := b.end-b.pos
	var rel := start-b.pos
	if span.is_zero_approx(): return contact(rel,motion,radius)
	var axis := span.normalized()
	var along := clampf(rel.dot(axis),0,span.length())
	if (rel-axis*along).length_squared()<=radius*radius: return 0.0
	var best := minf(contact(rel,motion,radius),contact(start-b.end,motion,radius))
	var n := axis.orthogonal()
	var rate := motion.dot(n)
	if absf(rate)>0.000001:
		var t := (-signf(rate)*radius-rel.dot(n))/rate
		if t>=0 and t<best and t<=1:
			var x := (rel+motion*t).dot(axis)
			if x>=0 and x<=span.length(): return t
	return best

func _sweep(b: Threat, start: Vector2, motion: Vector2, offset: float, duration: float) -> float:
	if b.kind==Kind.FIELD:
		if b.touching: return INF
		return field_entry(start,motion,b)
	var delta := b.pos-b.previous
	return contact(b.previous+delta*offset-start,delta*duration-motion,HIT_RADIUS+b.radius)

func inside_arena(p: Vector2, radius: float) -> bool:
	return absf(p.x)<=arena_size.x*0.5+radius and absf(p.y)<=arena_size.y*0.5+radius

func crossing(ship: Model) -> Vector2:
	if mirror or arena_size==Vector2.ZERO: return Vector2.ZERO
	return Model.Tuning.crossing(ship.pos,ship.vel,arena_size)

func rushing(ship: Model) -> bool:
	# A tap remains live through the parry window while moving into the dash.
	return ship.burst>0 or (pacts.active(Pacts.RAM) and (style.now-style.ignition<9 or style.returning()) and ship.vel.dot(ship.boost_dir)>150)

func contact_radius(rush: bool) -> float:
	return RAM_RADIUS if rush and shield>0 and pacts.active(Pacts.RAM) else HIT_RADIUS

func resolve(ship: Model, start: Vector2, trail_contact := Callable()) -> void:
	ramming = rushing(ship)
	var motion := ship.pos-start
	var first := INF
	var source := Kind.CONTACT
	var damage := 12.0
	var normal := Vector2.ZERO
	var split := 1.0
	var pivot := ship.pos
	var tail := Vector2.ZERO
	var relative := motion-(sentry-old_sentry)
	if single_hull and health>0 and relative.dot(start-old_sentry)<0:
		var reach := BODY+contact_radius(ramming)
		var t := contact(start-old_sentry,relative,reach)
		# A killing shot cancels only contacts at the same instant or later.
		var surviving := health
		if not dummy and t<=1:
			for pending in strikes:
				if pending.time>t+0.000001: break
				surviving -= maxi(1,roundi(pending.amount))
		if t<=1 and surviving>0:
			first = t
			split = t
			var at := old_sentry.lerp(sentry,t)
			normal = (at-start-motion*t).normalized()
			pivot = at-normal*(reach+0.01)
			ship.rebound_from_hull(normal)
			tail = ship.vel*Model.DT*(1.0-t)
			tail -= normal*maxf(0.0,(tail-(sentry-at)).dot(normal))
			ship.pos = pivot+tail
	var victim: Threat
	var before := motion*split
	# Conservative broad phase for linear shots. Include both segments when
	# a hull contact deflects the ship mid-step. Fields use their own capsule.
	var lo := start.min(ship.pos).min(pivot)
	var hi := start.max(ship.pos).max(pivot)
	var expired := false
	var near: Threat
	var graze_pos := Vector2.ZERO
	var graze_gap := 31.0
	# A real landing is a second point at the end of this tick. A pilot
	# grazing the edge has no body or graze zone on the far side.
	var jump := crossing(ship)
	var landing := ship.pos-jump
	var can_graze := mods!=null and protected_ticks==0 and style.now-style.last_graze>=22 and ship.vel.length_squared()>260.0*260
	for b in active:
		if b.remaining<=0:
			expired = true
			continue
		if b.seeking:
			if b.wake.size()>=14: b.wake.remove_at(0)
			b.wake.append(b.pos)
		b.previous = b.pos
		var scale := 1.0
		if mods and mods.flight.bubble_until>style.now: scale = mods.flight.motion_scale(b)
		b.pos += b.velocity*Model.DT*scale
		b.remaining -= 1
		if b.remaining==0: expired = true
		var projectile := b.kind==Kind.DIRECT or b.kind==Kind.ROW
		# The missile nose hits the wall. Ordinary rounds retire off screen.
		var margin := -b.radius if b.seeking else b.radius
		var wall := false
		if projectile and arena_size!=Vector2.ZERO:
			if not inside_arena(b.pos,margin):
				wall = b.seeking
				b.remaining = 0
				expired = true
		# A distant projectile can reach a trail even if it misses the player.
		var block_time := INF
		if b.trail_blockable and trail_contact.is_valid():
			block_time = trail_contact.call(b)
			if block_time<=1 and arena_size!=Vector2.ZERO and not inside_arena(b.previous.lerp(b.pos,block_time),margin):
				block_time = INF
		# Use the closest approach on this one real segment. A co-moving shot
		# must actually pass the ship. Never award a hit, parry or trail block.
		if can_graze and b.trail_blockable and not b.grazed and block_time>1 and b.remaining>0:
			var rel := b.previous-start
			var delta := b.pos-b.previous-motion
			if delta.length_squared()>0.0001 and rel.dot(delta)<0:
				var eta := -rel.dot(delta)/delta.length_squared()
				if eta<=1:
					var gap_left := (rel+delta*eta).length()-HIT_RADIUS-b.radius
					if gap_left>0.1 and gap_left<graze_gap:
						graze_gap = gap_left
						near = b
						graze_pos = b.previous.lerp(b.pos,eta)
		var pad := HIT_RADIUS+b.radius
		var arrives := projectile and jump!=Vector2.ZERO and b.pos.distance_squared_to(landing)<=pad*pad
		if b.kind!=Kind.FIELD and block_time>1 and not arrives and not wall:
			if minf(b.pos.x,b.previous.x)>hi.x+pad or maxf(b.pos.x,b.previous.x)<lo.x-pad: continue
			if minf(b.pos.y,b.previous.y)>hi.y+pad or maxf(b.pos.y,b.previous.y)<lo.y-pad: continue
		var local := _sweep(b,start,before,0,split)
		var time := local*split if local<=1 else INF
		var point := start+before*local if local<=1 else start
		if time>1 and split<1:
			local = _sweep(b,pivot,tail,split,1.0-split)
			time = split+local*(1.0-split)
			if local<=1: point = pivot+tail*local
		if arrives and time>1:
			time = 1.0
			point = landing
		if projectile and arena_size!=Vector2.ZERO and time<=1 and not inside_arena(b.previous.lerp(b.pos,time),margin):
			time = INF
		if block_time<=1 and block_time<=time:
			b.remaining = 0
			expired = true
			if mods:
				var segment: Variant = mods.lab.trail.contact_segment
				mods.block(b.previous.lerp(b.pos,block_time),segment.id,-b.velocity.normalized(),segment.drifted)
			trail_blocked.emit(b.previous.lerp(b.pos,block_time),b.trail_cost)
			continue
		if wall and time>1:
			style.effect.emit("bloom",b.pos,-b.velocity.normalized())
			continue
		if projectile and b.remaining>0:
			if time<=1 and shield>0 and b.trail_blockable:
				var toward := point.direction_to(b.previous.lerp(b.pos,time))
				var guard := style.now-style.ignition<9 and pacts.active(Pacts.RAM) and toward.dot(ship.boost_dir)>0.45
				if not guard and mods: guard = mods.hull.parry(toward,b.previous.lerp(b.pos,time))
				if guard:
					b.remaining = 0
					expired = true
					style.guards += 1
					if mods: mods.flight.dodge(true,b.previous.lerp(b.pos,time))
					style.effect.emit("parry",point,toward)
					continue
		if b.kind==Kind.FIELD and b.touching:
			var closest := Geometry2D.get_closest_point_to_segment(ship.pos,b.pos,b.end)
			if closest.distance_to(ship.pos)>HIT_RADIUS+b.radius: b.touching = false
		if time<first:
			first = time
			victim = b
			source = b.kind
			damage = b.damage
			var origin := Geometry2D.get_closest_point_to_segment(point,b.pos,b.end) if source==Kind.FIELD else b.previous.lerp(b.pos,time)
			normal = (origin-point).normalized()
	# Protection permits at most one damage event per tick.
	var damage_pending := first<=1
	for strike_event in strikes:
		if damage_pending and strike_event.time>first+0.000001:
			_apply_contact(damage,source,normal,victim)
			damage_pending = false
		if health>0:
			if strike_event.source!=Source.SIDE: impacts.append(strike_event)
			strike_target(strike_event.point,strike_event.rapid,strike_event.amount,strike_event.source,strike_event.derived)
	strikes.clear()
	if damage_pending: _apply_contact(damage,source,normal,victim)
	if near and first>1 and protected_ticks==0 and armor>0 and health>0:
		near.grazed = true
		style.last_graze = style.now
		style.grazes += 1
		style.add("擦弹",65)
		style.effect.emit("graze",graze_pos,near.velocity.normalized())
		ship.refuel(3)
		power(2)
		mods.flight.dodge(false,graze_pos)
	if expired or (victim and victim.remaining<=0):
		# Stable compaction keeps tie resolution in emission order.
		var write := 0
		for b in active:
			if b.remaining<=0:
				round_retired.emit(b.id)
				recycled.append(b)
			else:
				if active[write]!=b: active[write] = b
				write += 1
		active.resize(write)
	if armor<=0 or health==0:
		finished = true
		cues.append("loss" if armor<=0 else "win")

func _apply_contact(damage: float, source: int, normal: Vector2, victim: Threat) -> void:
	contacting = victim
	var did_hit := hurt(damage,source,normal)
	contacting = null
	if not did_hit or not victim: return
	if source==Kind.FIELD:
		victim.touching = true
	elif source!=Kind.RUSH: victim.remaining = 0
