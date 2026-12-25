extends RefCounted

# Project the ship against a snapshot of the arena. The ace snapshot also
# contains committed attack paths. Evaluating an input never advances combat.
const Sight := preload("PilotSight.gd")
const Shape := Sight.Shape
const Style := preload("FlightStyle.gd")
const BODY := Sight.Sector.HIT_RADIUS
const STRIDE := Sight.STRIDE
const DT := STRIDE/60.0
const HORIZON := Sight.HORIZON
const MAX_SHOTS := 30
const RAM_BONUS := 8.0
const Z := Vector2.ZERO
var tune: Dictionary
var velocity: Vector2
var origin: Vector2
var heading: Vector2
var gun: Vector2
var delay: float
var view: Sight
var shots: Array[Sight.Shot] = []
var shelter: Sight.Warning
var passage := false
var fold: Sight.Warning
var collision: Sight.Contact
var obstacles: Array[Sight.Contact] = []
var goal := Vector2.INF
var nearby := 0
var precise := false
var return_left := 0

# Reconstruct the motion since the last usable observation from our own
# inputs. This intentionally misses collisions, recoil and outside impulses.
func project(v: Sight,now: int,history: Array[Dictionary]) -> void:
	view = v
	delay = clampf((now-v.frame)/60.0,0,0.45)
	origin = v.pos
	velocity = v.velocity
	heading = v.heading
	gun = v.gun
	return_left = maxi(0,v.last_impact+Style.RETURN_WINDOW-now) if v.shield>0 else 0
	var yaw := v.yaw
	for record in history:
		if record.ignite and record.frame>v.last_impact: return_left = 0
		if record.frame<v.frame: continue
		var dt := 1.0/60.0
		var dir: Vector2 = record.dir
		if precise:
			# Estimate how far the public bow and five-degree gimbal have
			# travelled since the sample. Never read the live ship's yaw.
			var gap := heading.angle_to(dir)
			var limit := deg_to_rad(tune.turn)
			yaw = move_toward(yaw,clampf(gap*14,-limit,limit),deg_to_rad(tune.angular)*dt)
			heading = heading.rotated(yaw*dt)
			var servo := deg_to_rad(5.0) if tune.gimbal else 0.0
			gun = heading.rotated(clampf(heading.angle_to(dir),-servo,servo))
		else:
			heading = heading.rotated(clampf(heading.angle_to(dir),-0.15,0.15))
		if record.ignite: velocity += dir*float(tune.impulse)
		velocity = thrust(velocity,heading if record.move else Z,dir if record.dash else Z,dt)
		origin = bounds(origin+velocity*dt,velocity)

func bounds(p: Vector2, speed: Vector2) -> Vector2:
	if view.mirror:
		var edge := view.span*0.5-Vector2.ONE*BODY
		return p.clamp(-edge,edge)
	return p-Sight.Sector.Model.Tuning.crossing(p,speed,view.span)

func thrust(speed: Vector2,drive: Vector2,boost: Vector2,dt: float) -> Vector2:
	var v := speed.length()
	var drag := float(tune.linear)+float(tune.quadratic)*v
	var result := speed*(1.0-drag*dt)
	var base := float(tune.accel)
	var along := speed.normalized()
	if drive!=Z:
		var dot := drive.dot(along)
		var force := drive*base-speed.slide(drive)*float(tune.lateral)
		if dot<0: force += along*maxf(base*dot*(float(tune.brake)-1.0),-v/dt)
		elif boost==Z: force -= along*minf(base,maxf(0,v-float(tune.speed))*5.0)*dot
		result += force*dt
	if boost!=Z:
		result += boost*(float(tune.boost_accel)+(0.0 if drive!=Z else base))*dt
		result -= along*maxf(0.0,v-float(tune.boost_speed))*8.0*dt
	return result

static func nearest(offset: Vector2,delta: Vector2) -> float:
	var u := clampf(-offset.dot(delta)/maxf(0.001,delta.length_squared()),0,1)
	return (offset+delta*u).length_squared()

