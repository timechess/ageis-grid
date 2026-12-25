extends Node2D

const L := preload("res://src/ui/FlightText.gd")

const Sector := preload("res://src/combat/Sector.gd")
const PhaseStrike := preload("res://src/render/bosses/PhaseStrike.gd")
const LIGHT_HULLS := {
	"rank":preload("res://assets/wing/Rank.svg"),
	"swarm":preload("res://assets/wing/Swarm.svg"),
	"orbit":preload("res://assets/wing/Orbit.svg")
}
const Z := Vector2.ZERO
const X := Vector2.RIGHT
const WHITE := Color("fff5da")
const HOT := Color("ff524c")
const AMBER := Color("ffb24a")
const ROSE := Color("ff506f")
const INK := Color("100f20")
const METAL := Color("544050")
const BONE := Color("dcbaa1")
const COPPER := Color("b76750")
const BRASS := Color("ffc37e")
const IRON := Color("272034")
const JADE := Color("ced7a6")
const FONT := preload("res://assets/fonts/Dock.otf")
var lab: Node2D
var top := false
var preview := ""
var preview_clock := 0.0
var pen := preload("VectorInk.gd").new()
var wing := preload("EliteArt.gd").new()
var portraits := preload("res://src/render/bosses/Portraits.gd").new()
var signals := preload("res://src/render/bosses/Signals.gd").new()
var contact_light: PhaseStrike

var reflections: ShaderMaterial
var lights := PackedVector4Array()

func set_economy(value: bool) -> void:
	pen.economy = value
	wing.economy = value
	portraits.economy = value
	signals.economy = value
	if contact_light: contact_light.light.set_shader_parameter("economy",value)

func _ready() -> void:
	# Portraits, silhouettes and hostile telegraphs never flash.
	if top or not lab: return
	contact_light = PhaseStrike.new()
	contact_light.light.set_shader_parameter("economy",pen.economy)
	add_child(contact_light)
	reflections = ShaderMaterial.new()
	reflections.shader = preload("res://assets/shaders/ContactLight.gdshader")
	lights.resize(4)
	material = reflections

func _contacts() -> void:
	var n := 0
	var events: Array = lab.feedback.events
	for i in range(events.size()-1,-1,-1):
		var event: RefCounted = events[i]
		if event.age>=0.068 or event.kind not in ["hit","weak","slam","dash_hit"]: continue
		var radius := 112.0 if event.kind=="slam" else 83.0
		var peak := 1.0-smoothstep(0.024,0.068,event.age)
		var p: Vector2 = event.origin
		lights[n] = Vector4(p.x,p.y,1.0/(radius*radius),peak*(0.29 if lab.steady else 0.88))
		n += 1
		if n==lights.size(): break
	if n: reflections.set_shader_parameter("lights",lights)
	reflections.set_shader_parameter("count",n)

func ring(p: Vector2, r: float, ink: Color, w:=2.0, a:=0.0, b:=TAU) -> void:
	pen.arc(p,r,ink,w,a,b)

func glow(p: Vector2, r: float, ink: Color) -> void:
	pen.halo(p,5.4*r,Color(ink,0.51*ink.a))
	pen.disc(p,r,ink)
	pen.disc(p,r*0.5,WHITE)

# A folded armour plate with a raised keel, dark bevel and fine engraved edge.
func plate(a: Vector2,b: Vector2,c: Vector2,d: Vector2,ink: Color) -> void:
	if not pen.economy:
		pen.bevel_outline(a,b,c,d,INK,4)
	var rim := ink.lerp(WHITE,0.46)
	pen.tri(a,b,c,rim,ink,ink.darkened(0.24))
	pen.tri(a,c,d,ink.darkened(0.18),ink.darkened(0.73),IRON.lerp(ink,0.31))
	pen.edge(a,c,ink.lightened(0.25),1.3)
	pen.edge(a,b,BONE,1.5)
	if pen.economy: return
	pen.edge(a,a.lerp(b,0.42),WHITE,1.75)
	pen.edge(a.lerp(d,0.27),d,Color(BRASS,0.58),1.5)
	pen.edge(a.lerp(b,0.2),c.lerp(b,0.2),INK,1.2)
	if a.distance_squared_to(c)>1400:
		pen.edge(a.lerp(d,0.21),c.lerp(d,0.21),Color(INK,0.72),1.1)
		pen.edge(a.lerp(b,0.32),b.lerp(c,0.68),Color(WHITE,0.44),0.9)
		pen.disc(a.lerp(c,0.79),1.8,INK)
		pen.disc(a.lerp(c,0.79),0.86,BRASS)

