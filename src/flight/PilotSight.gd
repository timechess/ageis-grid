extends RefCounted

const Trait := preload("res://src/build/Modules.gd").Trait
const Goal := preload("res://src/build/Modules.gd").Goal
# An observation contains values only. Never retain a controller, a live
# projectile or a reference to the encounter in the pilot's memory.
const Sector := preload("res://src/combat/Sector.gd")
const Zone := preload("res://src/combat/ThreatZone.gd")
const ClockBoss := preload("res://src/enemies/bosses/LastHour.gd")
const Serpent := preload("res://src/enemies/bosses/SkyWyrm.gd")
const Kite := preload("res://src/enemies/bosses/SunKite.gd")
const Shape := Zone.Shape
const STRIDE := 6
const HORIZON := 7

class Contact:
	var key: int
	var kind: String
	var point: Vector2
	var speed: Vector2
	var face: Vector2
	var radius: float
	var hull := 1.0
	var weak := false
	var guarded := false
	var threat := 0
	var main := false
	var solid := false
	var marks := 0
	var arming := 0
	var path := PackedVector2Array()

	func at(seconds: float) -> Vector2:
		if path.is_empty(): return point+speed*seconds
		var t := clampf(seconds*60.0/STRIDE,0,path.size()-1)
		var a := floori(t)
		return path[a].lerp(path[mini(a+1,path.size()-1)],t-a)

	func predict(u: Sector.Unit,boss: Sector.Boss,span: Vector2) -> void:
		speed = (u.p-u.prev)*60.0
		if speed.length_squared()>2400.0*2400.0: speed = Vector2.ZERO
		if boss and u==boss.core and not boss.stun and not boss.transition:
			if not boss.position_at(boss.skill_tick+1).is_finite(): return
			path.append(point)
			for k in range(1,HORIZON+3):
				path.append(boss.position_at(boss.skill_tick+STRIDE*k))
		elif kind=="well":
			arming = maxi(0,Sector.MINE_ARM-u.age)
			radius = Sector.MINE_RADIUS
			# Sum the decaying drift at the same stride as the route samples.
			var drag := Sector.MINE_DRAG
			for k in HORIZON+3:
				path.append(point+u.v*((1.0-pow(drag,k*STRIDE))/(60.0*(1.0-drag))))
		elif kind in ["V","C"] and (u.ray>0 or (u.cd>0 and u.cd<=48 and not u.disruption)):
			var wait := 0 if u.ray else u.cd
			var duration := u.ray if u.ray else (34 if kind=="V" else 49)
			var drift := (u.lock if u.ray else u.face)*(1430.0 if kind=="V" else 1170.0)/60.0
			var edge := span*0.5-Vector2.ONE*(radius+35)
			for k in HORIZON+3:
				path.append((point+drift*clampi(STRIDE*k-wait,0,duration)).clamp(-edge,edge))
		elif kind in ["S","E","L","V"] and speed.length_squared()>1:
			var limit := maxi(0,u.cd-(116 if kind=="E" else (118 if kind=="L" else 54)))
			for k in HORIZON+3:
				path.append(point.move_toward(u.home,speed.length()*mini(k*STRIDE,limit)/60.0))

class Shot:
	var point: Vector2
	var speed: Vector2
	var radius: float
	var blockable := false
	# A reversible star has a fixed coast, halt, and return. Store no live projectile.
	var halt := Vector2.INF
	var catch_in := 0
	var catch_left := 0
	var path := PackedVector2Array()

	func trace(b: Sector.Threat, target: Vector2, motion: Vector2) -> void:
		speed = b.velocity
		if not b.seeking and b.pattern==Sector.Path.STRAIGHT: return
		var at := point
		var v := speed
		path.append(at)
		for n in range(1,HORIZON*STRIDE+1):
			if b.seeking:
				v = Sector.pursuit(v,target+motion*(n/60.0)-at,b.age+n)
			else:
				v = Sector.steered(b,b.age+n,v)
			at += v/60.0
			if n%STRIDE==0: path.append(at)

class Warning:
	var shape: int
	var a: Vector2
	var b: Vector2
	var width: float
	var reach: float
	var gap: float
	var urgency: float
	var radius: float
	var safe := Vector2.INF
	var active := false
	var onset := INF
	var end := INF
	var radial := 0.0
	var pivot := Vector2.ZERO
	var spin := 0.0
	var slide := Vector2.ZERO
	var flight := false
	var passage := false
	var crease := Vector2.ZERO
	var opening := 0.0
	var echo := PackedVector2Array()

