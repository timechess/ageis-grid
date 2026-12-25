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
	return 0.25+0.75*clampf(p.layers[id]/240.0,0,1) if p.active(id) else 0.0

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

func _facet(q: Vector2, axis: Vector2, width: float, tint: Color) -> void:
	var n := axis.normalized().orthogonal()*width
	var tip := q+axis
	var joint := q+axis*0.38
	tri(q,joint+n,tip,STEEL,tint,WHITE)
	tri(q,joint-n,tip,Color("081c30"),STEEL,tint)
	edge(joint+n,tip,Color(WHITE,0.83),1.35)

func ship_fx(hull: Node2D, wake: Wake, tick: float, rapid: bool, hurt: int, steady: bool) -> void:
	if not hull.visible or (chrono<=0 and fold<=0): return
	var axis := Vector2.from_angle(hull.rotation-PI/2)
	var p := hull.position
	var intensity := 1.0-smoothstep(0,10,hurt)
	if chrono>0 and intensity>0:
		var opacity := smoothstep(0,8,tick-pulse_start) if rapid else 1.0-smoothstep(0,15,tick-pulse_end)
		if opacity>0: _clock(p,wake,tick,opacity*intensity,steady)
	if fold>0 and intensity>0: _plates(p,axis,tick,steady)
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
	var bands := 2 if advanced&(1<<P.TIME) and not economy else 1
	for j in bands:
		var radius := 72+j*11+(1-opacity)*24
		var speed := -0.041 if j==0 else 0.029
		var angle := (0.0 if steady else tick*speed)+j*0.34
		for side in 2:
			var start := side*PI+angle
			var tone := Color(tint if j==0 else LILAC,opacity*(0.49 if mixed else 0.76))
			arc(p,radius,tone,2.0,start,start+1.09)
			for k in 7:
				var unit := Vector2.from_angle(start+0.16*k)
				edge(p+unit*radius,p+unit*(radius+(9 if k%3==0 else 4)),tone,2)

func _plates(p: Vector2, axis: Vector2, tick: float, steady: bool) -> void:
	var dt := clampf((tick-payment)/7.0,0,1)
	var count := 4 if advanced&(1<<P.FOLD) else 3
	for s: int in [-1,1]:
		for j in count:
			var d := axis.rotated(s*((1.02 if mixed else 0.52)+0.42*j))
			var q := p+d*43
			_facet(q,d.rotated(-s*1.86)*(12+fold*6),3.6+fold*1.8,MINT if not free else STEEL)
			if dt<1 and not steady and (not mixed or j==1):
				var dest := p+axis*35
				edge(q,dest,Color(MINT,0.30*(1-dt)),2)
				_facet(q.lerp(dest,dt),q.direction_to(dest)*11,3,WHITE)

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
