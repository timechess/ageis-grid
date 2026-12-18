extends RefCounted

# One triangle list per local transform. A shared 384 x 128 texture contains
# a soft light, an antialiased disc and a feathered line. Solid polygons
# sample opaque white in the line strip. Painter's order is preserved.
const SOLID := Vector2(0.83,0.5)
# One column per line profile. Keep a ~1.5-unit transition regardless
# of stroke weight, including fine moving engravings at 720p.
const FEATHER := 0.78
const THIRD := 1.0/3.0
static var atlas: ImageTexture
var c: CanvasItem
# Local-space size of a pixel. Showroom ships have large transforms that
# would also magnify the feather and the minimum width of fine engravings.
var pixel := 1.0
var verts := PackedVector2Array()
var colors := PackedColorArray()
var coords := PackedVector2Array()
var idx := PackedInt32Array()

func _init() -> void:
	if atlas: return
	var img := Image.create(384,128,false,Image.FORMAT_RGBA8)
	for i in 128:
		var y := (i+0.5)/64-1.0
		for j in 128:
			var band := 1.0-smoothstep(-0.25+1.20*j/127.0,0.995,absf(y))
			var r := Vector2((j+0.5)/64-1.0,y).length()
			var fall := exp(-4.4*r*r-2.4*r)*(1.0-smoothstep(0.8,1.0,r))
			img.set_pixel(j,i,Color(1,1,1,fall))
			img.set_pixel(128+j,i,Color(1,1,1,1.0-smoothstep(0.937,0.995,r)))
			img.set_pixel(256+j,i,Color(1,1,1,band))
	atlas = ImageTexture.create_from_image(img)

func flush() -> void:
	if idx.is_empty(): return
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),idx,verts,colors,coords,PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())
	idx.clear()
	verts.clear()
	colors.clear()
	coords.clear()

func stamp(p := Vector2.ZERO, a := 0.0, size := 1.0) -> void:
	flush()
	c.draw_set_transform(p,a,Vector2.ONE*size)

func tri(a: Vector2, b: Vector2, q: Vector2, ca: Color, cb: Color, cq: Color) -> void:
	var n := verts.size()
	idx.append(n)
	idx.append(n+1)
	idx.append(n+2)
	verts.append(a)
	verts.append(b)
	verts.append(q)
	colors.append(ca)
	colors.append(cb)
	colors.append(cq)
	coords.append(SOLID)
	coords.append(SOLID)
	coords.append(SOLID)

func _quad(n: int) -> void:
	idx.append(n)
	idx.append(n+1)
	idx.append(n+2)
	idx.append(n+2)
	idx.append(n+1)
	idx.append(n+3)

func _sprite(p: Vector2, r: float, ink: Color, u: float, stretch := 1.0) -> void:
	if r<0.05 or ink.a<0.001: return
	_quad(verts.size())
	var x := stretch*r
	verts.append(p-Vector2(x,r))
	verts.append(p+Vector2(x,-r))
	verts.append(p+Vector2(-x,r))
	verts.append(p+Vector2(x,r))
	coords.append(Vector2(u+0.0014,0.004))
	coords.append(Vector2(u+THIRD-0.0014,0.004))
	coords.append(Vector2(u+0.0014,0.996))
	coords.append(Vector2(u+THIRD-0.0014,0.996))
	colors.append(ink)
	colors.append(ink)
	colors.append(ink)
	colors.append(ink)

func halo(p: Vector2, r: float, ink: Color, stretch := 1.0) -> void:
	_sprite(p,r,ink,0,stretch)

func disc(p: Vector2, r: float, ink: Color) -> void:
	_sprite(p,r*1.02,ink,THIRD)

func _pen(half_span: float) -> float:
	var f := clampf((1.25-2*FEATHER*pixel/half_span)/1.20,0.0,1.0)
	return (256.5+127*f)/384.0

func edge(a: Vector2, b: Vector2, ink: Color, width := 1.8) -> void:
	if ink.a<0.001 or width<=0.0: return
	var v := a.direction_to(b)
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	var u := _pen(radius)
	var n := v.orthogonal()*radius
	var start := a-v*(0.26*pixel)
	var end := b+v*(0.26*pixel)
	_stroke_pair(start-n,start+n,ink,u,true)
	_stroke_pair(end-n,end+n,ink,u,false)

func dash(a: Vector2, b: Vector2, ink: Color, width: float, spacing: float) -> void:
	var distance := a.distance_to(b)
	var spans := maxi(1,roundi(distance/(2*spacing)))
	var step := (b-a)/(spans*2+1)
	for i in spans+1:
		var point := a+step*i*2
		edge(point,point+step,ink,width)

func stroke(p: PackedVector2Array, ink: Color, width := 2.0) -> void:
	for i in range(1,p.size()): edge(p[i-1],p[i],ink,width)

func _stroke_pair(a: Vector2, b: Vector2, ink: Color, u: float, first: bool) -> void:
	if not first: _quad(verts.size()-2)
	verts.append(a)
	verts.append(b)
	colors.append(ink)
	colors.append(ink)
	coords.append(Vector2(u,0.004))
	coords.append(Vector2(u,0.996))

# Smooth paths only. One continuous strip avoids the holes and dark
# overlapping end caps of wide strokes on tightly curved metal parts.
func curved_stroke(points: PackedVector2Array, ink: Color, width: float) -> void:
	var last := points.size()-1
	if last<1: return
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	var u := _pen(radius)
	for i in points.size():
		var n := points[maxi(0,i-1)].direction_to(points[mini(last,i+1)]).orthogonal()*radius
		_stroke_pair(points[i]-n,points[i]+n,ink,u,i==0)

func arc(p: Vector2, r: float, ink: Color, width := 2.0, a := 0.0, b := TAU) -> void:
	if r<0.6 or absf(a-b)<0.0002 or ink.a<=0.001: return
	var count := clampi(ceili(absf(b-a)*sqrt(r/pixel)*1.18),4,136)
	var delta := (b-a)/count
	var normal := Vector2.from_angle(a)
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	var u := _pen(radius)
	var left := maxf(0.0,r-radius)
	var right := r+radius
	for i in count+1:
		_stroke_pair(p+normal*left,p+normal*right,ink,u,i==0)
		normal = normal.rotated(delta)

func strip(left: Vector2, right: Vector2, a: Color, b: Color, first: bool) -> void:
	if not first: _quad(verts.size()-2)
	verts.append(left)
	verts.append(right)
	coords.append(SOLID)
	coords.append(SOLID)
	colors.append(a)
	colors.append(b)
