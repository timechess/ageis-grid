extends "res://src/render/ArmorInk.gd"

const Unit := preload("res://src/enemies/FleetUnit.gd")
const Shell := preload("res://src/combat/ShellConductor.gd")
const Y := Vector2.DOWN
const BRONZE := Color("aa693a")
const TIN := Color("d1c5ae")
const JASPER := Color("338c88")
const PEARL := Color("7fffe1")
const SILK := Color("fc9bc9")
const MULBERRY := Color("92407a")
const DEEP := Color("473157")

# The magazine counter records everything captured during this cycle, even
# after a pearl is broken. Light only the fittings with a live attachment.
static func sockets(u: Unit,units: Array) -> int:
	var mask := 0
	for part: Unit in units:
		if part.hp<=0: continue
		if u.k=="N" and part.k=="mote" and part.owner==u and part.joint>=0:
			mask |= 1<<part.joint
		elif u.k=="E" and part.k=="knot" and part.owner==u:
			mask |= 1 if part.flank<0 else 2
		elif u.k=="g" and part.k=="pod" and part.parent==u:
			mask |= 1 if part.offset.y<0 else 2
	return mask

func build(u: Unit,t: float,slots: int) -> void:
	var time := u.cd if not u.disruption else 999
	var flash := WHITE if u.flash else TIN
	match u.k:
		"g": _ballast(u,1.0-smoothstep(0,54,time),t,slots,flash)
		"E": _loom(u,1.0-smoothstep(0,104,time),t,slots,flash)
		"N": _nautilus(u,1.0-smoothstep(Shell.AIM,Shell.LOAD,time),t,slots,flash)
		"pod": _magazine(u,flash)

# Broad diving planes carry the two independent gravity charges. The gaps
# stay dark when a bay is gone. Behind the brass lip the vanes turn inward.
func _ballast(u: Unit,wind: float,t: float,slots: int,flash: Color) -> void:
	var heat := AMBER.lerp(ROSE,wind)
	for j: int in [-1,1]:
		var n := Y*j
		var charged := slots & (1 if j<0 else 2)
		var bay := -X*7+n*34
		var brace := X*(28+wind*7)+n*37
		var stern := -X*42+n*19
		drive(stern,X,0.33+0.12*wind,heat,6)
		plate(brace,bay+n*4,stern-n*8,X*4-n*2,BRONZE)
		plate(stern-X*9,stern+n*13,bay+n*2,-X*20+n*9,DEEP)
		plate(X*51+n*14,brace,-X*8+n*17,X*7,Color("935f92"))
		edge(brace+X*2,X*49+n*14,flash,2.8)
		plate(X*57+n*6,X*41+n*26,X*19+n*14,X*24,COPPER)
		edge(brace-X*4,bay+X*11,INK,6)
		if charged: conduit(brace-X*4,bay+X*9,wind,heat,3.5)
		edge(stern-n*6,bay-n*9,BRASS,2.6)
		for i in 3:
			var grid := stern+X*(3+i*5)+n*8
			edge(grid,grid+X*6-n*12,IRON,4)
			edge(grid,grid+X*6-n*12,BRASS,1.4)
		hinge(bay,6,heat if charged else METAL)
	disc(Z,30,INK)
	arc(Z,28,BRONZE,4.8)
	for i in 3:
		var a := t*1.1+i*TAU/3
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var spat := v*(22-5*wind)
		tri(spat+n*9,n*21-v*15,-v*10,BRASS,BRONZE,DEEP)
		edge(spat+n*9,-v*10,Color(heat,0.72),2.1)
		arc(Z,27,flash,2.8,a,a+1.08)
	disc(Z,12,INK)
	arc(Z,10,heat,2.1)
	glow(Z,4.0+3*wind,heat if not u.flash else WHITE)

func _magazine(u: Unit,flash: Color) -> void:
	var host := u.parent as Unit
	var level := 0.0 if not host or host.disruption else 1.0-smoothstep(0,54,host.cd)
	var ink := AMBER.lerp(HOT,level)
	var heavy := host and host.k=="g"
	disc(Z,44,IRON)
	arc(Z,43,INK,8)
	for i in 4:
		var a := i*TAU/4.0+PI*0.25
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var p := v*(39+level*6)
		plate(p+v*11,p+n*23,v*17,p-n*23,BRONZE if heavy else METAL)
		edge(p+n*14,p-n*14,flash,4)
		arc(Z,26,ink,4.5,a-0.59,a+0.59)
	if heavy:
		for i in 3:
			var a := i*TAU/3+level*1.08
			arc(Z,17,flash,3.5,a,a+1.4)
	glow(Z,10+6*level,ink if not u.flash else WHITE)

