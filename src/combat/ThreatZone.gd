extends RefCounted

# A locked world-space warning doubles as its eventual collision shape.
# Contact consumes only this cast. A beam does not hit again during the fade.
enum Shape { RAIL, DISK, RIPPLE, SHUTTER, LANE, BAND, SHELTERS }
var shape: int
var tag: String
var rail_cue := ""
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
	return active() and not spent and not expired() and not sheltered(p,hit_radius)

# The HUD and pilot guide can use the exact same clearance as the eventual
# contact without treating the windup itself as an active attack.
func sheltered(p: Vector2, hit_radius: float) -> bool:
	return closest(p).distance_squared_to(p)>=pow(width+hit_radius,2)

func _limit(direction: Vector2, bounds: Vector2) -> float:
	var extent := INF
	for i in 2:
		if absf(direction[i])>0.001:
			extent = minf(extent,(bounds[i]-signf(direction[i])*a[i])/absf(direction[i]))
	return maxf(0,extent)

func refuge(p: Vector2, half: Vector2, hit_radius: float) -> Vector2:
	var bounds := half-Vector2.ONE*(hit_radius+12.0)
	match shape:
		Shape.LANE:
			# Stay on the centre line even if its perpendicular foot is off-map.
			var v := b.orthogonal()
			var along := (p-a).dot(v)
			if along<0: v = -v
			return a+v*minf(absf(along),_limit(v,bounds))
		Shape.BAND:
			# On a tall or wide arena the radial target can be off screen.
			# Follow the ring to its intersection with the inset arena edge.
			var goal := (Vector2.RIGHT if a==p else a.direction_to(p))*reach
			for i in 2:
				if absf(a[i]+goal[i])<=bounds[i]: continue
				goal[i] = signf(a[i]+goal[i])*bounds[i]-a[i]
				var chord := sqrt(maxf(0.0,reach*reach-goal[i]*goal[i]))
				goal[1-i] = -chord if goal[1-i]<0 else chord
			return a+goal
		Shape.SHELTERS:
			return a if p.distance_squared_to(a)<=p.distance_squared_to(b) else b
		Shape.SHUTTER:
			return a+b*minf(_limit(b,bounds),maxf(a.distance_to(p),1.6*hit_radius/maxf(0.01,sin(breach))))
	return a
