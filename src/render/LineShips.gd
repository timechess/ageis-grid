extends "res://src/render/ArmorInk.gd"

const Unit := preload("res://src/enemies/FleetUnit.gd")
const LACQUER := Color("bc4f43")
const NICKEL := Color("e6c9a7")
const FIN := Color("31848a")
const LENS := Color("87e0d8")
const WELD := Color("dfff9b")
const SCARLET := Color("982e47")
const OXIDE := Color("7b413d")

# Unit radius is 50 design units. Rig joints and their travel are local
# to each hull, including in the dossier, at approach and after recoil.
func build(u: Unit,clock: float,delay: int) -> void:
	var wind := smoothstep(0,54,54-delay) if delay>=0 and u.disruption<=0 else 0.0
	var thrust := clampf(u.p.distance_to(u.prev)*0.10,0,1)
	var flash := WHITE if u.flash else NICKEL
	match u.k:
		"B": _bastion(u,wind,flash)
		"V": _hunter(u,wind,thrust,flash)
		"C": _ram(u,wind,thrust,flash)
		"L": _railgun(u,wind,thrust,flash)
		"T": _kiln(u,wind,clock,flash)
		"H": _mender(u,wind,clock,flash)
		"M": _carrier(u,wind,flash)
		"S": _battery(u,wind,thrust,flash)

# Five sockets run along the working arc, with the central barrel set
# behind the shield. The two banks peel away during vulnerability.
func _bastion(u: Unit,wind: float,flash: Color) -> void:
	var breach := smoothstep(0.0,16.0,float(u.exposed))
	var cock := wind*0.8+minf(0.2,u.load*0.04)
	var ink := AMBER.lerp(ROSE,wind)
	lance(-X*12,0,46,39,METAL)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var joint := -X*6+y*26
		var tip := X*(37-15*breach)+y*(29+12*breach)
		var fang := X*(14-16*breach)+y*49
		var elbow := -X*23+y*43
		var root := X*(49-5*breach)+y*(7+23*breach)
		var a := -X*35+y*16
		drive(a,X,0.16+0.14*cock,AMBER,6)
		plate(a-X*9,joint+y*9,elbow+y*2,-X*37+y*28,OXIDE)
		plate(elbow,-X*6+y*44,-X*4+y*21,-X*22+y*11,METAL)
		for i in 3:
			var vent := a+y*(8+i*5)+X*i*5
			edge(vent,vent+X*9-y*6,BRASS,2.8)
		plate(root,tip,elbow,joint-y*16,LACQUER)
		plate(root,tip,joint,X*23+y*(9+11*breach),flash)
		plate(tip,fang,elbow,joint,COPPER)
		edge(fang,elbow,BRASS,2.0)
		edge(tip.lerp(fang,0.18),fang.lerp(elbow,0.22),INK,4.1)
		conduit(joint+y*3,tip-X*4,0.2+0.8*wind,ink)
		hinge(joint,5,BRASS)
		var barrel := X*(34+14*wind-7*u.recoil)+y*5
		edge(y*5,barrel,INK,9)
		edge(y*5,barrel,flash,5)
		edge(barrel-X*5,barrel,ink,5.1)
	plate(X*17,-X*9+Vector2.UP*23,-X*35,-X*9+Vector2.DOWN*23,OXIDE)
	iris(-X*9,13,ink,wind*2.5)
	if u.exposed==0:
		var bound := acos(0.28)
		arc(Z,55,Color(INK,0.95),6.5,-bound,bound)
		arc(Z,55,Color(ink,0.78),2.3,-bound,bound)
		for i in 5:
			var angle := (i-2)*bound*0.4
			var a := angle-bound*0.18
			var b := angle+bound*0.18
			var lit := i<u.load
			arc(Z,55,WHITE if lit else Color(BRASS,0.33),4.5,a,b)
			if lit: arc(Z,58,ink,2.4,a,b)
	if wind>0.02: glow(X*42,2+5*wind,ink)

