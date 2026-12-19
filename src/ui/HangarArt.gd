extends "DeckArt.gd"

# The side stations are fixed to the hull. The central well stays open, with
# a rail above the stores and one uninterrupted lip beneath the prices.
func bridge(view: Rect2) -> void:
	film(view,GRAPHITE,BED)
	var width := view.size.x
	var x := view.position.x
	film(Rect2(x,0,width,92),Color("273239"),Color("10181e"))
	edge(Vector2(x,89),Vector2(view.end.x,89),BED,7)
	edge(Vector2(x,92),Vector2(view.end.x,92),RIM,1.7)
	film(Rect2(x,95,338-x,976),Color("18242b"),Color("0b1319"))
	film(Rect2(1483,95,view.end.x-1483,976),Color("1b262e"),Color("0b1319"))
	spine(340,93,1051,-1)
	spine(1479,93,1051,1)
	film(Rect2(348,94,1123,367),Color("071016"),Color("141f28"))
	# Recess above the rack. The coaming is behind the ten cargo positions.
	film(Rect2(348,445,1123,161),Color("182228"),Color("0a1016"))
	film(Rect2(348,487,1123,116),BED,Color("17242c"))
	edge(Vector2(350,486),Vector2(1470,486),Color("465660"),1.5)
	film(Rect2(348,612,1123,384),Color("182329"),Color("0b1319"))
	rib(Vector2(344,612),Vector2(1475,612),12,RIM,GRAPHITE)
	edge(Vector2(344,606),Vector2(1475,606),Color("7e8a8d"),1.6)
	for side: int in [-1,1]:
		var at := Vector2(909+side*551,611)
		screw(at)
		screw(at-Vector2(side*19,0))
	# One shared carriage track above the goods.
	film(Rect2(351,685,1116,9),Color("46525d"),Color("0c1217"))
	edge(Vector2(350,685),Vector2(1469,685),RIM,1.4)
	edge(Vector2(350,693),Vector2(1469,693),BED,4)
	film(Rect2(350,935,1120,54),Color("222d32"),Color("12191f"))
	edge(Vector2(350,935),Vector2(1470,935),RIM,1.6)
	edge(Vector2(350,990),Vector2(1470,990),Color("3a4851"),2)
	slashes(Vector2(33,66),3,SAFFRON,9,37)
	slashes(Vector2(348,1051),6,Color("505e63"),13,12)
	edge(Vector2(441,1045),Vector2(1466,1045),STEEL,2)
	flush()

func route(wave: int,bosses: Array) -> void:
	var base := Vector2(368,71)
	for j in 15:
		var pt := base+Vector2(j*26,0)
		var ink := SIGNAL if j<wave else Color("4a5961")
		if j==wave-1: ink = SAFFRON
		if j+1 in bosses:
			tick(pt+Vector2(9,0),9,8,ink)
		else: edge(pt,pt+Vector2(18,0),ink,5 if j==wave-1 else 3)
		if j==wave-1:
			halo(pt+Vector2(9,0),17,Color(ink,0.37),2)
			tri(pt+Vector2(9,-5),pt+Vector2(4,-11),pt+Vector2(14,-11),ink,ink,ink)
	flush()

