extends "Passages.gd"

# Shared collision edges, distinct moving matter inside them. The two quiet
# dashed edges mean "about to fire" across every family. Direction, tooth
# spacing, silhouettes and material colours remain readable without bloom.
const MATERIAL := {
	"sun_pass":"K","sun_echo":"K","intercept":"K","phase_K":"K",
	"silk":"J","tide":"J",
	"fang":"D","fire_gate":"D","scale_fall":"D",
	"dial":"O","second":"O","chime":"O","echo":"O","pendulum":"O","hour_mark":"O",
	"forge":"A","smelter":"A","ram_rail":"A","piston":"A",
	"string":"R","chord":"R","tremolo":"R","prelude":"R","unison":"R","phase_R":"R",
	"looking":"Y","shard":"Y","fold":"Y","prism":"Y","phase_Y":"Y",
}
const HOT := {"K":Color("ffb13d"),"J":Color("ff63ce"),"D":Color("ff5624"),
	"O":Color("f4a950"),"A":Color("ff792e"),"R":Color("ffcf65"),"Y":Color("cc73ff")}
var chevrons := StripPattern.new()
var weight := 1.0
var steady := false
var family := ""
var bounds := Vector2(1500,850)

func rail(z: Zone, hot: bool, color: Color, r: float) -> void:
	var key: String = family if z.tag in ["crown","afterstar"] else MATERIAL.get(z.tag,"")
	var ink: Color = HOT.get(key,color)
	var depth := z.age-z.windup
	if z.flight and hot:
		pass_head(z,key,ink)
		return
	if z.spent or depth>=z.duration:
		if z.flight:
			var age := smoothstep(0,15,depth-z.duration)
			edge(z.a,z.b,Color(ink,0.21*(1.0-age)),maxf(2.0,z.width*(1-age)*0.43))
			if not steady:
				var n := z.a.direction_to(z.b).orthogonal()*z.width*(1.0+age)
				for side: int in [-1,1]: dash(z.a+n*side,z.b+n*side,Color(ink,0.40*(1-age)),2,62)
		else: edge(z.a,z.b,Color("a5849e",0.20*color.a),2*z.width)
		return
	if not hot:
		forecast(z,key,ink,r)
		return
	var a := z.a
	var b := z.nozzle_tip() if z.tag=="fang" else z.b
	var n := a.direction_to(b).orthogonal()
	var w := z.width
	var phase := 0.32 if steady else (depth+weight)/float(z.duration)
	var flare := 0.0 if steady else 1.0-smoothstep(0,8,depth)
	if key=="R":
		edge(a,b,Color(BLACK,0.51),2*w)
		edge(a,b,Color(SEA,0.12+0.15*flare),2*w)
	else:
		edge(a,b,Color(ink,0.11+0.12*flare),2*w+34)
		edge(a,b,Color(ink,0.29+0.16*flare),2*w)
	match key:
		"J","R": strings(a,b,w,ink,phase,key=="J")
		"Y": glass(a,b,w,phase)
		"D": fire(a,b,w,phase,z.tag=="fire_gate")
		"O": clockwork(a,b,w,phase)
		"A": teeth(a,b,w,phase)
		"K": feathers(a,b,w,phase)
		_:
			edge(a,b,Color(ink.lightened(0.65),0.86),w*0.93)
			edge(a,b,IVORY,3)
			star(a,33,ink,t)
	# These rails have round end caps in ThreatZone.closest.
	for p: Vector2 in [a,b]:
		disc(p,w,Color(ink,0.24))
		arc(p,w,Color(ink,0.92),2.4)
	for side: int in [-1,1]:
		var offset := n*w*side
		edge(a+offset,b+offset,ink.lerp(IVORY,0.15+flare*0.55),3.1)
	if z.spin!=0 or z.slide!=Z: travel_marks(z,ink)

