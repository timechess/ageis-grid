extends Node2D

# The menu model and flight hull share panel geometry and nozzle hardpoints.
# The smaller in-flight version omits the finest rivets and cockpit markings.
const MUZZLE := Vector2(14.5,-17.5)
const NOZZLE := Vector2(8.5,32)
const Ink := preload("res://src/render/bosses/Ink.gd")
const NAVY := Color("0c1b34")
const STEEL := Color("416580")
const CHROME := Color("95c1d3")
const PALE := Color("e0f4ff")
const BLUE := Color("207db1")
const CYAN := Color("4df5ff")
const GOLD := Color("ffd48b")
const MINT := Color("4ef7c5")
var ink := Ink.new()
var showroom := false
var sweep := 0.0
var glow := 0.0
var _time := 0.0
var overdrive := false:
	set(value):
		if value==overdrive: return
		overdrive = value
		queue_redraw()

func _process(delta: float) -> void:
	if showroom and is_visible_in_tree():
		_time += delta
		sweep = 0.12+0.12*sin(_time*1.7)
		queue_redraw()

func _make_hex(center: Vector2, radius: float, angle: float) -> PackedVector2Array:
	var vertices := PackedVector2Array()
	for i in 6:
		vertices.append(center+Vector2.from_angle(angle+i*TAU/6)*radius)
	return vertices

func _draw_closed_poly(points: PackedVector2Array, color: Color, width: float) -> void:
	points.append(points[0])
	draw_polyline(points,color,width,true)

