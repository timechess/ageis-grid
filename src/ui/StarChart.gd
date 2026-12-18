extends RefCounted

const L := preload("res://src/ui/FlightText.gd")
# Shared instrument surfaces. All points are in the caller's local coordinates.
const FONT := preload("res://assets/fonts/Dock.otf")
const WHITE := Color("edf9ff")
const MINT := Color("64f4d2")
const INK := Color("061726")
const DIM := Color("acc5d9")
const LINE := Color("314c64")
const GOLD := Color("ffcf84")
static var bloom: GradientTexture2D

static func glow(c: CanvasItem,p: Vector2,r: Vector2,color: Color) -> void:
	if not bloom:
		bloom = GradientTexture2D.new()
		bloom.width = 192
		bloom.height = 192
		bloom.fill = GradientTexture2D.FILL_RADIAL
		bloom.fill_from = Vector2(0.5,0.5)
		bloom.fill_to = Vector2(1,0.5)
		var curve := Gradient.new()
		curve.offsets = PackedFloat32Array([0.0,0.18,0.4,0.7,1.0])
		curve.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.72),Color(1,1,1,0.33),Color(1,1,1,0.07),Color(1,1,1,0)])
		bloom.gradient = curve
	c.draw_texture_rect(bloom,Rect2(p-r,r*2),false,color)

static var sphere := preload("StarMap.gd").new()

static func sky(c: CanvasItem,size: Vector2,clear_top := 0.0) -> void:
	sphere.draw_chart(c,size,clear_top)

static func outline(b: Rect2,cut: float) -> PackedVector2Array:
	var p := b.position
	var q := b.end
	var d := minf(cut,minf(b.size.x,b.size.y)*0.42)
	return PackedVector2Array([p+Vector2(d,0),Vector2(q.x,p.y),q-Vector2(0,d),q-Vector2(d,0),Vector2(p.x,q.y),p+Vector2(0,d)])

static func frame(c: CanvasItem,b: Rect2,edge: Color,cut := 10.0,weight := 1.5) -> void:
	var points := outline(b,cut)
	points.append(points[0])
	c.draw_polyline(points,edge,weight,true)

static func plate(c: CanvasItem,b: Rect2,fill: Color,edge: Color,cut := 10.0,weight := 1.5) -> void:
	var points := outline(b,cut)
	var upper := fill.lightened(0.032)
	var lower := fill.darkened(0.14)
	c.draw_polygon(points,PackedColorArray([upper,upper,lower,lower,fill,upper]))
	if edge.a>0.0:
		points.append(points[0])
		c.draw_polyline(points,edge,weight,true)

static func sliders(c: CanvasItem,p: Vector2,ink: Color) -> void:
	for i in 3:
		var a := p+Vector2(-16,(i-1)*11)
		c.draw_line(a,a+Vector2(32,0),ink,2.1,true)
		c.draw_circle(a+Vector2([9,23,14][i],0),4,ink,true,-1,true)

static func flare(c: CanvasItem,p: Vector2,r: float,ink: Color) -> void:
	var u := Vector2.UP*r
	var x := Vector2.RIGHT*r
	var points := PackedVector2Array([p+u,p+(u+x)*0.21,p+x,p+(x-u)*0.21,p-u,p-(u+x)*0.21,p-x,p+(u-x)*0.21])
	c.draw_colored_polygon(points,ink)
	points.append(points[0])
	c.draw_polyline(points,ink,0.9,true)

static func chevron(c: CanvasItem,p: Vector2,h: float,color: Color,w := 2.5) -> void:
	c.draw_polyline(PackedVector2Array([p-Vector2(h,h),p,p-Vector2(h,-h)]),color,w,true)