func lance(p: Vector2, angle: float, length: float, width: float, ink: Color) -> void:
	var axis := Vector2.from_angle(angle)
	var side := axis.orthogonal()*width
	plate(p+axis*length,p+side,p-axis*length*0.57,p-side,ink)

func iris(p: Vector2,r: float,ink: Color,turn: float) -> void:
	pen.disc(p,r+3.4,INK)
	ring(p,r+1,BRASS,1.9)
	ring(p,r-2,ink,2.2)
	for i in 3:
		var a := turn+TAU*i/3
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		pen.tri(p+v*r*1.22+n*4,p+v*r*1.22-n*4,p+v*r*0.63,WHITE,COPPER,BONE)
		ring(p,r*0.71,BONE,1.7,a+0.31,a+1.39)
	glow(p,r*0.47,ink)
	pen.edge(p-X*r*0.93,p+X*r*0.93,Color(ink,0.55),2.3)
	pen.disc(p,r*0.26,WHITE)

# Articulated outer assemblies sit behind the armour and move before fire.
func rig(u: Sector.Unit, t: float, lit: Color) -> void:
	var k := u.k
	var open := smoothstep(0.0,54.0,54.0-u.cd)
	var thrust := clampf(u.p.distance_to(u.prev)*0.10,0,1)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var socket := -X*24+y*19
		if k in ["S","C","V","L","T","B"]:
			var length := 16+thrust*40+3*sin(t*23+j)
			pen.edge(socket,socket-X*length,Color(ROSE,0.26),8)
			pen.edge(socket,socket-X*length*0.79,AMBER,2)
			lance(socket,0,17,7,IRON)
			pen.edge(socket-X*9-y*4,socket-X*9+y*4,lit,2)
		match k:
			"S":
				# Swept spars stay bolted to the drive. Only the barrels recoil.
				plate(X*12+y*10,-X*31+y*45,-X*48+y*38,-X*17+y*10,IRON)
				pen.edge(-X*37+y*38,-X*19+y*16,METAL,3.6)
			"C":
				var tip := X*57+y*(7+9*open)
				plate(tip,-X*12+y*40,-X*46+y*53,-X*8+y*24,Color("9b3a47"))
				pen.edge(tip,-X*46+y*53,lit,1.8)
			"B":
				for i in 3:
					var v := Vector2.from_angle(j*(0.75+i*0.24))
					lance(v*47,v.angle()+j*1.36,23,9,BRASS if i%2 else METAL)
			"L":
				var rail := y*(9+open*16)
				lance(-X*25+rail,PI-j*0.15,41,6,IRON)
				pen.edge(rail+X*22,rail+X*86,lit,2)
			"M","g":
				for i in 3:
					lance(y*(24+i*10)-X*16,PI,34-i*5,6,IRON)
				if k=="g": ring(Z,57,ROSE,1.6,t+j*PI/2,t+j*PI/2+1.6)
			"H":
				ring(Z,52,Color(JADE,0.64),1.3,t+j*PI/2,t+j*PI/2+2.45)
			"T":
				for i in 5:
					var v := Vector2.from_angle(j*PI/2+i*PI/5-t)
					pen.edge(v*43,v*54,BRASS,2)