# A counterweighted pair of shears. The two spindles pay out separately.
func _loom(u: Unit,wind: float,t: float,slots: int,flash: Color) -> void:
	var heat := SILK.lerp(ROSE,wind)
	plate(-X*52,Y*29,X*22,-Y*29,DEEP)
	for j: int in [-1,1]:
		var n := Y*j
		var lit := slots & (1 if j<0 else 2)
		var s := wind if lit else 0.0
		var root := -X*16+n*19
		var elbow := -X*(31+4*s)+n*(39+8*s)
		var finger := X*20+n*(46+10*s)
		var wheel := X*16+n*(22+9*s)
		var beak := X*(52+5*s)+n*(8+18*s)
		plate(-X*55+n*32,elbow,root,-X*31+n*11,MULBERRY)
		plate(-X*61+n*8,-X*37+n*27,root,-X*22+n*2,METAL)
		plate(finger,elbow,root,X*14+n*20,DEEP)
		plate(finger+X*10,elbow,elbow-n*8,X*3+n*28,flash)
		edge(elbow+X*7,finger-X*10,SILK,2.7)
		hinge(elbow,5,BRASS)
		plate(beak,wheel+n*11,root,X*18-n*2,MULBERRY)
		plate(beak+X*6-n*3,wheel,wheel-X*13-n*13,X*31+n*6,flash)
		edge(beak-X*5,wheel,IRON,4.8)
		disc(wheel,12,INK)
		arc(wheel,10,BRASS,2.0)
		for i in 3:
			var a: float = j*(t*(3.0 if lit else 0.6)+wind*2.3)+TAU*i/3.0
			arc(wheel,7,heat if lit else METAL,3,a,a+1.37)
		if lit:
			conduit(wheel,beak,0.36+0.64*s,heat,3.3)
			glow(wheel,3.6,heat)
			edge(wheel,elbow,Color(SILK,0.87),1.7)
			edge(elbow,-X*6,SILK,1.4)
			if s>0.25: glow(beak,3+s*1.9,heat)
		else:
			hinge(wheel,4,METAL)
	plate(X*33,Y*21,-X*48,-Y*21,DEEP)
	plate(X*26,Y*16,-X*26,-Y*16,MULBERRY)
	for j: int in [-1,1]:
		var n := Y*j
		edge(-X*28,-X*9+n*12,flash,2.6)
		edge(-X*9+n*12,X*19,SILK,2.0)
	disc(-X*7,10,INK)
	glow(-X*7,5+wind,WHITE if u.flash else heat)

# Segmented nacre on a single continuous, off-centre spiral. The tentacles
# close as the pearls stop orbiting and the five fittings face their orbits.
func _nautilus(u: Unit,wind: float,t: float,slots: int,flash: Color) -> void:
	var eye := -X*9
	var heat := PEARL.lerp(AMBER,wind)
	var kick := u.recoil*8
	disc(eye,41,INK)
	plate(X*49,Y*32,eye-X*16,-Y*32,JASPER)
	for j: int in [-1,1]:
		var n := Y*j
		for i in 3:
			var lift := sin(t*3.2+i*1.48)*4.0
			var heel := X*11+n*(6+i*9)
			var reach := X*(46-4*i-kick)+n*(i*16+13+lift*(1-wind))
			var toe := X*(67-i*10-kick)+n*(i*17+12+lift*0.58-(i*3+3)*wind)
			var line := PackedVector2Array([heel,reach,toe])
			stroke(line,INK,10-i)
			stroke(line,JASPER,6-i)
			edge(heel,reach,flash,2.6)
			edge(reach,toe,heat,2.6)
			hinge(reach,3.3,BRASS)
			tri(toe-X*8+n*4,toe-X*8-n*4,toe+X*4,JASPER,flash,heat)
		plate(X*34+n*21,X*15+n*35,-X*9+n*28,X*17+n*9,JASPER)
		edge(X*13+n*22,X*30+n*21,BRASS,2.2)
	for i in range(16,-1,-1):
		var a := -0.71-i*0.493
		var v := Vector2.from_angle(a)
		var n := v.rotated(-0.493)
		var r := 53-i*2.03
		var edge1 := eye+v*r
		var edge2 := eye+n*(r-2.03)
		var inner := eye+v*r*0.5
		var base := eye+n*r*0.46
		var metal := JASPER.lightened(0.19) if i%3==0 else JASPER.darkened(0.1)
		var lip := edge1.lerp(edge2,0.44)+v.rotated(-0.24)*(2.0 if i<11 else 1.0)
		tri(edge1,edge2,inner,PEARL if i%3==0 else flash,metal,IRON)
		tri(inner,edge2,base,IRON,metal,INK)
		tri(edge1,lip,edge2,PEARL,flash,BRONZE)
		edge(edge1,lip,flash,2.3)
		edge(lip,edge2,BONE,1.9)
		edge(inner,edge1,INK,3.2)
		edge(inner,edge1,PEARL,1.3)
		if i<9 and not economy:
			var pin := edge1.lerp(edge2,0.51).lerp(inner,0.29)
			disc(pin,1.75,IRON)
			disc(pin,0.81,BRASS)
		if not economy: edge(edge1.lerp(inner,0.22),edge2.lerp(base,0.22),Color(INK,0.52),1.7)
	var hub := eye+X*2
	disc(hub,19,INK)
	arc(hub,17,BRASS,2.1)
	for i in Shell.LIMIT:
		var a := u.spin+i*TAU/Shell.LIMIT
		var live := slots & (1<<i)
		arc(hub,12,heat if live else METAL,4.8,a-0.43,a+0.43)
		if live: arc(hub,15,WHITE,2.0,a-0.19,a+0.19)
	glow(hub,5+1.2*wind,WHITE if u.flash else heat)
	plate(X*37,Y*12+X*16,X*13,-Y*12+X*16,flash)
	edge(X*21,X*32,INK,6)
	edge(X*23,X*31,heat,3)
