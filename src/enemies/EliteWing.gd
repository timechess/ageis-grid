extends RefCounted
# Independent attack clocks. All red geometry uses the same ThreatZone for
# its preview and its hit test. Unit references form a tree (child -> owner).
const Unit := preload("FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const Zone := preload("res://src/combat/ThreatZone.gd")
const TYPES := ["p","c","v","s","r"]

static func pod(d: Variant, key: String, u: Unit, point: Vector2, time: int) -> Unit:
	var a: Unit = d.attachment(key,point,u)
	a.solid = false
	a.alarm = time
	return a

static func part(d: Variant, u: Unit, ship: Ship) -> void:
	if u.age>=u.alarm or not u.owner or u.owner.hp<=0:
		u.hp = 0
		return
	u.spin += 0.026
	if u.k=="buoy" and u.age%d.interval(54)==d.interval(54)-9:
		var host := u.owner as Unit
		var other: Unit = host.link
		if other and other.hp>0 and other.p.distance_squared_to(u.p)<470*470:
			other.guard = maxi(other.guard,21)
		else:
			host.guard = maxi(host.guard,21)
		d.cue_at("pin",u.p)
		var dir := u.p.direction_to(ship.pos)
		if d.stream:
			if dir.is_zero_approx(): dir = Vector2.RIGHT
			for i in range(-1,2):
				d.round_at(u.p,dir.rotated(i*0.29),420,d.Path.STRAIGHT)
		else:
			for side: int in [-1,1]:
				d.round_at(u.p,dir.rotated(side*0.39),440,d.Path.ARC,-side*0.011)

static func sever(d: Variant, u: Unit) -> void:
	var host := u.owner as Unit
	if not host or host.hp<=0: return
	if u.k=="buoy":
		var ally: Unit = host.link
		if ally and ally.hp>0:
			ally.guard = 0
			ally.exposed = maxi(ally.exposed,74)
		host.guard = 0
	if u.k=="mirror":
		for v: Unit in d.units:
			if v.owner==host and v.hp>0 and v!=u: return
	d.disrupt(host,95)

static func steer(d: Variant, u: Unit, ship: Ship) -> void:
	u.cd -= 1
	if u.disruption>0:
		u.cd = maxi(103,u.cd)
		return
	var dir := u.p.direction_to(ship.pos)
	if dir==Vector2.ZERO: dir = Vector2.LEFT
	var edge: Vector2 = d.half_size-Vector2.ONE*90
	var flight := ship.vel.limit_length(740)
	var lead := (ship.pos+flight*0.47).clamp(-edge,edge)
	if u.cd>74:
		u.face = u.face.slerp(dir,0.12)
		if u.age==1 or u.cd==147: u.home = d.flank_point(u,ship,800 if u.k in ["s","c"] else 525)
		d.move(u,u.home,215 if u.k!="p" else 354)
	if u.cd==74:
		u.face = dir
		u.exit_point = lead
		u.lock = u.p.direction_to(lead)
		if u.lock==Vector2.ZERO: u.lock = dir
		u.wind = u.lock.orthogonal()*u.flank
		d.cue_at("laser" if u.k in ["s","c"] else "warn",u.p)
		match u.k:
			"p":
				# An angled approach punishes continuing straight. The centre
				# becomes safe when the two jaw lines have passed one another.
				var end := (lead+u.lock*310).clamp(-edge,edge)
				u.exit_point = end
				for side: int in [-1,1]:
					var a := u.p+u.wind*side*132
					var b := end-u.wind*side*55
					var vise: Zone = d.zone("pincer",u,Zone.Shape.RAIL,a,b,24,74,21)
					vise.hurt_scale = 1.05
			"c":
				# Aim through the player's predicted path from two destructible facets.
				for side: int in [-1,1]:
					var pivot := (lead+u.wind*side*362-u.lock*180).clamp(-edge,edge)
					var glass := pod(d,"mirror",u,pivot,134)
					var point := pivot+pivot.direction_to(lead)*1980
					var z: Zone = d.zone("glass",glass,Zone.Shape.RAIL,pivot,point,17,74+side*10,20)
					z.anchor = u
					z.hurt_scale = 1.12
			"v":
				if d.voyage.light_wings(): return
				var inward := u.seq%2==0
				var ring: Zone = d.zone("tide",u,Zone.Shape.RIPPLE,u.p,u.lock.rotated(u.flank*0.52),17,74,96)
				ring.reach = 1270
				ring.breach = 0.82
				ring.inward = inward
			"s":
				# The only line that follows the pilot is the faint range finder
				# before this lock. Splitting to either side commits all three.
				var lead_dir := u.lock
				for n in 3:
					var offset: Vector2 = u.wind*[0.0,178.0,-178.0][n]
					var rail: Zone = d.zone("needle",u,Zone.Shape.RAIL,u.p+offset,u.p+offset+lead_dir*3500,12,74+n*21,12)
					rail.visible_from = n*13
					rail.hurt_scale = 1.32 if n==0 else 0.86
			"r":
				var ally: Unit
				var score := -INF
				for v: Unit in d.units:
					if v==u or v.hp<=0 or v.k in ["H","r"] or not d._main(v) or v.k in d.BOSSES: continue
					var worth := 1.0-v.hp/float(v.cap)+v.radius*0.005-u.p.distance_to(v.p)*0.00042
					if worth>score:
						ally = v
						score = worth
				u.link = ally
				var point := u.p.lerp(ally.p,0.78) if ally else (u.p+u.wind*180).clamp(-edge,edge)
				var beacon := pod(d,"buoy",u,point,173)
				if d.voyage.light_wings(): return
				var wave: Zone = d.zone("choir",beacon,Zone.Shape.RIPPLE,point,dir,12,74,77)
				wave.breach = 1.09
				wave.reach = 850
	if u.cd==22: d.cue_at("pin",u.p)
	if u.cd==0:
		u.recoil = 1.0
		d.cue_at("launch",u.p)
		match u.k:
			"p": u.ray = 30
			"s":
				# The centre shot forces a turn. Coming in behind it catches
				# an exposed hull before the sniper relocates.
				u.exposed = 81
			"v":
				if d.stream:
					# Sweep through the predicted line, then reverse on the next volley.
					for i in range(-3,4):
						var aim := u.lock.rotated(i*0.22-0.39*u.flank)
						d.round_at(u.p,aim,405,d.Path.ARC,0.009*u.flank)
				else:
					for i in 9:
						var a := u.lock.rotated((i-4)*0.46+PI)
						d.round_at(u.p,a,347,d.Path.ARC,0.008*u.flank)
			"c":
				for i: int in [-2,0,2]: d.round_at(u.p,u.face.rotated(i*0.14),402,d.Path.RETURN,0.017*u.flank)
			"r":
				for i in 5: d.round_at(u.p,u.face.rotated((i-2)*0.32),330,d.Path.BLOOM,0.36*u.flank)
	if u.ray>0:
		u.p = u.p.lerp(u.exit_point,1.0/u.ray)
		u.ray -= 1
		if u.ray==0: u.exposed = 72
	if u.cd<=-48:
		u.seq += 1
		u.flank *= -1
		u.cd = d.cycle(u.k)-48
