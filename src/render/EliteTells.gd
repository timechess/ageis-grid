extends "res://src/render/AttackSight.gd"

const MINT := Color("68f9d7")
const THREAD := Color("ff88bf")
const VIOLET := Color("c991ed")
const CHARGE := Color("ffe386")
const DARK := Color("181729")

# Separate firing positions and disarmable components. The stored pearl's
# lock is frozen at AIM. A running well still drifts until the burst tick.
static func burst_center(well: Sector.Unit) -> Vector2:
	var frames := maxi(0,Sector.WELL_BURST-well.age)
	return well.p+well.v*((1.0-pow(Sector.MINE_DRAG,frames))/(60.0*(1.0-Sector.MINE_DRAG)))

static func ready(u: Sector.Unit) -> int:
	var parent := u.owner as Sector.Unit
	if not parent or u.hp<=0 or parent.hp<=0 or parent.disruption>0: return -1
	return parent.cd if parent.cd>0 and parent.cd<=TELL else -1

func warn(d: Sector,u: Sector.Unit,here: Vector2,fraction: float) -> void:
	match u.k:
		"mote": _pearl(d,u,here,fraction)
		"knot": _knot(d,u,here)
		"well": _pull(d,u,here,fraction)
		"c","r","v": _spread(d,u,here)

# Keep the extra volley local. A long ray here would mask the mirrors'
# crossing or the opening in the ripple. The fan stops before its turn.
static func departures(u: Sector.Unit,wings: bool) -> PackedVector2Array:
	var axes := PackedVector2Array()
	if u.k=="v":
		if wings:
			for i in range(-3,4): axes.append(u.lock.rotated(i*0.22-0.39*u.flank))
		else:
			for i in range(-4,5): axes.append(u.lock.rotated(i*0.46+PI))
	elif u.k=="c":
		for i in range(-1,2): axes.append(u.face.rotated(i*0.28))
	else:
		for i in range(-2,3): axes.append(u.face.rotated(i*0.32))
	return axes

func _spread(d: Sector,u: Sector.Unit,p: Vector2) -> void:
	if u.cd>36 or u.cd<1 or u.disruption or not d.inside_arena(p,0): return
	if u.k=="v" and u.lock.is_zero_approx(): return
	var q := 1-u.cd/36.0
	var ink := AMBER.lerp(ROSE,smoothstep(0.45,0.88,q))
	for v in departures(u,d.wing_salvos()):
		var begin := p+v*(u.radius+13)
		var end := begin+v*(20+q*29 if u.k=="v" else 26+q*50)
		edge(begin,end,Color(INK,0.78),6)
		edge(begin,end,Color(ink,0.73),2.9)
		_nose(end,v,ink,11.5)

func _knot(d: Sector,u: Sector.Unit,p: Vector2) -> void:
	var eta := ready(u)
	if eta<=0 or not d.inside_arena(p,0): return
	var rise := 1-eta/float(TELL)
	var tint := AMBER.lerp(ROSE,smoothstep(0.46,0.82,rise))
	for i in 6:
		var n := Vector2.from_angle(i*TAU/6)
		var end := p+n*(73+72*rise)
		var at := p+n*43
		edge(at,end,Color(INK,0.8),5)
		dash(at,end,tint,2.7,14)
		_nose(end,n,tint,13)

func _pearl(d: Sector,u: Sector.Unit,p: Vector2,blend: float) -> void:
	var shell := u.owner as Sector.Unit
	if not shell or shell.hp<=0: return
	var eta := ready(u)
	var start := shell.at(blend)
	if eta<0:
		edge(start,p,Color(MINT,0.39),2.3)
		return
	var progress := 1-eta/float(TELL)
	var ink := AMBER.lerp(ROSE,smoothstep(0.55,0.9,progress))
	edge(start,p,Color(ink,0.41),2.5)
	if not d.inside_arena(p,0): return
	for j in range(-1,2):
		var dir := u.lock.rotated(j*(0.15 if shell.alarm else 0.32))
		var tint := Color(ink,0.55 if j else 0.85)
		if shell.alarm:
			# Stagger the ends of the fan so overlapping pearls still have
			# a single, identifiable centre. Only the centre marks ignition.
			dash(p+dir*36,p+dir*(172 if j else 281),tint,2.6,13)
			if not j:
				var tip := p+dir*(99+progress*42)
				_nose(tip,dir,ink,12)
				_nose(tip+dir*17,dir,ink,12)
		else:
			var path := Transform2D(dir.angle(),p)*bend(Sector.Path.ARC,480,0.009*j*shell.flank,24 if j else 30)
			for i in range(2,path.size(),2): edge(path[i-1],path[i],tint,2.7)
			if not j: _nose(path[5],path[4].direction_to(path[5]),ink,12)

