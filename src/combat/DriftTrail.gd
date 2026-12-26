extends Node2D

const DuelUnit := preload("res://src/enemies/FleetUnit.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const Duel := preload("Duel.gd")
const LIFE := 132
const Rules := preload("TrailRules.gd")
const MAX_SEGMENTS := 3
const GROUP_SIZE := 10
const PERFECT_POWER := 1.55
const FADE_TICKS := 12

# All particles emitted by one drift share a single durability pool.
class Segment:
	var id: int
	var durability := Rules.DURABILITY
	var fade := -1
	var power := 1.0
	var width := 1.0
	var perfect := false
	var jet := false
	var residual := 0.0
	var drifted := false
	var target: DuelUnit
	var track := 0
	var allowance := -1

class Cloud:
	var center: Vector2
	var previous: Vector2
	var velocity: Vector2
	var age := 0
	var radius := 30.0
	var phase: float
	var segment: Segment
	var through := false

var primed: Array[Cloud] = []
var prior_count := 0
var clouds: Array[Cloud] = []
var segments: Array[Segment] = []
var contact_segment: Segment
var sweep_min := Vector2.ZERO
var sweep_max := Vector2.ZERO
var group_bounds := PackedVector4Array() # min x/y, max x/y of each run
var indexed_size := 0
var last_drift := -1
var flame_ticks := 0
var flame := false
var life := LIFE
var durability := Rules.DURABILITY
var cooldown := 0
var hits := 0
var blocks := 0
const FLASH_TICKS := 10
var flashes: Array[Vector2] = []
var ages: Array[int] = []

func clear() -> void:
	prior_count = 0
	primed.clear()
	clouds.clear()
	segments.clear()
	last_drift = -1
	flame_ticks = 0
	contact_segment = null
	cooldown = 0
	hits = 0
	blocks = 0
	flashes.clear()
	ages.clear()
	queue_redraw()

func live() -> bool:
	for c in clouds:
		if c.segment.fade<0: return true
	return false

func rebase(delta: Vector2) -> void:
	for c in primed: c.center -= delta
	for c in clouds: c.center -= delta
	for i in flashes.size(): flashes[i] -= delta

# Guidance bends actual exhaust. It cannot replenish, spawn or teleport
# a cloud, and never converts a boost-only segment into a drift.
func guide_to(victim: DuelUnit, duration: int) -> bool:
	var guided := false
	for seg in segments:
		if seg.fade>=0 or seg.allowance==0: continue
		if seg.target==victim and seg.track>0: continue
		for c in clouds:
			if c.segment!=seg or c.through: continue
			if seg.allowance<0: seg.allowance = duration
			seg.target = victim
			seg.track = seg.allowance
			guided = true
			break
	return guided

func _sample_cloud(ship: Model, tick: int) -> Cloud:
	var c := Cloud.new()
	# Freeze the plume direction at emission. Later turns only affect new clouds.
	c.center = ship.pos-ship.heading*30+ship.exhaust_dir*12
	c.previous = c.center
	c.velocity = ship.exhaust_dir*clampf(360+ship.vel.length()*0.22,420,740)
	if flame: c.velocity = ship.exhaust_dir*Rules.JET_SPEED
	c.phase = tick*0.37
	return c

func advance(ship: Model, duel: Duel, tick: int) -> void:
	cooldown = maxi(0,cooldown-1)
	if not flashes.is_empty():
		for i in ages.size(): ages[i] += 1
		while not ages.is_empty() and ages[0]>=FLASH_TICKS:
			ages.pop_front()
			flashes.pop_front()
		queue_redraw()
	var p := ship.pacts
	flame = p.active(Model.Pacts.FLAME)
	life = p.life
	durability = p.durability
	var ignition := p.advanced(Model.Pacts.FLAME)
	var fresh := ship.boosted if ignition else (ship.drift_ready and last_drift!=ship.drift_count)
	var drift := ship.drift_count!=prior_count
	prior_count = ship.drift_count
	if ignition and drift: fresh = true
	if ignition and fresh: flame_ticks = 40 if drift else 24
	var emitting := flame_ticks>0 if ignition else ship.drift_ready
	flame_ticks = maxi(0,flame_ticks-1)
	# Only the wing ribbon remembers the bend. It has no hitbox until
	# release, and shares one segment and durability pool with the live trail.
	if not flame and ship.drift_windup>0:
		if ship.drift_windup==Model.DRIFT_WINDUP: primed.clear()
		primed.append(_sample_cloud(ship,tick))
	elif not drift or flame:
		primed.clear()
	if clouds.is_empty() and not emitting: return
	if fresh:
		last_drift = tick if ignition else ship.drift_count
		var segment := Segment.new()
		segment.id = last_drift
		segment.perfect = drift and ship.perfect_turn
		segment.drifted = drift
		segment.jet = flame
		if flame and duel.mods: duel.mods.accent("comet_ignite")
		if flame and p.ember_rank>0: segment.residual = 1.50 if p.ember_rank==2 else 0.75
		segment.durability = durability
		if drift and flame:
			segment.power = PERFECT_POWER if ship.perfect_turn else 1.25
			if segment.perfect and duel.mods and duel.mods.terminal.is_forecast: segment.power *= 1.5
			segment.width = 1.28 if ship.perfect_turn else 1.0
		segments.append(segment)
		for c in primed:
			c.segment = segment
			if duel.arena_size==Vector2.ZERO or duel.inside_arena(c.center,c.radius): clouds.append(c)
		primed.clear()
		if segments.size()>MAX_SEGMENTS:
			segments[segments.size()-MAX_SEGMENTS-1].fade = FADE_TICKS
	for segment in segments:
		if segment.fade>0: segment.fade -= 1
		if segment.track>0 and (segment.target.hp<=0 or segment.target.guard>0):
			segment.target = null
			segment.track = 0
	var kept := 0
	for c in clouds:
		c.age += 1
		if c.segment.track>0 and not c.through:
			var delta := c.segment.target.p-c.center
			# Once through the target, coast down the original tangent. A single
			# guiding pulse cannot trap an entire plume in a damaging orbit.
			if delta.length_squared()<=pow(c.segment.target.radius+10,2):
				c.through = true
			else:
				var a := rotate_toward(c.velocity.angle(),delta.angle(),0.121)
				c.velocity = Vector2.from_angle(a)*(940 if flame else 780)
		elif not flame: c.velocity *= exp(-2.4*Model.DT)
		c.previous = c.center
		c.center += c.velocity*Model.DT
		# Diffusion adds variance linearly with elapsed time.
		c.radius = c.segment.width*sqrt(900.0+(9700.0 if flame else 4600.0)*c.age*Model.DT)
		# Like a projectile, keep only the part still visible on its original side.
		if c.segment.fade==0 or (not flame and c.age>=life) or (duel.arena_size!=Vector2.ZERO and not duel.inside_arena(c.center,c.radius)): continue
		clouds[kept] = c
		kept += 1
	clouds.resize(kept)
	for segment in segments:
		if segment.allowance>0: segment.allowance -= 1
		if segment.track>0: segment.track = segment.allowance
	if emitting and not segments.is_empty() and segments.back().id==last_drift:
		var c := _sample_cloud(ship,tick)
		c.segment = segments.back()
		c.radius *= c.segment.width
		if duel.arena_size==Vector2.ZERO or duel.inside_arena(c.center,c.radius): clouds.append(c)
	while not segments.is_empty():
		if not clouds.is_empty() and segments[0]==clouds[0].segment: break
		if emitting and segments[0].id==last_drift: break
		segments.pop_front()
	queue_redraw()

func displace(center: Vector2, radius: float, phase_age: int, duration := 68) -> void:
	# A phase shock front only pushes the exhaust it actually touches.
	# Keep the rest of each trail live, including durability and ownership.
	var step := 520.0/duration
	var r := radius+phase_age*step
	for c in clouds:
		var diff := c.center-center
		var distance := diff.length()
		if distance>r or (phase_age>1 and c.previous.distance_to(center)<r-step): continue
		var axis := diff/distance if distance>0.01 else Vector2.from_angle(c.phase)
		c.through = true
		c.velocity = axis*900+axis.orthogonal()*c.velocity.dot(axis.orthogonal())*0.35

func covered(center: Vector2, radius: float) -> Array[Cloud]:
	var found: Array[Cloud] = []
	for c in clouds:
		if c.segment.fade>=0 or (not found.is_empty() and found.back().segment==c.segment): continue
		if c.center.distance_squared_to(center)<=pow(c.radius+radius,2):
			found.append(c)
			if not flame: break
	if found.size()<2: return found
	found.sort_custom(func(a: Cloud,b: Cloud) -> bool: return a.segment.power>b.segment.power)
	return found

func stacked(found: Array[Cloud]) -> float:
	var total := 0.0
	for i in found.size(): total += found[i].segment.power*[1.0,0.3,0.12][i]
	return total

# Build once after displacement and trail damage. Interceptions can only
# remove clouds from this envelope until the next simulation step.
func blocker(shots: int) -> Callable:
	contact_segment = null
	if clouds.is_empty(): return Callable()
	if shots<4 or clouds.size()<3: return first_contact
	# Adjacent samples form a tight run even when the ship has turned back
	# or started a second trail on the other side of the arena.
	indexed_size = clouds.size()
	var groups := ceili(float(indexed_size)/GROUP_SIZE)
	if groups!=group_bounds.size(): group_bounds.resize(groups)
	sweep_min = Vector2.INF
	sweep_max = -Vector2.INF
	for j in groups:
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for i in range(j*GROUP_SIZE,mini(indexed_size,(j+1)*GROUP_SIZE)):
			var cloud := clouds[i]
			if cloud.segment.fade>=0 or cloud.segment.durability<=0: continue
			var reach := Vector2.ONE*(cloud.radius+0.01)
			lo = lo.min(cloud.center.min(cloud.previous)-reach)
			hi = hi.max(cloud.center.max(cloud.previous)+reach)
		group_bounds[j] = Vector4(lo.x,lo.y,hi.x,hi.y)
		sweep_min = sweep_min.min(lo)
		sweep_max = sweep_max.max(hi)
	if not sweep_min.is_finite(): return Callable()
	return _swept_contact

func _swept_contact(b: Duel.Threat) -> float:
	contact_segment = null
	var reach := Vector2.ONE*b.radius
	var lo := b.pos.min(b.previous)-reach
	var hi := b.pos.max(b.previous)+reach
	if lo.x>sweep_max.x or hi.x<sweep_min.x or lo.y>sweep_max.y or hi.y<sweep_min.y: return INF
	# A previous interception in this step may have erased a whole segment.
	if indexed_size!=clouds.size() or indexed_size<=GROUP_SIZE: return first_contact(b)
	var earliest := INF
	for j in group_bounds.size():
		var box := group_bounds[j]
		if lo.x>box.z or hi.x<box.x or lo.y>box.w or hi.y<box.y: continue
		earliest = _contact_range(b,j*GROUP_SIZE,mini(indexed_size,(j+1)*GROUP_SIZE),earliest)
		if earliest==0.0: break
	return earliest

func first_contact(b: Duel.Threat) -> float:
	contact_segment = null
	return _contact_range(b,0,clouds.size(),INF)

func _contact_range(b: Duel.Threat, begin: int, end: int, earliest: float) -> float:
	var step := b.pos-b.previous
	for i in range(begin,end):
		var c := clouds[i]
		if c.segment.fade>=0 or c.segment.durability<=0: continue
		var radius := c.radius+b.radius
		var time := INF
		if c.age==0:
			if c.center.distance_squared_to(b.pos)<=radius*radius: time = 1.0
		else:
			var relative := step-(c.center-c.previous)
			var separation := b.previous-c.previous
			if absf(separation.x)>absf(relative.x)+radius or absf(separation.y)>absf(relative.y)+radius: continue
			time = Duel.contact(separation,relative,radius)
		if time<earliest:
			earliest = time
			contact_segment = c.segment
			if earliest==0.0: break
	return earliest

func _spend(segment: Segment, cost: int) -> void:
	# A depleted Everflame segment keeps its original lifetime, hits and
	# direction. It can no longer intercept, including later in this tick.
	if segment.durability<=0: return
	segment.durability = maxi(0,segment.durability-cost)
	if segment.durability==0:
		if segment.residual>0:
			segment.power *= segment.residual
		else:
			segments.erase(segment)
			clouds = clouds.filter(func(c: Cloud) -> bool: return c.segment!=segment)
	queue_redraw()

func on_block(point: Vector2, cost: int) -> void:
	# Duel emits synchronously only when the trail beat shield contact.
	_spend(contact_segment,cost)
	contact_segment = null
	blocks += 1
	flashes.append(point)
	ages.append(0)
	queue_redraw()

func touching(center: Vector2, radius: float) -> Cloud:
	for c in clouds:
		if c.segment.fade>=0: continue
		if c.center.distance_squared_to(center)<=pow(c.radius+radius,2): return c
	return null

func on_damage(c: Cloud) -> void:
	_spend(c.segment,Rules.DAMAGE_COST)
	hits += 1

func damage(d: Duel) -> void:
	if cooldown>0 or d.health<=0: return
	var found := covered(d.sentry,Duel.BODY)
	if found.is_empty(): return
	var c := found[0]
	# The duel queues trail hits at t=0 behind any rounds already touching.
	var remaining := d.health
	for strike in d.strikes:
		if strike.time>0: break
		remaining -= roundi(strike.amount)
		if remaining<=0: return
	var normal := d.sentry.direction_to(c.center)
	d.queue_strike(0.0,d.sentry+normal*Duel.BODY,normal,true,d.pacts.trail*stacked(found),Duel.Source.TRAIL)
	if d.ignition(d.scorch,d.sentry,normal):
		d.queue_strike(0.0,d.sentry,normal,true,d.pacts.trail*Rules.NOVA,Duel.Source.TRAIL,true)
	for cloud in found: on_damage(cloud)
	cooldown = Rules.HIT_INTERVAL
