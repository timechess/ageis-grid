extends "res://src/render/VectorInk.gd"

# Shared world-space pens. The soft sprite is generated once from an analytic
# gradient. Plates, pinstripes and ribbons are resolved at the viewport DPI.
const Unit := preload("res://src/enemies/FleetUnit.gd")
const Flight := preload("res://src/enemies/bosses/BossFlight.gd")
const Zone := preload("res://src/combat/ThreatZone.gd")
const Z := Vector2.ZERO
const X := Vector2.RIGHT
const Y := Vector2.DOWN
const IVORY := Color("fff6d6")
const BLACK := Color("090b20")
const GOLD := Color("ffd273")
const AMBER := Color("ffad56")
const CHERRY := Color("ff4264")
const FLARE := Color("ff7544")
const SEA := Color("4cffe1")
const ICE := Color("b4fbff")
const BLUE := Color("5395ff")
const IRIS := Color("bba4ff")
const ROSE := Color("ff83c6")
const WHITE := Color("fffdf6")
var t := 0.0
var panel_seam := 2.5

func dir(a: float) -> Vector2:
	return Vector2.from_angle(a)

static func clock_hand(midnight: bool, progress: float, index: int) -> float:
	var travel := (1.0-progress)*(PI if midnight else TAU)
	return -PI/2+(travel if index==0 else -travel*0.5)

func lamp(p: Vector2, r: float, ink: Color) -> void:
	halo(p,r*6,Color(ink,0.80))
	disc(p,r,ink)
	disc(p,r*0.51,WHITE)

func star(p: Vector2, r: float, ink: Color, angle := 0.0) -> void:
	halo(p,2*r,Color(ink,0.65))
	for i in 4:
		var n := dir(angle+i*PI/2)
		var root := n.orthogonal()*r*0.153
		tri(p-root,p+root,p+n*r*(1 if i%2 else 1.66),WHITE,ink,Color(ink,0.08))

func plate(tip: Vector2, left: Vector2, root: Vector2, right: Vector2, ink: Color, trim: Color, bevel := 2.0) -> void:
	if not economy:
		var backing := Color(BLACK,ink.a*0.90)
		var width := bevel+panel_seam
		bevel_outline(tip,left,root,right,backing,width)
		if pixel<1.0:
			for point: Vector2 in [tip,left,root,right]: disc(point,width*0.50,backing)
	tri(tip,left,root,trim,ink.lightened(0.11),ink.darkened(0.62))
	tri(tip,root,right,ink,ink.darkened(0.60),ink.darkened(0.19))
	if not economy: edge(root,tip,Color(trim,ink.a*0.74),bevel*0.63)
	edge(left,tip,trim,bevel)

func jewel(p: Vector2, a: float, length: float, width: float, ink: Color, trim: Color) -> void:
	var v := dir(a)
	var n := v.orthogonal()*width
	plate(p+v*length,p+n,p-v*length*0.74,p-n,ink,trim)

func curve(a: Vector2, b: Vector2, q: Vector2, e: Vector2, count := 14) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in count+1:
		points.append(a.bezier_interpolate(b,q,e,i/float(count)))
	return points

func ribbon(points: PackedVector2Array, r: float, start: Color, stop: Color, edge_color: Color) -> void:
	if points.size()<2: return
	var rim := PackedVector2Array()
	var color_rim := PackedColorArray()
	var prev := X
	for i in points.size():
		var along := points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		if along.length_squared()>0.01: prev = along.normalized()
		var f := i/float(points.size()-1)
		var side := prev.orthogonal()*r*(1.0-f*f)*0.5
		strip(points[i]-side,points[i]+side,start.lerp(stop,f),start.darkened(0.52).lerp(stop,f),i==0)
		rim.append(points[i]-side)
		color_rim.append(Color(edge_color,edge_color.a*(1-f*f)))
	for i in range(1,rim.size()): edge(rim[i-1],rim[i],color_rim[i],1.8)

func sigil(p: Vector2, r: float, tint: Color, f: float) -> void:
	halo(p,2*r,Color(tint,0.35))
	for i in 4:
		var a := i*PI/2+f
		arc(p,r,Color(tint,0.82),3,a,a+0.98)
		edge(p+dir(a)*(r-5),p+dir(a)*(r+5),WHITE,2.3)
