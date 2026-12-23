extends "Ink.gd"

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
			halo(q,78,Color(ink,0.32))
			disc(q,32,BLACK)
			arc(q,32,ink,3)
			var theta := -PI/2+0.19*sin(t*2+peg.joint)
			for j in 3: jewel(q,theta+TAU*j/3,44,9,TURQUOISE,IVORY)
			disc(q,13,BLACK)
			lamp(q,8+peg.flash,ink)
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
			sigil(q,89,ICE if y.twin.vulnerable else IRIS,t)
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
	bezel(p,r+1,5.5,-0.7,BRASS,IVORY)
	for j in 4:
		var a := PI*j/2+tension*0.67
		arc(p,r*0.70,POLISHED,3.1,a,a+0.94)
	lamp(p,r*0.25+2*tension,FLARE)

func pincer(close: float, flash: float) -> void:
	var ink := OXIDE.lerp(IVORY,flash)
	var reach := 51-29*close
	disc(Z,32,COAL)
	arc(Z,28,AMBER,4)
	for h: int in [-1,1]:
		var n := Y*h
		var tip := X*76+n*(reach*0.43)
		var face := X*47+n*(reach+10)
		var root := -X*22+n*18
		var bite := X*29+n*(reach*0.43+5)
		plate(tip,face,root,bite,ink,GOLD,3.3)
		var ridge := X*46+n*(reach*0.75)
		tri(tip,face,ridge,IVORY,REDHOT,AMBER)
		tri(ridge,face,bite,ink,REDHOT,COAL)
		edge(tip,ridge,IVORY,2.1)
		edge(bite,tip,POLISHED,3.8)
		edge(root,face,FLARE,2.8)
		var pivot := X*12+n*29
		disc(pivot,7,BLACK)
		disc(pivot,4,BRASS)
		for j in 3:
			var v := bite.lerp(tip,0.17+0.22*j)
			tri(v-X*4,v+X*5,v-n*6,GUNMETAL,IVORY,AMBER)
		var glow := Vector2(55,h*reach*0.43)
		halo(glow,24,Color(REDHOT,0.58*close))
		edge(glow,Vector2(75,h*reach*0.43),IVORY,1.9)
	bezel(Z,20,6,-0.74,OXIDE,AMBER)
	arc(Z,13,REDHOT,3.5)
	lamp(Z,8,GOLD)

# A turned metal seat, with a bright bevel opposite the recessed edge.
func bezel(p: Vector2, radius: float, width: float, light: float, base: Color, shine: Color) -> void:
	var steps := 32 if pixel<1.5 and not economy else 20
	if radius>80: steps *= 2
	disc(p,radius+1.5,BLACK)
	for i in steps+1:
		var a := TAU*i/steps
		var n := dir(a)
		var dot := cos(a-light)
		var reflection := pow(absf(dot),6.0)
		var rim := base.darkened(0.56).lerp(base,0.5+0.5*dot)
		var outer := rim.lerp(shine,reflection*(0.76+dot*0.24))
		var inner := rim.darkened(0.65).lerp(shine,0.54*maxf(-dot,0.0))
		strip(p+n*radius,p+n*(radius-width),outer,inner,i==0)
	if not economy:
		arc(p,radius,Color(shine,0.78),1.6,light-0.65,light+0.65)
		arc(p,radius-width,Color(shine,0.64),1.6,light+2.6,light+3.7)

func foundry_shell(side: int, enamel: Color, flash: float) -> void:
	var n := Y*side
	var nose := X*94+n*41
	var corner := X*41+n*124
	var tail := -X*127+n*84
	var foot := -X*61+n*21
	var shade := Color("521d24").lerp(POLISHED,flash)
	# The black return and the orange lip belong to the same heavy casting.
	plate(nose,corner,tail,foot,shade,COAL,4)
	var rim := corner+X*3-n*9
	tri(nose,rim,tail,AMBER,enamel,shade)
	tri(nose,tail,foot,enamel,COAL,BLACK)
	edge(rim,tail,Color("f5753e"),2.4)
	edge(rim,nose,GOLD,2.4)
	var jaw := X*94+n*74
	var tip := jaw+X*53-n*27
	var ridge := jaw+n*28
	var root := jaw-X*57
	var lip := jaw-n*28
	var under := -X*8+n*3
	plate(tip+under,ridge+under,root+under,lip+under,COAL,GUNMETAL,4)
	var face := REDHOT.lerp(IVORY,flash)
	var crest := jaw+X*5+n*7
	tri(tip,ridge,crest,IVORY,face,AMBER)
	tri(crest,ridge,root,face,enamel,shade)
	tri(tip,crest,lip,GOLD,enamel,shade)
	tri(crest,root,lip,enamel,shade,COAL)
	edge(tip,crest,IVORY,2.2)
	edge(crest,root,FLARE,2.2)
	edge(tip,ridge,GOLD,3.0)
	edge(ridge,root,OXIDE,3.0)
	if not economy:
		for j in 3:
			var fin := jaw-X*(6+j*8)+n*(13-j*3)
			edge(fin,fin-X*6-n*8,COAL,4.2)
			edge(fin+X*2,fin-X*4-n*8,AMBER,1.6)
	var eye := X*82+n*58
	jewel(eye,side*0.38,23,10,BLACK,AMBER)
	edge(eye-X*7-n*3,eye+X*10+n*4,ICE,3)
	lamp(eye+X*5+n,5,ICE)