# The long empty fork folds into the slipstream. Two cold vanes, one red nose.
func _hunter(u: Unit,wind: float,thrust: float,flash: Color) -> void:
	var fold := 1.0 if u.ray>0 else wind
	var heat := maxf(fold,thrust)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var nose := X*29+y*7
		var base := -X*8+y*15
		var spar := -X*(18+20*fold)+y*(42-23*fold)
		var tail := -X*(33+17*fold)+y*(42-21*fold)
		var socket := base+y*2-X*6
		var fork := -X*29+y*(16+6*(1-fold))
		drive(fork-X*5,X,heat,LENS,4.5)
		if u.ray>0:
			var jet := fork-X*4
			tri(jet+y*3,jet-y*3,jet-X*96,WHITE,LENS,Color(FIN,0))
		edge(fork,tail,LENS,4.5)
		edge(base,spar,IRON,11)
		plate(spar,nose,base,tail,FIN)
		edge(spar,nose,LENS,2.8)
		edge(tail,spar,BRASS,2)
		plate(nose,base+y*10,fork,X*3+y*8,IRON)
		conduit(fork,base+y*4,0.4+0.6*heat,LENS,2.9)
		plate(X*21+y*5,base+y*7,-X*14+y*9,X*4,flash)
		hinge(socket,4.5,BRASS)
		edge(nose-X*2,spar.lerp(nose,0.52),WHITE,1.7)
	var point := X*(51+4*fold)
	plate(point,X*6+Vector2.UP*10,-X*21,X*6+Vector2.DOWN*10,LACQUER)
	plate(point,X*14+Vector2.UP*4,-X*6,X*14+Vector2.DOWN*4,flash)
	conduit(-X*7,X*44,0.37+0.63*fold,ROSE,4.5)
	glow(X*4,4+2*fold,ROSE)

# Split ramming shoes. The mass stays aft when the piston moves forward.
func _ram(u: Unit,wind: float,thrust: float,flash: Color) -> void:
	var cock := 1.0 if u.ray>0 else wind
	var drive_level := maxf(thrust,cock)
	plate(X*36,-X*16+Vector2.UP*38,-X*40,-X*16+Vector2.DOWN*38,METAL)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var heel := -X*29+y*23
		var vane := -X*25+y*44
		var p := X*(24+21*cock)+y*17
		var q := X*(6+3*cock)+y*39
		drive(heel,X,drive_level,HOT,7)
		plate(q,vane,heel,X*7+y*9,SCARLET)
		plate(q+y*5,vane,heel,X*8+y*13,LACQUER)
		plate(q,X*4+y*35,-X*18+y*16,X*5+y*9,METAL)
		plate(q,vane+X*4,-X*27+y*33,-X*8+y*27,LACQUER)
		var ram := p-y*10
		var cap := p+y*11-X*4
		edge(heel,p,INK,17)
		edge(heel,p,BRASS,11)
		edge(heel,p,IRON,7)
		plate(cap,p-X*19+y*15,p-X*31-y*2,ram,flash)
		plate(ram-X*4,p-X*21+y*12,p-X*26-y*2,p-X*12-y*10,LACQUER)
		edge(ram,cap,WHITE,3.2)
		for i in 3:
			var notch := cap-X*(5+i*5)
			edge(notch,notch+X*1.5-y*5,INK,2.1)
		var a := -X*28+y*16
		conduit(a,p-X*17,0.29+0.71*cock,HOT)
		for i in 3:
			var slot := -X*(20-i*8)+y*(28-i*1.9)
			edge(slot,slot+X*4+y*(7-i),INK,3.8)
	plate(X*(22+7*cock),Vector2.UP*12,-X*31,Vector2.DOWN*12,LACQUER)
	plate(X*(11+12*cock),-X*11+Vector2.UP*10,-X*22,-X*11+Vector2.DOWN*10,IRON)
	conduit(-X*14,X*18,0.5+0.5*cock,ROSE,6)
	glow(-X*7,5+3*cock,HOT)

