extends "Ink.gd"
const CombatInk := preload("res://src/ui/UiTokens.gd")

const Crab := preload("res://src/enemies/bosses/ForgeCrab.gd")
const Lyre := preload("res://src/enemies/bosses/StarLyre.gd")
const Moth := preload("res://src/enemies/bosses/MirrorMoth.gd")
const COAL := Color("2c1628")
const GUNMETAL := Color("475365")
const POLISHED := Color("c8d0d3")
const OXIDE := Color("ae3928")
const REDHOT := Color("fc602c")
const TURQUOISE := Color("10b9ad")
const MALACHITE := Color("095061")
const BRASS := Color("b78043")
const VIOLET := Color("8747cc")
const PERIWINKLE := Color("4469e0")

# A summoned part still has a full hitbox until the move ends. Pull its
# reflections inward without shrinking or hiding the solid target.
func recall(p: Vector2, radius: float, left: int) -> void:
	if left>22 or left<0: return
	var f := 1.0-left/22.0
	for i in 4:
		var n := dir(PI*0.25+i*PI*0.5)
		var q := p+n*(radius+49-64*f)
		var v := n.orthogonal()*8
		var glow := Color(ICE,0.80*smoothstep(0.0,0.25,f))
		tri(q+v+n*20,q-v+n*20,q,Color(ICE,0),Color(ICE,0),glow)
		edge(q+n*15,q,glow,3.7)

# Sample the visible arc, not the motion clock. A held wind-up can leave
# dozens of identical points at the tail of an otherwise very fast pass.
# Stop at reversals, preserve both endpoints and fade to zero area.
func wake(points: Array[Vector2], p: Vector2, width: float, tint: Color, rim: Color, strength: float, reverse := false) -> void:
	if strength<=0.005: return
	var path := PackedVector2Array([p])
	var parked := 0
	for i in points.size():
		var q := points[-1-i] if reverse else points[i]
		if q.distance_squared_to(path[-1])<25:
			if path.size()==1: parked += 1
			continue
		if path.size()>1 and (path[-1]-path[-2]).dot(q-path[-1])<=0: break
		path.append(q)
	if path.size()<2: return
	if not reverse: strength *= 1.0-smoothstep(2,17,parked)
	var curve_points := PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		if i>1: curve_points.append(path[i-1].lerp(path[i],0.26))
		if i+1<path.size(): curve_points.append(path[i-1].lerp(path[i],0.74))
	curve_points.append(path[-1])
	var travel := PackedFloat32Array([0])
	for i in range(1,curve_points.size()):
		travel.append(travel[i-1]+curve_points[i-1].distance_to(curve_points[i]))
	strength *= smoothstep(53.0,196.0,travel[-1])
	if strength<=0.005: return
	var normals := PackedVector2Array()
	var peak := PackedFloat32Array()
	var count := curve_points.size()
	for i in count:
		var last := curve_points[maxi(0,i-1)]
		var next := curve_points[mini(count-1,i+1)]
		var n := last.direction_to(next).orthogonal()
		var u := travel[i]/travel[-1]
		var radius := width*(0.51+0.05*sin(9*u-t*8))*(1-u*u)
		if i>0 and i+1<count:
			var before := curve_points[i]-last
			var after := next-curve_points[i]
			var bend := maxf(absf(n.dot(before.normalized())),absf(n.dot(after.normalized())))
			if bend>0.001: radius = minf(radius,(0.45*minf(before.length(),after.length()))/bend)
		normals.append(n*radius)
		peak.append(strength*(1-u)*(1-u))
	for side: int in [-1,1]:
		for i in count:
			var q := curve_points[i]
			var delta := normals[i]*side
			strip(q,q+delta,Color(tint,peak[i]*0.36),Color(tint,peak[i]*0.035),i==0)
		for i in count:
			var q := curve_points[i]
			var delta := normals[i]*side*(0.65+0.08*sin(t*9-travel[i]*0.016))
			strip(q+delta*0.84,q+delta,Color(tint,0),Color(rim,peak[i]*0.83),i==0)
		for i in range(1,count):
			edge(curve_points[i-1]+normals[i-1]*side,curve_points[i]+normals[i]*side,Color(rim,peak[i]*0.55),1.8)
	for i in count:
		var h := normals[i]*0.048
		strip(curve_points[i]-h,curve_points[i]+h,Color(rim,peak[i]*0.78),Color(tint,peak[i]*0.42),i==0)

