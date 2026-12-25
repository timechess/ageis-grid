extends RefCounted

const Unit := preload("FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const TYPES := ["rank","swarm","orbit"]
const FLIGHT := 54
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

func _init(team: String, field: Variant) -> void:
	roster = team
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
	var count := 7 if kind=="rank" else (6 if kind=="orbit" else (10 if next==2 else 5))
	var center := marker+direction*306.0
	var start: int = field.units.size()
	var saved: float = field.shot
	var lead: Unit = field.deploy(roster[next],center,next%3)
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
		u.p -= direction*650.0
		u.prev = u.p
	elapsed = 0

func step(field: Variant) -> void:
	if next>=roster.length(): return
	if entering.is_empty():
		var active: int = field.escorts()
		wait -= 1
		if active>=MAX_LEADS or (active>=2 and wait>0): return
		launch(field)
	elapsed += 1
	var t := minf(1.0,elapsed/float(FLIGHT))
	# Ease into formation without jumping to the pilot's first steering pose.
	for u in entering:
		u.prev = u.p
		u.p = u.home-direction*(650.0*(1.0-t)*(1.0-0.46*t))
	if elapsed<FLIGHT: return
	var lead := entering[0]
	field.left -= field.voyage.hp(lead.k)
	for u in entering:
		u.entry_delay = 15
		field.units.append(u)
	entering.clear()
	next += 1
	wait = 180 if next>=3 else 72

static func orbit(index: int, age: int) -> Vector2:
	return Vector2.from_angle(floorf(index/3.0)*PI+(index%3-1)*0.58+age*0.023)*157.0

static func steer(u: Unit, ship: Ship, half: Vector2) -> void:
	var edge := (half-Vector2.ONE*17).max(Vector2.ONE)
	match u.k:
		"rank":
			# The entire column commits to the same pass. Bank only at
			# the edge, without teleporting the swept collision segment.
			if u.age==1: u.v = Vector2(-signf(u.home.x)*420,-u.flank*225)
			u.p += u.v/60.0
			if absf(u.p.x)>edge.x: u.v.x = -signf(u.p.x)*absf(u.v.x)
			if absf(u.p.y)>edge.y: u.v.y = -signf(u.p.y)*absf(u.v.y)
		"swarm":
			# Stagger throttle and limit turning so a hard turn can sweep
			# the whole pursuit across a previously laid trail.
			if u.age==1: u.v = u.face*320.0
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
