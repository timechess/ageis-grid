extends RefCounted

# A locked world-space warning doubles as its eventual collision shape.
# Contact consumes only this cast. A beam does not hit again during the fade.
enum Shape { RAIL, DISK, RIPPLE, SHUTTER, LANE, BAND, SHELTERS }
var shape: int
var tag: String
var a: Vector2
var b: Vector2
var width: float
var windup: int
var visible_from := 0
var duration: int
var age := 0
var spent := false
var hurt_scale := 1.0
var breach := 0.0
var reach := 0.0
var inward := false
var owner: RefCounted
var anchor: RefCounted

func _init(key: String, caster: RefCounted, kind: int, start: Vector2, end: Vector2, radius: float, warning: int, live: int) -> void:
	tag = key
	owner = caster
	shape = kind
	a = start
	b = end
	width = radius
	windup = warning
	duration = live

func active() -> bool:
	return age>=windup and age<windup+duration

func expired() -> bool:
	return age>=windup+duration+15 or (owner and owner.hp<=0) or (anchor and anchor.hp<=0)

func ramp() -> float:
	return clampf((age-visible_from)/float(windup-visible_from),0,1)

func radius() -> float:
	var q := clampf((age-windup)/float(duration),0,1)
	return lerpf(140,reach,1.0-q if inward else q)

func closest(p: Vector2) -> Vector2:
	if shape==Shape.DISK: return a
	if shape==Shape.RAIL: return Geometry2D.get_closest_point_to_segment(p,a,b)
	# Phase fields damage the *outside* of a lane, ring or refuge. Return
	# the nearest dangerous point, so the entire ship must fit in the gap.
	if shape==Shape.LANE:
		var distance := (p-a).dot(b)
		if absf(distance)>=reach: return p
		return p+b*((-reach if distance<0 else reach)-distance)
	if shape==Shape.BAND:
		var distance := a.distance_to(p)
		if absf(distance-reach)>=breach: return p
		return a+a.direction_to(p)*(reach+(-breach if distance<reach else breach))
	if shape==Shape.SHELTERS:
		var anchor_point := a if p.distance_squared_to(a)<p.distance_squared_to(b) else b
		if p.distance_to(anchor_point)>=reach: return p
		var v := anchor_point.direction_to(p)
		return anchor_point+(Vector2.RIGHT if v.is_zero_approx() else v)*reach
	var dir := a.direction_to(p)
	if dir.is_zero_approx(): dir = b
	var theta := b.angle_to(dir)
	if shape==Shape.SHUTTER:
		# Filled sector, with a fully open wedge. Use the closest point on
		# the finite side, including the hub and the tip of the outer rim.
		if absf(theta)<breach:
			var side := b.rotated(breach if theta>=0 else -breach)
			return a+side*clampf((p-a).dot(side),0,reach)
		return a+(p-a).limit_length(reach)
	if absf(theta)<breach: dir = b.rotated(breach if theta>=0 else -breach)
	return a+dir*radius()

func overlaps(p: Vector2, hit_radius: float) -> bool:
	return active() and not spent and not expired() and closest(p).distance_squared_to(p)<pow(width+hit_radius,2)