func newcomers(d: Variant, b: Flight, weight: float, p: Vector2, scale_: float, flash: float, charge: float, accent: float) -> void:
	if b is Crab:
		var a := b as Crab
		for u in a.jaws:
			if u.hp<=0: continue
			var q := u.at(weight)
			var axis := p.direction_to(q)
			var h := p.lerp(q,0.46)+axis.orthogonal()*u.flank*48
			hydraulic(h,p,a.grip)
			hydraulic(h,q,a.grip)
			knuckle(h,15,a.grip)
			stamp(q,a.aim.angle(),0.9)
			pincer(0.45+a.grip*0.52,u.flash/6.0)
			stamp()
		stamp(p,a.orientation,scale_)
		crab(lerpf(a.grip,0.95,charge),maxf(a.exhaust,charge+0.21*accent),flash,a.jaws.is_empty())
	elif b is Lyre:
		var r := b as Lyre
		for peg in r.pegs:
			if peg.hp<=0: continue
			var q := peg.at(weight)
			var ink := SEA
			halo(q,91,Color(ink,0.44))
			disc(q,32,BLACK)
			arc(q,32,ink,3)
			var theta := -PI/2+0.19*sin(t*2+peg.joint)
			for j in 3: jewel(q,theta+TAU*j/3,44,9,TURQUOISE,IVORY)
			lamp(q,10+peg.flash,ink)
			recall(q,42,r.length-r.skill_tick)
		stamp(p,0.069*sin(t*2.14),scale_)
		lyre(maxf(r.pluck,0.84*accent),r.tonic+PI*charge,flash)
	elif b is Moth:
		var y := b as Moth
		if y.action=="swap" and y.trails.size()>1:
			var life := 1.0-smoothstep(26,64,y.skill_tick-y.windup)
			wake(y.trails,p,97,IRIS,ROSE,life,true)
		if y.twin and y.twin.hp>0:
			var q := y.twin.at(weight)
			stamp(q,-PI/2+y.twin.face.angle(),scale_*0.71)
			moth(y.fold,0,y.twin.flash/6.0,true)
			stamp()
			sigil(q,89,CombatInk.ENEMY if y.twin.vulnerable else IRIS,t)
			recall(q,104,y.length-y.skill_tick)
		stamp(p,y.orientation-PI/2,scale_)
		moth(lerpf(y.fold,0.92,charge),maxf(y.flicker,0.56*accent),flash,false)

# Jaws are real, independently destructible targets. All linkages are
# recessed steel so they cannot be mistaken for the hot rail projected
# across the arena. Compression uses the actual strike envelope.
func hydraulic(a: Vector2, b: Vector2, compression: float) -> void:
	var u := a.direction_to(b)
	var n := u.orthogonal()
	var metric := a.distance_to(b)
	if metric<1.0: return
	var length := minf(88,metric*(0.48+0.20*compression))
	edge(a,b,BLACK,22)
	for side: int in [-1,1]:
		var h := n*side*5.5
		edge(a+h,b+h,GUNMETAL,6.4)
		edge(a+h+n*1.5,b+h+n*1.5,POLISHED,2.0)
	edge(a,b,REDHOT,1.7+compression*1.8)
	var cap := a+length*u
	plate(cap+u*8,a+n*11,a-u*3,a-n*11,OXIDE,AMBER)
	for i in 3:
		var pin := cap-u*(i*7.5)
		edge(pin-n*9,pin+n*9,BLACK,6.2)
		edge(pin-n*9,pin+n*9,BRASS,3.7)
		edge(pin-n*8,pin+n*2,IVORY,1.7)