func threats() -> void:
	shots.clear()
	nearby = 0
	shelter = null
	passage = false
	fold = null
	goal = Vector2.INF
	collision = null
	obstacles.clear()
	var closest := INF
	var reaction := 0.56 if view.fuel<Sight.Sector.Model.IGNITION+3 else 0.32
	for c in view.ships:
		if not c.solid: continue
		var delta := c.point+c.speed*delay-origin
		var closing := (velocity-c.speed).dot(delta.normalized())
		if closing>0 and delta.length()<c.radius+BODY+105+closing*reaction:
			obstacles.append(c)
		var gap := sqrt(nearest(delta,(c.speed-velocity)*0.56))-c.radius-BODY
		if gap<95 and gap<closest:
			closest = gap
			collision = c
	# Rank by closest approach along the current glide, so a dense ring
	# cannot push a nearby incoming shot out of the fixed work budget.
	var ranked: Array[float] = []
	var end := origin+velocity*0.63
	var jump := end-bounds(end,velocity) if not view.mirror else Z
	for b in view.shots:
		var offset := b.point+b.speed*delay-origin
		var envelope := 480.0+0.7*(velocity.length()+b.speed.length())
		if jump!=Z and (offset+jump).length_squared()<offset.length_squared(): offset += jump
		if offset.length_squared()>envelope*envelope: continue
		var risk := nearest(offset,(b.speed-velocity)*0.63)
		if not b.path.is_empty():
			for k in HORIZON:
				var relative := b.path[k]-origin-velocity*(k*DT)
				risk = minf(risk,nearest(relative,b.path[k+1]-b.path[k]-velocity*DT))
		if risk<190.0*190.0: nearby += 1
		if risk>510.0*510.0: continue
		var index := ranked.bsearch(risk+0.07*offset.length_squared())
		if index>=MAX_SHOTS: continue
		ranked.insert(index,risk+0.07*offset.length_squared())
		shots.insert(index,b)
		if shots.size()>MAX_SHOTS:
			shots.pop_back()
			ranked.pop_back()
	for z in view.warnings:
		if z.passage and z.end>delay: passage = true
		if z.crease!=Z and z.end>delay and (not fold or z.onset>fold.onset): fold = z
		if z.end>delay and z.safe.is_finite() and (not shelter or z.onset<shelter.onset or (z.onset==shelter.onset and z.urgency>shelter.urgency)):
			shelter = z
			goal = z.safe
			if z.shape==Shape.LANE: goal = origin+z.b*(z.a-origin).dot(z.b)

# Aim for the edge of the capture circle, leaving space for the ship to pass.
# The boost must still be live on arrival. Re-solve after every mouse sweep,
# and put even a perfect intercept through the ordinary collision/zone tests.
var capture := false
var star_goal: Sight.Shot

func counter(hand: Vector2) -> Vector2:
	capture = false
	star_goal = null
	var best := INF
	var course := Z
	for star in view.stars:
		var delta := star.halt-origin
		if delta.length_squared()>520*520: continue
		# A flying pass can reach the ring even when there is no time
		# to turn. Test the current heading before planning an approach.
		for ticks in range(1,10):
			if ticks<star.catch_in or ticks>=star.catch_left: continue
			var eta := ticks/60.0
			var end := delta-(velocity+hand*float(tune.impulse))*eta
			if end.length_squared()<=72*72:
				capture = true
				star_goal = star
				return hand
		for ticks: int in [9,15,21,27,33,39,45]:
			if ticks<star.catch_in or ticks>=star.catch_left: continue
			var seconds := ticks/60.0
			var offset := delta-velocity*seconds
			var dir := offset.normalized()
			var arc := absf(dir.angle_to(hand))
			var lag := 0 if arc<=0.34 else (6 if arc<=1.35 else 12)
			var active := ticks-lag
			if active<1: continue
			var shift := float(tune.impulse)*active/60.0
			var miss := absf(offset.length()-shift)
			if miss>68+seconds*410: continue
			var cost := ticks+arc*3+absf(miss-48.0)*0.10
			if cost<best:
				best = cost
				star_goal = star
				capture = active<=9 and miss<=72
				# Leave a glancing approach instead of pointing the bow
				# into a stationary projectile before ignition.
				course = dir if capture else dir.rotated(signf(hand.angle_to(dir))*0.12)
	return course

# Still allow aiming through a blocker. Do not add thrust straight at
# its hull while chasing a more valuable target behind it.
func blocked(aim: Vector2,ram_target: Sight.Contact) -> bool:
	for c in obstacles:
		if c==ram_target: continue
		var delta := c.point+c.speed*delay-origin
		if delta.dot(aim)>0 and absf(delta.cross(aim))<c.radius+BODY+12: return true
	return false