# A captive charge slides to the tips of the two rails.
func _railgun(u: Unit,wind: float,thrust: float,flash: Color) -> void:
	var charge := smoothstep(0,110,110-u.cd) if u.disruption<=0 else 0.0
	var hot := AMBER.lerp(ROSE,wind)
	lance(-X*18,0,31,22,IRON)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var rear := -X*36+y*17
		var rail := y*(15-6*charge)
		var muzzle := rail+X*(49+8*wind-10*u.recoil)
		var fin := rear-X*6+y*6
		edge(fin,rear+X*23,BRASS,4.4)
		var blade := -X*21+y*(35+7*charge)
		drive(rear,X,thrust,HOT,5.0)
		plate(X*19+y*18,blade,-X*45+y*21,-X*19+y*10,SCARLET)
		plate(X*23+y*13,blade,-X*21+y*18,-X*4+y*7,flash)
		plate(rail+X*21,rail+X*5+y*9,rail-X*22,rail+X*3-y*5,SCARLET)
		edge(blade,blade+X*12-y*4,BRASS,2.9)
		plate(muzzle,rail+X*13+y*6,rail-X*24,rail-X*5-y*6,METAL)
		edge(rail-X*7,muzzle,INK,6)
		conduit(rail-X*12,muzzle,0.12+0.88*charge,hot,3.5)
		for i in 3:
			var lug := rail+X*(19+9*i)
			edge(lug-y*4,lug+y*6,flash,2.7)
		edge(muzzle-X*6,muzzle,WHITE,4)
		if wind>0: glow(muzzle,2.2+2*wind,hot)
	plate(X*6,-X*21+Vector2.UP*17,-X*51,-X*21+Vector2.DOWN*17,COPPER)
	iris(-X*18,11,hot,charge*3.2)
	if wind>0.05:
		edge(-X*7,X*(54*wind),Color(ROSE,wind),2.6)
		glow(X*44*wind,wind*5,WHITE)

# A three-jaw rotor turns around a hollow firing chamber.
func _kiln(u: Unit,wind: float,t: float,flash: Color) -> void:
	var heat := AMBER.lerp(HOT,wind)
	var spread := wind*7+u.recoil*4
	var angle := t*0.56+maxf(wind,u.recoil)*0.82
	disc(Z,32,IRON)
	arc(Z,27,METAL,5.0)
	arc(Z,21,INK,3.4)
	for j in 3:
		var a := angle+j*TAU/3
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var root := v*(26+spread)
		var tip := v*(40+spread)+n*30
		var toe := v*(31+spread)-n*28
		var wide := v*(48+spread)-n*11
		plate(wide,root+n*10,v*15,root-n*8,METAL)
		edge(v*17,wide,INK,8)
		edge(v*17,wide,BRASS,3.1)
		plate(tip,wide,toe,root,flash)
		plate(tip,v*(40+spread)-n*7,toe-n*3,v*(24+spread),LACQUER)
		edge(wide,tip,BRASS,2.5)
		hinge(root+n*2,5.5,flash)
		arc(Z,27,heat,2.4,a+0.2,a+1.18)
		var gate := v*16
		plate(gate+n*17,gate+v*7,gate-n*11,gate-v*4,COPPER)
		if not economy:
			for i in 3:
				var vane := wide+n*(7*i)-v*6
				edge(vane,vane+n*3-v*7,INK,2.4)
	var chamber := X*(12*wind-6*u.recoil)
	arc(chamber,14+6*wind,Color(heat,0.62),2.4)
	disc(chamber,13+4*wind,INK)
	halo(chamber,45,Color(HOT,0.40+0.45*wind))
	glow(chamber,5+8*wind,heat)

