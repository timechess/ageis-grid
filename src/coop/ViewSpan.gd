extends RefCounted

const Frame := preload("ViewFrame.gd")
const Logbook := preload("FlightLog.gd")
const Sector := Frame.Sector
const Model := Frame.Model
const Unit := Frame.Unit
var a: Frame
var b: Frame
var ticks := 1
var poses := []
var jump := Vector2.ZERO
var jump_step := Vector2.INF
var shots := {}
var units := []
var bullets := []
var zones := []
var joints := []
var world_time := 0
var intro := 0
var controls_used := 0
var new_rounds := []
var arrivals := []

func _init(first: Frame, last: Frame) -> void:
	a = first
	b = last
	ticks = maxi(1,b.tick-a.tick)
	world_time = a.sector.time
	intro = a.sector.intro
	_pilot()
	if a.sector.relief:
		for flight in a.sector.relief.flights: arrivals.append([flight,flight.elapsed])
	shots = a.shots.duplicate()
	shots.merge(b.shots,true)
	# A missing round that does not have a recent retire event must not
	# survive a discontinuity. Late joiners never need an earlier key.
	for id: int in a.shots:
		if not b.shots.has(id):
			shots[id].stop = mini(shots[id].stop,b.tick)
		elif shots[id].info.has("guide") and shots[id].stop>a.tick:
			# Replace just this interpolation span, never a shared keyframe.
			var shot: Dictionary = shots[id].duplicate()
			var stop := mini(b.tick,shot.stop)
			if stop<=a.tick: continue
			var from: Vector2 = shot.p+a.shots[id].v*((a.tick-shot.start+1)/60.0)
			var to: Vector2 = shot.p+shot.v*((stop-shot.start+1)/60.0)
			shot.v = (to-from)*(60.0/(stop-a.tick))
			shot.p = from-shot.v*((a.tick-shot.start+1)/60.0)
			shots[id] = shot
	for id: int in a.ids:
		var u: Unit = a.ids[id]
		if not b.ids.has(id): continue
		var v: Unit = b.ids[id]
		if u.k!=v.k or u.p.distance_to(v.p)>maxf(140,48*ticks): continue
		units.append([u,v,u.p,u.p-u.prev,u.face,u.lock,u.recoil,u.spin,u.heading,u.age,u.cd,u.ray])
	for id: int in a.zones:
		var z: Sector.Zone = a.zones[id]
		if b.zones.has(id): zones.append([z,b.zones[id],z.a,z.b,z.age])
	var boss := a.sector.boss
	if boss and b.sector.boss and boss.core.k==b.sector.boss.core.k and boss.phase==b.sector.boss.phase:
		for name: String in Frame.BOSS_FIELDS+Frame.POSE[boss.core.k]:
			var start: Variant = boss.get(name)
			var finish: Variant = b.sector.boss.get(name)
			if typeof(start)!=typeof(finish): continue
			if start is Array and start.size()==finish.size(): joints.append([name,start.duplicate(),finish])
			elif start is float or start is Vector2: joints.append([name,start,finish])
	for id: int in a.threats:
		var r: Sector.Threat = a.threats[id]
		bullets.append([r,b.threats.get(id),r.pos,r.velocity,r.age,r.remaining])
	for id: int in b.threats:
		if a.threats.has(id): continue
		var dest: Sector.Threat = b.threats[id]
		var spawn := maxi(0,ticks-maxi(0,dest.age-1))
		var shot := Sector.Threat.new()
		shot.id = id
		shot.kind = dest.kind
		shot.radius = dest.radius
		shot.velocity = dest.velocity
		shot.pattern = dest.pattern
		shot.seeking = dest.seeking
		shot.motif = dest.motif
		shot.curve = dest.curve
		shot.end = dest.end
		shot.departure = dest.departure
		new_rounds.append([shot,dest,spawn])

# Use the pilot's resolved phase. The cursor history before an anchor
# is unavailable to the replay and a quantized turn may cross a threshold.
static func _pose(m: Model,controls: PackedByteArray,at: int) -> Array:
	var flags := controls.decode_u16(at) if at>=0 else 0
	return [m.pos,m.vel,m.heading,m.gun,m.thrust,m.exhaust_dir,m.burst,m.boosted,m.drift_ready,m.shot,flags>>11]

func _pilot() -> void:
	var model := Model.new()
	model.tune = a.craft.tune
	Frame._read(model,Frame.SHIP,Frame._sample(a.craft,Frame.SHIP))
	var span := Model.Tuning.flight_span(a.sector.arena_size)
	var target := b.craft.pos
	if not a.sector.mirror:
		jump = ((model.pos-target)/span).round()*span
		target += jump
	poses.append(_pose(model,a.controls,a.controls.size()-Logbook.STRIDE))
	var advance := b.controls.size()-ticks*Logbook.STRIDE
	# Simulate input only over the tiny interval being painted. Use the
	# observed endpoints if a burst loss exceeded the redundant history.
	if a!=b and advance>=0:
		for at in range(advance,b.controls.size(),Logbook.STRIDE):
			Logbook.replay(model,b.controls,at)
			poses.append(_pose(model,b.controls,at))
			controls_used += 1
		var miss := target-model.pos
		for j in range(1,ticks):
			poses[j][0] += miss*smoothstep(0,ticks,j)
		poses.pop_back()
	var final := _pose(b.craft,b.controls,b.controls.size()-Logbook.STRIDE)
	final[0] = target
	poses.append(final)
	if jump!=Vector2.ZERO:
		# Only fold a crossing confirmed by the two keyframes. A grazing
		# flight inside the entry band can stay on the same side.
		for j in range(1,poses.size()):
			var shift := Model.Tuning.crossing(poses[j][0],poses[j][1],a.sector.arena_size)
			for axis in 2:
				if jump[axis]!=0 and (shift[axis]*jump[axis]>0 or j==poses.size()-1):
					jump_step[axis] = minf(jump_step[axis],j)