# Approximate signed distance to the displayed boundary. Positive is safe.
static func clearance(z: Sight.Warning,p: Vector2,time := 0.0) -> float:
	var q := p-z.a
	var radius := q.length()
	match z.shape:
		Shape.RAIL:
			if z.flight and time>=z.onset:
				# Include the motion between route samples. A safe wake can
				# be crossed even while the head is still in the arena.
				var duration := maxf(z.end-z.onset,1.0/60)
				var head := (time-z.onset+1.0/60)/duration
				var from := z.a.lerp(z.b,clampf(head-DT/duration,0,1))
				var to := z.a.lerp(z.b,minf(1,head))
				return p.distance_to(Geometry2D.get_closest_point_to_segment(p,from,to))-z.width
			var dt := maxf(0.0,minf(time,z.end-1.0/60)-maxf(0.0,z.onset))
			# Undo the hand's rotation or the gate's sweep in the hazard frame.
			if z.spin: p = z.pivot+(p-z.pivot).rotated(-z.spin*dt)
			else: p -= z.slide*dt
			return p.distance_to(Geometry2D.get_closest_point_to_segment(p,z.a,z.b))-z.width
		Shape.DISK:
			if not z.echo.is_empty():
				var i := clampi(roundi(time*120.0/STRIDE),0,z.echo.size()-1)
				radius = p.distance_to(z.echo[i])
			return radius-z.width
		Shape.LANE: return z.reach-absf(q.dot(z.b))
		Shape.PRESS:
			var excess := Vector2(absf(q.dot(z.b))-z.reach,absf(q.cross(z.b))-z.gap)
			return excess.max(Vector2.ZERO).length()+minf(0,maxf(excess.x,excess.y))
		Shape.SHELTERS: return z.reach-minf(radius,p.distance_to(z.b))
		Shape.BAND: return z.gap-absf(radius-z.reach)
		Shape.SHUTTER:
			var opening := z.gap-absf(z.b.angle_to(q))
			return maxf(radius-z.reach,radius*sin(clampf(opening,-1.57,1.57)))
		Shape.RIPPLE:
			var ring := z.radius+z.radial*maxf(0.0,time-maxf(0.0,z.onset))
			var angle := z.b.angle_to(q)
			if absf(angle)>=z.gap: return absf(radius-ring)-z.width
			return q.distance_to(z.b.rotated(z.gap if angle>=0 else -z.gap)*ring)-z.width
	return INF

