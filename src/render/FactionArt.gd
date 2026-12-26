extends "VectorInk.gd"

# The clock, armour and tracer use separate parts of the silhouette.
const P := preload("res://src/build/Pacts.gd")
const Wake := preload("Wake.gd")
const LILAC := Color("c5a7ff")
const COPPER := Color("fbb377")
const MINT := Color("60f5d7")
const WHITE := Color("f6fff8")
const STEEL := Color("7695ad")
const JADE := Color("b5ec88")
var chrono := 0.0
var fold := 0.0
var etch := 0.0
var flame := 0.0
var advanced := 0
var mixed := false
var sustaining := false
var free := false
var payment := -100
var pulse_start := -100
var pulse_end := -100

func clear() -> void:
	chrono = 0
	fold = 0
	etch = 0
	flame = 0
	advanced = 0
	mixed = false
	sustaining = false
	free = false
	payment = -100
	pulse_start = -100
	pulse_end = -100

static func level(p: P, id: int) -> float:
	if not p.active(id): return 0.
	# Geometry and discrete counts use exactly what an observer can read.
	# The underlying faction layers retain their original precision.
	var strength := .25+.75*clampf(p.layers[id]/240.,0.,1.)
	return roundi(strength*255.)/255.

func read(p: P, pulse: int, debt: bool, shield: float, tick: int) -> void:
	chrono = level(p,P.TIME)
	etch = level(p,P.ETCH)
	flame = level(p,P.FLAME)
	fold = level(p,P.FOLD)
	advanced = 0
	var active := 0
	for i in 6:
		if p.active(i):
			active += 1
			if p.advanced(i): advanced |= 1<<i
	mixed = active>1
	sustaining = debt
	free = pulse>0 or shield<=0 or (bool(advanced&(1<<P.FOLD)) and shield<p.shield*P.FOLD_FREE_BELOW)
	if pulse>0 and pulse_start<=pulse_end: pulse_start = tick
	if pulse==0 and pulse_start>pulse_end: pulse_end = tick

func pack(tick: int) -> PackedByteArray:
	var flags := int(mixed) | (int(sustaining)<<1) | (int(free)<<2)
	return PackedByteArray([roundi(chrono*255),roundi(etch*255),roundi(flame*255),roundi(fold*255),
		advanced,flags,clampi(tick-payment,0,99),clampi(tick-pulse_start,0,99),clampi(tick-pulse_end,0,99)])

func unpack(data: PackedByteArray, tick: int) -> void:
	clear()
	if data.size()!=9: return
	chrono = data[0]/255.0
	etch = data[1]/255.0
	flame = data[2]/255.0
	fold = data[3]/255.0
	advanced = data[4]
	mixed = bool(data[5]&1)
	sustaining = bool(data[5]&2)
	free = bool(data[5]&4)
	payment = tick-data[6]
	pulse_start = tick-data[7]
	pulse_end = tick-data[8]

func _facet(q: Vector2, axis: Vector2, width: float, tint: Color,opacity := 1.0) -> void:
	var n := axis.normalized().orthogonal()*width
	var tip := q+axis
	var joint := q+axis*0.38
	var steel := Color(STEEL,opacity)
	var face := Color(tint,opacity)
	tri(q,joint+n,tip,steel,face,Color(WHITE,opacity))
	tri(q,joint-n,tip,Color("081c30",opacity),steel,face)
	edge(joint+n,tip,Color(WHITE,.83*opacity),1.56)

func ship_fx(hull: Node2D, wake: Wake, tick: float, rapid: bool, hurt: int, steady: bool, gun := Vector2.ZERO) -> void:
	if not hull.visible or (chrono<=0 and fold<=0): return
	var axis := Vector2.from_angle(hull.rotation-PI/2)
	var p := hull.position
	var intensity := 1.0-smoothstep(0,10,hurt)
	if chrono>0 and intensity>0:
		var opacity := smoothstep(0,8,tick-pulse_start) if rapid else 1.0-smoothstep(0,15,tick-pulse_end)
		if opacity>0: _clock(p,wake,tick,opacity*intensity,steady)
	if fold>0 and intensity>0: _plates(p,axis,axis if gun.is_zero_approx() else gun,tick,steady,intensity)
	flush()