func forecast(z: Zone, key: String, ink: Color, r: float) -> void:
	var a := z.a
	var b := z.b
	var axis := a.direction_to(b)
	var n := axis.orthogonal()
	var length_ := a.distance_to(b)
	if length_<0.1: return
	var w := z.width
	var urgent := smoothstep(0.50,0.99,r)
	var rim := ink.lerp(CHERRY,0.19+0.46*urgent) if key else AMBER.lerp(CHERRY,urgent)
	var material := ink.lerp(IVORY,0.12+urgent*0.52)
	var count := clampi(roundi(length_/269),2,28)
	var pitch := length_/count
	edge(a,b,Color(BLACK,0.52),2*w+9)
	edge(a,b,Color(ink,0.07+0.13*urgent),2*w)
	for side: int in [-1,1]:
		var offset := n*side*w
		edge(a+offset,b+offset,Color(rim,0.40+0.36*r),3.2)
		dash(a+offset,b+offset,Color(rim,0.81+0.19*r),4.3,31)
	if z.flight:
		# The arrowheads start well inside the world even when the muzzle
		# and the destination are outside it.
		for j in count:
			var p := a+axis*pitch*(j+0.32+(0.0 if steady else 0.48*r))
			var h := n*(w*(0.9-0.45*r))
			var tip := p+axis*minf(pitch*0.28,67)
			tri(p-h,tip,p+h,Color(ink,0.03),Color(ink,0.23+urgent*0.28),Color(ink,0.03))
			stroke([p-h,tip,p+h],Color(material,0.6+0.34*r),3.6)
			if key=="K":
				var tail := tip-axis*29
				stroke([p-h-axis*29,tail,p+h-axis*29],Color(IVORY,0.57),2.3)
		if key=="K" or key=="D":
			var edge_p := entry_point(a,axis,bounds-Vector2.ONE*48)
			halo(edge_p,149,Color(ink,0.60))
			star(edge_p,23+24*urgent,ink,axis.angle())
		elif key=="Y": jewel(a,axis.angle(),38,17,IRIS,IVORY)
		elif key=="R": lamp(b,10+5*r,ink)
		return
	if z.spin!=0 or z.slide!=Z: travel_marks(z,ink)
	match key:
		"R","J":
			# Winding strings leave dark gaps between successive notes.
			edge(a,b,Color(material,0.58),1.9)
			for j in count:
				var p := a+axis*pitch*(j+0.5)
				if key=="J": disc(p,5+r*3,material)
				else:
					var h := n*maxf(4,w*(1-r)*0.86)
					edge(p-h,p+h,material,3)
					disc(p,4.8,IVORY)
		"Y":
			for j in count:
				var p := a+axis*pitch*(j+0.5)
				var left := p-axis*pitch*(0.2+0.23*r)
				var right := 2*p-left
				var h := n*w*(1.0-r*0.8)
				tri(left,p+h,right,Color(IRIS,0.05),Color(ink,0.61),Color(ROSE,0.35))
				stroke([left,p-h,right],Color(material,0.82),2.9)
		"O":
			for j in count*3:
				var p := a+axis*(j+0.5)*(pitch/3.0)
				var tall := j%3==1
				var h := w*(0.22+0.69*r)*(1.0 if tall else 0.41)
				edge(p-n*h,p+n*h,Color(material,0.94 if tall else 0.64),3.2)
			if z.tag not in ["dial","second"]: jewel(a,axis.angle(),25,12,ink,IVORY)
		"D","K":
			for j in count:
				var p := a+axis*pitch*(j+0.25)
				for side: int in [-1,1]:
					var back := p+n*w*side*0.8
					var tip := p+axis*pitch*(0.19+0.46*r)
					tri(back,p,tip,Color(FLARE,0),Color(ink,0.15),Color(material,0.52))
					edge(back,tip,material,2.5)
			if z.tag=="fang": halo(a,97+52*r,Color(FLARE,0.50+0.50*r))
		_:
			pointers(a,axis,n,w,length_,count,material,urgent,r)