# Score several reachable alternatives instead of averaging opposing exits.
# A dash is budgeted only after the hand can physically turn that far.
func risk(dir: Vector2,move: bool,boost: bool,lag: int,ram: bool,focus: Sight.Contact,budget: float,intercept := false) -> float:
	var pos := origin
	var vel := velocity
	var face := heading
	var cost := 0.0
	var danger := 0.0
	var weight := 2.4 if precise else (1.45 if view.shield<16 else 0.82)
	if ram and boost: budget += RAM_BONUS
	var close := INF
	var hit := false
	var turned := false
	var previous := pos
	var elapsed := delay
	var seen := 0
	var burning := false
	for i in HORIZON:
		var angle := face.angle_to(dir)
		turned = absf(angle)<1.20
		var old_face := face
		face = face.rotated(clampf(angle,-0.46 if i==0 else -0.94,0.46 if i==0 else 0.94))
		burning = boost and i==lag
		if burning:
			if return_left>lag*STRIDE: vel = dir*float(tune.boost_speed)
			else: vel += dir*float(tune.impulse)
		var drive := old_face.slerp(face,0.5) if move and turned and i<3 else Z
		var prior_vel := vel
		vel = thrust(vel,drive,dir if burning else Z,DT)
		var travel := prior_vel.lerp(vel,0.58)*DT
		pos = bounds(pos+travel,vel)
		var jump := (pos-previous-travel).length_squared()>4.0
		if jump and view.mirror:
			for axis in 2:
				if absf(pos[axis]-previous[axis]-travel[axis])>0.1: vel[axis] *= -1
		var trust := 1.0-0.10*i
		for j in shots.size():
			if seen & (1<<j): continue
			var b := shots[j]
			var point := b.point+b.speed*elapsed
			var step := b.speed*DT
			if not b.path.is_empty():
				point = b.path[i]
				step = b.path[i+1]-point
			var gap := point-previous
			if not jump and gap.length_squared()>440.0*440.0: continue
			if absf(point.x)>view.span.x*0.5+55 or absf(point.y)>view.span.y*0.5+55: continue
			var distance := nearest(gap,step-travel)
			if jump: distance = minf(distance,pos.distance_squared_to(point+step))
			if distance>154.0*154.0: continue
			if intercept and b==star_goal and b.catch_in<=(i+1)*STRIDE and b.catch_left>i*STRIDE:
				# On approach re-evaluate before the last two ship lengths.
				# On ignition, the caught star vanishes before a direct hit.
				if (not boost and i>0) or (boost and i>=lag):
					continue
			var margin := sqrt(distance)-BODY-b.radius
			var penalty := (5.3 if margin<0 else 0.0)+maxf(0,1.0-margin/52.0)*1.8
			# Only discount a clean pass in the outer part of the graze zone.
			# Never reduce the penalty for a near collision.
			if view.graze_window and not view.urgent and b.blockable and i<3 and not jump \
					and margin>=19 and margin<31 and vel.length_squared()>300*300 \
					and gap.dot(step-travel)<0 and (gap+step-travel).dot(step-travel)>=0:
				penalty = 0.0
			if precise and margin<12: penalty += 18.0
			danger += penalty*trust
			if margin<=0 or (penalty>0 and not precise): seen |= 1<<j
		elapsed += DT
		for z in view.warnings:
			if elapsed-DT>=z.end: continue
			var clearance_ := clearance(z,pos,elapsed)-BODY
			if not jump and elapsed-0.5*DT>=z.onset:
				clearance_ = minf(clearance_,clearance(z,(pos+previous)*0.5,elapsed-0.5*DT)-BODY)
			if elapsed>=z.onset and clearance_<14:
				cost += (48.0+maxf(0,-clearance_)*0.25)*trust
			if z==shelter:
				var left := maxf(0,24-clearance_)
				var urgency := 0.18+i*0.18+z.urgency*0.4
				cost += urgency*minf(27,left/39.0)
				continue
			if clearance_>90 or (z.crease!=Z and elapsed<z.onset): continue
			var depth := clampf((86-clearance_)/94,0.0,2.1)
			var severity := 1.45 if z.active else z.urgency+0.10
			cost += depth*severity*trust*(2.2 if z.shape==Shape.RAIL else 1.4)
		for c in view.ships:
			if not c.solid and c.kind not in ["mine","well"]: continue
			if c.arming>(i+1)*STRIDE: continue
			if ram and burning and c.kind in Sight.Sector.Light.TYPES: continue
			var center := c.at(elapsed) if not c.path.is_empty() else c.point+c.speed*minf(0.52,elapsed)
			var dist := pos.distance_to(center)-c.radius-BODY
			if not jump:
				var prior := c.at(elapsed-DT) if not c.path.is_empty() else c.point+c.speed*minf(0.52,elapsed-DT)
				dist = sqrt(nearest(prior-previous,center-prior-travel))-c.radius-BODY
			if precise and c.kind=="well" and pos.distance_squared_to(center)<Sight.Sector.WELL_RANGE*Sight.Sector.WELL_RANGE:
				vel += pos.direction_to(center)*(Sight.Sector.WELL_PULL*STRIDE)
			if c==focus:
				close = minf(close,dist)
				# A powered approach may turn or ignite at the next
				# decision. Still avoid a collision before that point.
				if hit or (ram and not boost and i>0): continue
				# Shielded contact needs to happen while the ignition is live.
				var live := i==lag or (i==lag+1 and (return_left>lag*STRIDE or previous.lerp(pos,0.4).distance_to(center)<c.radius+Sight.Sector.RAM_RADIUS))
				if ram and boost and live and dist<10 and not jump:
					# Approximate the short rebound by its average speed.
					# A head-on impact will leave us on the near side.
					var away := center.direction_to(previous)
					if away.dot(vel)<0:
						hit = true
						pos = center+away*(c.radius+Sight.Sector.RAM_RADIUS)
						vel = vel.slide(away)+away*320.0
						continue
			if dist<95:
				var brush := maxf(0,1.0-dist/95.0)
				cost += ((16.0 if dist<=6 else 0.0)+2.4*brush*brush)*trust
		# All remaining penalties are nonnegative. Allow for the single
		# possible ram bonus before discarding a route that cannot win.
		if cost+danger*weight>budget: return INF
		previous = pos
	if hit: cost -= RAM_BONUS
	elif close<0: cost += 1.2
	if shelter:
		var miss := maxf(0,18+BODY-clearance(shelter,pos))
		cost += miss/17.0
		if miss>0: cost += goal.distance_to(pos)/140.0
		else: cost += vel.length()/340.0
	if fold:
		# At the end of this route prefer the back of the advancing
		# wing. A line clear right now can sweep an entire wedge.
		var q := pos-fold.pivot
		var left := maxf(0.0,elapsed-maxf(fold.onset,0.0))
		var angle := maxf(0.0,fold.opening-absf(fold.spin)*left)
		var room := absf(q.cross(fold.crease))*cos(angle)-absf(q.dot(fold.crease))*sin(angle)
		cost += maxf(0.0,BODY+fold.width+39-room)/9.0
	if not view.mirror and jump_distance(pos)>0.48: cost += 0.45
	return cost+danger*weight

func jump_distance(point: Vector2) -> float:
	var q := (point/view.span).abs()
	return maxf(q.x,q.y)
