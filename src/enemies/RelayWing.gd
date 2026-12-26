extends RefCounted

# Personal batches and joint defense share the flight path. Only the pilot
# advances the queue. Viewers reconstruct a pose without deploying a ship.
const Light := preload("LightWing.gd")
const Stats := preload("EnemyStats.gd")
const Unit := Light.Unit
const Ship := Light.Ship
const LIMIT := Light.MAX_LEADS*2
const GAP := Light.FLIGHT >> 1
const LANES := [
	Vector2(1,0.36),Vector2(-1,0.55),Vector2(0.38,-1),Vector2(-0.33,1),
	Vector2(1,-0.22),Vector2(-1,0.06),Vector2(-0.38,-1),Vector2(0.36,1),
	Vector2(1,0.68),Vector2(-1,0.72),Vector2(0.52,-1),Vector2(-0.51,1),
	Vector2(1,0.06),Vector2(-1,0.29),Vector2(-0.65,1),Vector2(0.65,1),
]
var flights: Array[Arrival] = []
var waiting: Array[Array] = []
var cooldown := 0
var opening := true
var reserves := 0

class Arrival:
	var slot: int
	var lane: int
	var elapsed: int
	var marker: Vector2
	var direction: Vector2
	var destination: Vector2
	var entering: Array[Unit] = []

	func _init(uid: int, k: String, prize: int, state: Array, half: Vector2) -> void:
		slot = state[0]
		lane = state[1]
		elapsed = state[2]
		var lead := Unit.new()
		lead.fleet_id = uid
		lead.k = k
		lead.prize = prize
		lead.radius = Stats.radius(k)
		lead.cap = 1
		lead.hp = 1
		lead.cd = 180
		entering.append(lead)
		if k in Stats.POD_SHARE:
			for sign_y: int in [1,-1]:
				var pod := Unit.new()
				pod.k = "pod"
				pod.radius = Stats.radius("pod")
				pod.cap = 1
				pod.hp = 1
				pod.offset = Vector2(-9,75*sign_y)
				pod.parent = lead
				entering.append(pod)
		layout(half)
		pose(elapsed)

	func state() -> Array:
		return [slot,lane,elapsed]

	func layout(half: Vector2) -> void:
		var edge: Vector2 = LANES[lane]
		marker = half*edge
		direction = inward(edge)
		destination = landing(half,edge)

	static func inward(edge: Vector2) -> Vector2:
		return Vector2(-edge.x,0) if absf(edge.x)==1 else Vector2(0,-edge.y)

	static func landing(half: Vector2, edge: Vector2) -> Vector2:
		var axis := inward(edge)
		var depth := minf(355.0,absf(half.dot(axis))*0.47)
		return half*edge+axis*depth

	func position(t: float) -> Vector2:
		# A brief clear edge for the warning, then bank and brake at the
		# assigned berth. The widest carrier starts wholly outside the arena.
		var start := marker-direction*227.0
		var bend := direction.orthogonal()*(146.0 if lane%2 else -146.0)
		return start.bezier_interpolate(marker-direction*128.0,destination+bend,destination,t)

	func pose(age: float) -> void:
		var t := clampf(age/Light.FLIGHT,0,1)
		var here := position(t)
		var before := position(maxf(0.0,(age-1.0)/Light.FLIGHT))
		var axis := before.direction_to(here) if before!=here else direction
		axis = axis.slerp(direction,smoothstep(0.62,1.0,t))
		for u in entering:
			u.p = here+u.offset
			u.prev = before+u.offset
			u.face = axis

	func land(field: Variant, ship: Ship) -> void:
		var lead := entering[0]
		var start: int = field.units.size()
		var u: Unit = field.deploy(lead.k,destination,slot)
		u.fleet_id = lead.fleet_id
		u.prize = lead.prize
		for i in range(start,field.units.size()):
			var part: Unit = field.units[i]
			part.face = direction
			part.entry_delay = Light.GRACE
			part.wait_for_gap = true
		# On the last tick of the opening, steering has not run yet.
		# Preserve the approach nose until the first combat step.
		if field.intro and u.k!="B" and u.k not in field.Wing.TYPES:
			var aim: Vector2 = field.heading_to_pilot(u.k,u.p,ship,field.half_size)
			if not aim.is_zero_approx(): u.face = aim
		field.left -= field.voyage.hp(u.k)

static func valid(state: Variant) -> bool:
	return state is Array and state.size()==3 and state[0] is int and state[1] is int and state[2] is int \
		and state[0]>=0 and state[0]<LIMIT and state[1]>=0 and state[1]<LANES.size() \
		and state[2]>=0 and state[2]<Light.FLIGHT

static func clearance(a: Vector2, b: Vector2, size: Vector2) -> float:
	var delta := (a-b).abs()
	return delta.min((size-delta).abs()).length()

func _lane(field: Variant, ship: Ship, slot: int) -> int:
	# Reserve room for a coasting pilot as well as one braking now. Account
	# for the actual exit/entry bands when this course crosses the seam.
	var span := Ship.Tuning.flight_span(field.arena_size)
	var coast := ship.vel.limit_length(900.0)*(Light.FLIGHT/60.0)
	var best := 0
	var widest := -INF
	# Break equal-clearance ties on different edges in successive personal
	# waves and batches. Do not draw from the pilot's campaign RNG.
	var first := slot
	if not field.relay: first += field.level-1+5*field.wave
	for j in LANES.size():
		var lane := (first+j)%LANES.size()
		var edge: Vector2 = LANES[lane]
		var p := Arrival.landing(field.half_size,edge)
		var room := clearance(p,ship.pos,span)-300.0
		room = minf(room,clearance(p,ship.pos+coast*0.5,span)-250.0)
		room = minf(room,clearance(p,ship.pos+coast,span)-300.0)
		for other: Unit in field.units:
			if other.hp>0:
				room = minf(room,clearance(p,other.p,field.arena_size)-other.radius-120.0)
		for other in flights:
			room = minf(room,clearance(p,other.destination,field.arena_size)-236.0)
			if Arrival.inward(edge)==other.direction: room -= 300.0
		# Once clear, rotate among edges instead of clustering opposite the pilot.
		room = minf(room,115.0)
		if room>widest:
			best = lane
			widest = room
	return best

func resume(uid: int, k: String, prize: int, state: Array, half: Vector2) -> void:
	flights.append(Arrival.new(uid,k,prize,state,half))
	cooldown = maxi(cooldown,GAP-int(state[2]))

func launch(field: Variant, ship: Ship) -> void:
	if cooldown>0 or waiting.is_empty(): return
	var order: Array = waiting.pop_front()
	var slot: int = order[3]
	resume(order[0],order[1],order[2],[slot,_lane(field,ship,slot),0],field.half_size)
	if opening and flights.size()==1 and not field.relay:
		field.sentry = flights[0].destination
		field.old_sentry = field.sentry

func step(field: Variant, ship: Ship) -> void:
	launch(field,ship)
	cooldown = maxi(0,cooldown-1)
	for i in range(flights.size()-1,-1,-1):
		var flight := flights[i]
		flight.layout(field.half_size)
		flight.elapsed += 1
		if flight.elapsed<Light.FLIGHT:
			flight.pose(flight.elapsed)
			continue
		flight.land(field,ship)
		opening = false
		flights.remove_at(i)