func hull(u: Sector.Unit, clock: float, _phase: int) -> void:
	var k := u.k
	pen.halo(Z,117,Color("030719dc"))
	if k in Sector.Wing.TYPES:
		pen.flush()
		wing.draw(self,u,clock)
		return
	var ready := u.cd<=54 and Sector.Stats.has_cycle(k) and not u.disruption
	var light := WHITE if u.flash else (HOT if ready else COPPER)
	var accent := AMBER if k in ["B","M","g","T","H"] else ROSE
	rig(u,clock,accent if ready else BONE)
	if ready: glow(Z,22,Color(accent,0.25))
	match k:
		"N":
			var shell := Color("259ca1") if not u.flash else WHITE
			var crest := Color("ffdc90")
			var open := 1.0 if u.cd>117 else u.cd/117.0
			for j: int in [-1,1]:
				for i in 4:
					var n := Vector2.from_angle(j*(0.36+i*0.29+0.24*open))
					var root := n*29
					var tip := root+n.rotated(j*0.75)*(28+10*open+4*sin(clock*3.6+i))
					lance(tip.lerp(root,0.41),root.angle_to_point(tip),19,6+i,Color("59c9c3"))
					glow(tip,2.3,crest)
			pen.disc(Z,44,IRON)
			for i in 18:
				var q := (19-i)/19.0
				var axis := Vector2.from_angle(u.spin*0.39+i*0.54)
				var back := axis.rotated(0.62)
				var edge := axis*(15+q*36)
				var ridge := back*(15+q*34)
				var base := axis*(12+q*14)
				plate(edge,base,back*(11+q*14),ridge,shell.darkened(0.12+0.3*(i%2)))
				pen.edge(edge,ridge,crest,1.6)
			for i in 5:
				var v := Vector2.from_angle(TAU*i/5+u.spin)
				glow(v*27,3.2,crest if i<u.load else Color("35516c"))
		"V":
			var fold := clampf(1-u.cd/54.0,0,1) if u.ray<=0 else 1.0
			for side: int in [-1,1]:
				var n := Vector2.DOWN*side
				var tip := n*(60-36*fold)-X*(39+44*fold)
				plate(tip,X*5+n*31,X*44+n*4,-X*26+n*11,Color("38879e"))
				pen.edge(tip,X*16+n*20,Color("73dfdf"),3)
				pen.edge(-X*27+n*16,-X*(69+76*fold)+n*16,Color("71ebff",0.48),5)
			lance(X*19,0,56,15,light)
			glow(X*35,6,AMBER)
		"E":
			for i in 6:
				var a := i*PI/3+clock*0.51
				var n := Vector2.from_angle(a)
				var joint := n.rotated(0.31)*(59+9*sin(clock*3.0))
				var p := n*34
				pen.edge(p,joint,IRON,10)
				pen.edge(p,joint,BRASS,2.2)
				lance(joint,a+2.16,29,10,Color("8456a1"))
				glow(joint,4,ROSE)
				ring(Z,46,Color("e7b4ff"),2.0,a,a+0.72)
				lance(n*28,a+PI/2,20,13,light)
			ring(Z,25,Color("e76bdb"),4)
		"S":
			var charge := smoothstep(0,54,54-u.cd) if ready else 0.0
			for side: int in [-1,1]:
				var y := Vector2(0,side)
				var tip := -X*29+y*47
				var rack := y*27
				var muzzle := rack+X*(38-6*u.recoil)
				plate(X*28+y*9,tip,-X*39+y*29,-X*13+y*6,light)
				pen.tri(tip,-X*34+y*31,X*14+y*15,BRASS,IRON,COPPER)
				pen.edge(tip,X*19+y*14,BONE,1.9)
				for i in 3:
					var vent := -X*(28-5*i)+y*(36-3*i)
					pen.edge(vent,vent+X*6-y*9,INK,2.4)
				plate(rack+X*21,rack-X*12+y*6,rack-X*25,rack-X*6-y*7,METAL)
				pen.edge(rack-X*9,muzzle,INK,8)
				pen.edge(rack-X*8,muzzle,BONE,3.5)
				pen.edge(rack-X*8,muzzle-X*3,IRON,1.6)
				pen.edge(muzzle-X*8,muzzle,BRASS,5.5)
				pen.edge(rack-X*8,rack-X*8+X*(7+26*charge),AMBER,2.0)
				glow(muzzle,2.7+2.8*charge+2*u.recoil,accent.lerp(WHITE,charge))
			lance(Z,0,51,15,BONE)
			lance(X*16,0,24,7,IRON)
			pen.edge(X*22,X*43,AMBER,2.0)
		"B":
			lance(Z,0,36,32,METAL)
			for j: int in [-1,1]:
				plate(Vector2(49,0),Vector2(22,j*59),Vector2(-34,j*41),Vector2(10,0),light)
				plate(Vector2(39,j*8),Vector2(16,j*45),Vector2(-10,j*36),Vector2(15,j*17),BONE)
				for i in 3: pen.edge(Vector2(-36+6*i,j*34),Vector2(-51+6*i,j*21),COPPER,3)
			if not u.exposed:
				ring(Z,55,Color(accent,0.4),7,-1.285,1.285)
				ring(Z,59,accent,2,-1.285,1.285)
				ring(Z,63,WHITE,3,-1.28,-1.28+2.56*minf(1,u.load/5.0)+0.001)
		"H":
			for i in 4:
				var a := i*PI/2+clock*0.57
				lance(Vector2.from_angle(a)*27,a,33,13,BONE)
				ring(Z,41,AMBER,2,a+0.2,a+1.37)
			pen.disc(Z,23,INK)
			ring(Z,22,JADE,2)
			ring(Z,17,Color(JADE,0.55),1)
			for i in 2:
				pen.edge(X.rotated(i*PI/2)*-14,X.rotated(i*PI/2)*14,AMBER,7)
				pen.edge(X.rotated(i*PI/2)*-11,X.rotated(i*PI/2)*11,WHITE,2.6)
			pen.halo(Z,37,Color(AMBER,0.58))
			return
		"C":
			for j: int in [-1,1]:
				plate(Vector2(63,5*j),Vector2(-30,44*j),Vector2(-11,16*j),Vector2(-35,3*j),light)
				pen.edge(Vector2(44,9*j),Vector2(-19,30*j),AMBER,3)
			lance(Z,0,37,11,METAL)
			for side: int in [-1,1]:
				var tip := Vector2(-27,40*side)
				pen.edge(tip,Vector2(57,5*side),WHITE,1.9)
				pen.edge(tip,Vector2(-18,21*side),BRASS,3.1)
				glow(tip,3.1,ROSE)
			pen.edge(X*20,X*57,AMBER,2.7)
			if u.ray>0: pen.edge(Z,-X*110,Color(HOT,0.53),9)
		"g","M":
			if k=="g":
				for i in 7:
					var a := i*TAU/7+clock*1.2
					var dir := Vector2.from_angle(a)
					lance(dir*56,a+0.63,22,7,Color("875697"))
					ring(Z,62,ROSE,2,a,a+0.52)
			for i in range(-2,3):
				lance(Vector2(i*15,0),PI/2,49-abs(i)*6,11,BONE if i%2 else light)
			lance(Z,0,54,18,METAL)
		"pod":
			for i in 6:
				var a := TAU*i/6
				lance(Vector2.from_angle(a)*35,a+0.55,18,16,light)
			ring(Z,26,AMBER,3)
		"L":
			for j: int in [-1,1]:
				lance(Vector2(12,j*15),0,76,9,BONE)
				lance(Vector2(-27,j*21),j*0.5,39,15,light)
			pen.edge(-X*51,X*78,accent,2)
			for j: int in [-1,1]:
				var rail := Vector2.DOWN*j*15
				pen.edge(rail-X*9,rail+X*73,Color("190e29"),4.7)
				pen.edge(rail+X*17,rail+X*73,BRASS,2.2)
				glow(rail+X*73,3.7,ROSE)
		"T":
			for i in 3:
				var a := clock+i*TAU/3
				lance(Vector2.from_angle(a)*39,a+1.2,34,11,light)
				ring(Z,31,AMBER,4,a,a+1.7)
			ring(Z,24,HOT,2)
	if k in ["M","g","N","B","E"]:
		for i in 4:
			var v := Vector2.from_angle(PI*0.25+i*PI/2)
			var tip := v*32
			pen.edge(v*18,tip,IRON,5.1)
			pen.edge(v*18,tip,Color(BRASS,0.85),2.1)
			glow(tip,2.6,accent)
	if k in ["B","g","E"]:
		for i in 12:
			var spoke := Vector2.from_angle(TAU*i/12+clock*0.29)
			pen.edge(spoke*20,spoke*(27 if i%3==0 else 24),BONE,1.5)
	if k=="C":
		for j: int in [-1,1]:
			for i in 3:
				var v := Vector2(15-i*10,j*(12+i*4))
				pen.edge(v,v+Vector2(-3,j*6),WHITE,2)
	iris(Z,15,WHITE if u.flash else accent,clock*1.7)
	if ready: glow(Vector2(22,0),3+(54-u.cd)*0.12,accent)

