extends RefCounted

const STUN_HINT := "失衡   ·   全力进攻  %.1f s"

# Shared combat clock. Subclasses own navigation, casts, counterplay and parts.
# No reference back to the sector is retained on a boss, unit or warning.
const Parts := preload("res://src/enemies/BossParts.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Model := Duel.Model
const Zone := preload("res://src/combat/ThreatZone.gd")
const X := Vector2.RIGHT
const Z := Vector2.ZERO
const PHASE_DAMAGE := 2.0
var regalia := preload("Crown.gd").new()
var core: Unit
var part_basis := 0
var sockets := 0
var part_hits := {}
var part_total := 0
var part_lethal := false
var remote_break := false
var phase := 1
var deflect := 0
var deflect_at := X
var issued := 0
var thresholds: Array[float] = []
var titles: Array[String] = []
var color := Color.WHITE
var call := ""
var advice := ""
var action := ""
var skill_tick := 0
var windup := 0
var length := 0
var recovery := 0
var sequence := 0
var transition := 0
var exit_window := 0
var phase_field: Zone
var phase_call := ""
var phase_hint := ""
var stun := 0
var turn := 1
var last := {}
var stats := {}
var focus := Vector2.ZERO
var drift := Vector2.ZERO
var facing := X
var range_to_ship := 0.0
var still := 0
var orbit_bias := 0.0
var wrap_memory := 0
var travel := Vector2.ZERO
var arena: Vector2
var radius := 0.0
var time := 0
var trail: Array[Vector2] = []
var breaks := 0
var release := 0
var release_cue := "cast"
var open := 0.0
var opening_speed := 0.13
var orientation := 0.0
var focus_point := Vector2.ZERO

func start(d: Variant, body: Unit) -> void:
	core = body
	part_basis = d.voyage.part_basis if d.voyage and d.voyage.cooperative else core.cap
	regalia.enabled = d.voyage!=null and d.voyage.enhanced
	if regalia.enabled: regalia.next = d.voyage.interval(regalia.next)
	core.cd = 999
	radius = body.radius
	arena = d.half_size
	configure(d)
	core.seen_hp = core.cap
	core.face = Vector2.LEFT
	orientation = PI

func configure(_d: Variant) -> void:
	pass

func next_skill(_d: Variant) -> void:
	pass

func execute(_d: Variant, _ship: Model) -> void:
	pass

func observe(_d: Variant, _ship: Model) -> void:
	pass

func check_counter(_d: Variant, _ship: Model) -> void:
	pass

func collide(_d: Variant, _ship: Model, _start := _ship.pos) -> void:
	pass

func part(_d: Variant, _u: Unit, _ship: Model) -> void:
	pass

func destroyed(_d: Variant, _u: Unit) -> void:
	pass

func cleanup(d: Variant) -> void:
	for u: Unit in d.units:
		if u.owner==core: u.hp = 0

func title() -> String:
	return titles[phase-1]

func hint() -> String:
	if transition>0: return phase_hint if field_live() else title()
	if stun>0: return STUN_HINT
	return advice

func inside(p: Vector2, inset := 140.0) -> Vector2:
	var edge := (arena-Vector2.ONE*inset).max(Vector2.ONE*10)
	return p.clamp(-edge,edge)

func predict(seconds: float) -> Vector2:
	return inside(focus+drift.limit_length(880)*seconds,85)

# Positive angles turn clockwise in screen coordinates. A little under a
# second of consistent lateral flight is persuasive, a single flick isn't.
func orbit_sign() -> int:
	return int(signf(orbit_bias)) if absf(orbit_bias)>=0.46 else 0

func axis(a: Vector2,b: Vector2) -> Vector2:
	return a.direction_to(b) if a.distance_squared_to(b)>0.01 else X

func turn_to(direction: Vector2, speed := 0.085) -> void:
	orientation = rotate_toward(orientation,direction.angle(),speed)
	core.face = Vector2.from_angle(orientation)

# An already committed manoeuvre has a fixed path. Returning infinity
# means this flight still steers in response to its target.
func position_at(_cast_tick: int) -> Vector2:
	return Vector2.INF

func slide(goal: Vector2, speed: float, acceleration := 1300.0) -> void:
	var delta := goal-core.p
	var wish := delta.limit_length(speed/4)*4.0
	travel = travel.move_toward(wish,acceleration/60.0)
	core.p = inside(core.p+travel/60.0,radius+15)

func choose(scores: Dictionary) -> String:
	# Prefer a counter to the pilot's last manoeuvre, but age out repeats.
	# Decisions are deterministic with the same inputs and formation.
	var best := -INF
	var selected := ""
	for move: String in scores:
		var ago := sequence-int(last.get(move,-1))
		var weight := float(scores[move])+minf(5,ago)*0.6
		if ago<=1 and last.has(move): weight -= 15
		if ago>=4: weight += 6
		if weight>best:
			best = weight
			selected = move
	return selected

# An empty contact leaves the release to the move's own individual strikes.
func cast(key: String, name_: String, counter: String, warning: int, total: int, contact := "cast") -> void:
	release_cue = contact
	call = name_
	advice = counter
	action = key
	length = total
	windup = warning
	skill_tick = 0
	last[key] = sequence
	sequence += 1
	sockets = 0
	stats[key] = int(stats.get(key,0))+1
	turn = -turn

func signal_fx(d: Variant, key: String, p: Vector2, dir := X) -> void:
	d.style.effect.emit(key,p,dir)

func sever_part(d: Variant, u: Unit, dir: Vector2, stun_ticks := 0) -> void:
	# A break and an interruption share a voice. Keep the fragments, but
	# let the interruption (or the death of the core) own the contact.
	if stun_ticks>0 or core.hp<=0:
		d.style.visual.emit("sever",u.p,dir)
		if stun_ticks>0: interrupt(d,stun_ticks,u.p)
	else:
		signal_fx(d,"sever",u.p,dir)

func sever_feedback(d: Variant, u: Unit, dir: Vector2, portion: float, stun_ticks: int) -> void:
	# Price the hit before exposure. Award a break on the outgoing shell
	# before feedback can change phase and clear its marks and counters.
	if d.voyage and d.voyage.cooperative:
		# Recoil has already been awarded once by the captain.
		sever_part(d,u,dir,stun_ticks)
		return
	var amount: int = d.adjusted(core,ceili(part_basis*portion))
	if stun_ticks>0 and phase<=thresholds.size():
		sever_part(d,u,dir,stun_ticks)
		receive(d,core,amount)
	else:
		# Lethal feedback on the final shell still owns the kill.
		receive(d,core,amount)
		sever_part(d,u,dir,stun_ticks)

const Stats := preload("res://src/enemies/EnemyStats.gd")
func summon(d: Variant, key: String, p: Vector2, portion := 0.0) -> Unit:
	var slot := Parts.socket(core.k,key,sequence,sockets) if d.voyage and d.voyage.cooperative else -1
	var hp := Parts.capacity(part_basis,key,slot) if slot>=0 else maxi(12,roundi(part_basis*(portion if portion else Stats.PART_SHARE[key])))
	var u: Unit = d.make(key,p,hp)
	u.part_slot = slot
	sockets += 1
	u.owner = core
	u.attack = d.attack(core)
	u.solid = false
	return u

func fan(d: Variant, p: Vector2, dir: Vector2, n: int, spacing: float, speed: float, curve := 0.0) -> void:
	for i in n:
		var angle := (i-(n-1)*0.5)*spacing
		var v := dir.rotated(angle)
		d.round_at(p,v,speed,d.Path.ARC if curve!=0 else d.Path.STRAIGHT,curve)

func interrupt(d: Variant, duration: int, at: Vector2) -> void:
	if stun>0 or transition>0 or core.hp<=0: return
	if d.mods and not remote_break:
		d.mods.growth.decode(core)
		if not d.secondary_break: d.mods.flight.break_skill()
	regalia.cancel()
	stun = duration
	deflect = 0
	# Successful interventions buy room for riskier glass-cannon loadouts.
	if not remote_break:
		d.shield = minf(d.pacts.shield,d.shield+0.22*d.pacts.shield)
		if d.voyage and d.armor>0 and d.voyage.mode!=d.Voyage.Mode.RUSH:
			d.armor = minf(d.pacts.armor,d.armor+minf(18,(d.pacts.armor-d.armor)*0.14))
		d.protected_ticks = maxi(18,d.protected_ticks)
		d.style.add("击破架势",160)
		d.power(8)
	breaks += 1
	skill_tick = length
	recovery = 0
	travel = Z
	core.exposed = maxi(core.exposed,duration)
	# A stagger cancels this boss's attack, not the independently
	# telegraphed hazards of escorts that are still fighting.
	for i in range(d.zones.size()-1,-1,-1):
		var owner := d.zones[i].owner as Unit
		if not owner or owner==core or owner.owner==core: d.zones.remove_at(i)
	signal_fx(d,"stagger",at,core.face)
	cleanup(d)

func field_live() -> bool:
	return transition>0 and phase_field!=null and not phase_field.expired() and phase_field.age<phase_field.windup+phase_field.duration

func phase_attack(_d: Variant, _pilot: Vector2) -> void:
	pass

func phase_step(_d: Variant, _ship: Model, _frame: int) -> void:
	pass

# Notes between damaging strokes belong to the same timeline in flight and
# in the spectator buffer. No extra network events or timers are needed.
func phase_cues(frame: int, play: Callable) -> void:
	if frame==1: play.call("rise_"+core.k,core.p)

# Use the recorded phrase, including its rounding to whole physics steps.
func beat(index: float) -> int:
	return roundi(Stats.pickup(core.k,phase)*index/(4.0 if phase==2 else 6.0))

func phase_rail(d: Variant, tag: String, a: Vector2, b: Vector2, width: float, on: int, live: int, notice: int, sound := "") -> Zone:
	var z: Zone = d.zone(tag,core,Zone.Shape.RAIL,a,b,width,on,live)
	z.visible_from = maxi(0,on-notice)
	z.hurt_scale = PHASE_DAMAGE
	z.passage = true
	z.rail_cue = sound
	return z

# The HUD follows the next visible contact. The music always follows the
# final downbeat, even during a sequence with multiple earlier hits.
func next_warning(zones: Array) -> Zone:
	var next := phase_field
	for z: Zone in zones:
		if not z.passage or z.tag=="piston" or z.age<z.visible_from or z.age>=z.windup+z.duration: continue
		if z.windup-z.age<next.windup-next.age: next = z
	return next

# A full chord or a set of mirror facets can strike on the very same tick.
# Never show a green readout just because the first of these lines is clear.
func clear_of(warning: Zone, zones: Array, p: Vector2) -> bool:
	if warning.carried: return true
	if not warning.clear_course(p,Duel.HIT_RADIUS): return false
	for z: Zone in zones:
		if z==warning or not z.passage or z.windup-z.age!=warning.windup-warning.age: continue
		if z.age>=z.visible_from and not z.clear_course(p,Duel.HIT_RADIUS): return false
	return true

func transition_ticks() -> int:
	return Stats.pickup(core.k,phase)+Stats.recovery(core.k)

func forecast(d: Variant, label: String, message: String, shape: int, a: Vector2, b: Vector2, reach: float) -> void:
	phase_call = label
	phase_hint = message
	phase_field = d.zone("phase_"+core.k,core,shape,a,b,0.0,Stats.pickup(core.k,phase),7)
	phase_field.reach = reach
	phase_field.hurt_scale = PHASE_DAMAGE
	phase_field.passage = true
	phase_field.rail_cue = "climax_"+core.k
	phase_field.voice_at = Z

func change_phase(d: Variant) -> void:
	regalia.cancel()
	phase += 1
	last.clear()
	stun = 0
	deflect = 0
	transition = transition_ticks()
	action = ""
	call = title()
	sequence = 0
	skill_tick = 0
	length = 0
	recovery = 0
	travel = Z
	core.exposed = 0
	core.guard = transition
	# Marks on the old shell do not ride the invulnerable transition.
	# Earned faction layers, ammunition and ship-side charges are untouched.
	core.etch = Unit.Pacts.Etching.new()
	core.scorch = Unit.HeatLoad.new()
	if d.mods: d.mods.shed_marks(core)
	d.zones.clear()
	d.active.clear()
	cleanup(d)
	phase_field = null
	# The incoming phrase owns its warnings and the final contact.
	if d.voyage: phase_attack(d,d.craft.pos if d.craft else focus)
	signal_fx(d,"phase",core.p,core.face)

func observe_ship(ship: Model) -> void:
	# An eight-frame sensor cadence, bounded lead and inertial filtering.
	# Explicitly discard pre-wrap velocity samples when the ship changes sides.
	wrap_memory = maxi(0,wrap_memory-1)
	if time==1 or time%8==0:
		var reset := time==1 or focus.distance_to(ship.pos)>620
		if reset:
			if time>1: wrap_memory = 246
			orbit_bias = 0
		focus = ship.pos
		drift = ship.vel if reset else drift.lerp(ship.vel,0.56)
		facing = ship.heading
		var lateral := core.p.direction_to(focus).cross(drift)
		orbit_bias = lerpf(orbit_bias,clampf(lateral/465.0,-1,1),0.17)
	still = mini(300,still+1) if drift.length()<225 else maxi(0,still-3)
	range_to_ship = focus.distance_to(core.p)

func step(d: Variant, ship: Model) -> void:
	arena = d.half_size
	time += 1
	exit_window = maxi(0,exit_window-1)
	deflect = maxi(0,deflect-1)
	if core.flash<3: core.seen_hp = maxi(core.hp,core.seen_hp-ceili(core.cap*0.003))
	observe_ship(ship)
	if time%2==0:
		trail.push_front(core.p)
		if trail.size()>32: trail.pop_back()
	release = maxi(0,release-1)
	observe(d,ship)
	if phase<=thresholds.size() and core.hp<=core.cap*thresholds[phase-1]:
		change_phase(d)
	if transition>0:
		if phase_field:
			var frame := transition_ticks()+1-transition
			# Shared shells can change between steps, before cues are reset.
			phase_cues(frame,d.cue_at)
			phase_step(d,ship,frame)
			if frame==phase_field.windup:
				d.style.visual.emit("downbeat",phase_field.voice_position(),core.face)
		transition -= 1
		if transition==0 and phase_field:
			# A hull may be passing through a pilot as it becomes solid.
			# Allow a short exit without extending immunity to other attacks.
			for u: Unit in d.units:
				if (u==core or u.owner==core) and u.hp>0 and u.solid and u.p.distance_to(ship.pos)<u.radius+Duel.HIT_RADIUS+30:
					exit_window = 24
					break
			for i in range(d.zones.size()-1,-1,-1):
				if d.zones[i].passage: d.zones.remove_at(i)
			phase_field = null
		open = lerpf(open,1.0,0.10)
		return
	if stun>0:
		stun -= 1
		open = lerpf(open,1.0,0.18)
		return
	if skill_tick>=length:
		if recovery>0:
			recovery -= 1
			open = lerpf(open,0.0,opening_speed)
			check_counter(d,ship)
			regalia.step(d,self,ship)
			return
		next_skill(d)
		recovery = d.voyage.interval(length)-length if d.voyage else 0
		d.cue_at("invoke",core.p)
	skill_tick += 1
	open = lerpf(open,1.0 if skill_tick<=windup else 0.0,opening_speed)
	if skill_tick==windup:
		issued += 1
		release = 14
		if not release_cue.is_empty(): d.cue_at(release_cue,core.p)
	execute(d,ship)
	regalia.step(d,self,ship)

func resistance(u: Unit, kind: int, side: Vector2, derived: bool) -> float:
	if transition>0 or time==0: return 0
	if u!=core or core.exposed>0 or stun: return 1.0
	# Repeated slams from one side meet the same reinforced plate. A second
	# approach from behind, or a successful interruption, bypasses it.
	var factor := 0.48 if sequence==1 and skill_tick<windup else 1.0
	if kind==Duel.Source.IMPACT and not derived:
		if deflect>0 and side.dot(deflect_at)>0.24: factor *= 0.75
		deflect_at = side
		deflect = 40
	return factor

func clear_hits() -> void:
	part_hits.clear()
	part_total = 0
	part_lethal = false

# Queue only effective contact. Destruction and its consequences wait for
# the same authoritative receipt on every lane, including the sender.
func queue_hit(u: Unit, amount: int, derived: bool) -> int:
	var row: Array = part_hits.get(u.part_slot,[0,0,false])
	var accepted := mini(amount,u.hp-row[0])
	if accepted<=0: return 0
	row[0] += accepted
	row[2] = derived
	part_hits[u.part_slot] = row
	part_total += accepted
	if row[0]>=u.hp: part_lethal = true
	return accepted

func receive(d: Variant, u: Unit, amount: int) -> void:
	if u.hp<=0 or amount<=0 or transition>0: return
	if u.part_slot>=0:
		queue_hit(u,amount,d.secondary_break)
		return
	if u==core and d.voyage and d.voyage.cooperative:
		# Includes reflected damage, destruction of parts and deferred clock
		# damage. Only the room can break a shell or finish this boss.
		d.shared_damage = mini(u.hp,d.shared_damage+amount)
		return
	# Phase bars are separate shells. A ram, stacked burn or a single high
	# damage volley may crack one shell, but cannot erase the next pattern.
	if u==core and phase<=thresholds.size():
		var floor_hp := floori(core.cap*thresholds[phase-1])
		if u.hp-amount<=floor_hp:
			d.ledger.damage(u.hp-floor_hp,d.voyage!=null and d.voyage.endless>0)
			u.hp = floor_hp
			change_phase(d)
			return
	d.ledger.damage(mini(u.hp,amount),d.voyage!=null and d.voyage.endless>0)
	u.hp -= amount
	if u.hp<=0: d.kill(u)
