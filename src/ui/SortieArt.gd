extends RefCounted

const Chart := preload("StarChart.gd")
const INK := Color("071524")
const SILVER := Color("dceffb")
const TEAL := Color("84dddf")
const GOLD := Color("ffcf8c")
const RED := Color("ff9083")
const R := Vector2.RIGHT
const D := Vector2.DOWN

# Paired steel wings also appear on entry into port. Each bevel has a lit
# north plane and a blued underside, with colour reserved for the inlay.
static func wings(c: CanvasItem,p: Vector2,span: float,hue: Color) -> void:
	for signum: int in [-1,1]:
		var axis := R*signum
		for i in 3:
			var root := p+axis*(56-6*i)+D*(14*i-14)
			var tip := root+axis*(span-35*i)-D*(21-7*i)
			var ridge := tip-axis*19+D*9
			var edge := root+axis*7+D*5
			var face := PackedVector2Array([root,tip,ridge,edge])
			c.draw_polygon(face,PackedColorArray([SILVER,hue,hue.darkened(0.40),Color("43627d")]))
			c.draw_polygon(PackedVector2Array([edge,ridge,ridge-axis*19+D*6,edge-axis*3+D*6]),PackedColorArray([Color("193449"),hue.darkened(0.31),Color("3b586d"),Color("193449")]))
			c.draw_line(root,tip,Color(SILVER,0.82),1.2,true)

static func insignia(c: CanvasItem,p: Vector2,hue: Color,broken: bool) -> void:
	Chart.glow(c,p,Vector2(328,117),Color(hue,0.20))
	if not broken: wings(c,p,144,hue)
	c.draw_circle(p,59,INK,true,-1,true)
	c.draw_arc(p,59,0,TAU,72,Color(hue,0.82),2,true)
	c.draw_arc(p,44,0,TAU,72,Color(hue,0.43),1.2,true)
	for i in 24:
		var u := Vector2.from_angle(TAU*i/24)
		c.draw_line(p+u*(46 if i%3==0 else 50),p+u*55,Color(hue,0.8),1.7,true)
	if broken:
		for s: int in [-1,1]:
			var side := R*s
			var v := p+side*6
			c.draw_polygon(PackedVector2Array([v-D*35,v+side*33-D*19,v+side*22+D*15,v+D*36,v+side*9+D*4]),PackedColorArray([SILVER,hue,hue.darkened(0.55),hue,hue.darkened(0.7)]))
			for j in 3:
				var at := p+side*(80+20*j)-D*11
				c.draw_line(at,at-side*10+D*22,Color(hue,0.89-0.25*j),4,true)
		return
	for i in 8:
		var u := Vector2.from_angle(TAU*i/8)
		var n := u.orthogonal()*10
		var apex := p+u*(48 if i%2==0 else 32)
		var foot := p+u*7
		c.draw_colored_polygon(PackedVector2Array([apex,p+u*14+n,foot]),hue.darkened(0.4))
		c.draw_colored_polygon(PackedVector2Array([apex,p+u*14-n,foot]),hue.lerp(SILVER,0.65))
	Chart.flare(c,p,19,hue)
	c.draw_circle(p,5,Color.WHITE)

static func report(c: Control,hue: Color,top: float,broken := false,bottom := 258.0) -> void:
	var mid := c.size*0.5
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("020915ad"))
	var box := Rect2(mid+Vector2(-558,top),Vector2(1116,bottom-top))
	var crest := mid+D*top
	Chart.glow(c,box.get_center(),box.size*Vector2(0.83,0.9),Color(hue,0.09))
	Chart.plate(c,box,Color("09192b"),Color("46647a"),27,2.1)
	Chart.frame(c,box.grow(-8),Color("435d735c"),22,1.4)
	Chart.glow(c,crest+D*99,Vector2(387,136),Color(hue,0.071))
	for signum: int in [-1,1]:
		var side := R*signum
		c.draw_line(crest+side*58,crest+side*520,Color(hue,0.68),2.1,true)
		for j in 5:
			var pt := crest+side*(461+j*12)
			c.draw_line(pt+D*10,pt+D*(18 if j%2==0 else 14),Color(hue,0.57),1.6,true)
		var leg := mid+side*507+D*(bottom-42)
		c.draw_line(leg,mid+side*397+D*(bottom-42),Color(hue,0.4),1.6,true)
		Chart.flare(c,leg,6,hue)
	insignia(c,crest,hue,broken)