func knuckle(p: Vector2, r: float, tension: float) -> void:
	disc(p,r+2,BLACK)
	arc(p,r-1,BRASS,3.5)
	for j in 4:
		var a := PI*j/2+tension*0.67
		arc(p,r*0.70,POLISHED,3.1,a,a+0.94)
	lamp(p,r*0.33+2*tension,FLARE)

func pincer(close: float, flash: float) -> void:
	var ink := OXIDE.lerp(IVORY,flash)
	var reach := 51-29*close
	disc(Z,32,COAL)
	arc(Z,28,AMBER,4)
	for h: int in [-1,1]:
		var joint := Vector2(12,38*h)
		plate(Vector2(76,h*reach*0.43),Vector2(47,h*(reach+10)),Vector2(-22,h*18),Vector2(29,h*(reach*0.43+5)),ink,GOLD,3.3)
		plate(joint+X*32,joint-Y*12,joint-X*35,joint+Y*13,REDHOT,AMBER)
		jewel(Vector2(37,h*reach*0.58),-PI/2*h,13,7,BRASS,IVORY)
		var face := Vector2(48,h*(reach+7))
		edge(Vector2(17,h*18),face,COAL,6.5)
		edge(Vector2(17,h*18),face,GOLD,2.0)
		for j in 3:
			var v := Vector2(24+8*j,h*(reach*0.58+4.0))
			edge(v,v+Vector2(-2,8*h),POLISHED,2.3)
		var glow := Vector2(55,h*reach*0.43)
		halo(glow,24,Color(REDHOT,0.58*close))
		edge(glow,Vector2(75,h*reach*0.43),IVORY,1.9)
	disc(Z,18,BLACK)
	arc(Z,15,REDHOT,5)
	lamp(Z,8,GOLD)