func pointers(a: Vector2,u: Vector2,n: Vector2,radius: float,length: float,marks: int,light: Color,urgent: float,r: float) -> void:
	var arrow := clampf(radius*0.48,6.0,16.0)
	var reach := (radius-arrow)*pow(1.0-r,0.72)
	# Both rows have the same geometry. Translate them toward each
	# other as the countdown runs, without moving the outside rails.
	var pitch := length/marks
	var key := Vector4(pitch,arrow,3.0+urgent,pixel)
	if chevrons.shape!=key or chevrons.points.size()!=marks*8:
		var tip := preload("res://src/render/VectorInk.gd").new()
		tip.pixel = pixel
		tip.edge((Y-X)*arrow,Z,WHITE,key.z)
		tip.edge(Z,(Y+X)*arrow,WHITE,key.z)
		chevrons.shape = key
		chevrons.points.clear()
		chevrons.uv.clear()
		for j in marks:
			var xf := Transform2D(0.0,X*pitch*(j+0.5))
			chevrons.points.append_array(xf*tip.verts)
			chevrons.uv.append_array(tip.coords)
	for s: int in [-1,1]:
		var xf := Transform2D(u,n*s,a+n*reach*s)
		_stamp_strip(chevrons,xf,Color(light,0.69+0.3*r),2*marks,4)

func entry_point(p: Vector2, axis: Vector2, span: Vector2) -> Vector2:
	var at := 0.0
	for i in 2:
		if absf(axis[i])<0.001: continue
		at = maxf(at,(-signf(axis[i])*span[i]-p[i])/axis[i])
	return p+axis*at

func travel_marks(z: Zone, ink: Color) -> void:
	if z.tag in ["piston","tide"]: return
	var left := z.duration-1-maxi(0,z.age-z.windup)
	if left<3: return
	if z.spin:
		var v := z.pivot.direction_to(z.a if z.a.distance_to(z.pivot)>500 else z.b)
		var both := z.tag in ["fold","crown","afterstar"]
		for side in (2 if both else 1):
			var start := v.angle()+PI*side
			var radius := 655.0 if z.tag=="smelter" else minf(513,z.pivot.distance_to(z.b)*0.81)
			arc(z.pivot,radius,Color(ink,0.44),2.8,start,start+left*z.spin)
			for j in 4:
				var axis := dir(start+left*z.spin*(j+0.50)/4)
				var p := z.pivot+axis*radius
				var tip := p-axis.orthogonal()*17*signf(z.spin)
				stroke([p+axis*13,tip,p-axis*13],Color(ink,0.92-0.14*j),4)
	else:
		var delta := z.slide*left
		dash(z.a+delta,z.b+delta,Color(ink,0.32),2,29)
		for j in 5:
			var p := z.a.lerp(z.b,(j+0.5)/5.0)
			var v := delta.normalized()
			for k in 3:
				var q := p+v*(z.width+36+43*k)
				stroke([q+v.orthogonal()*15,q+v*13,q-v.orthogonal()*15],Color(ink,0.76-0.14*k),3.6)

# This trail follows the real per-step sweep, including when a pass is faster
# than one ship diameter. The luminous front alone is still dangerous.
func leading_edge(z: Zone) -> void:
	var p := z.point(z.age-1.0+weight)
	var v := z.a.direction_to(z.b)
	var a := v.angle()
	arc(p,z.width,Color(GOLD,0.96),4.5,a-PI*0.5,a+PI*0.5)
	if not steady:
		var nose := p+v*z.width
		star(nose,31,IVORY,a)
		for side: int in [-1,1]:
			var h := v.orthogonal()*z.width*side
			edge(p+h,p+h-v*194,Color(ICE,0.76),3)