func furnace(heat: float) -> void:
	var light := -0.72+0.12*sin(1.6*t)
	disc(-X*6,71,Color("0a091ccb"))
	bezel(Z,68,10,light,Color("be723c"),Color("fff2bc"))
	var radius := 20.0+14*heat+sin(t*6.0)
	# The vanes overlap the incandescent pool even at full exhaust.
	disc(Z,57,Color("701a12"))
	disc(Z,radius+7,REDHOT)
	disc(Z,radius+1,AMBER)
	halo(Z,105,Color(FLARE,0.76))
	for i in 12:
		var a := TAU*i/12
		var bolt := dir(a)*63
		disc(bolt,3.4,COAL)
		disc(bolt+X*0.8,1.9,POLISHED)
		var blade := a-t*0.25+heat*0.13
		var outside := dir(blade)*56
		var shoulder := dir(blade+PI/6)*56
		var lip := dir(blade+0.35+heat*0.38)*radius
		var next := lip.rotated(PI/6)
		var sheen := GUNMETAL.lerp(Color("9eacbb"),0.5+0.5*cos(blade-light))
		tri(outside,shoulder,lip,BLACK,sheen,Color("6f2922"))
		tri(shoulder,next,lip,sheen,OXIDE,BLACK)
		edge(outside,lip,BLACK,3.0)
		edge(lip,next,FLARE,2.8)
		if not economy: edge(shoulder,shoulder.lerp(next,0.58),Color(POLISHED,0.72),1.7)
	arc(Z,56,BLACK,3)
	arc(Z,radius+3,Color("ff761c"),3.6)
	for i in 4:
		var start := i*PI/2+0.14
		arc(Z,48,Color("321b26"),5.6,start,start+1.28)
		arc(Z,48,Color(AMBER,0.6+heat*0.32),2.4,start,start+1.28)
	halo(Z,radius*3.7,Color(REDHOT,0.53+heat*0.3))
	disc(Z,radius*0.82,Color("ffcf51"))
	for i in 3:
		var a := t*1.9+i*TAU/3
		var u := dir(a)*radius
		var v := u.orthogonal()
		tri(u*0.88,v*0.62,-u*0.37,Color("ff7b16"),Color("fff994"),WHITE)
	lamp(Z,radius*0.42,Color("ffeb87"))
	for i: int in [-1,0,1]:
		var v := Y*radius*(1.04 if i==0 else 0.87)
		var p := X*(i*radius*0.56)
		edge(p-v,p+v,COAL,7.4)
		edge(p-v+X*2,p+v+X*2,FLARE,2.4)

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
			arc(node,9,BRASS,2.6)
			lamp(node,4.3,FLARE)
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
		foundry_shell(side,enamel,flash)
		for i in 3:
			var q := Vector2(-89+i*30,side*(73+i*6))
			plate(q-X*37,q+Y*19,q+X*26,q-Y*15,enamel if i%2 else GUNMETAL,GOLD)
			edge(q-X*25,q-X*6,Color(FLARE,0.84),3.5)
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
	furnace(heat)

# Continuous, asymmetric highlights follow the bow instead of crossing the strings.
func enamel_bow(bow: PackedVector2Array, side: int, enamel: Color) -> void:
	curved_stroke(bow,BLACK,41)
	curved_stroke(bow,BRASS,35)
	curved_stroke(bow,MALACHITE,27)
	var glint := 0.53+0.28*sin(t*1.34+side*0.43)
	var rim := PackedVector2Array()
	for i in bow.size():
		var axis := bow[maxi(0,i-1)].direction_to(bow[mini(bow.size()-1,i+1)])
		var n := axis.orthogonal()*side
		var p := bow[i]
		var along := i/float(bow.size()-1)
		var gleam := 1.0-smoothstep(0.0,0.19,absf(along-glint))
		strip(p-n*10,p+n*9,enamel.lerp(ICE,0.76*gleam),Color("04273e"),i==0)
		rim.append(p+n*15)
	curved_stroke(rim,GOLD,2.6)

