extends "res://src/combat/Sector.gd"

const Book := preload("DrillBook.gd")
const Cast := preload("DrillZone.gd")
const START := {"F":112,"U":158,"W":105,"I":137}
const TRACK := Book.DISK_DELAY+2*Book.STAMP_STEP
const VOLLEY := Book.FIXED+2*Book.BURST_STEP

# A transient plan owns no archive, faction progression or campaign RNG.
# Practice always uses 60 Hz. The two flights share a health budget, but
# the usual batch change clears their active fire and committed attacks.
static func plan(index: int) -> Voyage:
	if not index: return null
	var p := Voyage.new(1,RandomNumberGenerator.new())
	var group: String = Book.ROSTER[index]
	var paired := group.length()>1
	p.groups=PackedStringArray([group.left(2),group.right(2)] if paired else [group])
	p.hull_scale=0.75 if paired else 1.0
	p.hit_scale=0.82 if paired else 1.0
	p.total=0
	for team in p.groups: p.total+=p.strength(team)
	return p

func deploy(k: String,pos: Vector2,index: int) -> Unit:
	var u := super.deploy(k,pos,index)
	u.face=Vector2.LEFT
	u.cd=START[k]
	if waves[wave].length()>1:
		# Stagger launches. The opening stays reachable before the return pass.
		if k=="F": u.cd+=65
		if k=="I": u.cd+=60
	return u

func _drift(u: Unit,ship: Model,preferred: float,speed: float) -> void:
	# A firing drill teaches a weapon, so never plan a direct charge through
	# the pilot to reach a far flank. Slide along the wall on a cramped map.
	var outward := ship.pos.direction_to(u.p)
	if outward.is_zero_approx(): outward=-u.face
	var separation := u.p.distance_to(ship.pos)
	var radial := clampf((preferred-separation)/240.0,-1.0,1.0)
	var tangent := 0.82 if u.k=="F" else (0.35 if u.k=="U" else 0.57)
	var velocity := outward*radial + outward.orthogonal()*u.flank*tangent
	for wing in units:
		if wing==u or wing.hp<=0: continue
		var repel := 1.0-smoothstep(130,425,u.p.distance_to(wing.p))
		velocity+=wing.p.direction_to(u.p)*repel*1.7
	if separation<295: velocity=outward+outward.orthogonal()*0.72*u.flank
	move(u,u.p+velocity*speed/60.0,speed)
	var toward := u.p.direction_to(ship.pos)
	if not toward.is_zero_approx(): u.face=toward

func _reload(u: Unit,exposure: int) -> void:
	u.cd=cycle(u.k)
	u.flank *= -1
	u.seq+=1
	u.exposed=exposure
	u.alarm=0
	u.load=0

func pilot(u: Unit,ship: Model) -> void:
	u.cd-=1
	if u.k=="I":
		_scan(u,ship)
		return
	if u.k=="U":
		_press(u,ship)
		return
	if u.alarm>0:
		u.alarm-=1
		if u.alarm==Book.RETURN_TIME/2.0: u.exposed=79
		if u.alarm>0: return
	if u.cd>Book.READY:
		if u.k=="F": _drift(u,ship,935,294)
		else: _drift(u,ship,870,166)
		return
	if u.cd==Book.READY:
		if u.k=="F": _throw(u,ship)
		else: _door(u,ship)
		cue_at("warn",u.p)
	if u.cd==21: cue_at("pin",u.p)
	if u.cd==0:
		cue_at("launch",u.p)
		u.recoil=1
		_reload(u,0 if u.k=="F" else 67)
		if u.k=="F": u.alarm=Book.RETURN_TIME

func _throw(u: Unit,ship: Model) -> void:
	var edge := half_size-Vector2.ONE*HIT_RADIUS
	var lead := ship.pos+ship.vel.limit_length(720)*0.32
	var target := lead.clamp(-edge,edge)
	var axis := u.p.direction_to(target)
	if not axis.is_zero_approx(): u.face=axis
	var start := u.p+u.face*(u.radius+5)
	var reach := maxf(275,(target-start).dot(u.face))
	var bulge := clampf(reach*0.25,154,245)
	zones.append(Cast.scythe(u,start,start+u.face*reach,u.face.orthogonal()*u.flank*bulge))