func pass_head(z: Zone, key: String, ink: Color) -> void:
	var v := z.a.direction_to(z.b)
	var n := v.orthogonal()
	var p := z.point(z.age-1.0+weight)
	var a := z.point(z.age-1)
	var b := z.point(z.age)
	var w := z.width
	var tint := Color(ink,0.38 if z.spent else 1.0)
	var run := minf(p.distance_to(z.a),1240.0 if key=="K" else 701.0)
	var tail := p-v*run
	var near := Color(ink,0.08 if steady else 0.45)
	var fade := Color(ink,0)
	edge(a,b,Color(ink,0.14 if z.spent else 0.40),2*w)
	disc(b,w,Color(ink,0.2))
	for side: int in [-1,1]:
		var h := n*w*side
		if z.passage and not z.spent and p.distance_squared_to(z.b)>144:
			dash(p+h,z.b+h,Color(ink,0.58),3,48)
		edge(a+h,b+h,tint,3)
		if steady: continue
		tri(p,p+h,tail,Color(WHITE,0.58),near,fade)
		tri(tail,p+h,tail+h*1.4,fade,near,fade)
		for i in (5 if key=="K" else 2):
			var at := p+h*(0.18+i*0.19)
			var end := at-v*run*(0.80+0.19*cos(i*1.76))+h*(0.14+0.06*i)
			tri(at,at+h*0.06,end,Color(WHITE,0.83),ink,fade)
	halo(p,3.1*w,Color(ink,0.66))
	if key=="K":
		# A fan of sheared light on the two wingtips, with a cool contrail.
		for side: int in [-1,1]:
			var h := n*w*side
			var tip := p+v*w
			var fin := p+h-v*0.46*w
			tri(tip,fin,p-v*1.55*w,IVORY,tint,Color(BLUE,0.19))
			edge(tip,fin,WHITE,5)
			if not steady:
				tri(fin,fin+h*0.19,tail+h*1.8,ICE,Color(SEA,0.50),Color(BLUE,0.0))
				edge(fin,fin-v*minf(run,387)+h*0.24,Color(ICE,0.65),2.4)
	elif key=="Y":
		for i in 4:
			var h := n*(i-1.5)*w*0.39
			var mid := p+h-v*w*absf(i-1.5)
			tri(mid-n*w*0.19,mid+n*w*0.19,p+v*w*1.7,IRIS,ROSE,WHITE)
			edge(mid,p+v*w*1.7,ICE,2.2)
	elif key=="D":
		for j in 3: jewel(p-v*j*w*0.86,v.angle(),w*1.3,w*(0.81-j*0.21),FLARE,GOLD)
	elif key=="O":
		jewel(p,v.angle(),w*1.6,w*0.61,IRIS,IVORY)
		arc(p,w,ink,2.5)
	else:
		star(p,w*0.94,tint,v.angle())
		disc(p,w*0.34,IVORY)

func strings(a: Vector2, b: Vector2, w: float, ink: Color, phase: float, silk: bool) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var distance := a.distance_to(b)
	if distance<0.01: return
	var cycles := clampi(roundi(distance/388),2,17)
	var stride := 4 if economy else 8
	var samples := cycles*stride
	# The chord runs well beyond both edges. Keep the phase of the full
	# string but only tessellate its visible span plus two neighbours.
	var span := bounds.dot(v.abs())+w+28
	var offset := a.dot(v)
	var first := maxi(0,floori((-span-offset)*samples/distance)-2)
	var last := mini(samples,ceili((span-offset)*samples/distance)+2)
	if last<=first: return
	var width := w*0.81
	var swing := 0.78 if silk else 0.78+0.22*cos(phase*TAU*1.75)
	var one := PackedVector2Array()
	var two := PackedVector2Array()
	for i in range(first,last+1):
		var x := float(i)/samples
		var p := a.lerp(b,x)
		var y := sin(TAU*(x*cycles+phase*(1.0 if silk else 0.81)))
		var h := n*width*swing*y
		one.append(p+h)
		two.append(p-h if silk else p+n*width*cos(TAU*(x*cycles-phase*0.52)))
		if silk and i%stride==(1 if economy else 2):
			disc(p+h,6.2,ink)
			disc(p+h,3.1,WHITE)
		elif not silk and i%4==0:
			if economy: disc(p,5.6,IVORY)
			else: jewel(p,v.angle(),12,8,GOLD,IVORY)
			if i%stride==0: edge(p-n*w*0.93,p+n*w*0.93,Color(ICE,0.64),2.5)
	if not economy: curved_stroke(one,Color(ink,0.63),9)
	curved_stroke(one,IVORY,3.7)
	curved_stroke(two,ROSE if silk else ICE,4.1)
	if not silk: edge(a,b,Color(GOLD,0.80),2.5)