func beam(a: Vector2,b: Vector2,fire: bool,ink:=HOT) -> void:
	if not fire:
		pen.edge(a,b,Color(INK,0.55),6)
		pen.edge(a,b,Color(ink,0.15),14)
		pen.dash(a,b,Color(ink,0.93),3.1,16)
		return
	pen.edge(a,b,Color(ink,0.16),45)
	pen.edge(a,b,ink,14)
	pen.edge(a,b,WHITE,4)

func light_hull(u: Sector.Unit, here: Vector2, intro: int) -> void:
	var size := 1.32*maxf(0.01,smoothstep(0,0.72,1.0-intro/72.0))
	pen.flush()
	draw_set_transform(here,u.face.angle(),Vector2.ONE*size)
	draw_texture_rect(LIGHT_HULLS[u.k],Rect2(-20,-20,40,40),false)
	if u.flash:
		var strength := u.flash/6.0
		pen.edge(Vector2(5,-5),Vector2(10,0),Color(WHITE,strength),2)
		pen.edge(Vector2(10,0),Vector2(5,5),Color(BRASS,strength),2)
		pen.flush()
	draw_set_transform(Z)

func approach(stream: Sector.Light, t: float) -> void:
	if stream.entering.is_empty(): return
	var axis := stream.direction
	var across := axis.orthogonal()
	var point := stream.marker+axis*30
	var fade := 1.0-smoothstep(20,48,stream.elapsed)
	for i in 3:
		var tip := point+axis*(i*14+stream.elapsed*0.65)
		for side: int in [-1,1]:
			pen.edge(tip-axis*10+across*side*16,tip,Color(BRASS,fade*(1-i*0.24)),3)
	for u in stream.entering:
		var here := u.at(lab.fraction)
		var tail := here-u.face*u.radius
		var length := minf(u.p.distance_to(u.prev)*3.0,clampf(u.radius,18,48))
		if length>1.0: pen.edge(tail,tail-u.face*length,Color(COPPER,0.68),2.5)
		if u.k in Sector.Light.TYPES:
			light_hull(u,here,0)
		else:
			pen.flush()
			draw_set_transform(here,u.face.angle(),Vector2.ONE*u.radius/50)
			hull(u,t,0)
			pen.flush()
			draw_set_transform(Z)

