extends "res://src/render/ArmorInk.gd"

const Book := preload("res://src/training/DrillBook.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const SEA := Color("38897f")
const GLASS := Color("8be7ca")
const ORE := Color("c16a39")
const LACQUER := Color("a0353e")
const FROST := Color("ffe4c1")
const PLUM := Color("75588e")
const LILAC := Color("cfb5ff")
const SLATE := Color("342d46")
const HONEY := Color("f8d477")

# The four silhouettes use the same folded plate stock as the main fleet.
# Motion is bound to the firing state, not to the menu or frame rate.
func hull(u: Unit,t: float) -> void:
	var charge := smoothstep(0,Book.READY,Book.READY-u.cd) if u.cd>0 else 0.0
	var thrust := clampf(u.p.distance_to(u.prev)/6.0,0.16,1.0)
	var rim := WHITE if u.flash else FROST
	match u.k:
		"F": _skiff(u,charge,thrust,rim)
		"U": _press(u,thrust,rim)
		"W": _sluice(u,charge,thrust,rim)
		"I": _dish(u,t,thrust,rim)

func _skiff(u: Unit,wind: float,thrust: float,rim: Color) -> void:
	var empty := u.alarm>0
	var open := wind if not empty else 0.72
	var fire := AMBER.lerp(ROSE,wind)
	var back := -X*37
	var hub := -X*14
	drive(back,X,thrust,GLASS,6.5)
	plate(X*14,Vector2(-21,-27),back-X*6,Vector2(-24,24),METAL)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var ankle := -X*14+y*31
		var arch := -X*1+y*(39+5*open)
		var point := X*(32+4*open)+y*(34+6*open)
		if j==1: point -= X*9
		var wrist := X*6+y*26
		var slide := X*(8+7*open)+y*17
		drive(ankle-X*9,X-y*0.13,thrust*0.6,AMBER)
		plate(hub-X*23,ankle,arch,hub+y*13,SEA)
		plate(arch,ankle-X*6,hub-X*15,hub+y*13,rim)
		edge(ankle-X*6,arch,GLASS,2.7)
		plate(point,arch,hub+y*13,slide,SEA)
		plate(point,arch,wrist,slide,rim)
		edge(wrist,slide,INK,4.3)
		conduit(hub+y*15,slide,0.23+open*0.77,fire,2.8)
		hinge(ankle,4.7,BRASS)
		if not economy:
			for i in 3:
				var clip := arch+X*(i*4+1)-y*(3+i)
				edge(clip,clip+X*4-y*5,INK,2.2)
		if not empty:
			var tooth := point+X*10-y*12
			var root := X*(7+12*open)+y*3
			plate(tooth,point,slide,root,Color("84bab0"))
			edge(tooth,root,rim,2.3)
			edge(tooth,tooth-X*6+y*3,fire,2.2)
		else:
			edge(arch,point,GLASS,2.2)
			edge(wrist,wrist+X*10-y*6,HOT,3.1)
	plate(X*10,hub+Vector2.UP*19,back,hub+Vector2.DOWN*18,LACQUER)
	iris(hub,11,fire,open*1.6)
	if empty: return
	var carriage := X*(9+11*wind)
	plate(carriage+X*14,carriage+Vector2.UP*7,carriage-X*8,carriage+Vector2.DOWN*7,rim)
	glow(carriage,3+4*wind,fire)

# Each rectangular shoe has a separate breech and a return spring.
func _press(u: Unit,thrust: float,rim: Color) -> void:
	var active := u.cd<=Book.DISK_DELAY+2*Book.STAMP_STEP and u.cd>0
	var open := smoothstep(0,31,124-u.cd) if active else 0.0
	disc(Z,30,INK)
	for i in 3:
		var v := Vector2.from_angle(i*TAU/3)
		var n := v.orthogonal()
		var slot := 2-i
		var left := u.cd-slot*Book.STAMP_STEP
		var flame := smoothstep(0,Book.DISK_DELAY,Book.DISK_DELAY-left) if left>0 else 0.0
		var back := 1.0-smoothstep(0,16,-left) if left<=0 else 0.0
		if i==2 and not active: back=u.recoil
		var heel := v*(31+open*5-6*back)
		var toe := heel+v*13
		var ink := AMBER.lerp(ROSE,flame)
		drive(heel-v*10-n*22,-n,thrust*0.49,AMBER,3.7)
		plate(heel+n*19,v*5+n*31,-n*5,heel-n*13,METAL)
		for j: int in [-1,1]:
			var arm := n*10*j
			edge(v*9+arm,heel+arm,INK,8)
			edge(v*9+arm,heel+arm,rim,4.3)
			edge(v*14+arm,v*22+arm,COPPER,5.5)
		plate(toe+n*17,toe-n*17,heel-n*20,heel+n*20,ORE)
		plate(toe+n*17,toe-n*17,toe-v*6-n*14,toe-v*6+n*14,rim)
		edge(heel+n*19,heel-n*19,INK,3.1)
		for j in 4:
			var stripe := toe-v*7+n*(j*7-12)
			edge(stripe,stripe-v*5+n*4,INK,3.0)
		hinge(heel-n*19,4.6,BRASS)
		var light := v*26
		disc(light,7,INK)
		arc(light,6.0,BRASS,1.65)
		if left<=Book.DISK_DELAY and left>0: glow(light,3.4+1.2*flame,ink)
		else: disc(light,3.7,METAL)
	plate(X*21,Vector2.UP*20,-X*21,Vector2.DOWN*20,LACQUER)
	plate(X*16,Vector2.UP*16,-X*16,Vector2.DOWN*16,rim)
	plate(X*12,Vector2.UP*12,-X*12,Vector2.DOWN*12,IRON)
	for j: int in [-1,0,1]:
		var p := Vector2(0,5*j)
		edge(p-X*(8-4*absi(j)),p+X*(8-4*absi(j)),HOT if active else AMBER,2.7)

# Telescoping lintels visibly pull apart before the travelling gate.
func _sluice(u: Unit,wind: float,thrust: float,rim: Color) -> void:
	var lift := maxf(wind,u.recoil)
	var hue := LILAC.lerp(ROSE,wind)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var joint := -X*10+y*22
		var end := X*(22-9*u.recoil)+y*(44+6*lift)
		var back := -X*33+y*33
		var guide := X*(30-10*u.recoil)+y*(11+13*lift)
		var lever := guide-X*14+y*5
		drive(back,X,thrust,ROSE,5.8)
		plate(back+y*4,joint-X*5,Vector2(-11,0),-X*35+y*15,METAL)
		edge(joint,lever,INK,10)
		edge(joint,lever,BRASS,5.8)
		edge(joint,lever,SLATE,2.2)
		edge(back,guide-y*3,IRON,7)
		plate(end,joint+y*19,back,lever,PLUM)
		plate(end,guide,lever,joint+y*12,rim)
		plate(end,guide,guide-X*7,lever+y*8,PLUM)
		edge(end,guide,rim,2.6)
		conduit(guide-X*4,end-X*5,0.15+0.85*wind,hue,3.6)
		hinge(joint,5.4,BRASS)
		for i in 3:
			var a := back+X*(7*i+6)-y*3
			edge(a,a+X*7+y*9,INK,3.3)
			edge(a+X*2,a+X*9+y*9,rim,1.3)
		var pivot := -X*9+y*12
		plate(lever-X*4,pivot+y*7,-X*36+y*8,pivot-y*7,COPPER)
		lance(guide,PI*0.5*j,7,5,LACQUER)
		glow(guide,2.8+2.8*wind,hue)
	plate(-X*2,Vector2(-19,-21),-X*46,Vector2(-19,21),METAL)
	plate(-X*3,Vector2(-23,-14),-X*44,Vector2(-23,14),rim)
	plate(-X*8,Vector2(-22,-10),-X*37,Vector2(-22,10),IRON)
	conduit(-X*30,-X*10,0.40+lift*0.60,hue,4.7)

# A perforated gold receiver with an off-axis counterweight. Four lamps
# fill from the hinge to the tip as the tracking sensor acquires the pilot.
func _dish(u: Unit,t: float,thrust: float,rim: Color) -> void:
	var lit := clampf(u.load/float(Book.ACQUIRE),0,1)
	var eye := X*(33-6*u.recoil)
	var joint := -X*14
	var tone := HONEY.lerp(ROSE,lit)
	var tail := Vector2(-37,25)
	if u.recoil>0.06:
		var jet := X*(43+26*u.recoil)
		var n := Vector2.UP*(4+5*u.recoil)
		tri(eye+n,eye-n,jet,Color(WHITE,u.recoil),Color(BRASS,u.recoil),Color(HOT,0))
	drive(tail,X,thrust,HOT)
	plate(Vector2(-4,29),joint,-X*44,tail+Vector2.DOWN*8,COPPER)
	plate(Vector2(-14,27),Vector2(-21,4),Vector2(-44,8),tail,IRON)
	for i in 4:
		var rib := tail+Vector2(5*i,-3)
		edge(rib,rib+Vector2(-5,-13),BRASS,2.0)
	edge(joint,Vector2(-33,-34),IRON,6)
	edge(joint,Vector2(-33,-34),rim,2.1)
	hinge(Vector2(-33,-34),4.6,HONEY)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var root := -X*28
		var last := root
		var tip := X*(11+3*lit)+y*44
		for i in range(1,7):
			var f := i/6.0
			var post := root+y*f*44+X*(39+3*lit)*f*f
			var a := post+X*(11-6*f)
			var color := ORE if i%2 else COPPER
			tri(last,post,a,color,IRON,color)
			tri(last,a,last+X*(12-6*f),IRON,color,Color("99603d"))
			edge(last,post,rim,2.2)
			if not economy:
				edge(last,a,Color(HONEY,0.70),1.5)
				edge(post,a,INK,1.8)
			last=post
		edge(tip,eye,IRON,4.6)
		edge(tip,eye,BRASS,1.6)
		edge(tip,joint,Color(HONEY,0.78),1.6)
		plate(tip+X*5,tip-X*13-y*3,tip-X*21-y*19,tip-y*9,rim)
		hinge(tip,3.9,tone)
	plate(X*22,Vector2(-9,-14),-X*42,Vector2(-9,14),METAL)
	plate(eye,Vector2(-8,-10),joint-X*17,Vector2(-7,10),rim)
	conduit(-X*26,eye,0.27+lit*0.73,tone,4.7)
	disc(eye,12,INK)
	arc(eye,11,rim,2)
	arc(eye,8,LACQUER,3,-1.57+t*0.32,3.22+t*0.32)
	glow(eye+X*3,4.7+lit*2,tone)
	for i in 4:
		var p := Vector2(-14+i*8,-15)
		edge(p,p+Vector2(-2,7),INK,8.1)
		edge(p,p+Vector2(-2,7),tone if lit*4>=i+1 else METAL,5.0)