func glass(a: Vector2, b: Vector2, w: float, phase: float) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var count := clampi(roundi(a.distance_to(b)/(188 if economy else 128)),3,40)
	var step := (b-a)/count
	for i in count:
		var p := a+step*i
		var mid := p+step*(0.5+0.24*sin(i*2.7+TAU*phase))
		var h := n*w*(1 if i%2 else -1)
		var far := p+step
		tri(p,far,mid+h,Color(BLUE,0.73),Color(IRIS,0.36),WHITE)
		tri(p,far,mid-h,Color("651c82"),ROSE,IRIS)
		edge(p-h,mid+h,Color(ICE,0.90),2.4)
		edge(mid-h,far,Color(ROSE,0.76),2.7)
		if i%4==1: star(mid,13,IRIS,phase)

func fire(a: Vector2, b: Vector2, w: float, phase: float, front: bool) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var count := clampi(ceili(a.distance_to(b)/(133 if economy else 85)),1,41)
	var stride := (b-a)/count
	var core := PackedVector2Array()
	for i in count:
		var p := a+stride*i
		var g := 0.5+0.5*sin(i*3.7+phase*35)
		var root := p+n*w*(0.33-0.60*g)
		core.append(root)
		for side: int in [-1,1]:
			var end := p+stride
			var h := n*w*side
			var tip := end+h*(0.36+0.59*g)
			tri(root,p+h,tip,IVORY,Color(CHERRY,0.33),Color(FLARE,0.84))
			tri(root,tip,end,WHITE,Color(GOLD,0.2),FLARE)
			if not steady and not economy and i%3==1:
				var ash := p+h*(1.4+0.8*g)
				edge(ash,ash+v*(12+18*g),Color(GOLD,0.71),2.8)
		if front: edge(root-n*w*0.58,root+n*w*0.58,Color(IVORY,0.78),4)
	core.append(b)
	curved_stroke(core,Color(GOLD,0.83),w*0.74)
	curved_stroke(core,IVORY,5.2)
	halo(a,153,GOLD)
	star(b,w*0.97,IVORY,v.angle())

func clockwork(a: Vector2, b: Vector2, w: float, phase: float) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var count := clampi(roundi(a.distance_to(b)/54),4,70)
	edge(a,b,Color("502b38"),w*1.36)
	edge(a,b,Color(AMBER,0.66),w*1.01)
	edge(a,b,IVORY,3.6)
	for i in count:
		var p := a.lerp(b,(i+0.5)/count)
		var h := n*w*(0.92 if i%5==0 else 0.54)
		edge(p-h,p+h,IVORY,3.4 if i%5==0 else 1.9)
		if i%10==0: jewel(p,v.angle(),w*1.52,0.65*w,IRIS,WHITE)
	arc(a,w+4,GOLD,4)
	jewel(a,v.angle()+phase*PI,w,w*0.38,ROSE,IVORY)

func teeth(a: Vector2, b: Vector2, w: float, phase: float) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var count := clampi(roundi(a.distance_to(b)/138),3,40)
	var stride := (b-a)/count
	edge(a,b,Color("441b28",0.78),w*1.82)
	edge(a,b,Color(FLARE,0.67),w*0.84)
	for i in count:
		var q := a+stride*(i+0.5)
		for side: int in [-1,1]:
			var root := q+n*side*w
			var tip := q+n*side*w*(0.18+0.23*sin(i+phase*17))
			var h := stride*0.40
			tri(root-h,root+h,tip,Color("812d23"),FLARE,IVORY)
			stroke([root-h,tip,root+h],GOLD,3.5)
	edge(a,b,IVORY,w*0.12)

func feathers(a: Vector2, b: Vector2, w: float, phase: float) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var count := clampi(roundi(a.distance_to(b)/193),2,29)
	var stride := (b-a)/count
	for i in count:
		var p := a+stride*i
		for side: int in [-1,1]:
			var h := n*side*w
			var tip := p+stride*(0.72+phase*0.28)
			tri(p+h,p,tip,Color(GOLD,0.72),Color(BLUE,0.36),IVORY)
			edge(p+h,tip,IVORY,3.5)

