extends "VectorInk.gd"

# Ordnance has a solid pointed nose and a fading shaft. Enemy rounds are
# circular, with separate warning rings. Both keep their simulation positions.
const P := preload("res://src/build/Pacts.gd")
const WHITE := Color("f5ffff")
const ICE := Color("51e8ff")
const INK := Color("061526")

static func shot_color(p: P) -> Color:
	if p.active(P.HEAT): return Color("ffad62")
	if p.active(P.FOLD): return Color("79ffdd")
	if p.active(P.ETCH): return Color("b7a2ff")
	return ICE

func bolt(p: Vector2,v: Vector2,tone: Color,factor: float) -> void:
	var n := v.orthogonal()*factor
	var tip := p+v*10*factor
	var back := p-v*factor*54
	var end := Color(tone,0)
	halo(p,27*factor,Color(tone,0.73))
	# A short blue-black rim preserves the point over brass hulls, without
	# making the fading wake look solid or extending the collision nose.
	if factor>0.9:
		var rim := Color(INK,0.80)
		tri(tip+v*3,p+n*9,p-n*9,rim,rim,rim)
		tri(p-n*9,p+n*9,back,rim,rim,Color(INK,0))
	tri(p-n*10,p+n*10,back-v*7,Color(tone,0.49),Color(tone,0.49),end)
	tri(tip,p+n*7,p-n*7,tone,tone,tone)
	tri(p-n*7,p+n*7,back,tone,tone.darkened(0.27),end)
	tri(tip,p+n*3.7,p-n*3.7,WHITE,WHITE,WHITE)
	tri(p-n*3.7,p+n*3.7,back+v*14*factor,WHITE,WHITE,Color(WHITE,0.07))

func casing(p: Vector2,v: Vector2,info: Dictionary,prism: bool,ranged: bool,can_return: bool) -> void:
	var n := v.orthogonal()
	var distance := p.distance_to(info.start) if ranged else 0.0
	if info.has("rail"): edge(p-v*40,p+v*17,WHITE,3.8)
	for side: int in [-1,1]:
		var w := n*side
		if info.has("pressure"):
			var head := p+v*16+w*4
			tri(head,head+w*8-v*22,head-v*58,WHITE,Color("c7b9f6"),Color("765fa4",0.12))
		if info.has("glass"):
			var tip := p+w*6+v*7
			tri(tip,tip-v*22+w*6,tip-v*70+w*2,WHITE,Color("91cde9"),Color(ICE,0.0))
		if info.has("rail"):
			for j in 3:
				var a := p-v*(11+j*10)
				edge(a,a+w*(7-j),ICE,2.6)
		if info.has("ember"):
			var notch := p-v*16+w*6
			tri(notch+v*13,notch-v*6+w*8,notch-v*23,WHITE,Color("efb775"),Color("a25734"))
		if prism or info.has("moon"):
			edge(p+w*5+v*5,p+w*10-v*8,ICE,3.3)
			edge(p+w*10-v*8,p+w*6-v*26,WHITE,2.2)
		if distance>=610 and distance<760:
			var root := p+w*8
			var tip := root+w*11-v*9
			edge(root+v*6,tip,WHITE,2.7)
			edge(root-v*14,tip,ICE,2.2)
			if can_return: tri(root+v*4,tip,root-v*14,ICE,WHITE,ICE)

func pulse(p: Vector2,v: Vector2) -> void:
	var tint := Color("baa1ff")
	var n := v.orthogonal()
	for s: int in [-1,1]:
		var tip := p+n*4.8*s
		var trail := tip-v*60+n*1.3*s
		tri(tip-n*6,tip+n*6,trail,tint,tint,Color(tint,0.0))
		edge(tip+v*6,tip-v*28,WHITE,2.9)
	halo(p,28,Color(tint,0.8))
	tri(p+v*14,p+n*7,p-n*7,WHITE,WHITE,WHITE)

func spark_round(p: Vector2,v: Vector2) -> void:
	var n := v.orthogonal()
	var rim := Color("daad74")
	var end := p-v*42
	tri(p+v*8,p+n*3.9,end,WHITE,rim,Color(rim,0.06))
	tri(p+v*8,p-n*3.9,end,WHITE,Color("e48c52"),Color(rim,0.12))
	edge(p+v*7,p-v*12,WHITE,2.1)

func star_round(p: Vector2,v: Vector2) -> void:
	var n := v.orthogonal()*6
	var gold := Color("ffba61")
	halo(p,32,Color(gold,0.8))
	tri(p-n,p+n,p-v*75,gold,gold,Color(gold,0.0))
	edge(p,p-v*50,gold,2.6)
	tri(p-n,p+n,p+v*18,WHITE,WHITE,gold)
	tri(p-n,p+n,p-v*17,WHITE,WHITE,Color("fff4ac"))

# Heat tracks are persistent friendly hazards. Their segmented side marks
# and white core are distinct from a continuous red enemy sight line.
static func beam(canvas: Node2D,start: Vector2,end: Vector2,tone: Color,life: float,steady: bool) -> void:
	var delta := end-start
	var distance := delta.length()
	if distance<0.5: return
	var axis := delta/distance
	var n := axis.orthogonal()
	var tint := tone
	var energy := sin(life*PI*0.5)
	var thick := 1.0+energy*3.2
	canvas.draw_line(start,end,Color(INK,0.47*energy),thick+5,true)
	if not steady: canvas.draw_line(start,end,Color(tint,0.19*energy),thick*4,true)
	canvas.draw_line(start,end,Color(tint,0.53*energy),thick*2,true)
	canvas.draw_line(start,end,Color(tint.lerp(WHITE,0.84),energy),thick,true)
	if distance>140 and not steady:
		var head := start.lerp(end,1.0-life*life)
		var radius := n*7.0*energy
		if energy>0.05:
			var bright := Color(WHITE,energy)
			var soft := Color(tint,0)
			canvas.draw_polygon(PackedVector2Array([head-radius,head+radius,head+axis*minf(48,distance*life*life+1)]),PackedColorArray([bright,bright,soft]))