func _draw() -> void:
	ink.c = self
	ink.pixel = 1.0/maxf(1.0,get_screen_transform().x.length()) if showroom else 1.0
	ink.panel_seam = 1.10 if showroom else 2.5
	var lit := Color("d9aaff") if overdrive else CYAN
	var wake := lit.lerp(MINT,sweep)
	if not showroom:
		# The combat hull needs a dark backing when passing through a
		# bright trail. Enemy ordnance is still drawn above the ship.
		ink.halo(Vector2.ZERO,133,Color("010619fa"))
		ink.halo(Vector2.ZERO,94,Color("010619f0"))
		for side: int in [-1,1]:
			var wing := Vector2(side*(38-7*sweep),22+8*sweep)
			ink.edge(Vector2(0,-28),wing,Color("01091ae0"),13)
			ink.edge(wing,Vector2(0,22),Color("01091ae0"),12)
		ink.edge(Vector2(0,-42),Vector2(0,-27),Color("a1ffff"),5.5)
	ink.halo(Vector2(0,8),64,Color(lit,0.22))
	for s: int in [-1,1]:
		var x := Vector2(s,0)
		var y := Vector2.DOWN
		var port := NOZZLE*Vector2(s,1)
		var tip := Vector2(s*(38-7*sweep),22+8*sweep)
		var joint := Vector2(s*14,7)
		var root := Vector2(s*7,-20)
		# Outboard spar with stacked ceramic vanes and a gold leading edge.
		ink.plate(tip,root,Vector2(s*8,21),Vector2(s*25,17),BLUE,PALE,0.92)
		ink.plate(tip-x*6+y*6,joint-y*8,Vector2(s*11,20),Vector2(s*24,23),STEEL,CHROME,0.65)
		ink.tri(root,tip,joint,PALE,CHROME,STEEL)
		ink.tri(joint-y*8,tip,joint,NAVY,BLUE,NAVY)
		ink.edge(root.lerp(tip,0.53),tip,GOLD,1.15 if showroom else 2.6)
		ink.edge(joint-y*5,tip-x*5-y*4,lit,0.98)
		for j in 3:
			var a := joint.lerp(tip,0.22+j*0.14)+y*3
			ink.edge(a,a+x*3-y*2.5,CHROME if j!=2 else GOLD,0.88)
		if showroom:
			var blade := (tip-root).normalized()
			var hinge := root.lerp(tip,0.73)
			var chord := (joint-hinge).normalized()
			var bay := tip-x*6+y*6
			ink.edge(bay,tip-x*11+y*4,PALE,0.27)
			ink.edge(hinge+chord*0.73,hinge+chord*4.18,NAVY,0.25)
			for k in 3:
				var notch := tip.lerp(joint-y*8,0.36+0.042*k)
				ink.edge(notch,notch-y*1.82+x*0.8,BLUE,0.26)
			for mark: Vector2 in [hinge-blade*1.8+chord,tip.lerp(joint,0.35)]:
				_rivet(mark)
		ink.lamp(tip,1.1 if showroom else 2.24,wake)
		# Split engine nacelles and a recessed grille.
		ink.plate(joint-y*22,joint+x*4,port+x*3,joint-x*7,NAVY,CHROME,0.9)
		ink.plate(joint-x*5-y*7,joint+x*1.9,port-y*1.7,joint-x*11,STEEL,PALE,1)
		ink.tri(port-x*4,port+x*4,joint-x*4,BLUE,NAVY,NAVY)
		for i in 3:
			var at := port-y*(4+i*2.65)
			ink.edge(at-x*2.3,at+x*3.5,lit if i==0 else CHROME,0.8)
		ink.edge(port-x*4.2,port+x*4.2,PALE,1.75)
		ink.halo(port,10,Color(wake,0.93))
		if glow>0.015 and not showroom:
			var vent := joint.lerp(tip,0.48)
			var molten := Color("ff623f",glow)
			ink.halo(vent,17,Color(molten,glow*0.8))
			ink.edge(joint,vent,molten,4.7)
			ink.edge(joint,vent,Color("ffda97",glow),1.8)
		var gun := MUZZLE*Vector2(s,1)
		ink.plate(gun,gun+x*2+y*5,joint-x*1.5,gun-x*2.5+y*5,BLUE,PALE,0.72)
		ink.edge(gun+x*1.9+y*3,gun-x*1.9+y*3,GOLD,1.2)
		if showroom:
			ink.tri(root.lerp(tip,0.59),root.lerp(tip,0.67),tip-x*7,BLUE,NAVY,BLUE)
			for i in 3:
				var v := tip.lerp(root,0.15+i*0.035)
				ink.edge(v,v+y*2-x,PALE,0.36)
			var cap := joint+x*1.8+y*0.75
			ink.edge(cap.lerp(port,0.20),cap.lerp(port,0.53),PALE,0.27)
			ink.edge(port-y*2-x*4,port-y*7-x*5,CHROME,0.53)
			ink.lamp(gun,0.96,lit)
	var nose := Vector2(0,-46)
	var keel := Vector2(0,28)
	ink.plate(nose,Vector2(-13,1),keel,Vector2(13,1),STEEL,PALE,1.3)
	for s: int in [-1,1]:
		var edge := Vector2(s*12,1)
		var rib := Vector2(s*4,-22)
		var rear := Vector2(s*4,19)
		ink.tri(nose,edge,rib,PALE,CHROME,STEEL)
		ink.tri(rib,edge,rear,CHROME,STEEL,NAVY)
		ink.edge(edge,keel,CHROME,1.1)
		ink.edge(nose.lerp(edge,0.42),nose.lerp(edge,0.56),GOLD,1.5)
		if showroom:
			var trim := rib.lerp(edge,0.84)
			ink.edge(trim.lerp(rib,0.58),trim,NAVY,0.26)
			ink.edge(nose.lerp(edge,0.66),rib.lerp(edge,0.65),PALE,0.28)
			_rivet(rib.lerp(edge,0.66)+Vector2(s*0.7,-1.2))
			ink.edge(edge,Vector2(s*4,19),GOLD,0.38)
			for i in 3:
				var p := rib.lerp(rear,0.75+0.05*i)+Vector2(s*2,0)
				ink.edge(p,p+Vector2(s*1.8,-1.4),PALE,0.54)
	# Dark smoked canopy, twin reflections, shielded reactor.
	ink.plate(Vector2(0,-33),Vector2(-6,-11),Vector2(0,-3),Vector2(6,-11),NAVY,lit,0.78)
	ink.tri(Vector2(0,-31),Vector2(-4,-12),Vector2(1,-7),CHROME,BLUE,NAVY)
	ink.edge(Vector2(-1,-25),Vector2(-3,-16),PALE,0.71)
	ink.edge(nose,Vector2(0,-34),lit,1.16)
	if showroom:
		ink.tri(Vector2(0,-28),Vector2(3.7,-12),Vector2(1.7,-9),BLUE,STEEL,NAVY)
		ink.edge(Vector2(1.0,-25),Vector2(3.5,-14),CHROME,0.24)
		ink.edge(Vector2(-3.46,-12.7),Vector2(3.45,-14.1),Color(PALE,0.55),0.22)
		ink.edge(Vector2(-2.8,-17),Vector2(-0.8,-19.6),Color(PALE,0.66),0.22)
	var heart := Vector2(0,6)
	var color := lit.lerp(Color("ff974e"),glow)
	ink.flush()
	draw_colored_polygon(_make_hex(heart,10.6,PI/6),NAVY)
	if showroom:
		_reactor(heart,color)
		ink.lamp(heart,3.8+0.44*sin(_time*4.0),color)
	else:
		_draw_closed_poly(_make_hex(heart,10,PI/6),PALE,1.22)
		_draw_closed_poly(_make_hex(heart,7.5,PI/6),color,1.58)
		ink.halo(heart,40,Color(color,0.83))
		ink.disc(heart,8.4,color)
		ink.disc(heart,6.3,Color.WHITE)
		ink.star(nose,4.8,lit,PI/2)
	if showroom:
		for i in 3:
			var v := _time*0.47+i*TAU/3
			ink.arc(heart,5.5,PALE,0.43,v,v+0.91)
		ink.star(nose,2.35,lit)
	ink.flush()


func _rivet(at: Vector2) -> void:
	ink.disc(at,0.58,NAVY)
	ink.disc(at-Vector2(0.09,0.11),0.34,PALE)
	ink.disc(at,0.16,STEEL)

func _reactor(center: Vector2, light: Color) -> void:
	var rim := _make_hex(center,10.7,PI/6)
	var inner := _make_hex(center,9.1,PI/6)
	var well := _make_hex(center,7.3,PI/6)
	for i in 6:
		var j := (i+1)%6
		var silver: Color = [STEEL,CHROME,PALE,CHROME,STEEL,NAVY][i]
		ink.tri(rim[i],rim[j],inner[j],PALE,silver,STEEL)
		ink.tri(inner[j],inner[i],rim[i],STEEL,silver,PALE)
		ink.edge(rim[i],rim[j],PALE,0.34)
		ink.edge(well[i],well[j],light,1.07)
		ink.disc(well[i],0.55,PALE)
		ink.disc(rim[i].lerp(inner[i],0.41),0.28,NAVY)
	ink.arc(center,6.2,Color(light,0.45),0.2)