var precise := false
var frame: int
var span: Vector2
var pos: Vector2
var velocity: Vector2
var heading: Vector2
var gun: Vector2
var yaw := 0.0
var fuel: float
var cool: float
var locked: bool
var shield: float
var armor: float
var charge: int
var shot_wait := 0
var rapid: bool
var pulse_left := 0
var reserved := 0.0
var peak_rate := 6.0
var full_heat := false
var mirror: bool
var intro: bool
var ships: Array[Contact] = []
var shots: Array[Shot] = []
var stars: Array[Shot] = []
var warnings: Array[Warning] = []
var gate := Vector2.INF
var tracks: Dictionary[int,Vector2] = {}
var goals := {}
var tricks := {}
var trail := false
var wrapped := false
var rammed := false
var last_impact := -999
var drifted := false
var hot := false
var recovering := false
var graze_window := false
var laser := false
var open_core := false
var follow_up := false
var pulse_barrage := false
var anneal := false
var organ := false
var organ_warm := false
var cooling := false
var first_after_lock := false
var recovered := false
var cooled_once := false
var heat_cycle := false
var trail_reward := false
var focus := 0
var urgent := false
var fuel_max := Sector.Pacts.TANK
var heat_max := Sector.Pacts.HEAT_CAPACITY
var shield_max := Sector.Pacts.SHIELD

func wants(goal: Goal) -> bool:
	return goals.has(goal)

func new_trick(key: String) -> bool:
	return wants(Goal.TRICK) and not tricks.has(key)

# Only the pilot's own fitted parts, visible meters and completed actions.
# Never hold a live module/controller reference past the observation.
func _equipment(d: Sector, ship: Sector.Model) -> void:
	fuel_max = ship.pacts.fuel
	heat_max = ship.pacts.heat
	shield_max = d.pacts.shield
	hot = ship.overloaded()
	full_heat = ship.full_heat()
	peak_rate = Sector.Pacts.BASE_HZ*d.pacts.fire_rate(false,1.0)
	# Record a witnessed hull impact. The response still has to wait for
	# the normal sight delay and the next input sample.
	if d.pacts.active(Sector.Pacts.RAM) and d.style.last_ram>=0:
		last_impact = frame-(d.style.now-d.style.last_ram)
	if not d.mods: return
	var effects: Variant = d.mods
	reserved = effects.flight.balance_due()+effects.flight.owed
	# Visible beam mode and the first round after a heat lock. A beam has no flight time.
	laser = frame<effects.guns.pierce_end or frame<effects.heat.beam_end or (frame<effects.heat.anneal_end and not rapid and not locked)
	# These launch-count effects aim themselves, even if the main shot misses.
	pulse_barrage = effects.r.has(99)
	follow_up = effects.r.has(126) or (effects.r.has(147) and d.pacts.active(Sector.Pacts.VOLLEY))
	anneal = effects.r.has(101)
	organ = effects.r.has(164) and d.pacts.active(Sector.Pacts.VOLLEY)
	organ_warm = effects.terminal.organ_warm
	cooling = effects.cooling
	first_after_lock = effects.growth.recovery_shot
	recovered = effects.r.gains.get(68,0)>0
	cooled_once = effects.r.gains.get(31,0)>0
	heat_cycle = effects.growth.needs_cooling or effects.growth.near_limit
	trail_reward = effects.capabilities.has(Trait.TRAIL_HIT)
	goals = effects.growth.opportunities()
	if goals.is_empty(): return
	graze_window = wants(Goal.HOT_GRAZE) and effects.growth.graze_heat() and effects.ready(130) and shield>=20
	tricks = effects.flight.actions.duplicate()
	trail = effects.lab.trail.live()
	wrapped = frame-effects.wrapped<=120
	rammed = frame-effects.after_impact<=180
	drifted = frame-effects.last_drift<=120
	recovering = wants(Goal.RECOVER) and effects.depleted
	focus = effects.same

func _estimate(previous: RefCounted,key: int,where: Vector2,limit: float) -> Vector2:
	tracks[key] = where
	if not previous or not previous.tracks.has(key) or previous.frame>=frame: return Vector2.ZERO
	var move: Vector2 = where-previous.tracks[key]
	if key==0 and not mirror:
		var period := Sector.Model.Tuning.flight_span(span)
		move -= (move/period).round()*period
	var speed: Vector2 = move*(60.0/(frame-previous.frame))
	# A jump or a new formation is not a fast-moving target.
	return speed if speed.length_squared()<limit*limit else Vector2.ZERO

