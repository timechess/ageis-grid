extends RefCounted

const Unit := preload("FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const TYPES := ["rank","swarm","orbit"]

# Each detachment shares a main hull's objective. No extra defense points,
# target rolls, or random draws from the voyage stream.
static func deploy(field: Variant, leaders: Array[Unit]) -> void:
	var heavy := leaders[0]
	for lead in leaders:
		if lead.radius>heavy.radius: heavy = lead
	var edge: Vector2 = field.half_size-Vector2.ONE*22
	for j in leaders.size():
		var lead := leaders[j]
		var kind := "swarm"
		var count := 10 if field.wave==0 else 5
		if field.wave==0 and j<2:
			kind = "rank"
			count = 7
		elif field.wave==1 and lead==heavy:
			kind = "orbit"
			count = 6
		var side := 1 if lead.p.y>=0 else -1
		var port := 1 if lead.p.x>=0 else -1
		for i in count:
			var pos := lead.p
			match kind:
				"rank": pos += Vector2((i-3)*49*port,(128+(i-3)*30)*side)
				"swarm": pos += Vector2((112+46*(i%5))*port,(floorf(i/5.0)*56+(i%5)*12-55)*side)
				"orbit": pos += orbit(i,0)
			var hp := maxi(1,roundi(lead.cap*0.22/count))
			var u: Unit = field.make(kind,pos.clamp(-edge,edge),hp)
			u.owner = lead
			u.attack = lead.attack
			u.seq = i
			u.face = u.p.direction_to(Vector2.ZERO)
			u.flank = side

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
			if u.age<30+u.seq*5: return
			var delta := ship.pos-u.p
			var axis := delta.normalized()
			var goal := delta+axis.orthogonal()*(u.seq%5-2)*26.0
			u.v = u.v.move_toward(goal.normalized()*(375+9*u.seq),12.0)
			u.p += u.v/60.0
		"orbit":
			var lead := u.owner as Unit
			var anchor := (edge-Vector2.ONE*157).max(Vector2.ZERO)
			var goal := lead.p.clamp(-anchor,anchor)+orbit(u.seq,u.age)
			u.p = u.p.move_toward(goal,9.0)
	u.p = u.p.clamp(-edge,edge)
	if u.p!=u.prev: u.face = u.prev.direction_to(u.p)
