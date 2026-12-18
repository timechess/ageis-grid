extends "res://src/render/VectorInk.gd"

# Local drawing units. Centrepieces occupy about 68% of the face, the seat
# only describes the socket. Broad planes survive at cargo size.
const DARK := Color("081524")
const IVORY := Color("fff6e1")
const O := Vector2.ZERO
const UP := Vector2.UP
const X := Vector2.RIGHT
const Y := Vector2.DOWN
const PEWTER := Color("adbfce")
const BLUED := Color("26394f")
const BRASS := Color("d7aa6e")
var tone := IVORY
var enamel := BLUED
var light := IVORY
var steel := PEWTER
var small := false

func alloy(ink: Color) -> void:
	tone = ink.lerp(Color("b6cbde"),0.095)
	light = tone.lerp(Color("fcffff"),0.74)
	enamel = Color("06101e").lerp(tone,0.26)
	steel = PEWTER.lerp(tone,0.13)

func facet(a: Vector2,b: Vector2,q: Vector2,e: Vector2,ink: Color) -> void:
	# The crest catches skylight, with a much darker return face.
	var shade := BLUED.lerp(ink,0.18)
	var bright := ink.lerp(IVORY,0.53)
	tri(a,b,q,bright,ink,ink.darkened(0.64))
	tri(a,q,e,ink.darkened(0.06),shade.darkened(0.42),shade)
	edge(a,b,bright,1.8)
	edge(a,q,Color(bright,0.75),1.4)

func gem(p: Vector2,h := 13.0,w := 8.0,a := 0.0) -> void:
	var v := Vector2.from_angle(a)
	var u := v.orthogonal()
	var tip := p+u*h
	var heel := p-u*h
	var left := p-v*w
	var right := p+v*w
	var ridge := p-u*h*0.18-v*w*0.16
	tri(tip,left,ridge,light,tone,IVORY)
	tri(tip,ridge,right,light,tone,enamel)
	tri(left,heel,ridge,tone.darkened(0.27),enamel,tone)
	tri(heel,right,ridge,enamel,tone,light)
	edge(tip,left,IVORY,1.5)
	edge(tip,ridge,Color.WHITE,2.0)

func pin(p: Vector2,r := 5.5) -> void:
	var space := 50-maxf(absf(p.x),absf(p.y))
	halo(p,minf(space,r*2.4),Color(tone,0.63))
	disc(p,r*1.08,DARK)
	disc(p,r,tone.darkened(0.32))
	disc(p-Y*r*0.15,r*0.82,tone)
	disc(p-Vector2(0.12,0.18)*r,r*0.54,IVORY)

func sun(p: Vector2,r: float,count: int,a := 0.0) -> void:
	for j in count:
		var v := Vector2.from_angle(a+TAU*j/count)
		var w := v.orthogonal()*r*(0.21 if count<=6 else 0.13)
		var tip := p+v*r
		tri(p+w,p-w,tip,tone,light,tone)
		tri(p,p-w,tip,enamel,tone,light)
	pin(p,r*0.23)

func orbit(r: float,count: int,from: float,length: float,width := 4.5) -> void:
	for j in count:
		var a := from+TAU*j/count
		arc(O,r,tone,width,a,a+length)

# Specular bands change with the angle of the ring, independent of the
# module tint. A diagonal glint cuts the upper left and lower right.
func arc(p: Vector2,r: float,ink: Color,width := 2.0,a := 0.0,b := TAU) -> void:
	var start := verts.size()
	super.arc(p,r,ink,width,a,b)
	if width<3.2 or r<6: return
	for i in range(start,verts.size(),2):
		var h := (verts[i+1]-p).dot(Vector2(0.67,0.74))/(r+width*0.55)
		var glint := 1.0-smoothstep(0.03,0.47,absf(h+0.49))
		var shadow := 0.16+0.44*smoothstep(-0.38,0.54,h)
		colors[i] = ink.darkened(shadow).lerp(ink,glint*0.87)
		colors[i+1] = ink.lerp(Color(IVORY,ink.a),0.25+glint*0.68)
	if not small and width>=5.0:
		super.arc(p,r+width*0.40,Color(light,0.71*ink.a),1.0,a,b)

func ticks(r: float,count: int,l: float,a := 0.0) -> void:
	for j in count:
		var v := Vector2.from_angle(a+TAU*j/count)
		edge(v*r,v*(r+l),light if j%3==0 else tone,3.0)

func path(points: PackedVector2Array,w := 5.0) -> void:
	stroke(points,enamel,w+1.8)
	for i in range(1,points.size()):
		bar(points[i-1],points[i],w)

func shard(p: Vector2,v: Vector2,w: float) -> void:
	var s := v.normalized().orthogonal()*w
	tri(p+s,p,p+v,tone,light,light)
	tri(p,p-s,p+v,steel,enamel,tone)
	edge(p+s,p+v,Color(IVORY,0.85),1.5)