func crab(close: float, heat: float, flash: float, arms: bool) -> void:
	var enamel := OXIDE.lerp(IVORY,flash)
	for side: int in [-1,1]:
		for i in 3:
			var attach := Vector2(-13-i*31,side*58)
			var node := Vector2(33-77*i,side*(144-i*13+sin(t*2.5+i*0.67)*11))
			var toe := node+Vector2(-54-i*12,side*(34-i*16))
			edge(attach,node,BLACK,25)
			edge(attach,node,REDHOT,14)
			jewel(node.lerp(attach,0.4),node.angle_to_point(attach),48,13,enamel,AMBER)
			plate(toe,node-X*6,node+X*17,node-Y*(20*side),enamel,GOLD)
			disc(node,11,BLACK)
			lamp(node,6,FLARE)
			var port := Vector2(-95.0+i*6,side*(17+18*i))
			var plume := Vector2(64+heat*83+sin(t*13+i)*15,side*9)
			ribbon(curve(port,port-plume*0.47,port-plume*0.85,port-plume,5),19,AMBER,Color(REDHOT,0),FLARE)
		if arms:
			var elbow := Vector2(56,side*139)
			var claw := Vector2(131,side*(112-26*close+6*sin(t*2)))
			hydraulic(elbow,Vector2(28,0),close)
			hydraulic(elbow,claw,close)
			knuckle(elbow,20,close)
			var first := verts.size()
			pincer(close,flash)
			for v in range(first,verts.size()): verts[v] = claw+verts[v].rotated(-side*(0.16+0.27*close))
		plate(Vector2(94,side*41),Vector2(41,side*124),Vector2(-127,side*84),Vector2(-61,side*21),enamel,FLARE,4)
		for i in 3:
			var q := Vector2(-89+i*30,side*(73+i*6))
			plate(q-X*37,q+Y*19,q+X*26,q-Y*15,enamel if i%2 else GUNMETAL,GOLD)
			edge(q-X*25,q-X*6,Color(FLARE,0.84),3.5)
		var jaw := Vector2(94,side*74)
		plate(jaw+Vector2(53,-side*27),jaw-Y*28,jaw-X*57,jaw+Y*28,REDHOT,IVORY)
		jewel(Vector2(79,side*57),side*0.38,23,9,COAL,AMBER)
		lamp(Vector2(87,side*59),5,ICE)
		var port := Vector2(-77,side*94)
		for j in 5:
			var q := port+Vector2(j*16,j*2*side)
			var h := Vector2(-9,12*side)
			edge(q-h,q+h,BLACK,9.3)
			edge(q-h,q+h,Color(REDHOT,0.74+0.26*heat),4.4)
			edge(q-h,q,IVORY,1.6+heat*1.2)
	plate(X*109,Y*89,-X*134,-Y*89,GUNMETAL.lerp(IVORY,flash),GOLD,4)
	for s: int in [-1,1]:
		var n := Y*s
		plate(X*71,X*9+n*75,-X*107,n*17,enamel,BRASS,2.7)
		edge(-X*118,-X*50+n*37,BRASS,2.5)
		for k in 3:
			var a := X*(-72-k*11)+n*(8-k*1.6)
			edge(a,a+n*15-X*5,COAL,6)
			edge(a,a+n*12-X*5,POLISHED,2.4)
		plate(X*101,n*26+X*62,X*52,X*78,COAL,AMBER)
		edge(n*10+X*81,n*10+X*68,IVORY,3.0)
	disc(Z,68,BLACK)
	arc(Z,64,BRASS,6.5)
	arc(Z,59,POLISHED,2.5)
	for i in 12:
		var a := TAU*i/12+t*0.25
		var tip := dir(a)*62
		edge(tip,tip-dir(a)*7,GOLD,2.9)
		edge(tip,tip+dir(a)*4,BLACK,3.3)
		var u := dir(-a+heat*0.13)
		var shoulder := u.rotated(0.24)*53
		var lip := u.rotated(0.36+heat*0.38)*(23+14*heat)
		plate(u*56,shoulder,lip,lip.rotated(-0.41),GUNMETAL,BRASS)
		edge(lip,lip.rotated(-0.39),REDHOT,3.4)
	arc(Z,45,Color(FLARE,0.78),2.4)
	var radius := 21.0+14*heat+sin(t*6.0)
	halo(Z,126,Color(REDHOT,0.63+heat*0.30))
	disc(Z,radius+2,OXIDE)
	disc(Z,radius,REDHOT)
	lamp(Z,radius*0.68,GOLD)
	star(Z,radius*0.87,IVORY,-t)
	for i: int in [-1,0,1]:
		var v := Vector2(0,0.84*radius)
		var p := Vector2(i*(radius*0.59),0)
		edge(p-v,p+v,COAL,5.5)
		edge(p-v+X*2,p+v+X*2,AMBER,1.7)