func _line(a: Vector2,b: Vector2,width: float,urgency: float) -> Warning:
	var mark := Warning.new()
	mark.shape = Shape.RAIL
	mark.a = a
	mark.b = b
	mark.width = width
	mark.urgency = urgency
	warnings.append(mark)
	return mark

func _watch(u: Sector.Unit,previous: RefCounted,boss: Sector.Boss) -> void:
	var c := Contact.new()
	c.key = u.get_instance_id()
	c.kind = u.k
	c.point = u.p
	c.face = u.face
	c.radius = u.radius
	c.speed = _estimate(previous,c.key,c.point,2200.0)
	if precise: c.predict(u,boss,span)
	c.main = Sector.Stats.ROWS.has(c.kind)
	c.solid = u.solid
	# During a phase change only the marked attacks have contact.
	if boss and boss.transition and (u==boss.core or u.owner==boss.core):
		c.solid = false
	if precise and c.kind=="orb":
		c.solid = false
		# Leave room for one input interval before the beam fires.
		var reach := (Sector.BEAM_LOCK-u.age)*Sector.Model.MUZZLE_SPEED/60.0
		if reach>pos.distance_to(u.p)+130: c.threat = 1
	if not intro and (c.main or u.parent):
		c.hull = ceilf(10.0*u.hp/maxi(1,u.cap))*0.1
		c.marks = u.etch.stacks
	c.guarded = u.guard>0 or not u.vulnerable
	c.weak = u.exposed>0 or (c.kind=="scale" and u.weak)
	if c.weak and c.kind in Sector.BOSSES: open_core = true
	ships.append(c)
	# Match FleetArt.warning: yellow, red or no cue. In particular, a
	# tracking barrel before the warning reveals no countdown or endpoint.
	if intro or u.k in Sector.Wing.TYPES or u.disruption or not Sector.Stats.has_cycle(u.k): return
	if u.cd>54: return
	c.threat = 2 if u.cd<=21 else 1
	if c.kind in ["L","C","T","V","S","B"]:
		if precise and c.kind=="L" and u.cd>0:
			var ray := _line(u.p,u.p+u.face*Sector.BEAM_REACH,Sector.BEAM_RADIUS,0.72 if c.threat==2 else 0.24)
			ray.onset = u.cd/60.0
			return
		var barrel := u.p+u.face*u.radius
		var reach := 955.0 if c.kind in ["C","V"] else 3200.0
		var radius := 46.0 if c.kind in ["C","V"] else 21.0
		_line(barrel,barrel+u.face*reach,radius,0.72 if c.threat==2 else 0.24)

func _signal(z: Zone,boss: RefCounted) -> void:
	# Signals.draw omits delayed casts, including the second of a paired shot.
	if z.expired() or ((z.passage or not precise) and z.age<z.visible_from) or (z.tag=="solar" and not z.active()): return
	if z.spent or (z.plate and z.plate.spent) or (not z.active() and z.ramp()>=1.0): return
	var mark := Warning.new()
	mark.shape = z.shape
	mark.a = z.a
	mark.b = z.b
	mark.width = z.width
	mark.gap = z.breach
	mark.reach = z.reach
	mark.active = z.active()
	mark.passage = z.passage
	mark.urgency = floorf(z.ramp()*4.0)*0.25
	# The cockpit counts down to tenths. Read the drawn path and its
	# arrows on this snapshot, without polling the next live position.
	if precise or z.passage or z.shape in [Shape.RAIL,Shape.PRESS,Shape.DISK]:
		mark.onset = (z.windup-z.age)/60.0
		if not precise: mark.onset = roundf(mark.onset*10)*0.1
		mark.end = mark.onset+z.duration/60.0
		mark.flight = z.flight
		if z.spin or z.slide!=Vector2.ZERO:
			mark.pivot = z.pivot
			mark.spin = z.spin*60.0
			mark.slide = z.slide*60.0
			if z.tag=="fold":
				# Travel arcs show the crease and which side of each wing
				# is closing. The two wings have the same final axis.
				var arc := z.spin*(z.duration-1-maxi(z.age-z.windup,0))
				mark.crease = z.pivot.direction_to(z.b).rotated(arc)
				mark.opening = absf(arc)
		elif boss is ClockBoss:
			mark.pivot = boss.core.p
			if z.tag=="dial": mark.spin = boss.sweep_dir*boss.sweep*60.0/z.duration
			elif z.tag=="second": mark.spin = boss.hand_sign*ClockBoss.CATCH_ARC*60.0/(z.duration-1)
		elif z.tag=="fire_gate" and boss is Serpent:
			mark.slide = boss.sweep_axis*(120.0*boss.gate_edge/(z.duration-1))
	if z.shape==Shape.RIPPLE:
		mark.radius = z.radius()
		if precise: mark.radial = (z.reach-140)*60.0/maxi(z.duration,1)*(-1 if z.inward else 1)
	if z.shape in [Shape.LANE,Shape.SHELTERS,Shape.BAND,Shape.SHUTTER]:
		# This is the same destination as the on-screen shelter arrow.
		mark.safe = z.refuge(pos,span*0.5,Sector.HIT_RADIUS)
	warnings.append(mark)

