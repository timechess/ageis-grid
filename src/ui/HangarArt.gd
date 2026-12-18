extends "InstrumentCase.gd"

# The port is still a 1920 x 1080 design. All fittings, including empty
# sockets, use the same Rect2 as Dock's input and keyboard hints.
func drydock(p: Vector2, fitted: PackedByteArray) -> void:
	halo(p,258,Color("3d8eac89"),2.2)
	for sy: int in [-1,1]:
		for sx: int in [-1,1]:
			var a := p+Vector2(155*sx,78*sy)
			var b := p+Vector2(101*sx,44*sy)
			var part := int(sx>0)+int(sy>0)*2
			var x := Vector2(1.0*sx,0)
			var y := Vector2(0,1.0*sy)
			for off: int in [-1,1]:
				var sink := y*off
				strip(a+sink*20,a+sink*29,Color("355368"),Color("030c14"),true)
				strip(b+sink*12,b+sink*21,Color("7192a6"),Color("132235"),false)
				edge(a+sink*21,b+sink*13,Color(COLD,0.59),1.8)
			edge(a,b,VOID,33)
			edge(a,b,Color("314959"),12)
			edge(a,b,Color("101d29"),7)
			for j in 2:
				var tone := GLASS if fitted[part*2+j] else BLUE
				var t := a-x*(6+j*8)-y*(4+j*5)
				edge(t+y*7,t-y*7,tone,3.5)
				if fitted[part*2+j]: halo(t,19,Color(tone,0.42))
	disc(p,146,Color("04111ddf"))
	arc(p,144,BLUE,2.0)
	arc(p,135,Color("1a3046"),12.0)
	arc(p,126,Color("506f86"),2.0)
	arc(p,120,VOID,8)
	arc(p,114,Color("3b657e"),1.7)
	halo(p,160,Color("26617f94"))
	for j in range(-4,5):
		var dx := j*22
		var reach := sqrt(111.0*111-dx*dx)
		edge(p+Vector2(dx,-reach),p+Vector2(dx,reach),Color("5e92ae2a"),1)
		edge(p+Vector2(-reach,dx),p+Vector2(reach,dx),Color("5e92ae2a"),1)
	for k in 8:
		var a := k*TAU/8-0.37
		arc(p,140,Color("446680"),3.0,a,a+0.74)
		arc(p,141,Color("b2c7d5"),1.35,a,a+0.37)
		arc(p,121,Color(BRASS,0.60),2,a+0.12,a+0.62)
		var v := Vector2.from_angle(a+0.37)
		edge(p+v*125,p+v*140,BRASS,2)
		disc(p+v*144,3.2,VOID)
		disc(p+v*144,1.8,BRASS)
		for j in range(1,9):
			var t := Vector2.from_angle(a+0.37+j*TAU/72)
			edge(p+t*128,p+t*(136 if j%3==0 else 132),Color(COLD,0.75),1.5)
	flush()

func socket(b: Rect2, cargo: bool, hot: bool, receive: bool) -> void:
	var p := b.position
	var q := b.end
	var m := b.get_center()
	var rim := GLASS if hot else (COLD if receive else Color("415e73"))
	film(b,VOID,Color("0c2938") if hot else Color("0c1c2c"))
	var top := b.position.y+4
	for i in range(12,int(b.size.x-32),11):
		var a := Vector2(p.x+i,top)
		edge(a+Vector2(18,0),a+Vector2(0,30),Color("6aadc111"),1.8)
	edge(p,Vector2(q.x,p.y),VOID,5)
	edge(Vector2(p.x,q.y),q,rim,1.7)
	for side: int in [-1,1]:
		var u := Vector2(side,0)
		var t := m+u*(b.size.x*0.5-1)
		edge(t-Vector2(0,b.size.y*0.5),t+Vector2(0,b.size.y*0.5),Color(rim,0.52),1.4)
		for sign_y: int in [-1,1]:
			var v := Vector2(0,sign_y)
			var a := t+v*(b.size.y*0.5-1)
			var span := 12 if cargo else 22
			tri(a,a-u*span,a-v*10,rim,Color(rim,0.32),Color("223e58"))
			edge(a-u*span,a,rim,2.0)
			edge(a,a-v*14,rim,1.9)
		if not cargo:
			for j in 3:
				var s := t-Vector2(0,5*j-5)-u*7
				edge(s,s-u*7,rim,1.3)
	if not hot and not receive:
		var v := Vector2(0,8) if cargo else Vector2(0,10)
		for j in 4:
			var d := Vector2.from_angle(j*PI/2)
			edge(m+d*4,m+d*v.y,rim,1.4)
		if not cargo:
			for j in 4:
				arc(m,18,Color(rim,0.56),1.3,PI/2*j+0.22,PI/2*j+1.35)
	else:
		halo(m,72,Color(GLASS,0.21),1.5)
		edge(p,Vector2(q.x,p.y),rim,1.9)
	flush()

