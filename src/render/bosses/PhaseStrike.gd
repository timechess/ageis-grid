extends ColorRect

const Sector := preload("res://src/combat/Sector.gd")
const Zone := Sector.Zone
var light := ShaderMaterial.new()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	light.shader = preload("res://assets/shaders/PhaseStrike.gdshader")
	material = light
	hide()

# Fill the arena behind the hull and the marked edges. Draw nothing
# between strikes and never sample a screen texture.
func show_contact(d: Sector, blend: float, steady: bool) -> void:
	if not d or not d.boss or not d.boss.transition or d.finished:
		hide()
		return
	for zone in d.zones:
		if not zone.tag.begins_with("phase_") and zone.tag!="lateral_press": continue
		var frame := zone.age-zone.windup
		if frame< -11 or frame>21: continue
		position = -d.half_size
		size = d.arena_size
		var b := d.boss
		var v := zone.b
		var p := zone.a
		var focus := b.core.at(blend)
		if zone.carried and d.craft: focus = d.craft.pos
		if zone.shape==Zone.Shape.RAIL:
			v = zone.a.direction_to(zone.b)
			p = (zone.b+zone.a)*0.5
			if zone.flight: focus = zone.point(zone.age-1.0+blend)
			if b.core.k=="R": v *= b.turn
		light.set_shader_parameter("half_size",d.half_size)
		light.set_shader_parameter("origin",p)
		light.set_shader_parameter("bearing",v)
		light.set_shader_parameter("focus",focus)
		light.set_shader_parameter("opening",Vector2(zone.reach,zone.breach))
		light.set_shader_parameter("frame",frame+0.5*blend)
		light.set_shader_parameter("voice",Sector.Stats.BOSSES.find(b.core.k))
		light.set_shader_parameter("last",b.phase==3)
		light.set_shader_parameter("sheltered",zone.carried)
		light.set_shader_parameter("steady",steady)
		show()
		return
	hide()
