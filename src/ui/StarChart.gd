extends RefCounted

const L := preload("res://src/ui/FlightText.gd")
# Shared instrument surfaces. All points are in the caller's local coordinates.
const FONT := preload("res://assets/fonts/Dock.otf")
const WHITE := Color("edf5f6")
const MINT := Color("82e2e2")
const INK := Color("0e171e")
const DIM := Color("aec1ca")
const LINE := Color("3d505a")
const GOLD := Color("ffc16b")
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

static var trim := preload("DeckArt.gd").new()

# Inset panel with one lit catch, used for modal screens in port and in flight.
static func console(c: CanvasItem,b: Rect2,head := 0.0,ink := MINT) -> void:
	trim.c = c
	trim.film(b.grow(9),Color("05090ca1"),Color("020508c8"))
	trim.film(b,Color("18232b"),Color("0b1217"))
	if head>0:
		trim.film(Rect2(b.position,Vector2(b.size.x,head)),Color("29353d"),Color("151f25"))
		trim.edge(b.position+Vector2(0,head),Vector2(b.end.x,b.position.y+head),LINE,1.8)
	trim.spine(b.position.x,b.position.y,b.end.y,1)
	trim.spine(b.end.x,b.position.y,b.end.y,-1)
	trim.rib(b.position,Vector2(b.end.x,b.position.y),6,trim.RIM,trim.STEEL)
	trim.rib(Vector2(b.position.x,b.end.y),b.end,7,trim.STEEL,trim.BED)
	var start := b.position+Vector2(29,0)
	trim.lamp(start,start+Vector2(106,0),ink,3.6)
	trim.slashes(b.end-Vector2(91,12),5,trim.RIM,11,10)
	trim.flush()

# Position and contrast remain visible even when accent colors are identical.
static func row(c: CanvasItem,b: Rect2,ink: Color,marked: bool,over: bool) -> void:
	var bottom := Vector2(b.position.x,b.end.y)
	if marked or over:
		trim.c = c
		trim.film(b,Color(ink,0.18 if over else 0.12),Color(ink,0.023),true)
		trim.edge(b.position,bottom,ink,4.3)
		trim.flush()
	c.draw_line(bottom,b.end,ink if over else LINE,1.8 if over else 1.1,true)

static func header(c: CanvasItem,view: Rect2,origin: Vector2,height: float) -> void:
	var p := Vector2(view.position.x,0)
	var q := Vector2(view.end.x,0)
	var down := Vector2(0,height)
	var a := Color("28343d")
	var d := Color("111a21")
	c.draw_polygon(PackedVector2Array([p,q,q+down,p+down]),PackedColorArray([a,a,d,d]))
	c.draw_line(p+down,q+down,LINE,3)
	c.draw_line(p+down+Vector2(0,4),q+down+Vector2(0,4),Color("080e13"),4)
	for j in 3:
		var mark := origin+Vector2(j*10,0)
		c.draw_line(mark,mark+Vector2(21,-39),GOLD,5.0,true)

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

static func turn_signal(c: CanvasItem,p: Vector2,w: float,age: float,steady: bool) -> void:
	var t := 1.0 if steady else smoothstep(0.0,0.65,age)
	var ink := MINT.lerp(WHITE,sin(t*PI))
	var tip := p+Vector2(-7,0)
	chevron(c,tip,7,ink)
	chevron(c,tip-Vector2(9+8*(1-t),0),7,Color(ink,0.65))
	if t<1.0:
		var at := p+Vector2.DOWN*21
		c.draw_line(at,at+Vector2.RIGHT*w*t,Color(ink,1.0-t),2.5,true)
		glow(c,at+Vector2.RIGHT*w*t,Vector2(68,24),Color(ink,0.48*sin(t*PI)))

static func chevron(c: CanvasItem,p: Vector2,h: float,color: Color,w := 2.5) -> void:
	c.draw_polyline(PackedVector2Array([p-Vector2(h,h),p,p-Vector2(h,-h)]),color,w,true)