func _clock(p: Vector2, wake: Wake, tick: float, opacity: float, steady: bool) -> void:
	var tint := COPPER if sustaining else LILAC
	var count := 2+roundi(chrono*4)
	if not steady:
		var prev := p
		for i in range(1,mini(count*3+1,wake.samples)):
			var j := posmod(wake.head-i,Wake.MAX_POINTS)
			var left := wake.paths[2][j]
			var right := wake.paths[3][j]
			var mid := (left+right)*0.5
			if mid.distance_squared_to(prev)>160*160: break
			prev = mid
			if i%3 or mid.distance_squared_to(p)<36*36: continue
			var direction := (left-right).normalized().orthogonal()
			if direction.dot(wake.paths[0][j]-mid)>0: direction = -direction
			var alpha := opacity*(1-i/(count*3.0+3))*(0.38 if mixed else 0.65)
			# Separate shoulder, nacelle and keel silhouettes so the echoes
			# read as pieces of the ship, not a succession of warning arrows.
			var nose := mid+direction*56
			for wing: Vector2 in [left,right]:
				var root := mid.lerp(wing,0.32)+direction*22
				var shoulder := mid.lerp(wing,0.71)+direction*12
				tri(wing,shoulder,root,Color(tint,alpha*0.65),Color(tint,0),Color(WHITE,alpha*0.3))
				edge(wing,shoulder,Color(tint,alpha),2.6)
				edge(root,nose,Color(tint,alpha*0.72),2.2)
				edge(wing,wing-direction*17,Color(tint,alpha*0.62),1.8)
			edge(mid+direction*18,mid+direction*33,Color(WHITE,alpha*0.48),3.5)
	var bands := 2 if advanced&(1<<P.TIME) else 1
	var engage := 1.0 if steady else smoothstep(0,12,tick-pulse_start)
	var phase := 0.0 if steady else fposmod(tick/15.0,1.0)
	var step := floorf(tick/15.)+smoothstep(0,.36,phase)
	# The footprint still reads at a standstill, where all wing echoes
	# coincide. Layer count extends the rack, rank adds a counter-rotor.
	var growth := clampf((chrono-.25)/.75,0.,1.)
	var teeth := 4+roundi(6.*growth)
	var pitch := .137 if mixed else .16
	var span := (teeth-1)*pitch+.092
	for j in bands:
		var radius := 78+j*12+(1-opacity)*13
		var angle := .0 if steady else (step*.27+tick*.017)*(-1. if j==0 else .73)
		var weight := opacity*(.58 if mixed else .85)
		var tone := Color(tint if j==0 else LILAC,weight)
		for side in 2:
			var start := side*PI+angle+j*.36
			arc(p,radius,Color("130f27",.87*weight),7,start,start+span)
			arc(p,radius,tone,2.5,start,start+span)
			if economy and j: continue
			for k in teeth:
				var d := Vector2.from_angle(start+pitch*k)
				var heel := p+d*radius
				var end := heel+d*(8 if k%3==0 else 4)
				edge(heel,end,tone,2.2)
				if not j and k%3==0 and not economy:
					tri(heel,end,end+d.orthogonal()*4.2,Color(STEEL,weight),tone,Color(WHITE,weight*.88))
			if j>0 or economy: continue
			var normal := Vector2.from_angle(start)
			var along := normal.orthogonal()
			var center := p+normal*(radius+4+12*(1-engage))
			var heel := center+along*12
			var toe := center-along*7
			var steel := Color(STEEL,weight)
			tri(heel,center+normal*7,toe,steel,tone,Color(WHITE,weight))
			tri(heel,center-normal*6,toe,steel,Color("24253d",weight),tone)
			edge(heel,center+normal*7,Color(WHITE,weight),2.1)
	# A fixed pawl steps into the wheel. The two balance weights carry
	# the rotation even when several factions share the same silhouette.
	if not mixed and not economy:
		for side: int in [-1,1]:
			var axis := Vector2.UP*side
			var slip := (0.0 if steady else sin(PI*smoothstep(0,.46,phase)))
			var tip := p+axis*(76+(1-engage)*13+slip*6)
			var foot := tip+axis*20
			var cross := axis.orthogonal()
			tri(foot+cross*5,foot-cross*5,tip,Color(STEEL,opacity),Color(tint,opacity),Color(WHITE,opacity))
			edge(foot-cross*5,tip,Color(WHITE,.8*opacity),2.1)