func rib(a: Vector2,b: Vector2,w: float,ink: Color) -> void:
	var v := a.direction_to(b)
	var h := v.orthogonal()*w*0.5
	if h.dot(Vector2(-0.7,-1))<0: h = -h
	var rim := ink.lerp(IVORY,0.61)
	var dark := ink.lerp(DARK,0.68)
	tri(a+h,b+h,a,rim,ink,ink)
	tri(b+h,a,b,ink,ink,rim)
	tri(a-h,b-h,a,dark,ink.darkened(0.35),ink)
	tri(b-h,a,b,ink.darkened(0.35),ink,ink)
	edge(a+h,b+h,rim,1.35)

func bar(a: Vector2,b: Vector2,w := 6.0) -> void:
	rib(a,b,w,tone)

func dial(p: Vector2,r: float) -> void:
	disc(p,r+1.6,DARK)
	arc(p,r,steel,3.6)
	arc(p,r-3,tone,2.4,-2.67,-0.78)
	if not small:
		for j in 12:
			var v := Vector2.from_angle(j*PI/6)
			edge(p+v*(r-1),p+v*(r-(6 if j%3==0 else 4)),PEWTER,1.45)

func chassis(part: int) -> void:
	var shell := Color(steel,0.48)
	var inlay := Color(tone,0.38)
	halo(O,50,Color(tone,0.19))
	for j: int in [-1,1]:
		var u := X*j
		match part:
			0: # rifle slides
				var p := u*41
				edge(p-Y*20,p+Y*18,shell,2.1)
				edge(p+Y*18,p+Y*24-u*7,inlay,2.1)
				edge(p-Y*11,p-Y*24,shell,3.2)
			1: # engine fins
				var a := u*42-Y*11
				var b := u*32+Y*22
				tri(a,b,u*45+Y*8,Color(steel,0.42),Color(tone,0.32),Color(enamel,0.66))
				edge(b,u*15+Y*36,shell,1.9)
			2: # shield keel
				edge(u*39-Y*18,u*25-Y*30,shell,2.1)
				edge(u*39+Y*13,u*15+Y*35,inlay,2.1)
				tri(u*32+Y*20,u*9+Y*40,u*19+Y*36,shell,Color(tone,0.54),Color(steel,0.18))
			3: # gimbal
				var a := j*PI/2
				super.arc(O,41,shell,1.7,a-1.03,a+0.64)
				var v := Vector2.from_angle(a-0.11)
				edge(v*40,v*45,inlay,2.6)
			4: # dispatch punch
				for i: int in [-1,1]:
					var a := u*34+Y*i*9
					edge(a,u*11+Y*i*36,shell,1.9)
					edge(a+u*5,a+u*2+Y*i*5,inlay,2.8)

# Recessed enamel and polished lips. Avoid a glow strip around the
# silhouette, which obscures the cut-outs at 40–60 pixels.
func bowl(p: Vector2,r: float,ink: Color) -> void:
	disc(p,r+0.6,DARK)
	for i in 16:
		var a := Vector2.from_angle(i*PI/8)
		var b := Vector2.from_angle((i+1)*PI/8)
		var left := BLUED.lerp(ink,0.3+0.25*a.x)
		var right := BLUED.lerp(ink,0.3+0.25*b.x)
		tri(p,p+a*r,p+b*r,enamel.darkened(0.67),left,right)
	arc(p,r,ink,3.4)
	arc(p,r-2.3,Color(IVORY,0.64),1.5,0.37,1.95)

func vane(root: Vector2,tip: Vector2,h: float,sweep: float,ink: Color) -> void:
	var d := tip-root
	var u := d.normalized().orthogonal()
	var lead := root+d*0.28+u*(h+sweep)
	var rear := root+d*0.15-u*(h-sweep)
	var high := ink.lerp(IVORY,0.56)
	tri(tip,lead,root,high,ink,ink.darkened(0.51))
	tri(tip,root,rear,ink,ink.lerp(DARK,0.84),ink.lerp(BLUED,0.53))
	edge(tip,lead,high,1.8)
	edge(root,tip,Color(high,0.70),1.6)
	if h>6 and not small:
		edge(root.lerp(lead,0.61),lead.lerp(tip,0.60),ink.lerp(DARK,0.76),1.3)

func segment(p: Vector2,angle: float,outer: float,inner: float,span: float,ink: Color) -> void:
	var v := Vector2.from_angle(angle)
	var u := v.rotated(-span*0.5)
	var w := v.rotated(span*0.5)
	facet(p+u*outer,p+w*outer,p+w*inner,p+u*inner,ink)

func metal_star(p: Vector2,r: float,points: int,offset := 0.0) -> void:
	for i in points:
		var u := Vector2.from_angle(i*TAU/points+offset)
		vane(p,p+u*r,r*0.18,0,tone if i%2==0 else steel)
	pin(p,r*0.245)
