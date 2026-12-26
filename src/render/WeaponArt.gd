extends "VectorInk.gd"

# Ordnance has a solid pointed nose and a fading shaft. Enemy rounds are
# circular, with separate warning rings. Both keep their simulation positions.
const P := preload("res://src/build/Pacts.gd")
const WHITE := Color("f5ffff")
const ICE := Color("51e8ff")
const INK := Color("061526")
enum Round { BASIC, PULSE, SIDE, STAR, SPARK }

# Local guns and remote muzzle events use the same layers and silhouettes.
func projectile(kind: int, point: Vector2, axis: Vector2, tint: Color) -> void:
	match kind:
		Round.SPARK: spark_round(point,axis)
		Round.STAR: star_round(point,axis)
		Round.SIDE: bolt(point,axis,tint,0.52)
		Round.PULSE: pulse(point,axis)
		_: bolt(point,axis,tint,1.0)

static func shot_color(p: P) -> Color:
	if p.active(P.HEAT): return Color("ffad62")
	if p.active(P.FOLD): return Color("79ffdd")
	if p.active(P.ETCH): return Color("b5ec88")
	return ICE

func bolt(p: Vector2,v: Vector2,tone: Color,factor: float) -> void:
	var n := v.orthogonal()*factor
	var tip := p+v*10*factor
	var back := p-v*factor*54
	var end := Color(tone,0)
	if economy:
		tri(p-n*7,p+n*7,back,tone,tone.darkened(0.27),end)
		tri(tip,p+n*5,p-n*5,WHITE,WHITE,WHITE)
		return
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

func casing(p: Vector2,v: Vector2,info: Dictionary,growth := 0.0,age := 0.0,reduced := false) -> void:
	var n := v.orthogonal()
	if info.get("hot",false):
		# A paired copper wake belongs to the shot, even if the ship has
		# since entered cooldown. Its silhouette stays behind the nose.
		var full: bool = info.get("white_core",false)
		var gold := Color("ffb254").lerp(Color("fff6d8"),1.0 if full else growth*0.65)
		var length := 36+growth*38+(17 if full else 0)
		if full:
			tri(p+n*3,p-n*3,p-v*length,WHITE,WHITE,Color(gold,0))
		if not economy and not reduced:
			for j in 2+roundi(growth*4):
				var u := fposmod(age*0.061+j*0.618,1.0)
				var side := n*(1 if j%2==0 else -1)
				var root := p-v*(18+u*length)+side*(5+u*10)
				var tip := root-v*(6+14*(1-u))+side*4
				tri(root-n*1.4,root+n*1.4,tip,Color(gold,1-u),Color("ff9034",1-u),Color(gold,0))
		var tail := Color("ff642c",0)
		for sign_: int in [-1,1]:
			var flank := n*sign_
			var fin := p-v*12+flank*6
			var curl := 0. if reduced or economy else sin(age*.82+sign_*.9)*(1.6+2.8*growth)
			var lip := fin+flank*5-v*5
			var knee := fin-v*length*.52+flank*(6+curl)
			tri(fin+v*9,lip,knee,gold,Color("ff8b43"),Color("ff692f",.59))
			tri(fin-v*9,knee,fin-v*length+flank*(4-curl),gold,Color("ffa035",.81),tail)
			if not economy: edge(fin+v*2,lip,Color("fff3c9",.81),2.1)
	if info.has("rail"): edge(p-v*40,p+v*17,WHITE,3.8)
	for side: int in [-1,1]:
		var w := n*side
		if info.has("guide"):
			var tip := p+w*5+v*6
			tri(tip,tip-v*18+w*6,tip-v*42+w*3,WHITE,ICE,Color(ICE,0.0))
		if info.has("rail"):
			for j in 3:
				var a := p-v*(11+j*10)
				edge(a,a+w*(7-j),ICE,2.6)
		if info.has("ember"):
			var notch := p-v*16+w*6
			tri(notch+v*13,notch-v*6+w*8,notch-v*23,WHITE,Color("efb775"),Color("a25734"))
		if info.has("moon"):
			edge(p+w*5+v*5,p+w*10-v*8,ICE,3.3)
			edge(p+w*10-v*8,p+w*6-v*26,WHITE,2.2)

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

func guide(origin: Vector2, velocity: Vector2, speed: float, gun: Vector2, distance: float, zoom: float,
		pip: bool, aligned: bool, locked: bool, confirm: float) -> float:
	# Hollow velocity chevron and a separate true firing axis.
	if pip:
		var axis := velocity.normalized()
		var tip := origin+axis*(85+12*minf(1,velocity.length()/speed))
		var wing := axis.orthogonal()*5.0
		var tail := tip-axis*9.0
		c.draw_polyline(PackedVector2Array([tail+wing,tip,tail-wing]),Color("78ffc3"),2.1,true)
	var muzzle := origin+gun*85
	var center := origin+gun*distance
	var sight := Color("a8f5ff") if not locked else Color("ff996e")
	var flash := confirm/6.0 if not locked else 0.0
	var radius := (8.0+4.0*flash)/zoom
	c.draw_line(muzzle,muzzle+gun*18,Color(sight,0.65),1.4,true)
	c.draw_arc(center,radius,0,TAU,28,Color("031422",0.76),4,true)
	c.draw_arc(center,radius,0,TAU,28,sight.lerp(Color.WHITE,flash),1.6+flash,true)
	if not aligned or distance<=113: c.draw_circle(center,1.6,sight)
	return radius
