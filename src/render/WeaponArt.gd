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
	if p.active(P.ETCH): return Color("b7a2ff")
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

func casing(p: Vector2,v: Vector2,info: Dictionary) -> void:
	var n := v.orthogonal()
	if info.get("hot",false):
		# A paired copper wake belongs to the shot, even if the ship has
		# since entered cooldown. Its silhouette stays behind the nose.
		var gold := Color("ffda85")
		var tail := Color("ff642c",0)
		for sign_: int in [-1,1]:
			var flank := n*sign_
			var fin := p-v*12+flank*6
			tri(fin+v*9,fin+flank*5-v*5,fin-v*58+flank*4,gold,Color("ff8b43"),tail)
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
static func lance(canvas: Node2D,ray: Dictionary,life: float,steady: bool) -> void:
	var axis: Vector2 = ray.a.direction_to(ray.b)
	var side := axis.orthogonal()
	var width := 2.0+life*3.0
	if not steady: canvas.draw_line(ray.a,ray.b,Color(ICE,0.16*life),width*4,true)
	for sign_: int in [-1,1]:
		var rim := side*sign_*width
		canvas.draw_line(ray.a+rim,ray.b+rim,Color(ICE,life),1.8,true)
	canvas.draw_line(ray.a,ray.b,Color(WHITE,life),width,true)
	for at: Vector2 in ray.get("contacts",[]):
		var split := side*(10+22*(1-life))
		canvas.draw_line(at-split,at+split,Color(WHITE,life),3,true)

static func blackout(canvas: Node2D,f: Dictionary,life: float,steady: bool) -> void:
	if f.life>27:
		var at: Vector2 = f.a+Vector2.UP*(f.radius+15)
		for side: int in [-1,1]:
			var p := at+Vector2.RIGHT*side*5
			canvas.draw_line(p+Vector2.UP*7,p+Vector2.DOWN*7,Color("0b1923"),7,true)
			canvas.draw_line(p+Vector2.UP*7,p+Vector2.DOWN*7,ICE,3,true)
		canvas.draw_line(at+Vector2(-12,12),at+Vector2(24*life-12,12),WHITE,2,true)
		return
	var radius: float = 38+f.radius*(1.0-life*life)
	for j in 12:
		var angle := j*TAU/12.0
		canvas.draw_arc(f.a,radius,angle,angle+0.48,18,Color(f.color,life),2 if steady else 4,true)
		if not steady: canvas.draw_arc(f.a,radius-14,angle,angle+0.47,18,Color(ICE,0.15*life),10,true)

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