# A switch has one illuminated contact when latched. Hover brings up a
# separate short underline, preserving both states without relying on hue.
static func control(c: CanvasItem,b: Rect2,ink: Color,on: bool,over: bool) -> void:
	var p := b.position
	var q := b.end
	var top := Vector2(q.x,p.y)
	var base := Vector2(p.x,q.y)
	var cut := Vector2(minf(13,b.size.y*0.22),0)
	var tone := ink if on or over else Color("768b96")
	var a := Color("26343d").lerp(ink,0.18 if on else (0.13 if over else 0.0))
	var d := Color("141f26").lerp(ink,0.11 if on else (0.05 if over else 0.0))
	c.draw_polygon(PackedVector2Array([p,top, q-cut,base]),PackedColorArray([a,a,d,d]))
	c.draw_line(p,top,Color(tone,0.96 if on or over else 0.57),2.0 if on else 1.5,true)
	c.draw_line(base,q-cut,Color("070c10"),3.1,true)
	if on:
		c.draw_line(p,base-Vector2(0,3),ink,5.5,true)
		c.draw_line(top-Vector2(6,0),q-cut-Vector2(6,3),Color(ink,0.6),2.7,true)
	if over:
		c.draw_line(base-Vector2(0,2),q-cut-Vector2(0,2),ink,3.0,true)
		c.draw_line(top,q-cut,ink,2.0,true)

static func tab(c: CanvasItem,b: Rect2,ink: Color,on: bool,over: bool) -> void:
	var p := Vector2(b.position.x,b.end.y)
	var q := b.end
	if over or on:
		c.draw_polygon(PackedVector2Array([b.position,Vector2(q.x,b.position.y),q,p]),PackedColorArray([Color(ink,0),Color(ink,0),Color(ink,0.15),Color(ink,0.15)]))
	c.draw_line(p,q,ink if on or over else LINE,3.4 if on else 1.6,true)
	if on:
		var point := Vector2(b.get_center().x,q.y)
		c.draw_colored_polygon(PackedVector2Array([point-Vector2(7,0),point+Vector2(7,0),point+Vector2(0,7)]),ink)

static func label(c: CanvasItem,p: Vector2,body: String,sz: int,color: Color,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(c,FONT,p,body,align,w,sz,color)

# The same amber release lever used on the title and in port.
static func launch(c: CanvasItem,b: Rect2,time: float,saved: bool,focused := false) -> void:
	var p := b.position
	var e := b.end
	var q := Vector2(e.x,p.y)
	var base := Vector2(p.x,e.y)
	var width := minf(b.size.x*0.14,b.size.y*0.36)
	var end := Vector2(width,0)
	var gap := Vector2(12,0)
	var edge := Color("ffcf82")
	var metal := Color("ee993b")
	c.draw_polygon(PackedVector2Array([p,q-gap,e-end-gap,base]),PackedColorArray([edge,GOLD,metal,Color("ffb54b")]))
	c.draw_polygon(PackedVector2Array([q-gap*0.55,q,e-end,e-end-gap*0.55]),PackedColorArray([edge,GOLD,metal,GOLD]))
	c.draw_line(p,q-gap,Color("ffe5b5"),2.0,true)
	c.draw_line(base,e-end-gap,Color("b7772d"),2.3,true)
	if focused:
		c.draw_line(p,base,WHITE,5.0,true)
		c.draw_line(p,q-gap,WHITE,3.3,true)
		c.draw_line(base,e-end-gap,WHITE,2.7,true)
	var tip := Vector2(e.x-(43 if focused else 49)+2.0*sin(time*4.0),b.get_center().y)
	chevron(c,tip,10,INK,3.7)
	if not saved: chevron(c,tip-Vector2(14,0),10,Color(INK,0.72),3.7)

static func coin(c: CanvasItem,p: Vector2,ink: Color) -> void:
	c.draw_circle(p,11,ink,false,2.2,true)
	c.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*6,p+Vector2.RIGHT*4,p+Vector2.DOWN*6,p+Vector2.LEFT*4]),ink)

static func check_mark(c: CanvasItem,p: Vector2,ink: Color) -> void:
	c.draw_polyline(PackedVector2Array([p+Vector2(-8,0),p+Vector2(-2,6),p+Vector2(9,-6)]),ink,3,true)

static func trophy(c: CanvasItem,p: Vector2,ink: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-9,-10),p+Vector2(9,-10),p+Vector2(6,0),p+Vector2(0,5),p+Vector2(-6,0)]),ink)
	for dx: int in [-1,1]:
		c.draw_circle(p+Vector2(8*dx,-4),5,ink,false,2,true)
	c.draw_line(p,p+Vector2(0,10),ink,3)
	c.draw_line(p+Vector2(-7,10),p+Vector2(7,10),ink,3)

static func stack_mark(c: CanvasItem,p: Vector2,ink: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-13,-5),p+Vector2(0,-11),p+Vector2(13,-5),p+Vector2(0,1)]),ink)
	for y: int in [0,5]:
		c.draw_polyline(PackedVector2Array([p+Vector2(-12,y),p+Vector2(0,y+6),p+Vector2(12,y)]),ink,2,true)
