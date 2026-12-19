extends RefCounted

# An elite that converts live allied projectiles into shootable chambers.
# Stored rounds never count as hits, blocks, grazes, or extra formation HP.
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Duel := preload("Duel.gd")
const LIMIT := 5
const LOAD := 117
const AIM := 54
const X := Vector2.RIGHT

static func chamber(d: Variant, shell: Unit, at: Vector2) -> void:
	var u: Unit = d.attachment("mote",at,shell)
	u.joint = shell.load
	u.solid = false
	u.home = at
	u.spin = (u.p-shell.p).angle()
	shell.load += 1

static func cartridges(d: Variant, shell: Unit) -> Array[Unit]:
	var motes: Array[Unit] = []
	for u: Unit in d.units:
		if u.hp>0 and u.k=="mote" and u.owner==shell: motes.append(u)
	return motes

static func orbit(d: Variant, u: Unit) -> void:
	var shell := u.owner as Unit
	if not shell or shell.hp<=0:
		u.hp = 0
		return
	if shell.cd<=AIM: return
	var angle := shell.spin+u.joint*TAU/LIMIT
	var v := Vector2.from_angle(angle)
	var edge: Vector2 = d.half_size-Vector2.ONE*(u.radius+2)
	var goal := (shell.p+v*(152+14*sin(u.age*0.068))).clamp(-edge,edge)
	u.p = u.home.lerp(goal,smoothstep(0.0,29.0,u.age))
	u.face = v
	u.spin = angle

static func pilot(d: Variant, u: Unit, ship: Duel.Model) -> void:
	if u.disruption: return
	if u.cd>AIM: u.spin += u.flank*(0.021 if u.cd>LOAD else 0.041)
	if u.cd>LOAD:
		# Sail toward the densest nearby stream. Approach the pilot's flank
		# when other ships provide no suitable ammunition.
		var sum := Vector2.ZERO
		var weight := 0
		var best: Duel.Threat
		var distance := 435.0
		for shot: Duel.Threat in d.active:
			if not shot.trail_blockable or shot.remaining<=0 or shot.pos.distance_to(ship.pos)<126: continue
			var gap := u.p.distance_to(shot.pos)
			if gap>820: continue
			sum += shot.pos
			weight += 1
			if gap<distance:
				best = shot
				distance = gap
		if weight>0: u.home = sum/weight
		elif u.age==1 or u.cd==mini(218,d.cycle("N")-1): u.home = d.flank_point(u,ship,760)
		var bounds: Vector2 = (d.half_size-Vector2.ONE*204).max(Vector2.ONE*50)
		d.move(u,u.home.clamp(-bounds,bounds),286)
		if best and u.load<LIMIT and u.age%10==0:
			best.remaining = 0
			chamber(d,u,best.pos)
			d.style.effect.emit("bloom",best.pos,best.velocity.normalized())
	elif u.cd==LOAD:
		while u.load<3: chamber(d,u,u.p)
		u.alarm = 1 if ship.vel.length()>340 else 0
		d.cue_at("warn",u.p)
	if u.cd==AIM:
		var motes := cartridges(d,u)
		for i in motes.size():
			var pearl := motes[i]
			var lead := 0.42 if u.alarm else 0.12
			var dest := ship.pos+ship.vel.limit_length(780)*lead
			var n := pearl.p.direction_to(dest)
			if n.is_zero_approx(): n = X
			# Faster ships see a predicted crossing fan. Stationary pilots
			# get a converging volley with gaps between the central spokes.
			pearl.lock = n.rotated((i-(motes.size()-1)*0.5)*0.16) if u.alarm else n

static func release(d: Variant, shell: Unit) -> void:
	for u in cartridges(d,shell):
		var step := 0.15 if shell.alarm else 0.32
		for j: int in [-1,0,1]:
			var dir := u.lock.rotated(j*step)
			if shell.alarm: d.round_at(u.p,dir,205,d.Path.IGNITE)
			else: d.round_at(u.p,dir,480,d.Path.ARC,0.009*j*shell.flank)
		u.hp = 0
	shell.exposed = 86
	shell.load = 0
	shell.flank *= -1

static func lost(d: Variant, u: Unit) -> void:
	var shell := u.owner as Unit
	if not shell or not shell.hp or shell.disruption: return
	# A pilot who shoots every stolen round early deserves the same opening
	# as one who breaks the final magazine during its aiming animation.
	if (shell.cd<=LOAD or shell.load>=3) and cartridges(d,shell).is_empty():
		d.disrupt(shell,128)
		shell.cd = d.interval(276)