func drydock(p: Vector2, fitted: PackedByteArray) -> void:
	halo(p,223,Color("456c807e"),1.85)
	# Vertical launch rails with alternating approach lights. The lit cross
	# beams meet the four pairs of hardpoints at their actual heights.
	for side: int in [-1,1]:
		var u := Vector2(side,0)
		var axis := p+u*114
		var y := Vector2(0,170)
		sheet(axis-y-u*24,axis-y+u*20,axis+y-u*24,axis+y+u*20,Color("141e25"),BED)
		for k in 7:
			var a := axis+Vector2(0,-153+k*48)
			edge(a-u*12,a+u*12,Color("233037"),29)
			edge(a-u*14,a-u*14+Vector2(0,31),RIM,1.4)
		edge(axis-y+u*23,axis+y+u*23,STEEL,4)
		var line := p+u*73
		edge(line-y,line+y,Color("445660"),2.0)
		for k in 11:
			var at := line+Vector2(0,-155+31*k)
			edge(at,at+u*(13 if k%5==0 else 6),RIM,1.6)
		for sy: int in [-1,1]:
			var v := Vector2(0,sy)
			var part := int(side>0)+int(sy>0)*2
			var base := p+u*159+v*81
			var grip := p+u*99+v*47
			edge(base,grip,BED,52)
			for track: int in [-1,1]:
				var off := v*track
				edge(base+off*19,grip+off*17,STEEL,7)
				edge(base+off*22,grip+off*20,RIM,1.7)
			edge(base,grip,Color("54636c"),24)
			edge(base,grip,Color("26333c"),20)
			edge(base,grip,BED,8)
			edge(base,grip,Color("435964"),3.1)
			sheet(base-u*8-v*40,base+u*4-v*33,base-u*8+v*40,base+u*4+v*33,RIM,STEEL)
			for k in 2:
				var a := base-u*(15+k*10)-v*(9+k*6)
				var tone := SIGNAL if fitted[part*2+k] else RIM
				edge(a-v*10,a+v*10,tone,3.1)
				if fitted[part*2+k]: halo(a,19,Color(tone,0.42))
			var dock := p+u*126+v*147
			lamp(dock-v*21,dock+v*13,Color("aac9d3"),3.8)
			edge(dock+u*9-v*20,dock+u*9+v*18,RIM,2)
			var corner := p+u*153+v*171
			edge(corner,corner-v*55,Color("586772"),2)
			edge(corner,corner-u*44,Color("586772"),2)
			screw(corner-(u+v)*10)
		var guide := p+u*45
		for dy: int in [-1,1]:
			var v := Vector2(0,dy)
			edge(guide+v*154,guide+v*171,Color("83a1ac"),2)
			edge(guide+v*171,guide+v*171-u*23,Color("83a1ac"),2)
	# Soft bounce from the engine bay gives the bright hull a dark surround.
	halo(p,163,Color("030910cd"),0.98)
	halo(p+Vector2(0,95),116,Color("398fa25d"),1.47)
	crosshair(p+Vector2(0,-160),6.0,RIM)
	flush()

func socket(b: Rect2, cargo: bool, hot: bool, receive: bool) -> void:
	var p := b.position
	var q := b.end
	var m := b.get_center()
	var rim := SIGNAL if hot or receive else Color("52636e")
	if not cargo:
		film(b,Color("03080c"),Color("131f27"))
		edge(p,Vector2(q.x,p.y),BED,5)
		edge(Vector2(p.x,q.y),q,rim,1.6)
	for side: int in [-1,1]:
		var u := Vector2(side,0)
		var t := m+u*(b.size.x*0.5-2)
		if cargo:
			var top := t-Vector2(0,46)
			edge(top,top+Vector2(0,89),STEEL,1.6)
			edge(top-u*4,top-u*4+Vector2(0,9),rim,1.6)
			edge(top+Vector2(0,92),top+Vector2(0,92)-u*14,rim,2.4)
		else:
			for dy: int in [-1,1]:
				var v := Vector2(0,dy)
				var a := t+v*43
				edge(a,a-u*15,rim,2.6)
				edge(a,a-v*15,rim,2.6)
			for j in 3:
				var s := t-Vector2(0,6*j-6)-u*5
				edge(s,s-u*8,rim,1.6)
	if hot or receive:
		film(b,Color(SIGNAL,0.03),Color(SIGNAL,0.14))
		halo(m,48,Color(SIGNAL,0.19),1.6)
		edge(Vector2(p.x,q.y),q,rim,3)
	elif not cargo:
		for j in 4:
			var dir := Vector2.from_angle(j*PI/2)
			edge(m+dir*7,m+dir*15,rim,1.5)
		screw(m,4.6)
	flush()