# Split service grippers leave the ceramic cross unobstructed.
func _mender(u: Unit,wind: float,t: float,flash: Color) -> void:
	var linked: bool = u.link!=null and u.link.hp>0 and not u.disruption
	var active := WELD if linked else (ROSE if wind>0.3 else AMBER)
	disc(Z,24,IRON)
	for i in 4:
		var a := PI*0.25+i*PI*0.5+0.12*sin(t*2.6)
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var p := v*(37+(5 if linked else -2))
		edge(v*16,p,INK,11)
		edge(v*16,p,JADE,5.0)
		var tip := p+v*11
		plate(tip,p+n*16,p-v*14,p-n*16,JADE)
		plate(tip+v*4,p+n*14,p-v*7,p-n*14,METAL)
		edge(p+n*14,tip,flash,3.1)
		edge(p-n*14,tip,BRASS,2.6)
		hinge(p,5.6,active)
		arc(Z,28,Color(active,0.76),2.6,a+0.49,a+1.08)
	arc(Z,22,flash,2.6)
	disc(Z,20,INK)
	halo(Z,25,Color(active,0.64))
	for v: Vector2 in [X,Vector2.DOWN]:
		edge(v*-14,v*14,active,9.1)
		edge(v*-12,v*12,WHITE,4.0)

# The two outer rails extend mechanically before the pod launches.
func _carrier(u: Unit,wind: float,flash: Color) -> void:
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var well := y*29
		var cap := well+y*(13+7*wind)
		plate(X*33+y*5,X*24+cap,-X*32+well,-X*39+y*11,METAL)
		plate(X*27+y*11,X*25+cap,-X*3+well,-X*13+y*10,flash)
		plate(-X*16+well,-X*5+cap,-X*32+cap,-X*38+y*14,COPPER)
		edge(cap-X*24,cap+X*17,INK,8)
		edge(cap-X*22,cap+X*15,BRASS,2.5)
		disc(well,13,IRON)
		arc(well,12,AMBER,2.8)
		for i in 4:
			var v := Vector2.from_angle(i*PI/2+wind*0.78)
			edge(well+v*4,well+v*10,BONE,2.7)
		glow(well,3.4+3.1*wind,ROSE)
		drive(-X*32+y*12,X,0.26,AMBER)
	plate(X*47,Vector2.UP*17,-X*45,Vector2.DOWN*17,LACQUER)
	plate(X*45,Vector2.UP*8,-X*8,Vector2.DOWN*8,flash)
	iris(-X*12,13,AMBER,wind*1.5)

func _battery(u: Unit,wind: float,thrust: float,flash: Color) -> void:
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var tip := -X*27+y*42
		var rack := y*(25+5*wind)
		var muzzle := rack+X*(34+6*wind-9*u.recoil)
		drive(-X*34+y*18,X,thrust,HOT)
		plate(X*27+y*9,tip,-X*39+y*25,-X*13+y*6,LACQUER)
		tri(tip,-X*34+y*27,X*14+y*15,BRASS,IRON,COPPER)
		edge(tip,X*19+y*14,flash,2.4)
		for i in 3:
			var vent := -X*(26-5*i)+y*(32-3*i)
			edge(vent,vent+X*6-y*9,INK,2.4)
		plate(rack+X*21,rack-X*12+y*7,rack-X*25,rack-X*6-y*7,METAL)
		edge(rack-X*9,muzzle,INK,9)
		edge(rack-X*8,muzzle,flash,5.5)
		conduit(rack-X*8,muzzle-X*3,0.16+0.84*wind,HOT,2.1)
		edge(muzzle-X*7,muzzle,BRASS,5.5)
		glow(muzzle,2.7+2.8*wind+2*u.recoil,ROSE.lerp(WHITE,wind))
	lance(Z,0,50,16,flash)
	lance(X*16,0,24,7,IRON)
	edge(X*22,X*43,AMBER,2.0)
	iris(-X*7,12,ROSE,1.5*wind)
