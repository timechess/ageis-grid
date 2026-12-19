extends "DeckArt.gd"

# Title backdrop. Longitudes share joints, so the two faces of the ring
# remain aligned on an ultrawide canvas. Only traffic and beacons animate.
const AZURE := Color("81dcf2")
const NAV := Color("ffaf54")
const SPAN := PI/27.0
const INNER := 628.0
const PIER := Vector2(1621,413)
const SHADOW := Color("060d13")

static func station(a: float,r: float,z := 0.0) -> Vector2:
	return PIER+Vector2(-cos(a)*r+sin(a)*84.0,1.077*sin(a)*r)+Vector2(-0.87,0.42)*z

func panel(a: float,b: float,r: float,h: float,z: float,s: Color,d: Color) -> void:
	sheet(station(a,r,z),station(b,r,z),station(a,h,z),station(b,h,z),s,d)

func spar(a: float,b: float,r: float,ink: Color,width: float) -> void:
	edge(station(a,r),station(b,r),ink,width)

func bridge_deck() -> void:
	# An access ramp on the night side, in front of the planet's city lights.
	var p := Vector2(1404,1150)
	var slope := Vector2(0.895,-0.446)
	var normal := slope.orthogonal()
	# Far aerials and service cranes rise above the ramp.
	for j in 29:
		var base := p+slope*(71+j*36)
		var height := 14+posmod(j*71,46)
		var dark := Color("111e28")
		var a := base+normal*height
		edge(base-normal*46,a,dark,14.0+j%4*7.0)
		edge(a,a+normal*(j%7)*5,dark,3)
		if j%5==1:
			var tip := a+normal*(54+j*2)
			edge(a,tip,dark,9)
			edge(a+slope*27,tip-normal*32,dark,5)
			var arm := tip-normal*12
			edge(arm-slope*23,arm+slope*83,dark,7)
			edge(tip,arm+slope*73,dark,2)
			edge(tip+normal*4,tip+normal*22,dark,2)
			disc(tip+normal*22,2.5,NAV)
			halo(tip+normal*22,19,Color(NAV,0.57))
		for k in 3:
			if (j*3+k)%5==1: continue
			var light := a-normal*(k*8+8)
			edge(light,light+slope*5,Color("98c3c6"),1.4)
	var q := p+slope*1380
	sheet(p,q,p-normal*616,q-normal*616,Color("111d28"),SHADOW)
	for j in 16:
		var a := p+slope*(84*j)
		var b := a+slope*80
		sheet(a,b,a-normal*22,b-normal*22,Color("364752"),Color("0e151e"))
		for k in 5:
			var start := a-normal*24.0+slope*(k*16)
			var end := start-normal*102.0+slope*72
			edge(start,end,SHADOW,12.0)
			if k%2: edge(start,start-normal*8,Color("384957"),3.0)
		edge(a,b,Color("7896a3"),2.6)
		edge(a-normal*3,b-normal*3,SHADOW,2.5)
		if j%3: lamp(a+slope*10-normal*9,b-slope*50-normal*9,NAV if j%3==2 else ICE,2.3)
	rib(p-normal*119,q-normal*119,41,STEEL,SHADOW)
	edge(p-normal*98,q-normal*98,Color("455b66"),2.7)