func warning(u: Sector.Unit) -> void:
	if u.k in Sector.Wing.TYPES or u.cd>54 or u.disruption>0 or not Sector.Stats.has_cycle(u.k): return
	var ink := AMBER if u.cd>21 else ROSE
	var here := u.at(lab.fraction)
	var p := here+u.face*u.radius
	if u.k=="N":
		ring(here,u.radius+u.cd,ink,2.5)
	elif u.k=="E":
		ring(here,u.radius+u.cd,ink,2.5)
	elif u.k=="V":
		signals.corridor(here,here+u.face*810,39,1-u.cd/54.0,AMBER)
	elif (u.k=="S" and u.seq>=4 and u.seq%4==0) or (u.k=="B" and u.load>=5):
		var n := 2 if u.k=="S" else 5
		for i in range(-n,n+1):
			var dir := u.face.rotated(i*(0.21 if u.k=="S" else 0.18))
			pen.dash(p,p+dir*550,Color(ink,0.56),2,18)
	elif u.k=="S" and u.seq%4==2:
		for i in range(-2,3):
			var line := PackedVector2Array()
			for s in 42:
				line.append(p+u.face*16*s+u.face.orthogonal()*(i*103+(1-cos(s*0.154))*46*(-1 if i%2 else 1)))
			pen.stroke(line,Color(ink,0.48),2)
	elif u.k in ["L","C","T"]: beam(p,p+u.face*(950 if u.k=="C" else 4100),false,ink)
	elif u.k in ["M","g"]: ring(here,120-u.cd,AMBER,2)
	elif u.k=="S" and u.seq%2:
		var gap := 1 if u.seq%4==1 else -2
		for i in range(-6,7):
			if i==gap or i==gap+1: continue
			var a := p+u.face.orthogonal()*64*i
			if lab.sector.inside_arena(a,0): pen.dash(a,a+u.face*2000,Color(ink,0.38),2,20)
	else: pen.dash(p,p+u.face*2300,Color(ink,0.65),2,20)

func _draw() -> void:
	if reflections: _contacts()
	pen.c = self
	paint()
	pen.flush()