func lyre(pluck: float, tonic: float, flash: float) -> void:
	var enamel := TURQUOISE.lerp(IVORY,flash)
	var breath := sin(t*2.77)
	var rise := 12*breath+pluck*16
	var hub := Vector2(0,57)
	for side: int in [-1,1]:
		var horn := Vector2(side*(119+13*pluck),-149-rise)
		var root := Vector2(side*16,85)
		var bow := curve(root,Vector2(side*233,34),Vector2(side*69,-118),horn,28)
		var wind := curve(horn,horn+Vector2(side*135,-31),Vector2(side*182,49+rise),Vector2(side*59,145+rise))
		ribbon(wind,14,Color(SEA,0.68),Color(BLUE,0),SEA)
		curved_stroke(bow,BLACK,41)
		curved_stroke(bow,BRASS,34)
		curved_stroke(bow,enamel,24)
		curved_stroke(bow,MALACHITE,13)
		curved_stroke(bow,ICE,2)
		for j in range(4,27):
			var axis := bow[j-1].direction_to(bow[j+1])
			var normal := axis.orthogonal()*side
			var p := bow[j]
			edge(p+normal*6,p+normal*13,BRASS,2)
			edge(p-normal*12,p-normal*16,GOLD,1.5)
		for i: int in [3,6,9,12]:
			var q := bow[2*i]
			var axis := q.direction_to(bow[2*i+1])
			var wing := q+Vector2(side*(64-i*1.8),-46+rise*0.3)
			plate(wing,q+axis*18,q-Vector2(side*9,0),q-axis*23,enamel,GOLD)
			var ridge := q.lerp(wing,0.78)
			edge(q+axis*10,ridge,MALACHITE,4)
			edge(q+axis*10,ridge,Color(GOLD,0.8),1.5)
			disc(q,8,BLACK)
			arc(q,7,BRASS,2)
			lamp(q,3.1,GOLD)
		jewel(horn,-PI/2+side*0.27,44,17,BRASS,GOLD)
		lamp(horn,9,SEA)
		var end := Vector2(side*13,-71)
		var bridge := curve(horn,horn+Vector2(-side*43,6),end-X*side*36,end)
		curved_stroke(bridge,BLACK,14)
		curved_stroke(bridge,GOLD,9)
		curved_stroke(bridge,BRASS,4.5)
		for i in 4:
			var top := bridge[3+i*3]
			var foot := hub+X*side*(41-9*i)
			var shift := (5+pluck*21)*sin(t*7.0+side*i+tonic)
			var thread := curve(top,top.lerp(foot,0.45)+X*shift,top.lerp(foot,0.72)-X*shift,foot,9)
			curved_stroke(thread,MALACHITE,5.4)
			curved_stroke(thread,GOLD if i%2 else SEA,2.4)
			disc(top,7,BLACK)
			arc(top,6,GOLD,2)
			lamp(top,3.1,IVORY)
			# Send a single ringing partial from the soundboard up to the peg.
			var stroke_t := clampf(pluck*1.26-i*0.075,0,1)
			if stroke_t>0 and stroke_t<1:
				var k := mini(8,int(stroke_t*9))
				var note := thread[k].lerp(thread[k+1],stroke_t*9-k)
				var power := sin(stroke_t*PI)
				edge(note-Y*power*18,note+Y*power*18,Color(IVORY,power),3.5)
				lamp(note,power*6,GOLD if i%2 else SEA)
		plate(Vector2(side*122,41),Vector2(side*85,104),hub,Vector2(side*48,33),enamel,GOLD)
		for j in 3:
			var heel := Vector2(side*(71+6*j),84-10*j)
			edge(heel,heel+Vector2(side*13,-14),MALACHITE,4.5)
			edge(heel,heel+Vector2(side*13,-14),BRASS,1.5)
		jewel(Vector2(49*side,106),PI*0.5-side*0.52,53,18,BRASS,GOLD)
	jewel(Vector2(0,114),PI/2,74,26,enamel,GOLD)
	disc(hub,54,BLACK)
	arc(hub,52,GOLD,5)
	arc(hub,41,MALACHITE,12)
	for j in 6:
		var a := tonic+TAU*j/6
		arc(hub,40,SEA,4,a,a+0.64)
		jewel(hub+dir(a)*44,a,13,7,BRASS,GOLD)
	lamp(hub,24+pluck*9,TURQUOISE)
	star(hub,23+pluck*12,IVORY,t)
	var bridge_pin := Vector2(0,-82-rise*0.33)
	jewel(bridge_pin,-PI/2,42,17,MALACHITE,GOLD)
	lamp(bridge_pin,9,SEA)

