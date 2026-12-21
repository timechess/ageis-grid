extends RefCounted

# A locked world-space warning doubles as its eventual collision shape.
# Contact consumes only this cast. A beam does not hit again during the fade.
enum Shape { RAIL, DISK, RIPPLE, SHUTTER, LANE, BAND, SHELTERS, PRESS }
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
var carried := false
# A sliding piston and the solid plate it becomes share a single contact.
# Only the moving face points to its plate, so there is no reference cycle.
var plate: RefCounted
var hurt_scale := 1.0
var breach := 0.0
var reach := 0.0
var inward := false
var owner: RefCounted
var anchor: RefCounted
# A flight traverses its marked course instead of lighting it all at once.
# Other rails can move as rigid objects. The sector advances them even during
# a stun so their collision, drawing and strike sound stay on the same clock.
var flight := false
var slide := Vector2.ZERO
var spin := 0.0
var pivot := Vector2.ZERO
var passage := false
var voice_at := Vector2.INF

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

func advance() -> void:
	age += 1
	if age<=windup or age>=windup+duration: return
	if spin:
		a = pivot+(a-pivot).rotated(spin)
		b = pivot+(b-pivot).rotated(spin)
	elif slide!=Vector2.ZERO:
		a += slide
		b += slide

func point(tick: float) -> Vector2:
	return a.lerp(b,clampf((tick-windup+1.0)/duration,0,1))

func nozzle_tip() -> Vector2:
	return a.lerp(b,clampf((age-windup+1.0)/21.0,0,1))

func voice_position() -> Vector2:
	if voice_at.is_finite(): return voice_at
	return a if shape==Shape.PRESS else (a+b)*0.5

func expired() -> bool:
	return age>=windup+duration+15 or (owner and owner.hp<=0) or (anchor and anchor.hp<=0)

func ramp() -> float:
	return clampf((age-visible_from)/float(windup-visible_from),0,1)

func radius() -> float:
	var q := clampf((age-windup)/float(duration),0,1)
	return lerpf(140,reach,1.0-q if inward else q)

func closest(p: Vector2) -> Vector2:
	if shape==Shape.DISK: return a
	if shape==Shape.RAIL:
		if flight and active():
			return Geometry2D.get_closest_point_to_segment(p,point(age-1),point(age))
		if tag=="fang" and active():
			return Geometry2D.get_closest_point_to_segment(p,a,nozzle_tip())
		return Geometry2D.get_closest_point_to_segment(p,a,b)
	if shape==Shape.PRESS:
		# b is the along-die unit vector. The face has square corners.
		var v := b.orthogonal()
		return a+b*clampf((p-a).dot(b),-reach,reach)+v*clampf((p-a).dot(v),-breach,breach)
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
	return active() and not spent and not (plate and plate.spent) and not expired() and not sheltered(p,hit_radius)

func crosses(start: Vector2, p: Vector2, hit_radius: float) -> bool:
	if not flight or start==p: return overlaps(p,hit_radius)
	if not active() or spent or expired(): return false
	# Solve against the pilot *and* the moving head over this one step.
	# A seam jump must not create a path through the whole arena.
	if p.distance_squared_to(start)>320.0*320: return overlaps(p,hit_radius)
	var rel := point(age-1)-start
	var step := point(age)-p-rel
	var u := clampf(-rel.dot(step)/maxf(step.length_squared(),0.0001),0,1)
	return (rel+step*u).length_squared()<pow(width+hit_radius,2)

# The HUD and pilot guide can use the exact same clearance as the eventual
# contact without treating the windup itself as an active attack.
func sheltered(p: Vector2, hit_radius: float) -> bool:
	return closest(p).distance_squared_to(p)>=pow(width+hit_radius,2)

# Collision is instantaneous. The cockpit also warns a pilot who is still
# ahead of the moving nose. A wake behind the nose is safe to cross.
func clear_course(p: Vector2, hit_radius: float) -> bool:
	if not flight or not active(): return sheltered(p,hit_radius)
	var foot := Geometry2D.get_closest_point_to_segment(p,point(age-1),b)
	return foot.distance_squared_to(p)>=pow(width+hit_radius,2)

func _limit(direction: Vector2, bounds: Vector2) -> float:
	var extent := INF
	for i in 2:
		if absf(direction[i])>0.001:
			extent = minf(extent,(bounds[i]-signf(direction[i])*a[i])/absf(direction[i]))
	return maxf(0,extent)

func refuge(p: Vector2, half: Vector2, hit_radius: float) -> Vector2:
	var bounds := half-Vector2.ONE*(hit_radius+12.0)
	match shape:
		Shape.RAIL:
			var normal := a.direction_to(b).orthogonal()
			var side := signf((p-a).dot(normal))
			if side==0: side = 1.0
			var foot := Geometry2D.get_closest_point_to_segment(p,a,b)
			for i: int in [1,-1]:
				var goal := (foot+normal*side*i*(width+hit_radius+64)).clamp(-bounds,bounds)
				if absf((goal-a).dot(normal))>width+hit_radius: return goal
			return -bounds*normal.sign()*signf(a.dot(normal))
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