func paint() -> void:
	if preview!="":
		# Keep the feather width in screen pixels in both the contact strip and
		# the enlarged dossier. Boss portraits use quarter-scale design units.
		var scale_px := maxf(0.01,get_screen_transform().x.length())
		pen.pixel = minf(2.4,1.0/scale_px)
		wing.pixel = pen.pixel
		if preview in Sector.BOSSES:
			portraits.pixel = minf(2.4,4.0/scale_px)
			draw_set_transform(Z,0,Vector2.ONE*0.25)
			portraits.portrait(self,preview,preview_clock)
			portraits.flush()
			draw_set_transform(Z)
			return
		var sample := Sector.Unit.new()
		sample.k = preview
		sample.cd = 90
		sample.radius = Sector.Stats.ROWS[preview][Sector.Stats.RADIUS]
		if preview in ["M","g"]:
			var pod := Sector.Unit.new()
			pod.k = "pod"
			for side: int in [-1,1]:
				draw_set_transform(Vector2(-9,75*side))
				hull(pod,preview_clock,1)
				pen.flush()
			draw_set_transform(Z)
		hull(sample,preview_clock,1)
		return
	var d: Sector = lab.sector
	if contact_light: contact_light.show_contact(d,lab.fraction,lab.steady)
	if not d: return
	signals.steady = lab.steady
	signals.draw(self,d,top,lab.fraction)
	signals.flush()
	if top:
		dangers(d)
		return
	var t: float = (d.time-1.0+lab.fraction)/60.0
	if d.stream: approach(d.stream,t)
	if d.boss:
		portraits.draw(self,d,lab.fraction,lab.steady)
		portraits.flush()
	for u in d.units:
		if u.k in Sector.BOSSES or (d.boss and u.owner==d.boss.core): continue
		var here := u.at(lab.fraction)
		if u.jump>0:
			var exit := u.exit_point
			pen.dash(here,exit,Color(ROSE,0.46),2,13)
			for i in 3:
				var a := t*3+TAU*i/3
				ring(exit,68+u.jump,ROSE,4,a,a+1.54)
			ring(exit,64,BRASS,2)
		if u.parent:
			var joint := here.lerp((u.parent as Sector.Unit).at(lab.fraction),0.67)
			var wing := u.offset.normalized().orthogonal()*15
			plate(here,joint+wing,(u.parent as Sector.Unit).at(lab.fraction),joint-wing,METAL)
			pen.edge(here,(u.parent as Sector.Unit).at(lab.fraction),COPPER,3)
		if u.k=="mote" and u.owner:
			var shell := u.owner as Sector.Unit
			var ink := Color("66e6c8") if shell.cd>54 else AMBER
			pen.edge(shell.at(lab.fraction),here,Color(ink,0.3),2.4)
			if shell.cd<=54:
				for j: int in [-1,0,1]:
					var v := u.lock.rotated(j*(0.15 if shell.alarm else 0.32))
					pen.dash(here,here+v*(390 if shell.alarm else 240),Color(ink,0.56),2.2,14)
		if u.k=="H" and u.link and u.link.hp>0 and not u.disruption and here.distance_to((u.link as Sector.Unit).at(lab.fraction))<365:
			var beam_color := Color("e6ef89") if not u.load else ROSE
			pen.edge(here,(u.link as Sector.Unit).at(lab.fraction),Color(beam_color,0.20),12)
			pen.edge(here,(u.link as Sector.Unit).at(lab.fraction),beam_color,2.1)
			glow(here.lerp((u.link as Sector.Unit).at(lab.fraction),fmod(t*1.5,1)),5,beam_color)
			for i in 3:
				pen.disc(here+Vector2((i-1)*13,-64),4,ROSE if u.load>i else BONE)
		if not d.intro: warning(u)
	signals.flush()
	for u in d.units:
		if u.k in Sector.Light.TYPES:
			light_hull(u,u.at(lab.fraction),d.intro)
			continue
		if u.k in Sector.BOSSES or (not Sector.Stats.ROWS.has(u.k) and not u.parent): continue
		var r := u.radius
		var here := u.at(lab.fraction)
		var a := u.face.angle()
		var scale_in := 1.0-d.intro/72.0
		var squash := Vector2.ONE if u.k=="S" else Vector2(1-u.recoil*0.12,1+u.recoil*0.055)
		pen.flush()
		draw_set_transform(here,a,squash*r/50*maxf(0.01,smoothstep(0,0.82,scale_in)))
		hull(u,t,d.phase)
		pen.flush()
		draw_set_transform(Z)
		if u.k=="pod":
			var extent := 43+sin(t*6)*3
			for i in 4:
				var side := Vector2.from_angle(i*PI/2)
				var corner := here+(side+side.orthogonal())*extent
				var bracket := PackedVector2Array([corner-side*23,corner,corner-side.orthogonal()*23])
				pen.stroke(bracket,INK,7)
				pen.stroke(bracket,BRASS,4)
		if u.guard: ring(here,r+8,WHITE,5)
		if u.prize:
			# One gold diamond per bounty hull. Twin targets share the
			# same mark, without promising the full reward on both kills.
			var mark := here+Vector2(0,-r-20)
			var badge := PackedVector2Array([mark+Vector2.UP*12,mark+X*10,mark+Vector2.DOWN*12,mark-X*10,mark+Vector2.UP*12])
			pen.stroke(badge,INK,7)
			pen.stroke(badge,BRASS,3)
			pen.disc(mark,3.4,WHITE)
		if u.exposed>0:
			signals.sigil(here,r+12,Color("ffdf7a"),t*2.0)
			if u.disruption>0: signals.star(here-Vector2.DOWN*(r+19),12,BRASS,t)
		if d.intro:
			ring(here,r+10+d.intro,AMBER,2,0,TAU*scale_in+0.001)
			if not u.parent:
				pen.flush()
				L.draw(self,FONT,here+Vector2(-125,r+44),Sector.Stats.caption(u.k),HORIZONTAL_ALIGNMENT_CENTER,250,23,WHITE)
		else:
			var p := here+Vector2(-r*0.72,r+14)
			pen.edge(p,p+X*r*1.44,INK,7)
			pen.edge(p,p+X*r*1.44*u.hp/u.cap,WHITE if u.flash else AMBER,3)
	signals.flush()
	if d.finished: return
	for f in d.explosions:
		if f.has("etched"):
			var left: float = f.life/(18.0 if f.has("axis") else 31.0)
			var root: Vector2 = f.p
			for j in (3 if pen.economy else 6):
				var v: Vector2 = f.etched.rotated(j*2.4)
				var at := root+v*(minf(f.r,78)+(1-left)*(39+7*j))
				var shard := v.rotated(2.6*left)*left
				pen.tri(at,at+shard*18,at+shard.orthogonal()*5,Color("579c51",left),Color("d6ff97",left),Color(WHITE,left))
		if f.has("axis"):
			var fade: float = f.life/18.0
			for i in 5:
				var dir: Vector2 = f.axis.rotated(i*2.4)
				var at: Vector2 = f.p+dir*(1-fade)*(34+i*6)
				pen.tri(at,at+dir*10*fade,at+dir.orthogonal()*5*fade,Color(BONE,fade),Color(COPPER,fade),Color(METAL,fade))
			pen.disc(f.p,6*fade,Color(WHITE,fade*fade))
			continue
		var q: float = f.life/31.0
		ring(f.p,1+f.r*(2-q),Color(AMBER,q),2+4*q)
		for i in 13:
			var dir := Vector2.from_angle(i*2.4)
			var p: Vector2 = f.p+dir*f.r*(1-q)*(2+i%3)
			pen.edge(p,p+dir*q*28,Color(WHITE,q),3)