func ring() -> void:
	for j in range(-17,17):
		var a := j*SPAN
		var b := a+SPAN
		var p := station(a,INNER+61)
		var q := station(b,INNER+61)
		var f := station(a,INNER+54,72)
		var g := station(b,INNER+54,72)
		# Recessed bow truss and ties behind the pressure hull.
		rib(f,g,22,Color("273742"),SHADOW)
		edge(f,p,SHADOW,19)
		edge(f,p,Color("263741"),7)
		edge(f,q,SHADOW,11)
		edge(f,q,Color("23313b"),3.6)
		edge(g,p,SHADOW,7)
		edge(g,p,Color("182836"),2)
		if j%2==0:
			var tip := f+Vector2(-21,-7)
			edge(f,tip,SHADOW,5)
			edge(tip,tip+Vector2(-36,-11),Color("314350"),1.5)
		# The cavity is offset from the facing slabs by the station's depth.
		var rim := INNER-15
		sheet(station(a,rim,-54),station(b,rim,-54),station(a,INNER+4),station(b,INNER+4),Color("203743"),SHADOW)
		for k in 6:
			var t := a+SPAN*k/6.0
			var v := station(t,rim,-51)
			var w := station(t,INNER)
			edge(v,w,Color("111c25"),9.0)
			if k%3==0:
				edge(v,w,Color("416371"),3.7)
				edge(v,v.lerp(w,0.40),Color("6b8d97"),2.3)
			elif j%5==2: edge(v.lerp(w,0.44),v.lerp(w,0.59),Color("bce6ec"),1.9)
		edge(station(a,rim,-56),station(b,rim,-56),Color("486270"),3)
		edge(station(a,rim,-57),station(b,rim,-57),Color("a9c3c7"),1.5)
	for j in range(-17,17):
		var a := j*SPAN
		var b := a+SPAN
		var cool := smoothstep(-0.65,0.8,a)
		var face := Color("1d303c").lerp(Color("536067"),cool*0.86)
		var trim := Color("497388").lerp(Color("eab17d"),cool*0.87)
		var outer := INNER+64
		panel(a,b,INNER,outer,0,face.darkened(0.15),SHADOW)
		panel(a,b,outer-8,outer+7,0,Color("1b2731"),SHADOW)
		spar(a,b,INNER,Color("141e24"),13)
		spar(a,b,INNER+4,trim,2)
		spar(a,b,outer-8,Color("354652"),1.7)
		spar(a,b,INNER+11,SHADOW,4)
		panel(a+0.004,b-0.005,INNER+16,outer-16,0,face.darkened(0.26 if j%3==0 else 0.05),SHADOW)
		spar(a+0.006,b-0.006,INNER+17,face.lightened(0.09),1.7)
		edge(station(a,INNER),station(a,outer),SHADOW,4)
		for k in 5:
			var t := a+0.01+k*0.021
			if j%3==0:
				edge(station(t,INNER+25),station(t,INNER+40),SHADOW,5)
			elif posmod(j+3*k,7)<4:
				spar(t,t+0.008,INNER+31,Color("8eafbf"),1.6)
				spar(t,t+0.005,INNER+36,Color("45778b"),1.6)
			if k==0 or k==4: disc(station(t,outer-13),2.1,Color("617381"))
		if j%3!=0:
			spar(a+0.014,b-0.016,INNER-1,Color("295466"),5.0)
			spar(a+0.014,b-0.016,INNER-1,Color("9bcdda"),2.2)
		else:
			panel(a+0.002,b-0.002,INNER-8,INNER+13,0,trim,face)
			for k in 4:
				edge(station(a+0.012+k*0.026,INNER-6),station(a+0.023+k*0.026,INNER+9),Color("18242d"),6)
	for j in range(-14,15,4):
		var a := j*SPAN
		var tint := NAV if j>2 else AZURE
		panel(a-0.023,a+0.023,INNER-27,INNER+68,0,Color("687881"),SHADOW)
		panel(a-0.019,a+0.019,INNER-24,INNER+65,0,Color("13222e"),SHADOW)
		panel(a-0.015,a+0.015,INNER-21,INNER+23,0,Color("3e5664"),Color("1e2d36"))
		lamp(station(a-0.009,INNER-18),station(a+0.009,INNER-18),tint,4.6)
		for k in 3:
			spar(a-0.011,a+0.011,INNER+32+k*7,Color("58717d"),2.4)

func draw(canvas: CanvasItem,at: Vector2,t: float) -> void:
	if idx.is_empty():
		ring()
		bridge_deck()
	c = canvas
	c.draw_set_transform(at)
	# Re-submit immutable mesh data while the scene is visible. No per-frame
	# vertex generation for the two thousand pieces of the shipyard.
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),idx,verts,colors,coords,PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())
	for j in range(-14,15,4):
		var point := station(j*SPAN,INNER-19)
		var shine := NAV if j>2 else AZURE
		var blink := 0.61+0.24*sin(t*1.7+j)
		Chart.glow(c,point,Vector2(56,46),Color(shine,blink*0.56))
		c.draw_line(point-Vector2(15,0),point+Vector2(51,0),Color(shine,0.56*blink),1.7,true)
	c.draw_set_transform(Vector2.ZERO)

const Chart := preload("StarChart.gd")