func launch(b: Rect2, hot: bool) -> void:
	var m := b.get_center()
	var x := Vector2(b.size.x*0.5,0)
	var y := Vector2(0,b.size.y*0.5)
	var lamp := ICE if hot else GLASS
	halo(m,115,Color(GLASS,0.27 if hot else 0.12),2.9)
	film(b,Color("1a3548"),VOID)
	film(b.grow(-5),Color("236878") if hot else Color("164256"),Color("0b2336"))
	halo(m,78,Color(lamp,0.27 if hot else 0.13),3.8)
	for s: int in [-1,1]:
		var u := Vector2(s,0)
		var wing := m+x*s
		edge(wing-y,wing+y,Color("4b6f85"),2.5)
		for j: int in [-1,1]:
			var v := Vector2(0,j)
			var a := wing+y*j
			var point := m+u*80+v*4
			var root := a-v*11-u*12
			var tip := a-v*11-u*57
			tri(a,a-v*45,a-u*45,Color("507189"),VOID,BLUE)
			tri(root,point,tip,Color("648e9b"),Color(BRASS,0.78),Color("18394b"))
			edge(tip,point,Color(lamp,0.63),1.6)
			edge(a,a-u*202,lamp,2.1)
			edge(a-u*14-v*6,a-u*110-v*6,BRASS,1.7)
			for k in 3:
				var t := root-v*(k*9+2)
				edge(t,t-u*(47-k*11)-v*(9-k*2),Color(lamp,0.72-k*0.16),1.8)
			edge(m+u*119,m+u*154+v*21,BRASS,2.4)
			edge(m+u*110,m+u*145+v*20,Color(ICE,0.74),1.7)
		tick(m+u*98,4.4,10,ICE)
		halo(m+u*98,33,Color(lamp,0.65))
		edge(wing-u*7-y*0.37,wing-u*7+y*0.37,BRASS,3.0)
	flush()


# A silhouette on the daylight side of an orbital yard. Only painted when
# the pact column has room. The curve is sampled along x to keep both ends
# inside the column without a scissor rectangle.
func observatory() -> void:
	var base := Vector2(43,1022)
	for i in 74:
		var point := base+Vector2(fposmod(i*121.24,283),-fposmod(i*76.15,217))
		disc(point,1.9 if i%9==0 else 1.2,Color("b8ddeb66"))
		if i%9==0: halo(point,10,Color("7ee8fc38"))
	var sun := base+Vector2(195,-119)
	halo(sun,143,Color("5386ac97"))
	halo(sun,54,Color("c0b186b9"),2.65)
	var horizon := PackedVector2Array()
	for i in 49:
		var x := i*6
		horizon.append(base+Vector2(x,-63-0.36*x+0.00092*(x-66)*(x-66)))
	for k in 3:
		for j in horizon.size():
			var p := horizon[j]
			var strength := exp(-pow((p.x-sun.x)/62.0,2.0))
			var light := Color("6ca0be").lerp(Color("ffe4ad"),strength)
			if k==0: strip(p-Vector2(0,36),p,Color(light,0),Color(light,0.35),j==0)
			elif k==1: strip(p,p+Vector2(0,19),light,Color("2e5675"),j==0)
			else: strip(p+Vector2(0,19),Vector2(p.x,base.y),Color("2e5675"),Color("081524"),j==0)
	stroke(horizon,Color(ICE,0.67),1.9)
	for i in 53:
		var a := horizon[1+(i*31)%42]+Vector2(0,13+fposmod(i*19.57,51))
		var b := a+Vector2(4+i%19,-1.8-i%5)
		edge(a,b,Color("9fccdf25"),1+i%3)
	edge(sun-Vector2(74,0),sun+Vector2(74,0),Color("ffe9bb68"),1.2)
	halo(sun,58,Color("fff6d9ce"))
	disc(sun,4,Color("fff6d9"))
	for i in 14:
		var p := base+Vector2(6+i*21,-6)
		var w := 13.0+(i%2)*8
		var top := p-Vector2(0,9+fposmod(i*23.35,29))
		strip(p-Vector2(w*0.5,0),p+Vector2(w*0.5,0),VOID,VOID,true)
		strip(top-Vector2(w*0.5,0),top+Vector2(w*0.5,0),Color("0e222e"),Color("192c3a"),false)
		edge(top+Vector2(w*0.5,0),top+Vector2(w*0.5,12),Color("9fbab6"),1.3)
		var lamp := top+Vector2(0,6)
		disc(lamp,1.7,BRASS)
		halo(lamp,9,Color(BRASS,0.38))
	film(Rect2(base-Vector2(0,16),Vector2(288,16)),VOID,SHELL)
	for j in 2:
		var p := base+Vector2(65+j*159,0)
		var u := Vector2.RIGHT if j==0 else Vector2.LEFT
		var v := Vector2.UP*(1.0 if j==0 else 0.47)
		strip(p-u*28,p+u*28,VOID,VOID,true)
		strip(p-u*6+v*154,p+u*8+v*154,BLUE,Color("0b1a28"),false)
		edge(p+v*154,p+v*195,Color("1c3241"),3.5)
		edge(p+u*7+v*159,p+u*7+v*180,COLD,1.2)
		for k in 4:
			var h := p+v*(33+28*k)
			edge(h-u*24,h+u*24,VOID,6)
			edge(h-u*19+v*3,h+u*24+v*3,BLUE,1.7)
			edge(h+u*24+v*3,h+u*17+v*4,BRASS,2.2)
			if k<3: edge(h+u*21,h+u*8+v*27,VOID,2.6)
		var bridge := p+v*145
		edge(bridge-u*39,bridge+u*75,VOID,8)
		edge(bridge-u*37+v*3,bridge+u*74+v*3,COLD,1.5)
		edge(bridge,bridge+v*27,VOID,4)
		edge(bridge+v*27,bridge+u*67,Color("173144"),1.7)
		edge(bridge+u*65,bridge+u*65-v*37,VOID,1.6)
		for point: Vector2 in [p+v*196,bridge+u*74,bridge-u*37]:
			disc(point,1.8,BRASS)
			halo(point,12,Color(BRASS,0.73))
	flush()

