@abstract
extends Node2D

# The pilot and a spectator use the same painters and compositing order.
# Each owns its buffers. Neither view can change the other's simulation.
const Duel := preload("res://src/combat/Duel.gd")
const Sector := preload("res://src/combat/Sector.gd")
const Model := Sector.Model
const MUZZLE_OFFSET := 32.0
const Fleet := preload("FleetArt.gd")
const FlightHull := preload("FlightHull.gd")
const Effects := preload("DuelEffects.gd")
const Feedback := preload("CombatFeedback.gd")
const Sonic := preload("SonicWake.gd")
const Weapon := preload("WeaponArt.gd")
var sonic := Sonic.new()
var factions := preload("FactionArt.gd").new()
var ship := Model.new()
var steady := false
var tick := 0
var fraction := 1.0
var sky := ShaderMaterial.new()
var fleet_art := Fleet.new()
var danger_art := Fleet.new()
var hull := FlightHull.new()
var rings := preload("DiegeticHUD.gd").new()
var trail := preload("TrailView.gd").new()
var wake := preload("Wake.gd").new()
var effects := Effects.new()
var incoming := Effects.Incoming.new()
var feedback := Feedback.new()
var discharge := Node2D.new()
var ordnance := Node2D.new()
var weapons := Weapon.new()
var economy := false
var fire_fade: Tween

@abstract func _draw_discharge() -> void
@abstract func _draw_ordnance() -> void

func mount_flight(world: Node, threats: Node) -> void:
	sky.shader = preload("res://assets/shaders/Space.gdshader")
	fleet_art.lab = self
	danger_art.lab = self
	danger_art.top = true
	effects.lab = self
	discharge.draw.connect(_draw_discharge)
	sonic.c = discharge
	weapons.c = ordnance
	ordnance.draw.connect(_draw_ordnance)
	# Cables and beams pass behind the ship, fire control in front.
	for layer: Node2D in [fleet_art,trail,wake,discharge,hull,rings,effects,feedback,ordnance]:
		world.add_child(layer)
	threats.add_child(danger_art)
	threats.add_child(incoming)

# Final shots are still in the buffers when the simulation stops. Fade
# only their rendering, leaving the last impact, ship and debris untouched.
func _fire_opacity(alpha: float) -> void:
	ordnance.modulate.a = alpha
	discharge.modulate.a = alpha
	(incoming.material as ShaderMaterial).set_shader_parameter("opacity",alpha)

# Tint, casings and folded fins trail the projectile by up to 120
# world units. Preserve that margin and the interpolated camera position.
func visible_rounds() -> Rect2:
	return (ordnance.get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()).grow(160.)

func retire_fire() -> void:
	if not is_inside_tree(): return
	restore_fire()
	fire_fade = create_tween()
	fire_fade.tween_method(_fire_opacity,1.0,0.0,0.23).set_trans(Tween.TRANS_SINE)

func restore_fire() -> void:
	if not fire_fade: return
	fire_fade.kill()
	fire_fade = null
	_fire_opacity(1.0)

# View-specific camera transforms stay in the caller. A spectator has the
# current phase and clock, but no AI thresholds or combat simulation.
func update_sky(zone: Sector, damage: Duel, frame_tick: float) -> void:
	trail.reduced = steady
	var time := 0.0 if steady else frame_tick/60.0
	var scene := Vector4.ZERO
	if zone and zone.boss:
		var b := zone.boss
		var key := b.core.k
		var progress := b.phase-1.0-b.transition/float(b.transition_ticks())
		var blend := progress/float(Sector.Stats.PHASES[key].size())
		scene = Vector4(Sector.Stats.BOSSES.find(key)+1,blend,time,smoothstep(0.0,1.0,1-zone.intro/72.0))
	sky.set_shader_parameter("travel_time",time)
	sky.set_shader_parameter("encounter",scene)
	sky.set_shader_parameter("pilot",hull.position)
	sky.set_shader_parameter("drift",ship.vel)
	sky.set_shader_parameter("wave_a",Vector4.ZERO if steady else feedback.waves[0])
	sky.set_shader_parameter("wave_b",Vector4.ZERO if steady else feedback.waves[1])
	sky.set_shader_parameter("impact",feedback.contrast*(0.25 if steady else 1.0))
	var alarm := 0.0
	var hurt := 0.0
	if damage:
		if damage.armor<35: alarm = 0.32 if steady else 0.42+0.25*sin(tick*0.13)
		if damage.hit_fx>0:
			hurt = smoothstep(0,17,damage.hit_fx)*(-1.0 if damage.armor_struck else 1.0)
			if steady: hurt *= 0.44
	sky.set_shader_parameter("status",Vector3(hurt,feedback.surge,alarm))
	sky.set_shader_parameter("reactor",rings.reactor(tick) if damage else 0.0)
	hull.skin.set_shader_parameter("alarm",alarm)

func set_economy(value: bool) -> void:
	economy = value
	sky.set_shader_parameter("economy",value)
	fleet_art.set_economy(value)
	danger_art.set_economy(value)
	hull.ink.economy = value
	factions.economy = value
	sonic.economy = value
	weapons.economy = value
	trail.economy = value
	wake.economy = value
	feedback.economy = value
	for layer: Node2D in [fleet_art,danger_art,trail,wake,hull,feedback,ordnance,discharge]:
		layer.queue_redraw()
