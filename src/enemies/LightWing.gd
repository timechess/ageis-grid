extends RefCounted

const Unit := preload("FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const TYPES := ["rank","swarm","orbit"]
const FLIGHT := 54
const GRACE := 15
const ORBIT_RATE := 0.023
const PURSUIT_SPEED := 320.0
const MAX_LEADS := 4

# The roster is fixed at the dock. Only ships that have crossed the edge
# enter combat queries. Reserve HP and defense costs stay on the ledger.
var roster: String
var next := 0
var wait := 0
var elapsed := 0
var entering: Array[Unit] = []
var direction := Vector2.ZERO
var marker := Vector2.ZERO
var heavy := 3
var alternate_salvos := false

func _init(team: String, field: Variant, alternate := false) -> void:
	alternate_salvos = alternate
	roster = team
	if alternate:
		for i in range(4,team.length()):
			if field.Stats.radius(team[i])>field.Stats.radius(team[heavy]): heavy = i
	launch(field)

func remaining() -> int:
	return roster.length()-next

func launch(field: Variant) -> void:
	var half: Vector2 = field.half_size
	var lane: Vector2 = [Vector2(1,-0.53),Vector2(-1,0.51),Vector2(-0.33,-1),
		Vector2(0.43,1),Vector2(1,0.36),Vector2(-1,-0.35)][next]
	direction = Vector2(-lane.x,0) if absf(lane.x)==1 else Vector2(0,-lane.y)
	marker = half*lane
	var across := direction.orthogonal()
	var kind := "rank" if next<2 else ("orbit" if next==heavy else "swarm")
	if not alternate_salvos:
		# Rotate escort roles across the two original draws without rerolling.
		kind = TYPES[(next+field.wave)%TYPES.size()]
	var count := 7 if kind=="rank" else (6 if kind=="orbit" else (10 if next==2 else 5))
	var center := marker+direction*306.0
	var start: int = field.units.size()
	var saved: float = field.shot
	var lead: Unit = field.deploy(roster[next],center,next if not alternate_salvos else next%3)
	field.shot = saved
	var hp := maxi(1,roundi(lead.cap*0.22/count))
	for i in count:
		var pos := center
		match kind:
			"rank": pos += direction*(196-i*48)+across*(108+i*22)
			"swarm": pos += direction*(165-(i%5)*67)+across*(119+floorf(i/5.0)*52)
			"orbit": pos += orbit(i,0)
		var edge := (half-Vector2.ONE*23).max(Vector2.ONE)
		var u: Unit = field.make(kind,pos.clamp(-edge,edge),hp)
		u.owner = lead
		u.attack = lead.attack
		u.seq = i
		u.flank = 1 if lane.y>0 else -1
	# This includes the carrier's pods. Move them rigidly with their hull.
	entering.assign(field.units.slice(start))
	field.units.resize(start)
	for u in entering:
		u.home = u.p
		u.face = direction
		u.p = approach_position(u,0.0)
		u.prev = u.p
	elapsed = 0

static func rank_velocity(u: Unit) -> Vector2:
	return Vector2(-signf(u.home.x)*420,-u.flank*225)

# Cubic control points are relative to the existing combat position.
# The last handle sets the velocity at handoff (derivative = 3 * handle).
func approach_position(u: Unit, t: float) -> Vector2:
	var across := direction.orthogonal()
	var from := -direction*650.0
	var bank := -direction*376.0
	var exit_velocity := Vector2.ZERO
	var offset := Vector2.ZERO
	match u.k:
		"rank":
			# Front ships bank first. Unfold into the diagonal firing line.
			bank += across*(204.0-24.0*u.seq)-direction*9.0*u.seq
			exit_velocity = rank_velocity(u)
		"swarm":
			# Two staggered files fan out, then converge on their pursuit lanes.
			var row := u.seq%5
			var side := 1 if u.seq>=5 else -1
			bank += across*side*(116.0+row*18.0)
			bank -= direction*(row*24.0+side*36.0)
			exit_velocity = direction*PURSUIT_SPEED
		_:
			# A carrier, its pods and the orbit centre share one arc.
			bank += across*(135.0 if next==heavy and next%2 else -135.0)
			if u.k=="orbit":
				offset = orbit(u.seq,(t-1.0)*FLIGHT)-orbit(u.seq,0.0)
	var handle := -exit_velocity*(FLIGHT/180.0)
	return u.home+offset+from.bezier_interpolate(bank,handle,Vector2.ZERO,t)

func approach_pose(u: Unit, t: float) -> void:
	u.prev = u.p
	u.p = approach_position(u,t)
	if u.k=="orbit":
		# A follower on the returning side can briefly cancel the carrier's
		# velocity. Turn into its orbital tangent before that near-stop.
		var tangent := orbit(u.seq,1.0)-orbit(u.seq,0.0)
		u.face = direction.rotated(direction.angle_to(tangent)*smoothstep(0.21,1.0,t))
		return
	if u.p!=u.prev: u.face = u.prev.direction_to(u.p)
	if u.k=="rank":
		u.face = u.face.slerp(rank_velocity(u).normalized(),smoothstep(0.74,1.0,t))
	else:
		# Ease into the original combat heading before aim or pursuit takes over.
		u.face = u.face.slerp(direction,smoothstep(0.72,1.0,t))

func step(field: Variant) -> void:
	if next>=roster.length(): return
	if entering.is_empty():
		var active: int = field.escorts()
		wait -= 1
		if active>=MAX_LEADS or (active>=2 and wait>0): return
		launch(field)
	elapsed += 1
	var t := minf(1.0,elapsed/float(FLIGHT))
	for u in entering: approach_pose(u,t)
	if elapsed<FLIGHT: return
	var lead := entering[0]
	field.left -= field.voyage.hp(lead.k)
	for u in entering:
		u.entry_delay = GRACE
		field.units.append(u)
	entering.clear()
	next += 1
	wait = 180 if next>=3 else 72

static func orbit(index: int, age: float) -> Vector2:
	return Vector2.from_angle(floorf(index/3.0)*PI+(index%3-1)*0.58+age*ORBIT_RATE)*157.0

static func steer(u: Unit, ship: Ship, half: Vector2) -> void:
	var edge := (half-Vector2.ONE*17).max(Vector2.ONE)
	match u.k:
		"rank":
			# The entire column commits to the same pass. Bank only at
			# the edge, without teleporting the swept collision segment.
			if u.age==1: u.v = rank_velocity(u)
			u.p += u.v/60.0
			if absf(u.p.x)>edge.x: u.v.x = -signf(u.p.x)*absf(u.v.x)
			if absf(u.p.y)>edge.y: u.v.y = -signf(u.p.y)*absf(u.v.y)
		"swarm":
			# Stagger throttle and limit turning so a hard turn can sweep
			# the whole pursuit across a previously laid trail.
			if u.age==1: u.v = u.face*PURSUIT_SPEED
			var delta := ship.pos-u.p
			var axis := delta.normalized()
			var goal := delta+axis.orthogonal()*(u.seq%5-2)*26.0
			if u.age>u.seq*4: u.v = u.v.move_toward(goal.normalized()*(375+9*u.seq),12.0)
			u.p += u.v/60.0
		"orbit":
			var lead := u.owner as Unit
			var anchor := (edge-Vector2.ONE*157).max(Vector2.ZERO)
			var goal := lead.p.clamp(-anchor,anchor)+orbit(u.seq,u.age)
			u.p = u.p.move_toward(goal,9.0)
	u.p = u.p.clamp(-edge,edge)
	if u.p!=u.prev: u.face = u.prev.direction_to(u.p)