func mounted(b: Rect2,cargo: bool,ink: Color,elite: bool,hot: bool) -> void:
	var p := b.position
	var q := b.end
	var mark := SIGNAL if hot else (ink.lerp(NICKEL,0.24) if ink.a>0 else RIM)
	film(b,Color("233039") if not cargo else Color("142029"),Color("10171c"))
	if ink.a>0: film(b,Color(ink,0.14),Color(ink,0),not cargo)
	if not elite:
		edge(p,Vector2(q.x,p.y),mark if hot else RIM,2.7 if hot else 1.7)
		if not cargo: edge(p,p+Vector2(0,51),mark,3.6)
	if hot:
		var inset := Vector2(14,-6) if elite else Vector2.ZERO
		edge(Vector2(p.x,q.y)+inset,q+Vector2(-inset.x,inset.y),SIGNAL,3.0)
	flush()

func launch(b: Rect2,hot: bool) -> void:
	var p := b.position
	var q := b.end
	var m := b.get_center()
	var face := Color("ffcc77") if hot else SAFFRON
	var steel := Color("ffd997") if hot else Color("ef9e39")
	var cut := Vector2(35,0)
	var neck := Vector2(0,31)
	var top := Vector2(q.x,p.y)
	var bottom := Vector2(p.x,q.y)
	sheet(p,top,bottom,q,STEEL,Color("1c272e"))
	sheet(p,top-Vector2(112,0),bottom,q-Vector2(147,0),face,steel)
	sheet(top-Vector2(108,0),top-Vector2(95,0),q-Vector2(143,0),q-Vector2(130,0),face,steel)
	edge(p,top-Vector2(113,0),Color("ffe7aa"),2.6)
	edge(bottom,q-Vector2(148,0),Color("c48026"),3.4)
	edge(top,top+neck,Color("859299"),2.6)
	edge(top,top-cut,Color("859299"),2.6)
	for j in 3:
		var v := Vector2(q.x-78+j*21,m.y)
		var ink := face if hot or j==2 else Color(face,0.25+j*0.18)
		edge(v-Vector2(16,24),v,ink,6)
		edge(v-Vector2(16,-24),v,ink,6)
	if hot: halo(m+Vector2(132,0),62,Color(face,0.36),1.22)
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
	var ink := Color("8faab4")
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
	rule(p.x+14,p.y+21,321,Color(RIM,0.31),0.65)
	flush()


func rack(b: Rect2,fleet: Color,hot: bool) -> void:
	var left := b.position.x-6
	var y := b.position.y
	var right := b.end.x+6
	if fleet.a>0:
		# Leave the continuous price rail and selection indicators untouched.
		var surface := GRAPHITE.lerp(fleet,0.27)
		var shelf := BED.lerp(fleet,0.16)
		film(Rect2(left+1,y-5,right-left-2,107),surface,shelf)
		film(Rect2(left+1,y+102,right-left-2,129),shelf,BED.lerp(fleet,0.05))
	if left>362:
		edge(Vector2(left,y+14),Vector2(left,b.end.y-64),Color("37434a"),1.6)
		edge(Vector2(left,b.end.y-44),Vector2(left,b.end.y-9),Color("596166"),1.7)
	if hot:
		edge(Vector2(left+5,b.end.y),Vector2(right-5,b.end.y),SIGNAL,4)
		for side: int in [-1,1]:
			var arm := Vector2(b.get_center().x+side*(b.size.x/2-5),y-3)
			edge(arm,arm+Vector2(0,17),SIGNAL,3)
			edge(arm,arm-Vector2(24*side,0),SIGNAL,3)
	flush()

func manifest_line(b: Rect2,ink: Color,lit: bool,linked: bool) -> void:
	var m := b.get_center()
	var edge_x := b.position.x
	var y := b.position.y+6
	var end := b.end.y-6
	if lit or linked:
		film(b,Color(ink,0.16 if lit else 0.10),Color(ink,0.01),true)
		edge(Vector2(edge_x,y),Vector2(edge_x,end),ink,3.2)
	if linked:
		pointer(Vector2(b.end.x,m.y),8,SIGNAL)
	edge(Vector2(edge_x+19,end+5),Vector2(b.end.x-8,end+5),Color("2d3a41"),1.4)
	flush()
