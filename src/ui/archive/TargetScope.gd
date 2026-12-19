extends "../DeckArt.gd"

# The left rail is a contact strip, the central glass is a single sensor
# projection, and the right column is an opaque reading surface.
const CENTER := Vector2(804,519)

func console_base(area: Rect2) -> void:
	film(area,Color("131b22"),Color("080e13"))
	film(Rect2(area.position.x,124,430-area.position.x,881),Color("172229"),Color("0e171d"))
	film(Rect2(1188,124,area.end.x-1188,881),Color("172229"),Color("0e161b"))
	spine(424,123,998,-1)
	spine(1183,123,998,1)
	edge(Vector2(48,1006),Vector2(1872,1006),STEEL,2)
	flush()

func contact(b: Rect2,accent: Color,chosen: bool,hot: bool) -> void:
	var p := b.position
	var q := b.end
	var m := b.get_center()
	edge(Vector2(p.x,q.y),q,Color("37444b"),1.5)
	if chosen or hot:
		var ink := SAFFRON if chosen else accent
		film(b,Color(ink,0.21 if chosen else 0.1),Color(ink,0.026),true)
		edge(p,p+Vector2(0,b.size.y),ink,4)
		if chosen:
			pointer(Vector2(q.x-8,m.y),10,ink)
			edge(Vector2(p.x,q.y),Vector2(p.x+62,q.y),ink,2.1)
	flush()

func glass(ink: Color,revealed: bool,span: Vector2) -> void:
	var p := CENTER
	var steel := Color("263a45") if revealed else Color("1f2f3b")
	film(Rect2(438,239,732,572),Color("0a1219"),Color("131f26"))
	halo(p,390,Color(steel,0.62),1.26)
	halo(p,303,Color(ink,0.145 if revealed else 0.07),1.18)
	# Registration grid and pitch scale. The four measuring jaws track the
	# actual projected footprint of the selected ship, including its pods.
	for k in range(-7,8):
		var x := p.x+k*48
		edge(Vector2(x,246),Vector2(x,804),Color(NICKEL,0.079),1.2)
	for k in range(-5,6):
		var y := p.y+k*48
		edge(Vector2(444,y),Vector2(1164,y),Color(NICKEL,0.075),1.2)
		for j in range(-3,4):
			if k%2==0: crosshair(p+Vector2(j*96,k*48),3.4,Color(NICKEL,0.26))
	var bounds := Vector2(maxf(127,span.x*0.5+35),maxf(133,span.y*0.5+24))
	for side: int in [-1,1]:
		var u := Vector2(side,0)
		var start := p+u*350
		for j in range(-20,21):
			var pt := start+Vector2(0,j*12)
			edge(pt,pt-u*(20 if j%5==0 else 7),Color(NICKEL,0.53 if j%5==0 else 0.23),1.5)
		var base := p+u*bounds.x
		edge(start-u*27,base+u*10,Color(ink,0.39),1.7)
		for up: int in [-1,1]:
			var v := Vector2(0,up)
			var at := base+v*bounds.y
			edge(at,at-u*34,Color(ink,0.84),2.6)
			edge(at,at-v*20,Color(ink,0.84),2.6)
			edge(at-u*49,at-u*78,Color(ink,0.31),1.8)
			edge(at-v*33,at-v*63,Color(ink,0.31),1.8)
			var r := p+u*367+v*283
			tri(r,r-v*44,r-u*44,STEEL,Color("3f505b"),BED)
			edge(r-u*44,r-v*44,RIM,2.1)
			screw(r-(u+v)*12)
		var pin := p+u*365
		pointer(pin-u*7,-8*side,ink)
		lamp(pin-Vector2(0,31),pin+Vector2(0,31),ink,3.1)
	# Contact shadow on a narrow extrusion. No texture under the dossier.
	rib(Vector2(433,809),Vector2(1174,809),7,Color("384852"),BED)
	flush()

func phase_scale(start: Vector2,width: float,breaks: Array) -> void:
	var prev := start
	var tints := [SIGNAL,SAFFRON,Color("f48363")]
	for j in breaks.size()+1:
		var percent := float(breaks[j]) if j<breaks.size() else 0.0
		var pt := start+Vector2((1.0-percent)*width,0)
		var tint: Color = tints[mini(j,2)]
		edge(prev+Vector2.RIGHT*3,pt-Vector2.RIGHT*3,tint,8)
		if j<breaks.size():
			edge(pt-Vector2(0,11),pt+Vector2(0,9),NICKEL,2.6)
			tick(pt+Vector2(0,10),4.6,5.3,NICKEL)
		prev = pt
	flush()

func lock_marker(p: Vector2) -> void:
	arc(p-Vector2(0,6),13,NICKEL,3.8,PI,TAU)
	edge(p-Vector2(13,7),p+Vector2(-13,6),NICKEL,3.8)
	edge(p+Vector2(13,-7),p+Vector2(13,6),NICKEL,3.8)
	film(Rect2(p-Vector2(21,0),Vector2(42,26)),NICKEL,RIM)
	edge(p+Vector2(0,7),p+Vector2(0,18),BED,4)
	flush()