func lyre_wing(hub: Vector2, side: int, enamel: Color) -> void:
	var n := X*side
	var tip := n*122+Y*41
	var heel := n*85+Y*104
	var root := n*48+Y*33
	var ridge := n*64+Y*70
	plate(tip+Y*5,heel+Y*4,hub,root,Color("052036"),BRASS,3.0)
	tri(tip,root,ridge,ICE,enamel,MALACHITE)
	tri(tip,ridge,heel,enamel,Color("05263e"),MALACHITE)
	tri(hub,ridge,heel,BLACK,MALACHITE,TURQUOISE)
	tri(hub,root,ridge,BLACK,enamel,MALACHITE)
	edge(root,tip,IVORY,2.7)
	edge(tip,heel,GOLD,3.6)
	var scroll := curve(heel,heel-n*36-Y*44,tip-n*15+Y*38,tip,11)
	curved_stroke(scroll,BRASS,5.5)
	curved_stroke(scroll,GOLD,2.5)
	if not economy:
		var inset := curve(root+Y*11,ridge-Y*12,tip-n*35+Y*21,tip-n*13+Y*5,10)
		curved_stroke(inset,Color(ICE,0.72),1.6)
		jewel(n*85+Y*76,-PI/2+side*0.51,10,4,SEA,GOLD)

func lyre_stone(hub: Vector2, pluck: float, tonic: float) -> void:
	var glint := -2.23+0.22*sin(t*1.74)
	bezel(hub,54,9,glint,Color("e19638"),Color("fffdd6"))
	disc(hub,44,Color("05293b"))
	for j in 6:
		var a := tonic+TAU*j/6
		arc(hub,41,Color("169493"),3.3,a+0.15,a+0.89)
		jewel(hub+dir(a)*46,a,11,6,BRASS,IVORY)
	# Two cuts per facet. Keep the deep edges visible as the note brightens.
	var radius := 33.0+pluck*3.0
	var table := hub+dir(glint)*4
	halo(hub,96,Color(SEA,0.31+pluck*0.38))
	for i in 8:
		var a := TAU*i/8-PI/8
		var outer := hub+dir(a)*radius
		var next := hub+dir(a+PI/4)*radius
		var inner := table+dir(a+PI/8)*17
		var other := table+dir(a+PI*3/8)*17
		var shine := pow(absf(cos(a-glint)),5.0)
		var tone := Color("08748a").lerp(ICE,shine)
		tri(outer,next,inner,MALACHITE,tone,SEA)
		tri(next,other,inner,Color("043456"),TURQUOISE,tone)
		tri(inner,other,table,SEA,ICE,WHITE)
		edge(outer,next,Color(ICE,0.8),1.6)
	star(table+dir(glint)*15,7+pluck*6,IVORY,0.24)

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
		enamel_bow(bow,side,enamel)
		for i: int in [3,6,9,12]:
			var q := bow[2*i]
			var axis := q.direction_to(bow[2*i+1])
			var wing := q+Vector2(side*(64-i*1.8),-46+rise*0.3)
			plate(wing,q+axis*18,q-Vector2(side*9,0),q-axis*23,enamel,GOLD)
			var ridge := q.lerp(wing,0.78)
			edge(q+axis*10,ridge,MALACHITE,4)
			edge(q+axis*10,ridge,Color(GOLD,0.8),1.5)
			tri(wing,q-axis*21,q-axis*5,enamel,MALACHITE,Color("083245"))
			disc(q,9,BLACK)
			arc(q,7,GOLD,2.5)
			disc(q,4,TURQUOISE)
			disc(q-Vector2(1,1),2,ICE)
		jewel(horn,-PI/2+side*0.27,44,17,BRASS,GOLD)
		jewel(horn-Y*6,-PI/2+side*0.27,28,9,MALACHITE,IVORY)
		lamp(horn,9,SEA)
		var end := Vector2(side*13,-71)
		var bridge := curve(horn,horn+Vector2(-side*43,6),end-X*side*36,end)
		curved_stroke(bridge,BLACK,14)
		curved_stroke(bridge,BRASS,10)
		curved_stroke(bridge,GOLD,6)
		curved_stroke(bridge,IVORY,2.3)
		for i in 4:
			var top := bridge[3+i*3]
			var foot := hub+X*side*(41-9*i)
			var shift := (5+pluck*21)*sin(t*7.0+side*i+tonic)
			var thread := curve(top,top.lerp(foot,0.45)+X*shift,top.lerp(foot,0.72)-X*shift,foot,9)
			curved_stroke(thread,MALACHITE,5.4)
			curved_stroke(thread,GOLD if i%2 else SEA,2.4)
			disc(top,7.5,BLACK)
			arc(top,6,GOLD,2.5)
			edge(top-X*2+Y*2,top+X*2-Y*2,IVORY,2.6)
			# Send a single ringing partial from the soundboard up to the peg.
			var stroke_t := clampf(pluck*1.26-i*0.075,0,1)
			if stroke_t>0 and stroke_t<1:
				var k := mini(8,int(stroke_t*9))
				var note := thread[k].lerp(thread[k+1],stroke_t*9-k)
				var power := sin(stroke_t*PI)
				edge(note-Y*power*18,note+Y*power*18,Color(IVORY,power),3.5)
				lamp(note,power*6,GOLD if i%2 else SEA)
		lyre_wing(hub,side,enamel)
		jewel(Vector2(49*side,106),PI*0.5-side*0.52,53,18,BRASS,GOLD)
	jewel(Vector2(0,114),PI/2,74,26,enamel,GOLD)
	var point := Y*179
	for side: int in [-1,1]:
		var edge_ := X*side*21+Y*113
		tri(point,edge_,hub,SEA,MALACHITE,BLACK)
		edge(edge_,point,GOLD,2.2)
	jewel(Y*132,PI/2,27,9,MALACHITE,GOLD)
	jewel(Y*128,PI/2,14,4,TURQUOISE,ICE)
	lyre_stone(hub,pluck,tonic)
	var bridge_pin := Vector2(0,-82-rise*0.33)
	jewel(bridge_pin,-PI/2,42,17,MALACHITE,GOLD)
	lamp(bridge_pin,9,SEA)