func gauge(p: Vector2, key: int) -> void:
	var ink := Color("97bed3")
	var x := Vector2(10,0)
	var y := Vector2(0,10)
	match key:
		0:
			for dx: int in [-1,1]:
				for dy: int in [-1,1]:
					var pt := p+Vector2(dx,dy)*5.6
					tick(pt,5,5,ink)
		1:
			tick(p,4.5,11.2,ICE)
			for d: int in [-1,1]: edge(p+x*0.7*d,p+x*0.7*d+y*0.87,ink,1.9)
		2:
			for i in range(-1,2):
				var t := p+Vector2(i*6,0)
				edge(t+y*0.61,t-y*0.83,ink,1.9)
				edge(t+y*0.88,t+y,ink,1.9)
		3:
			arc(p,8.1,ink,1.7)
			for i in 4:
				var d := Vector2.from_angle(i*PI/2)
				edge(p+d*5,p+d*12,ink,1.9)
			disc(p,2.5,ICE)
		4:
			for i in range(-1,2):
				var t := p+Vector2(i*3.5,i*3.5)
				edge(t+Vector2(-7,8),t+Vector2(5,0)-y*0.9,ink,1.8)
			disc(p+Vector2(6,-8),3,ICE)
		5:
			stroke(PackedVector2Array([p-y,p-x*0.9-y*0.66,p-x*0.72+y*0.44,p+y,p+x*0.72+y*0.44,p+x*0.9-y*0.66,p-y]),ink,1.7)
			edge(p-x*0.45,p+x*0.45,ICE,1.7)
			edge(p-y*0.45,p+y*0.45,ICE,1.7)
		6:
			arc(p,9.5,ink,1.9,-1.1,4.6)
			edge(p,p-y*0.62,ICE,1.7)
			edge(p,p+x*0.56+y*0.28,ICE,1.7)
	rule(p.x+14,p.y+21,321,Color(BLUE,0.44),0.65)
	flush()


func rack(b: Rect2, ink: Color, hot: bool) -> void:
	var a := b.position+Vector2(7,8)
	var w := b.size.x-14
	var axis := b.get_center().x
	var y := b.position.y+72
	film(Rect2(a,Vector2(w,99)),Color(ink,0.085 if hot else 0.044),Color(ink,0))
	halo(Vector2(axis-19,y),88,Color(ink,0.27 if hot else 0.17),1.3)
	for s: int in [-1,1]:
		var p := Vector2(axis+s*(w*0.5-4),y)
		var t := p+Vector2(0,28)
		edge(p-Vector2(0,20),t,Color(ink,0.27),1.3)
		tick(p,2.2,5.2,Color(ink,0.61))
	var foot := b.end.y-52
	film(Rect2(a.x,foot, w,44),Color(VOID,0.64),Color(VOID,0))
	rule(a.x,foot,w,ink if hot else Color(ink,0.47),0.5)
	flush()