func moth(fold: float, flicker: float, flash: float, ghost: bool) -> void:
	var accent := CombatInk.ENEMY if ghost else ROSE
	var rim := Color(CombatInk.ENEMY,0.76) if ghost else IRIS
	var blue := Color("77488e",0.56) if ghost else PERIWINKLE
	var purple := Color("e38097",0.62) if ghost else VIOLET
	var ink := purple.lerp(IVORY,flash)
	var beat := 0.47+0.53*sin(t*3.7+float(ghost)*PI)
	var spread := (1.0-0.50*fold)*(0.78+beat*0.22)
	for side: int in [-1,1]:
		var s := side*spread
		var root := Vector2(side*11,-13)
		var angle := -0.37*side
		var outer := Vector2(s*177,-118+11*beat)
		var tail := Vector2(s*97,-174+13*beat)
		var silk := curve(Vector2(side*30,-69),Vector2(side*19,-155),Vector2(s*194,-143),tail)
		ribbon(silk,20,ink,Color(rim,0.09),accent)
		for i in 4:
			var tip := outer.lerp(tail,i/3.0)+Vector2(0,-sin(i*PI/3.0)*24)
			var foot := Vector2(s*(116-i*27),-42)
			plate(tip,foot-X*18,root,foot+X*23,blue,rim)
		var apex := Vector2(s*219,19+beat*16)
		var lip := Vector2(s*143,127+beat*14)
		var rib := Vector2(s*82,22+beat*10)
		var knots: Array[Vector2] = [outer,Vector2(s*192,-54),apex,Vector2(s*190,94),lip,Vector2(s*53,79)]
		for i in range(knots.size()-1):
			var a := knots[i]
			var b := knots[i+1]
			var peak := a.lerp(b,0.5)+Vector2(side*9,6)
			var shine := flicker*(0.5+0.5*cos(i*1.25-flicker*TAU))
			var enamel := blue if i%2 else ink
			plate(peak,a,rib,b,enamel.lerp(IVORY,0.52*shine),rim,2.3)
			var joint := rib.lerp(peak,0.73)
			var lip_a := rib.lerp(a,0.91)
			var lip_b := rib.lerp(b,0.91)
			tri(joint,lip_a,lip_b,Color(BLACK,0.7),Color(BLACK,0.37),Color(ink,0.06))
			edge(lip_b,joint,Color(rim,0.65),1.55)
			edge(lip_a,joint,Color(IVORY,0.55+0.45*shine),1.8)
			if i>0: jewel(rib.lerp(peak,0.85),rib.angle_to_point(peak),12,4.2,ink,rim)
		plate(lip,rib,root,Vector2(side*42,56),ink,accent)
		var stem := Vector2(side*25,-74)
		plate(outer,stem,root,rib,blue,rim)
		# Paired etched veins catch alternating light as the wings retract.
		var pivot := root.lerp(outer,0.26)
		for j in 3:
			var tail_rib := root.lerp(rib,0.36+j*0.21)
			var top_rib := pivot.lerp(outer,0.21+j*0.27)
			edge(tail_rib,top_rib,Color(BLACK,0.55),3.6)
			edge(tail_rib,top_rib,Color(rim,0.38+0.5*flicker),1.3)
		edge(root,outer,Color(IVORY,0.5+0.45*flicker),1.4)
		var eye := Vector2(s*124,36+beat*7)
		var length := 51-11*fold
		jewel(eye,angle,length,34,BLACK,rim)
		jewel(eye,angle,length*0.78,25,ink,accent)
		disc(eye,17,BLACK)
		var glint := 0.8*t*side+angle
		for i in 4:
			var q := glint+i*PI/2
			arc(eye,16,rim,2,q,q+1.06)
		jewel(eye,angle+PI/2,15+fold*3,8+4*flicker,ink,accent)
		lamp(eye,5+5*flicker,accent)
		star(eye,8+12*flicker,IVORY,angle)
		for i in 4:
			var q := Vector2(s*(50+i*23),-52-i*12)
			jewel(q,-angle,12,5,ink,accent)
		var whisker := curve(Vector2(14*side,47),Vector2(59*side,80),Vector2(21*side,124),Vector2(68*side,146+beat*12))
		curved_stroke(whisker,BLACK,7)
		curved_stroke(whisker,rim,3)
		lamp(whisker[-1],6,accent)
	for i in 5:
		jewel(Vector2(0,-105+i*23),-PI/2,25,11+i*4,blue,rim)
	jewel(Vector2(0,16),PI/2,62,33,ICE if ghost else ink,GOLD if not ghost else rim)
	lamp(Vector2(0,28),16,accent)
	star(Vector2(0,29),14,IVORY)