# A narrow reflected band is clipped to the two faces of a folding wing.
# Blue-green reflections are reserved for the twin.
func mirror_plane(root: Vector2, a: Vector2, b: Vector2, end: Vector2, phase: float, hue: Color) -> void:
	var mid := 0.49+0.29*sin(phase)
	var width := 0.13
	var clear := Color(hue,0.0)
	for side: Vector2 in [a,b]:
		for j in range(-1,2):
			var f := mid+j*width
			var line := root.lerp(end,f)
			var stop := root.lerp(side,f)
			var ink := Color(hue,0.72) if j==0 else clear
			strip(line,stop,ink,Color(ink,ink.a*0.31),j==-1)
		if not economy:
			edge(root.lerp(end,mid-0.055),root.lerp(side,mid-0.055),Color(hue,0.42),1.5)

func moth(fold: float, flicker: float, flash: float, ghost: bool) -> void:
	var accent := ICE if ghost else ROSE
	var rim := SEA if ghost else IRIS
	var blue := MALACHITE if ghost else PERIWINKLE
	var purple := TURQUOISE if ghost else VIOLET
	var ink := purple.lerp(IVORY,flash)
	var beat := 0.47+0.53*sin(t*3.7+float(ghost)*PI)
	var spread := (1.0-0.50*fold)*(0.78+beat*0.22)
	var pearl := Color("b4fff2") if ghost else Color("f5c9ff")
	var depth := Color("04384a") if ghost else Color("24164e")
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
			var sheen := 0.5+0.5*cos(i*1.34+beat*3.0+fold)
			tri(rib,a,peak,depth,enamel,rim.lerp(pearl,sheen))
			tri(rib,peak,b,depth,enamel.lerp(accent,sheen),blue)
			edge(a,peak,pearl,2.2)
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
		tri(outer,stem,root,pearl,blue,depth)
		tri(outer,root,rib,rim,depth,blue)
		mirror_plane(root,stem,rib,outer,beat*2.8+fold+side*0.14,pearl)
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
		var ray := dir(angle)
		var cut := ray.orthogonal()
		for h: int in [-1,1]:
			var tip := eye+ray*(length*0.84*h)
			tri(tip,eye+cut*26,eye,pearl,depth,rim)
			tri(tip,eye,eye-cut*26,depth,ink,accent)
		bezel(eye,19,4,angle-1.4,ink,pearl)
		var glint := 0.8*t*side+angle
		for i in 4:
			var q := glint+i*PI/2
			arc(eye,16,rim,2,q,q+1.06)
		jewel(eye,angle+PI/2,15+fold*3,8+4*flicker,ink,accent)
		lamp(eye,4+5*flicker,accent)
		star(eye,7+12*flicker,IVORY,angle)
		for i in 4:
			var q := Vector2(s*(50+i*23),-52-i*12)
			jewel(q,-angle,12,5,ink,accent)
		var whisker := curve(Vector2(14*side,47),Vector2(59*side,80),Vector2(21*side,124),Vector2(68*side,146+beat*12))
		curved_stroke(whisker,BLACK,7)
		curved_stroke(whisker,rim,3)
		lamp(whisker[-1],6,accent)
	for i in 5:
		jewel(Vector2(0,-105+i*23),-PI/2,25,11+i*4,blue,rim)
	jewel(Vector2(0,16),PI/2,62,33,ink,GOLD if not ghost else rim)
	jewel(Y*21,PI/2,43,22,depth,pearl)
	jewel(Y*24,PI/2,29,13,ink,accent)
	lamp(Vector2(0,28),10,accent)
	star(Vector2(0,29),14,IVORY)