func tide_path(z: Zone) -> void:
	if z.age>=z.windup+z.duration or z.spent: return
	var axis := z.slide.normalized()
	var across := z.a.direction_to(z.b)
	var gate := z.a-across*z.width
	var finish := gate+z.slide*(z.duration-1-maxi(z.age-z.windup,0))
	dash(gate,finish,Color(SEA,0.61),3,34)
	var front := gate if z.active() else gate+axis*83
	edge(front,front+(z.b-z.a),Color(ROSE,0.46),5.7)
	lamp(front,8,SEA)
	# Hanging barbs lift in order as the wave passes.
	for j in 9:
		var v := (j+0.5)/9.0
		var root := front.lerp(front+z.b-z.a,v)
		var rise := 0.67 if steady else 0.5+0.5*cos(t*6.5+j*0.89)
		var tip := root+axis*(49+143*rise)+across*45
		var path := curve(root,root+axis*69+across*76,tip-axis*46-across*68,tip,9)
		curved_stroke(path,Color(IRIS,0.19),12)
		curved_stroke(path,Color(ROSE,0.63),2.9)
		disc(tip,5,IVORY)
	for i in 4:
		var p := front-across*62+axis*(52+i*54)
		stroke([p-across*21,p+axis*18,p+across*21],Color(SEA,0.93-0.16*i),4)

func die(z: Zone, hot: bool, color: Color, r: float) -> void:
	var u := z.b*z.reach
	var v := z.b.orthogonal()*z.breach
	var quiet := z.spent or z.age>=z.windup+z.duration
	var ink := Color(AMBER.lerp(FLARE,r),color.a*(0.36 if quiet else 1.0))
	var block := Color("f1561c",color.a*(0.14 if not hot or quiet else 0.62))
	var p := z.a
	tri(p-u-v,p+u-v,p-u+v,block,block,block)
	tri(p+u+v,p+u-v,p-u+v,block,block,block)
	var face := PackedVector2Array([p-u-v,p+u-v,p+u+v,p-u+v,p-u-v])
	stroke(face,ink,4.5)
	if quiet: return
	var hit := smoothstep(0,9,z.age-z.windup)
	var offset := Vector2.UP*(1-smoothstep(0.74,1.0,r))*171 if not steady else Z
	for side: int in [-1,1]:
		var a := p-u+side*v
		var b := p+u+side*v
		for i in 9:
			var q := a.lerp(b,(i+0.5)/9.0)
			edge(q-u*0.05,q+u*0.036-v*0.21*side,ink,5)
		for end: Vector2 in [a,b]:
			edge(end,end+offset,Color(AMBER,0.46),2.4)
			if hot and not steady:
				for i in 4:
					var axis := p.direction_to(end).rotated((i-1.5)*0.37)
					var tip := end+axis*(146+59*sin(i*2.5))*hit
					edge(tip,tip+axis*23,Color(GOLD,1-hit),3.2)
	if not hot:
		dash(p-u+offset,p+u+offset,Color(AMBER,0.9),8.0,27)
		var x := u*0.45
		var y := v*0.44
		var q := p+offset
		tri(q-x-y,q+x-y,q-x+y,BLACK,ink,BLACK)
		tri(q+x+y,q+x-y,q-x+y,BLACK,ink,BLACK)
		stroke([q-x-y,q+x-y,q+x+y,q-x+y,q-x-y],IVORY,2.7)
		edge(p-u*r,p+u*r,ink,5)
	else:
		edge(p-u,p+u,Color(GOLD,0.94-hit*0.47),26)
		for i in 7:
			var at := p+u*((i-3)/3.0)
			var h := v*(1 if i%2==0 else -1)
			stroke([at,at+h*0.38-u*0.072,at+h*0.95],IVORY,4.7)
		halo(p,243,Color(FLARE,0.76))
