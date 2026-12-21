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

# A moving dial or warning can reuse the same local strip. Only the rigid
# transform and tint change. Keep a fixed number of slots for growing waves.
class StripPattern:
	var shape: Vector4
	var points := PackedVector2Array()
	var uv := PackedVector2Array()

	func build_arc(key: Vector4, count: int) -> void:
		shape = key
		var step := key.z/count
		var normal := Vector2.RIGHT
		points.resize(2*count+2)
		uv.resize(points.size())
		for i in count+1:
			points[2*i] = normal*key.x
			points[2*i+1] = normal*key.y
			uv[2*i] = Vector2(key.w,0.004)
			uv[2*i+1] = Vector2(key.w,0.996)
			normal = normal.rotated(step)

	func build_dash(key: Vector4, count: int) -> void:
		shape = key
		points.resize(4*count)
		uv.resize(points.size())
		for i in 2*count:
			points[2*i] = Vector2(i,-1)
			points[2*i+1] = Vector2(i,1)
			uv[2*i] = Vector2(key.w,0.004)
			uv[2*i+1] = Vector2(key.w,0.996)

static var arcs: Array[StripPattern] = []
static var dashes: Array[StripPattern] = []
static var strips: Array[PackedInt32Array] = [PackedInt32Array(),PackedInt32Array()]
static var quads: Array[PackedInt32Array] = [PackedInt32Array(),PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
static var solid_uv := PackedVector2Array([SOLID,SOLID,SOLID])
static var glow_uv := _sprite_uv(0)
static var disc_uv := _sprite_uv(THIRD)
var tint_strip := PackedColorArray()
var c: CanvasItem
# Local-space size of a pixel. Showroom ships have large transforms that
# would also magnify the feather and the minimum width of fine engravings.
var pixel := 1.0
var economy := false
var verts := PackedVector2Array()
var colors := PackedColorArray()
var coords := PackedVector2Array()
var idx := PackedInt32Array()

func _init() -> void:
	if atlas: return
	arcs.resize(256)
	dashes.resize(64)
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
	coords.append_array(solid_uv)

func _quad(n: int) -> void:
	idx.append(n)
	idx.append(n+1)
	idx.append(n+2)
	idx.append(n+2)
	idx.append(n+1)
	idx.append(n+3)

static func _sprite_uv(u: float) -> PackedVector2Array:
	var left := u+0.0014
	var right := u+THIRD-0.0014
	return PackedVector2Array([Vector2(left,0.004),Vector2(right,0.004),Vector2(left,0.996),Vector2(right,0.996)])

func _sprite(p: Vector2, r: float, ink: Color, uv: PackedVector2Array, stretch := 1.0) -> void:
	if r<0.05 or ink.a<0.001: return
	_quad(verts.size())
	var x := stretch*r
	verts.append(p-Vector2(x,r))
	verts.append(p+Vector2(x,-r))
	verts.append(p+Vector2(-x,r))
	verts.append(p+Vector2(x,r))
	coords.append_array(uv)
	colors.append(ink)
	colors.append(ink)
	colors.append(ink)
	colors.append(ink)

func halo(p: Vector2, r: float, ink: Color, stretch := 1.0) -> void:
	_sprite(p,r,ink,glow_uv,stretch)

func disc(p: Vector2, r: float, ink: Color) -> void:
	_sprite(p,r*1.02,ink,disc_uv)

func _pen(half_span: float) -> float:
	var f := clampf((1.25-2*FEATHER*pixel/half_span)/1.20,0.0,1.0)
	return (256.5+127*f)/384.0

func _edge_points(a: Vector2, b: Vector2, radius: float) -> void:
	var v := a.direction_to(b)
	var n := v.orthogonal()*radius
	var cap := v*(0.26*pixel)
	var start := a-cap
	var end := b+cap
	verts.append(start-n)
	verts.append(start+n)
	verts.append(end-n)
	verts.append(end+n)

func edge(a: Vector2, b: Vector2, ink: Color, width := 1.8) -> void:
	if ink.a<0.001 or width<=0.0: return
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	_quad(verts.size())
	_edge_points(a,b,radius)
	var u := _pen(radius)
	var left := Vector2(u,0.004)
	var right := Vector2(u,0.996)
	coords.append(left)
	coords.append(right)
	coords.append(left)
	coords.append(right)
	colors.append(ink)
	colors.append(ink)
	colors.append(ink)
	colors.append(ink)

# A bevel uses the same four capped strokes as edge(), in painter's order.
func bevel_outline(a: Vector2,b: Vector2,q: Vector2,d: Vector2,ink: Color,width: float) -> void:
	if ink.a<0.001 or width<=0.0: return
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	_append_strip(verts.size(),4,4)
	_edge_points(a,b,radius)
	_edge_points(b,q,radius)
	_edge_points(q,d,radius)
	_edge_points(d,a,radius)
	coords.append_array(_dash_pattern(4,radius).uv)
	tint_strip.resize(16)
	tint_strip.fill(ink)
	colors.append_array(tint_strip)

func _dash_pattern(count: int, radius: float) -> StripPattern:
	var key := Vector4(count,0,0,_pen(radius))
	var slot := hash(key)&63
	var pattern := dashes[slot]
	if not pattern:
		pattern = StripPattern.new()
		dashes[slot] = pattern
	if pattern.shape!=key: pattern.build_dash(key,count)
	return pattern

func dash(a: Vector2, b: Vector2, ink: Color, width: float, spacing: float) -> void:
	if ink.a<0.001 or width<=0 or spacing<=0: return
	var distance := a.distance_to(b)
	if distance<0.001: return
	var count := clampi(roundi(distance/(2*spacing))+1,2,512)
	var step := (b-a)/(count*2-1)
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	var pattern := _dash_pattern(count,radius)
	var normal := step.normalized().orthogonal()*radius
	_stamp_strip(pattern,Transform2D(step,normal,a),ink,count,4)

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
	var radius := maxf(0.50*pixel,0.5*width)+FEATHER*pixel
	var key := Vector4(maxf(0.0,r-radius),r+radius,b-a,_pen(radius))
	var slot := hash(key)&255
	var pattern := arcs[slot]
	if not pattern:
		pattern = StripPattern.new()
		arcs[slot] = pattern
	if pattern.shape!=key or pattern.points.size()!=2*count+2:
		pattern.build_arc(key,count)
	_stamp_strip(pattern,Transform2D(a,p),ink,count,2)

func _stamp_strip(pattern: StripPattern, xf: Transform2D, ink: Color, count: int, stride: int) -> void:
	_append_strip(verts.size(),count,stride)
	verts.append_array(xf*pattern.points)
	coords.append_array(pattern.uv)
	tint_strip.resize(pattern.points.size())
	tint_strip.fill(ink)
	colors.append_array(tint_strip)

# Strips share each end pair. Separate dashes have four vertices per
# rectangle. A preceding triangle can put the first vertex at any residue.
@warning_ignore("integer_division")
func _append_strip(start: int, count: int, stride: int) -> void:
	var residue := start%stride
	var pool := strips[residue] if stride==2 else quads[residue]
	var from := (start/stride)*6
	var stop := from+count*6
	while pool.size()<stop:
		var n := pool.size()/6*stride+residue
		pool.append(n)
		pool.append(n+1)
		pool.append(n+2)
		pool.append(n+2)
		pool.append(n+1)
		pool.append(n+3)
	idx.append_array(pool.slice(from,stop))

func strip(left: Vector2, right: Vector2, a: Color, b: Color, first: bool) -> void:
	if not first: _quad(verts.size()-2)
	verts.append(left)
	verts.append(right)
	coords.append(SOLID)
	coords.append(SOLID)
	colors.append(a)
	colors.append(b)