func dangers(d: Sector) -> void:
	if d.intro or d.finished: return
	portraits.c = self
	portraits.t = d.time/60.0
	if d.incoming_at.size():
		for spot in d.incoming_at:
			var radius := 68+float(d.reinforcement)
			ring(spot,radius,AMBER,3)
			for i in 3:
				var a := i*TAU/3+d.time/30.0
				ring(spot,58,ROSE,5,a,a+1.38)
			glow(spot,8,WHITE)
	for b in d.active:
		var pos := b.previous.lerp(b.pos,lab.fraction)
		if b.seeking:
			var tip := pos
			var red := Color("ff263e")
			for i in range(b.wake.size()-1,0,-1):
				var point := b.wake[i-1].lerp(b.wake[i],lab.fraction)
				var strength := 1.0-(b.wake.size()-i-1)/13.0
				pen.edge(tip,point,Color(red,0.25*strength),15*strength)
				pen.edge(tip,point,Color(red,strength),6*strength)
				tip = point
			pen.halo(pos,44,Color(red,0.68))
			pen.disc(pos,b.radius,red)
			pen.disc(pos,4.5,WHITE)
			continue
		if b.pattern==Sector.Path.HOUR and b.age>=48 and b.age<94:
			var n := -b.departure.normalized()
			var live: bool = d.boss and d.boss.core.k=="O" and d.boss.can_reverse()
			var radius := 16.0+(94-b.age)*0.38
			ring(pos,radius,Color("061225",0.86),9.0)
			ring(pos,radius,Color("56f2d9") if live else BRASS,4.2)
			if live:
				var tilt := n.angle()-b.age*0.078
				for j in 2:
					var a := tilt+j*PI
					ring(pos,37,Color("bcfff4",0.95),4.6,a,a+0.94)
			pen.edge(pos+n*14,pos+n*54,Color(HOT,0.94),3.8)
		elif b.pattern==Sector.Path.RETURN:
			var n := b.velocity.normalized()
			var out := n.orthogonal()*signf(b.curve)
			pen.stroke(PackedVector2Array([pos-n*18+out*12,pos+n*7,pos-n*7-out*9]),AMBER,2.4)
		if b.pattern in [Sector.Path.ARC,Sector.Path.SPIRAL,Sector.Path.WEAVE]:
			var tail := pos
			for i in mini(5,b.age>>1):
				var turn := b.curve if b.pattern!=Sector.Path.WEAVE else b.curve*cos((b.age-i*2)*0.114)
				var prev := tail-b.velocity.rotated(-turn*i*2)/30
				pen.edge(tail,prev,Color(AMBER,0.32-i*0.055),3-i*0.42)
				tail = prev
		if b.pattern==Sector.Path.IGNITE and b.age<42:
			ring(pos,12+(42-b.age)*0.32,AMBER,2)
			pen.edge(pos,pos+b.velocity.normalized()*47,Color(AMBER,0.6),2)
		if b.pattern==Sector.Path.BLOOM and b.age<40:
			pen.edge(pos,pos+b.velocity.normalized().rotated(b.curve)*58,Color(ROSE,0.7),2)
		if b.kind==d.Kind.FIELD:
			if b.remaining>62: beam(pos,b.end,true)
			else:
				pen.edge(pos,b.end,Color(HOT,0.3),21)
				pen.dash(pos,b.end,AMBER,3,12)
		if b.radius==35:
			ring(pos,31,HOT,9)
			ring(pos,31,WHITE,2)
			ring(pos,22,AMBER,2)
	for u in d.units:
		var here := u.at(lab.fraction)
		if u.k=="mote":
			var shell := u.owner as Sector.Unit
			var ink := Color("69ffda") if shell.cd>54 else AMBER
			pen.disc(here,27,IRON)
			var v := u.lock if shell.cd<=54 else u.face
			if v.is_zero_approx(): v = X
			for i in 3:
				var axis := v.rotated(i*TAU/3)
				lance(here+axis*16,axis.angle(),13,8,ink)
			ring(here,32,Color(ink,0.72),2)
			glow(here,8,WHITE if u.flash else ink)
		if u.k in ["mirror","buoy"]:
			pen.flush()
			wing.relay(self,u,here)
		if u.k=="knot":
			pen.flush()
			portraits.orb(u,ROSE,0.69,lab.fraction)
		if u.k=="orb":
			glow(here,18,HOT)
			ring(here,25,WHITE,2)
		if u.k in ["mine","well"]:
			if u.k=="well":
				if d.stream and u.age>=Sector.MINE_ARM and u.age<Sector.WELL_BURST:
					var reach := 50.0+1.8*(u.age-Sector.MINE_ARM)
					for i in range(-1,2):
						var axis := u.lock.rotated(i*Sector.SHARD_SPREAD)
						pen.edge(here+axis*31,here+axis*reach,Color(AMBER,0.84),2)
				for i in 3: ring(here,310-fposmod(d.time*1.5+i*96,288),Color(ROSE,0.25),2)
			if u.k=="mine" and u.seq==1:
				var lens := 34.0+sin(d.time*0.13)*3.0
				for side in 3:
					var start := d.time*0.042+side*TAU/3
					ring(here,lens,WHITE,2,start,start+1.22)
				if u.age<54: ring(u.home,32,Color(AMBER,0.75),2)
			elif u.age>=36: ring(here,88,Color(HOT,0.48),2)
			for i in 6: lance(here+Vector2.from_angle(i*PI/3)*16,i*PI/3,13,5,COPPER)
			glow(here,9,HOT if u.age>=(89 if u.seq==1 else 72) else AMBER)