func _plates(p: Vector2, axis: Vector2, gun: Vector2, tick: float, steady: bool, intensity: float) -> void:
	var dt := clampf((tick-payment)/8.,0,1)
	var count := 4 if advanced&(1<<P.FOLD) else 3
	var travel := 1.0-pow(1.-dt,2.4)
	var growth := clampf((fold-.25)/.75,0.,1.)
	var opened := sin(PI*travel)
	# Even the shortest stroke must clear the actual 52 px shield ring.
	# In reduced motion the plates roll in place, inside the shield.
	var lift := 0. if steady else (22.+14.*growth)*opened*(.88 if mixed else 1.)
	var roll := (.23+.59*growth)*opened*(.38 if steady else 1.)
	var lit := 1.0-smoothstep(.16,1,dt)
	var cold := STEEL if free else MINT
	var opacity := intensity*(.78 if mixed else 1.)
	for s: int in [-1,1]:
		var dest := p+gun*33+gun.orthogonal()*s*7
		for j in count:
			# Pivot around the thick part of the plate, behind the shield
			# and fuel readouts. The forward tips stay clear of the gun.
			var d := axis.rotated(s*((1.02 if mixed else .85)+.39*j))
			var q := p+d*(42.+lift)
			var arm := d.rotated(-s*(1.85-roll))*(15.+growth*6.+opened*(6.+growth*7.)*(.42 if steady else 1.))
			var tint := cold.lerp(WHITE,lit*(.32 if steady else .69))
			_facet(q-arm*.38,arm,4.0+fold*2.2+lit*1.3,tint,opacity)
			if opened>.04 and not economy:
				var seam := arm.normalized().orthogonal()*s
				edge(q-arm*.18+seam*3.6,q+arm*.24+seam*2.,Color("0a2436",opacity*opened),2.1)
			if dt>=1 or steady or (mixed and j!=1): continue
			var u := smoothstep(.041*j,.77+j*.065,dt)
			var n := gun.orthogonal()*s
			var source := q+arm*.27
			var mid := source.lerp(dest,u)+n*(7+8*fold)*sin(u*PI)
			var tip := mid.direction_to(dest)
			if tip.is_zero_approx(): continue
			var trailing := source.lerp(dest,u*u)
			tri(mid-tip.orthogonal()*2,mid+tip.orthogonal()*2,trailing,Color(MINT,lit*.77),Color(WHITE,lit*.71),Color(MINT,0))
			_facet(mid,tip*9,3,WHITE,lit*opacity)
		if lit>0 and not steady:
			edge(dest-gun*7,dest+gun*(9+fold*16),Color(MINT,.81*lit*opacity),3.1)

func round_fx(p: Vector2, v: Vector2, pulse: bool, reduced: bool) -> void:
	if fold>0:
		_facet(p-v*26,v*31,7+fold*3,MINT)
		for s: int in [-1,1]:
			var side := v.orthogonal()*s
			for j in (1 if mixed else 3):
				edge(p-v*(6+j*10)+side*(6+j*2),p-v*(21+j*10)+side*(9+j*2),MINT,2.3)
	if etch>0:
		tri(p+v*9,p-v*22+v.orthogonal()*4,p-v*22-v.orthogonal()*4,WHITE,JADE,JADE)
	if chrono>0 and pulse and not reduced:
		for i in (1 if mixed else 2):
			arc(p-v*(32+i*19),9+i*3,Color(LILAC,0.85-0.29*i),2,v.angle()+2.36,v.angle()+3.92)