# A blued steel surface with a lit bevel. Keep large panels and focused
# actions dark enough to preserve the eye's adaptation on return to flight.
static func control(c: CanvasItem,b: Rect2,ink: Color,on: bool,over: bool) -> void:
	var p := b.position
	var q := b.end
	var lit := on or over
	var accent := ink if lit else LINE.lerp(ink,0.23)
	var a := Color("132539").lerp(ink,0.18 if on else (0.11 if over else 0.014))
	var d := Color("071422").lerp(ink,0.083 if on else (0.051 if over else 0.0))
	var corners := outline(b,11)
	c.draw_polygon(corners,PackedColorArray([a,a,d,d,d,a]))
	var bevel := Color(accent,1.0 if lit else 0.69)
	c.draw_polyline(PackedVector2Array([corners[5],corners[0],corners[1]]),bevel,1.8 if lit else 1.35,true)
	c.draw_polyline(PackedVector2Array([corners[2],corners[3],corners[4]]),Color(accent,0.9 if lit else 0.39),1.7,true)
	var inset := minf(b.size.y*0.28,16.0)
	c.draw_line(corners[5],corners[5]+Vector2(0,inset),bevel,2.0,true)
	c.draw_line(corners[2],corners[2]-Vector2(0,inset),bevel,2.0,true)
	if lit:
		var t := Vector2(b.get_center().x,q.y)
		var u := Vector2(minf(51,b.size.x*0.28),0)
		glow(c,t,Vector2(u.x*1.54,16),Color(ink,0.37))
		c.draw_line(t-u,t+u,ink,2.2,true)
		flare(c,t,4.2,WHITE)
		if on:
			c.draw_line(p+Vector2(4,14),Vector2(p.x+4,q.y-4),ink,3.0,true)

# Navigation switches hang off one rail rather than looking like another
# list of actions. The marker stays on the current page during hover.
static func tab(c: CanvasItem,b: Rect2,ink: Color,on: bool,over: bool) -> void:
	var p := Vector2(b.position.x,b.end.y)
	var q := b.end
	var v := b.get_center()
	var accent := ink if on or over else LINE
	if over or on:
		glow(c,v,Vector2(b.size.x*0.76,b.size.y),Color(ink,0.16 if on else 0.084))
		c.draw_polygon(PackedVector2Array([b.position,Vector2(q.x,b.position.y),q,p]),PackedColorArray([Color(ink,0),Color(ink,0),Color(ink,0.12),Color(ink,0.12)]))
	c.draw_line(p,q,accent,2.8 if on else 1.6,true)
	for pt: Vector2 in [p,q]:
		c.draw_line(pt,pt-Vector2(0,8 if on else 4),accent,2.2,true)
	if on: flare(c,Vector2(v.x,q.y),6.2,GOLD)

static func label(c: CanvasItem,p: Vector2,body: String,sz: int,color: Color,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(c,FONT,p,body,align,w,sz,color)

# A cool silver face for the one focused primary action. Motion belongs
# to the bevel, leaving both the label and a long saved score unobstructed.
static func launch(c: CanvasItem,b: Rect2,time: float,saved: bool) -> void:
	var p := b.position
	var end := b.end
	var face := Color("adcbd9")
	var tail := Color("639db5")
	glow(c,b.get_center(),Vector2(b.size.x*0.75,b.size.y*1.46),Color("a1e5fa21"))
	c.draw_polygon(outline(b,17),PackedColorArray([Color("d5eaf3"),Color("89c8d8"),tail,tail,face,Color("d0e4ef")]))
	frame(c,b,Color("d6f5ff"),17,1.8)
	c.draw_line(p+Vector2(18,3),Vector2(end.x-3,p.y+3),Color(WHITE,0.59),2,true)
	c.draw_line(Vector2(p.x+2,end.y-3),end-Vector2(18,3),Color(INK,0.31),2,true)
	var y := b.get_center().y
	if not saved:
		for i in 4:
			var a := Vector2(end.x-112-i*15,p.y+4)
			var d := Vector2(-47,b.size.y-8)
			c.draw_colored_polygon(PackedVector2Array([a,a+Vector2(7,0),a+d+Vector2(7,0),a+d]),Color(INK,0.055+0.021*i))
	var t := fposmod(time*0.29,1.0)
	var edge := Vector2(lerpf(p.x+62,end.x-46,t),p.y+2)
	c.draw_line(edge-Vector2(39,0),edge+Vector2(39,0),Color(WHITE,sin(PI*t)*0.75),2.6,true)
	for i in 3:
		chevron(c,Vector2(end.x-33-i*15,y),12,Color(INK,1.0-i*0.25),4.0)