func _echo(clock: ClockBoss) -> void:
	if clock.action!="echo" or clock.ghost_spent or clock.echo.is_empty() or clock.stun or clock.transition: return
	var age := clock.skill_tick-clock.windup
	if age>=ClockBoss.ECHO_FRAMES or age< -STRIDE*HORIZON: return
	var mark := Warning.new()
	mark.shape = Shape.DISK
	mark.width = ClockBoss.ECHO_RADIUS
	mark.onset = -age/60.0
	mark.end = (ClockBoss.ECHO_FRAMES-age)/60.0
	mark.active = clock.ghost_active
	for k in range(0,STRIDE*HORIZON+1,STRIDE>>1):
		mark.echo.append(clock.echo_pose(clampi(age+k,0,ClockBoss.ECHO_FRAMES-1)).origin)
	warnings.append(mark)

func sample(d: Sector,s: Sector.Model,step: int,previous: RefCounted,enhanced := false) -> void:
	precise = enhanced
	frame = step
	span = d.arena_size
	mirror = d.mirror
	intro = d.intro>0
	pos = s.pos
	velocity = _estimate(previous,0,pos,2400.0)
	heading = s.heading
	if previous and previous.frame<frame:
		yaw = previous.heading.angle_to(heading)*60.0/(frame-previous.frame)
	if precise:
		velocity = s.vel
		yaw = s.yaw
		shot_wait = maxi(0,s.fire_cd-1)
	gun = s.gun
	fuel = roundf(s.fuel)
	cool = roundf(s.energy)
	locked = s.locked
	shield = roundf(d.shield)
	armor = roundf(d.armor)
	charge = floori(d.charge)
	rapid = d.pulse>0
	pulse_left = d.pulse
	if not intro: _equipment(d,s)
	for u in d.units:
		if u.hp>0 and d.inside_arena(u.p,u.radius): _watch(u,previous,d.boss)
	if intro: return
	for b in d.active:
		if b.remaining<=0: continue
		if b.kind==Sector.Kind.FIELD:
			var ray := _line(b.pos,b.end,b.radius,1.0)
			if precise:
				ray.onset = 0.0 if not b.touching else INF
				ray.end = b.remaining/60.0
			continue
		if not d.inside_arena(b.pos,b.radius): continue
		var shot := Shot.new()
		shot.point = b.pos
		if precise: shot.trace(b,pos,velocity)
		else: shot.speed = _estimate(previous,-b.id,b.pos,3600.0)
		if precise and b.pattern==Sector.Path.HOUR and d.boss is ClockBoss and d.boss.can_reverse():
			shot.catch_in = ClockBoss.CATCH_START-b.age
			shot.catch_left = shot.catch_in+ClockBoss.CATCH_SPAN
			if shot.catch_in<=HORIZON*STRIDE and shot.catch_left>0:
				shot.halt = b.pos+b.velocity*(maxi(0,shot.catch_in-1)/60.0)
				stars.append(shot)
		shot.radius = b.radius
		shot.blockable = b.trail_blockable
		shots.append(shot)
	for z in d.zones: _signal(z,d.boss)
	if precise and d.boss is ClockBoss: _echo(d.boss)
	# The gold gate and dive corridor are drawn separately by Signals.sun.
	if d.boss is Kite and not d.boss.transition and not d.boss.stun:
		var ray := d.boss as Kite
		if ray.gate_ticks>0: gate = ray.gate
		if ray.action=="dive" and ray.skill_tick<ray.windup:
			_line(ray.start_pos,ray.finish,ray.radius,0.75)