func _pull(d: Sector,u: Sector.Unit,here: Vector2,blend: float) -> void:
	if u.age<Sector.MINE_ARM: return
	var clock := u.age-Sector.MINE_ARM+blend
	var radius := Sector.WELL_RANGE
	arc(here,radius,Color(VIOLET,0.32),2.2)
	# Broken arcs, with an open centre. Pull is not field damage.
	for j in 2:
		var portion := fposmod(clock/100.0+j*0.5,1.0)
		var r := lerpf(radius,54,portion)
		var ink := Color(VIOLET,0.38*sin(portion*PI))
		for i in 3:
			var a := i*TAU/3+clock*0.008+j
			var axis := Vector2.from_angle(a)
			arc(here,r,ink,2.6,a-0.84,a+0.84)
			var nose := here+axis*(r-10)
			var wing := axis.orthogonal()*11
			edge(nose,nose+axis*11+wing,ink,3)
			edge(nose,nose+axis*11-wing,ink,3)
	if not d.wing_salvos() or u.age>=Sector.WELL_BURST: return
	var left := Sector.WELL_BURST-u.age
	var aim := burst_center(u)
	var progress := 1-left/float(Sector.WELL_BURST-Sector.MINE_ARM)
	var tint := AMBER.lerp(ROSE,smoothstep(0.43,0.90,progress))
	for j in range(-1,2):
		var n := u.lock.rotated(j*Sector.SHARD_SPREAD)
		var stop := aim+n*(147+progress*219)
		dash(aim+n*34,stop,Color(tint,0.83),2.8,17)
		_nose(aim+n*(80+progress*86),n,tint,16)

func attachment(d: Sector,u: Sector.Unit,here: Vector2) -> void:
	if u.hp<=0: return
	if u.k=="well":
		_well(d,u,here)
		return
	var eta := ready(u)
	var ink := MINT if u.k=="mote" else THREAD
	if eta>0: ink = AMBER.lerp(ROSE,smoothstep(8,36,TELL-eta))
	var r := u.radius
	disc(here,r,DARK)
	arc(here,r,INK,6)
	arc(here,r,Color(ink,0.8),2.2)
	if u.k=="mote":
		var v := u.lock if eta>0 else u.face
		if v.is_zero_approx(): v = X
		for i in 3:
			var n := v.rotated(i*TAU/3)
			var root := here+n*11
			var lr := n.orthogonal()*9
			tri(root-lr,root+lr,here+n*r,ink,INK,IVORY)
			edge(root-lr,here+n*r,ink,1.9)
	else:
		for i in 3:
			var v := Vector2.from_angle(i*TAU/3)
			var a := here+v*27
			var b := here+v.rotated(TAU/3)*27
			edge(a,b,ink,2.8)
			edge(here-v*25,here-v*16,IVORY,3.5)
		if u.cap>0: arc(here,r-5,IVORY,2.4,-PI*0.5,TAU*u.hp/u.cap-PI*0.5)
	if eta>0: arc(here,r+5,ink,4.1,-PI/2,TAU*(1.0-eta/float(TELL))-PI/2)
	halo(here,36,Color(ink,0.69))
	disc(here,9,ink)
	disc(here,5 if not u.flash else 11,IVORY)

func _well(d: Sector,u: Sector.Unit,p: Vector2) -> void:
	var primed := u.age>=Sector.MINE_ARM
	var rim := ROSE if primed else AMBER
	var r := Sector.MINE_RADIUS
	disc(p,r,DARK)
	arc(p,r,INK,6)
	if primed: arc(p,r,ROSE,3.6)
	else:
		arc(p,r,Color(AMBER,0.41),2.4)
		arc(p,r,CHARGE,3.7,-PI/2,-PI/2+TAU*u.age/Sector.MINE_ARM)
	for i in 3:
		var n := Vector2.from_angle(TAU*i/3+u.age*0.031)
		var tip := p+n*23
		var pivot := p+n.orthogonal()*17
		tri(tip,pivot,p-n*10,VIOLET,DARK,INK)
		edge(tip,pivot,IVORY,2.3)
	disc(p,11,INK)
	arc(p,10,rim,3)
	if u.flash: disc(p,8,IVORY)
	if d.wing_salvos() and primed and u.age<Sector.WELL_BURST:
		disc(p,5,AMBER)
