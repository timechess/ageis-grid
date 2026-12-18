extends Camera2D

const Model := preload("res://src/flight/FlightModel.gd")
var previous_center := Vector2.ZERO
var center := Vector2.ZERO
var previous_zoom := Vector2.ONE
var current_zoom := Vector2.ONE
var base_zoom := Vector2.ONE
var bump := 0.0
var lead := Vector2.ZERO
var magnification := 1.0

func _weight(half_life: float) -> float:
	return 1.0-pow(0.5,Model.DT/half_life)

func frame_arena(height: float) -> void:
	lead = Vector2.ZERO
	offset = Vector2.ZERO
	rotation = 0.0
	bump = 0.0
	magnification = 1.0
	center = Vector2.ZERO
	previous_center = center
	current_zoom = Vector2.ONE*get_viewport_rect().size.y/height
	previous_zoom = current_zoom
	display(1.0)

func follow(ship: Model, pointer: Vector2, reset: bool, intro: bool) -> void:
	var size := get_viewport_rect().size
	var speed := ship.vel.length()
	var tuning := ship.tune
	var half := 540.0 if tuning.wide_view else 360.0
	var desired := ship.vel.limit_length(tuning.speed)/float(tuning.speed)*half*0.16
	# Only read screen coordinates here. Camera movement must not feed back into look-ahead.
	var mouse := (pointer-size*0.5)/(size*0.5)
	if tuning.lead:
		desired += mouse.normalized()*clampf((mouse.length()-0.15)/0.85,0,1)*half*0.10
	if reset:
		offset = Vector2.ZERO
		rotation = 0
		bump = 0
		lead = Vector2(78,0) if intro and not tuning.wide_view else Vector2.ZERO
		magnification = 1.0
	else:
		var threshold := float(tuning.speed)*0.83
		var factor := smoothstep(threshold,float(tuning.boost_speed),speed)
		var target := lerpf(1.0,tuning.zoom,factor)
		magnification = lerpf(magnification,target,_weight(0.25 if target<magnification else 0.8))
		lead = lead.lerp(desired.limit_length(half*0.24),_weight(0.18))
	previous_center = center
	previous_zoom = current_zoom
	current_zoom = Vector2.ONE*(minf(size.x,size.y)/(2.0*half))*magnification
	center = ship.pos+lead/magnification
	if reset:
		previous_center = center
		previous_zoom = current_zoom
		display(1.0)

func rebase(delta: Vector2) -> void:
	previous_center -= delta
	center -= delta
	position -= delta

func display(fraction: float) -> void:
	position = previous_center.lerp(center,fraction)
	base_zoom = previous_zoom.lerp(current_zoom,fraction)
	zoom = base_zoom*(1.0+bump)
	force_update_scroll()

# Input always projects through base_zoom, never through these presentation offsets.
func motion(pixels: Vector2, twist: float, impulse: float) -> void:
	if pixels.is_zero_approx() and offset==Vector2.ZERO and rotation==twist and bump==impulse: return
	ignore_rotation = false
	offset = pixels/base_zoom
	rotation = twist
	bump = impulse
	zoom = base_zoom*(1.0+bump)
	force_update_scroll()

func relative(world: Vector2) -> Vector2:
	return (world-position-offset).rotated(-rotation)*zoom