static func _space(p: Vector2,dir: Vector2,bounds: Vector2) -> float:
	var available := 184.0
	for axis in 2:
		if absf(dir[axis])<0.0001: continue
		var clearance := bounds[axis]-signf(dir[axis])*p[axis]
		available=minf(available,clearance/absf(dir[axis]))
	return maxf(0.0,available)

func _door(u: Unit,ship: Model) -> void:
	var aim := u.p.direction_to(ship.pos)
	if not aim.is_zero_approx(): u.face=aim
	# Both gap boundaries need not be on-screen, but the centre at the
	# pilot's depth must be accessible without crossing the arena seam.
	var normal := u.face.orthogonal()*u.flank
	var bounds := half_size-Vector2.ONE*HIT_RADIUS
	var gap := _space(ship.pos,normal,bounds)
	if gap<184:
		var alternate := _space(ship.pos,-normal,bounds)
		if alternate>gap: gap = -alternate
	var distance := u.p.distance_to(ship.pos)
	var origin := u.p+u.face*(u.radius+29)+normal*gap
	var span := clampi(ceili(distance/Book.SLIDE)+31,69,191)
	for j: int in [-1,1]:
		zones.append(Cast.gate(u,origin,u.face,j,span))

func resolve_zones(ship: Model,start := ship.pos) -> void:
	super.resolve_zones(ship,start)
	for z: Cast in zones:
		if not z.spent or z.contact_tick>=0: continue
		z.contact_tick=z.age
		z.contact_point=z.closest(ship.pos)

func _press(u: Unit,ship: Model) -> void:
	if u.cd>TRACK:
		_drift(u,ship,930,121)
		return
	var delta := TRACK-u.cd
	if delta<=2*Book.STAMP_STEP and delta%Book.STAMP_STEP==0:
		zones.append(Cast.seal(u,ship.pos,floori(delta/float(Book.STAMP_STEP))))
		cue_at("warn",ship.pos)
	if u.cd<=2*Book.STAMP_STEP and u.cd%Book.STAMP_STEP==0:
		u.recoil=1.0
		for z in zones:
			if z.owner==u and z.age==z.windup-1: cue_at("launch",z.a)
		if u.cd==0: _reload(u,74)

func _scan(u: Unit,ship: Model) -> void:
	if u.alarm>0:
		u.alarm-=1
		if u.alarm<=2*Book.BURST_STEP and u.alarm%Book.BURST_STEP==0:
			if u.alarm==2*Book.BURST_STEP: cue_at("launch",u.p)
			bullet(u.p+u.face*(u.radius+6),u.face,900)
			u.recoil=1.0
			if not u.alarm: _reload(u,49)
		return
	if u.cd>Book.SCAN:
		_drift(u,ship,890,267)
		u.face=u.face.rotated(Book.sweep(u.flank,0.0)*(1.0-smoothstep(0,30,u.cd-Book.SCAN)))
		return
	if u.cd==Book.SCAN:
		u.lock=u.p.direction_to(ship.pos)
		if u.lock.is_zero_approx(): u.lock=u.face
		cue_at("warn",u.p)
	if u.cd<=0:
		_reload(u,87)
		return
	u.face=u.lock.rotated(Book.sweep(u.flank,1.0-u.cd/float(Book.SCAN)))
	var offset := ship.pos-u.p
	if offset.length_squared()<=Book.RANGE*Book.RANGE and absf(u.face.angle_to(offset))<=Book.FOV:
		u.load+=1
	else: u.load=maxi(0,u.load-2)
	if u.load>=Book.ACQUIRE:
		u.exit_point=ship.pos
		if not offset.is_zero_approx(): u.face=offset.normalized()
		u.alarm=VOLLEY
		cue_at("pin",u.p)
