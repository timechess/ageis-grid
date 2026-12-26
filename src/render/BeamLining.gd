extends "VectorInk.gd"

# Interior materials for the three variable-width weapons. Only the body
# owns the extent and caps. Normalized cross-sections use that same width.
const PEARL := Color("f6fcff")
const BLUE := Color("3684c7")
const PURPLE := Color("674ba1")
const MINT := Color("95ffe6")
const GRAPHITE := Color("16384c")
const BRASS := Color("ffd88a")

func render(f: Dictionary,dir: Vector2,r: float,age: float,opacity: float,elite: bool,reduced: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var reach := a.distance_to(b)
	if r<5.5 or reach<21. or opacity<.01: return
	var w := dir.orthogonal()
	var run := age*(.28 if reduced else 1.)
	if f.kind==99:
		_strings(a,b,w,r,run,opacity,elite,reduced)
	else:
		for side: int in [-1,1]:
			var n := w*side
			if f.kind==85: _facets(a,dir,n,reach,r,run,side,opacity,elite)
			else: _latches(a,dir,n,reach,r,run,opacity,elite)
	flush()

func _facets(a: Vector2,v: Vector2,n: Vector2,length: float,r: float,t: float,side: int,opacity: float,elite: bool) -> void:
	var lit := Color(PEARL,opacity*.85)
	var under := Color(BLUE,opacity*.76)
	var pitch := 48.+r*.82
	var offset := fposmod((.23 if side>0 else .67)+2.6*t,1.)
	for i in range(-1,mini(39,ceili(length/pitch))):
		var base := (i+offset)*pitch
		var foot := a+v*clampf(base,0.,length)+n*r*.26
		var tip := a+v*clampf(base+pitch*.78,0.,length)+n*r*.89
		var heel := a+v*clampf(base+pitch*.41,0.,length)+n*r*.83
		tri(foot,heel,tip,Color(BLUE,0),under,lit)
		edge(heel,tip,Color(PEARL,opacity*.66),1.7)
		if elite:
			var notch := a+v*clampf(base+pitch*.22,0.,length)+n*r*.31
			tri(foot,notch,heel,lit,under,Color(PEARL,.17*opacity))
			edge(notch,tip,lit,1.8)
			edge(foot,heel,under,1.5)

func _strings(a: Vector2,b: Vector2,n: Vector2,r: float,t: float,opacity: float,elite: bool,reduced: bool) -> void:
	# Offset each braid by the actual bearing. The first and last point
	# stay fixed at the muzzle and the first struck surface.
	var phase := a.angle_to_point(b)*5.3-t*12.
	var steps := clampi(ceili(a.distance_to(b)/10.),14,63)
	var voices := 1 if reduced else (3 if elite else 2)
	for j in voices:
		var prev := a
		for i in range(1,steps+1):
			var u := float(i)/steps
			var turn := u*TAU*2.62+phase+TAU*j/voices
			var depth := .5+.5*cos(turn)
			var pos := a.lerp(b,u)+n*(r*.78*sin(turn)*sin(PI*u))
			var tint := PURPLE.lerp(PEARL,depth)
			edge(prev,pos,Color(tint,opacity*(.59+.35*depth)),1.6+depth*1.3)
			prev = pos

func _latches(a: Vector2,v: Vector2,n: Vector2,length: float,r: float,t: float,opacity: float,elite: bool) -> void:
	var dark := Color(GRAPHITE,opacity*.76)
	var lit := Color(MINT,opacity*.91)
	var pitch := 82.+r*.54
	var shift := fposmod(t*3.,1.)
	var size := minf(18.,r*.62)
	edge(a+n*r*.69,a+n*r*.69+v*length,dark,2.1)
	for i in range(-1,mini(34,ceili(length/pitch))):
		var dist := pitch*(i+shift)
		var start := a+v*clampf(dist,0,length)+n*r*.51
		var corner := a+v*clampf(dist+size,0,length)+n*r*.84
		var end := a+v*clampf(dist+size+pitch*.39,0,length)+n*r*.84
		var heel := a+v*clampf(dist+pitch*.39,0,length)+n*r*.51
		tri(start,corner,end,dark,lit,dark)
		tri(start,end,heel,dark,dark,lit)
		edge(corner,end,Color(PEARL,opacity),2.3)
		if elite:
			edge(start,corner,Color(BRASS,opacity),2.7)
			edge(heel,end,Color(BRASS,opacity),2.)
