extends "res://src/combat/ThreatZone.gd"

const DrillZone := preload("res://src/training/DrillZone.gd")
const Book := preload("res://src/training/DrillBook.gd")

var stamp_index := 0
var contact_tick := -1
var contact_point := Vector2.ZERO

func advance() -> void:
	if spent: age+=1
	else: super.advance()

func displacement() -> Vector2:
	return slide if age>windup and active() else Vector2.ZERO

# Test both rounded ends, not the infinite line through the rails.
# Move into the final rail's frame so a fast dodge and a moving gate
# meet at the same time. Wrapping does not sweep through the arena.
func crosses(start: Vector2,p: Vector2,hit_radius: float) -> bool:
	if slide.is_zero_approx(): return super.crosses(start,p,hit_radius)
	if not active() or expired() or spent: return false
	if p.distance_squared_to(start)>320.0*320: return overlaps(p,hit_radius)
	var relative := start+displacement()
	if relative.is_equal_approx(p): return overlaps(p,hit_radius)
	var contact := Geometry2D.get_closest_points_between_segments(relative,p,a,b)
	return contact[0].distance_squared_to(contact[1])<pow(width+hit_radius,2)

# Reuse the swept moving-head collision of a flight. The curve, including
# its return half, is also the one traced by the tactical projection.
func point(tick: float) -> Vector2:
	if not flight: return super.point(tick)
	var q := clampf((tick-windup+1)/duration,0,1)
	if q<=0.0 or q>=1.0: return a
	return a.lerp(b,(1.0-cos(TAU*q))*0.5)+pivot*sin(TAU*q)

static func scythe(caster: RefCounted,start: Vector2,aim: Vector2,offset: Vector2) -> DrillZone:
	var z := DrillZone.new("sickle",caster,Shape.RAIL,start,aim,Book.EDGE,Book.READY+1,Book.RETURN_TIME)
	z.flight=true
	z.pivot=offset
	return z

static func seal(caster: RefCounted,p: Vector2,index := 0) -> DrillZone:
	var z := DrillZone.new("stamp",caster,Shape.DISK,p,p,Book.STAMP_RADIUS,Book.DISK_DELAY+1,10)
	z.stamp_index=index
	return z

static func gate(caster: RefCounted,center: Vector2,along: Vector2,side: int,duration_: int) -> DrillZone:
	var right := along.orthogonal()*side
	var z := DrillZone.new("gate",caster,Shape.RAIL,center+right*Book.GAP,center+right*(Book.GAP+478),Book.RAIL,Book.READY+1,duration_)
	z.slide = along*Book.SLIDE
	return z