func pilot(ship: Model, elapsed: float) -> int:
	var f := clampf(elapsed/ticks,0,1)*(poses.size()-1)
	var i := mini(floori(f),poses.size()-2)
	var t := f-i
	var old: Array = poses[i]
	var next: Array = poses[i+1]
	ship.pos = old[0].lerp(next[0],t)
	if f>=jump_step.x: ship.pos.x -= jump.x
	if f>=jump_step.y: ship.pos.y -= jump.y
	ship.vel = old[1].lerp(next[1],t)
	ship.heading = old[2].slerp(next[2],t)
	ship.gun = old[3].slerp(next[3],t)
	ship.thrust = old[4].lerp(next[4],t)
	ship.exhaust_dir = old[5].slerp(next[5],t)
	ship.burst = lerpf(old[6],next[6],t)
	var pose: Array = old if t<0.5 else next
	ship.boosted = pose[7]
	ship.drift_ready = pose[8]
	ship.shot = pose[9]
	return pose[10]

# Endpoint tangents use one physical step. Bound them near impacts so a
# correction, sharp bounce or paused enemy cannot overshoot its endpoints.
static func curve(p: Vector2, q: Vector2, start: Vector2, end: Vector2, t: float) -> Vector2:
	var distance := p.distance_to(q)
	if distance<0.001: return p
	var reach := distance*1.5
	return p.lerp(q,t*t*(3-2*t))+t*(1-t)*((1-t)*start.limit_length(reach)-t*end.limit_length(reach))

func sample(t: float) -> void:
	if a==b: return
	var step := t*ticks
	var world := a.sector
	for row: Array in arrivals:
		var flight: Sector.Relay.Arrival = row[0]
		var age := minf(Sector.Light.FLIGHT,row[1]+step)
		flight.elapsed = roundi(age)
		flight.pose(age)
	world.time = roundi(lerpf(world_time,b.sector.time,t))
	world.intro = roundi(lerpf(intro,b.sector.intro,t)) if b.sector.intro<=intro else intro
	for row: Array in units:
		var u: Unit = row[0]
		var v: Unit = row[1]
		u.p = curve(row[2],v.p,row[3]*ticks,(v.p-v.prev)*ticks,t)
		u.prev = u.p-row[3].lerp(v.p-v.prev,t)
		u.face = row[4].slerp(v.face,t)
		u.lock = row[5].slerp(v.lock,t)
		u.recoil = lerpf(row[6],v.recoil,t)
		u.spin = lerp_angle(row[7],v.spin,t)
		u.heading = lerp_angle(row[8],v.heading,t)
		u.age = roundi(lerpf(row[9],v.age,t))
		if v.cd<=row[10]: u.cd = roundi(lerpf(row[10],v.cd,t))
		if v.ray<=row[11]: u.ray = roundi(lerpf(row[11],v.ray,t))
	var course := Vector2.ZERO
	for row: Array in zones:
		var z: Sector.Zone = row[0]
		var v: Sector.Zone = row[1]
		z.a = row[2].lerp(v.a,t)
		z.b = row[3].lerp(v.b,t)
		z.age = roundi(lerpf(row[4],v.age,t))
		# A sun pass can cross an entire viewport between anchors. Interpolate
		# the committed course, never the turn outside the playing field.
		if z.passage and z.flight and z.active() and world.boss and world.boss.core.k=="K":
			var body := world.boss.core
			var at := lerpf(row[4],v.age,t)
			body.p = z.point(at)
			body.prev = z.point(at-1.0)
			course = z.a.direction_to(z.b)
			body.face = course
	for row: Array in joints:
		if row[1] is Array:
			var list: Array = world.boss.get(row[0])
			for j in list.size(): list[j] = row[1][j].lerp(row[2][j],t)
		elif row[1] is Vector2: world.boss.set(row[0],row[1].lerp(row[2],t))
		elif row[0] in ["orientation","theta"]: world.boss.set(row[0],lerp_angle(row[1],row[2],t))
		else: world.boss.set(row[0],lerpf(row[1],row[2],t))
	# Keep the actual sprite on the course as well as its face vector.
	if course!=Vector2.ZERO: world.boss.orientation = course.angle()
	world.active.clear()
	for row: Array in bullets:
		var shot: Sector.Threat = row[0]
		var next: Sector.Threat = row[1]
		if next:
			shot.velocity = row[3].lerp(next.velocity,t)
			shot.pos = curve(row[2],next.pos,row[3]*(ticks/60.0),next.velocity*(ticks/60.0),t)
			shot.age = roundi(lerpf(row[4],next.age,t))
			shot.remaining = roundi(lerpf(row[5],next.remaining,t))
		else:
			if step>=row[5] or t>=1 or a.tick+step>=b.intercepts.get(shot.id,b.tick): continue
			shot.pos = row[2]+row[3]*(step/60.0)
		shot.previous = shot.pos-shot.velocity/60.0
		world.active.append(shot)
	for row: Array in new_rounds:
		if step<row[2]: continue
		var shot: Sector.Threat = row[0]
		var next: Sector.Threat = row[1]
		shot.age = maxi(0,next.age-roundi(ticks-step))
		shot.remaining = next.remaining+roundi(ticks-step)
		shot.pos = next.pos-next.velocity*((ticks-step)/60.0)
		shot.previous = shot.pos-shot.velocity/60.0
		world.active.append(shot)
