extends RefCounted

const FADE := 12
const STEPS := 48

static func travel(layers: int) -> int:
	return 18+roundi(layers*0.075)

static func reach(layers: int) -> float:
	return 328.0+1.5*layers

static func half_span(layers: int) -> float:
	return 80.0+0.5*layers

# The spectator frame already carries the exact half-span, including half pixels.
static func layers(radius: float) -> int:
	return clampi(roundi((radius-80)*2),0,240)

# Axial offsets of the inner and outer edge at normalized transverse position y.
static func profile(layers: int,y: float) -> Vector2:
	var front := half_span(layers)*(sqrt(1.38*1.38-y*y)-1.38)
	return Vector2(front-(18.0+0.15*layers)*(1-y*y),front)

# Sweep each strip from the previous inner edge to the current cutting edge.
# A circle either touches one of the two contours or its centre is inside.
static func contact(point: Vector2,radius: float,layers: int,age: int) -> Vector2:
	var half := half_span(layers)
	var speed := reach(layers)/travel(layers)
	var tip := age*speed
	if absf(point.y)>half+radius or point.x>tip+radius or point.x<tip-speed-half-radius:
		return Vector2.INF
	var step := 2*half/STEPS
	var first := clampi(floori((point.y-radius+half)/step),0,STEPS-1)
	var last := clampi(floori((point.y+radius+half)/step),0,STEPS-1)
	var shift := Vector2(maxf(0,tip-speed),tip)
	var y := first*step-half
	var a := profile(layers,y/half)+shift
	for j in range(first,last+1):
		var next := (j+1)*step-half
		var b := profile(layers,next/half)+shift
		if point.y>=y and point.y<=next:
			var section := a.lerp(b,(point.y-y)/step)
			if point.x>=section.x and point.x<=section.y: return point
		for edge in 2:
			var hit := Geometry2D.get_closest_point_to_segment(point,Vector2(a[edge],y),Vector2(b[edge],next))
			if hit.distance_squared_to(point)<=radius*radius: return hit
		if j==0 or j==STEPS-1:
			var end := a if j==0 else b
			var corner := Vector2(clampf(point.x,end.x,end.y),y if j==0 else next)
			if corner.distance_squared_to(point)<=radius*radius: return corner
		a = b
		y = next
	return Vector2.INF
