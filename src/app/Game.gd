extends Node2D

const FlightHull := preload("res://src/render/FlightHull.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const Tuning := preload("res://src/flight/FlightTuning.gd")
const Duel := preload("res://src/combat/Duel.gd")
@export var duel_mode := false
@export var fixed_view := true
@export_range(900,2160,30) var arena_height := 1260
var slow_frames := 0
var lesson := 0
var crossings := 0
var demo := false
var menu := false
const Flow := preload("PilotFlow.gd")
const Music := preload("res://src/audio/FlightMusic.gd")
var flow: Flow
const Run := preload("res://src/campaign/DockRun.gd")
var campaign: Run
const ModuleFX := preload("res://src/build/ModuleFX.gd")
const MUZZLE_OFFSET := 32.0
var fx: ModuleFX
var details: Array[Dictionary] = []
var fixed: bool:
	get: return menu or lesson>0 or (duel_mode and fixed_view)
var edge_hulls: Array[FlightHull] = []
var edge_rings: Array[Node2D] = []
var copies := PackedVector2Array()
const Sector := preload("res://src/combat/Sector.gd")
var sector: Sector
var current_plan: Run.Voyage
var stage_id: int:
	get: return current_plan.id if current_plan else 0
var fleet_art := preload("res://src/render/FleetArt.gd").new()
var danger_art := preload("res://src/render/FleetArt.gd").new()
var duel := Duel.new()
var waiting := false
var activate := false
const Effects := preload("res://src/render/DuelEffects.gd")
var effects := Effects.new()
var incoming := Effects.Incoming.new()
var feedback := preload("res://src/render/CombatFeedback.gd").new()
const Pacts := preload("res://src/build/Pacts.gd")
var loadout := Pacts.new()
var training := false
var shot_values: Array[float] = []
enum Round { BASIC, PULSE, SIDE, STAR, SPARK }
var rounds: Array[int] = []
const Instruments := preload("res://src/ui/Instruments.gd")
const GATES := [Vector2(-400,120),Vector2(-40,-120),Vector2(430,50),Vector2(-180,260)]
const AQUA := Color("65f9e0")
const AMBER := Color("ffbc62")
const BLUE := Color("7bc5ec")
const FONT := preload("res://assets/fonts/Dock.otf")
var ship := Model.new()
var presets: Array[Dictionary] = [Tuning.profile(0),Tuning.profile(1)]
var profile := 0
var course := true
var halted := false
var camera := preload("res://src/render/FlightCamera.gd").new()
var hull := FlightHull.new()
var rings := preload("res://src/render/DiegeticHUD.gd").new()
var wake := preload("res://src/render/Wake.gd").new()
const Preferences := preload("Preferences.gd")
const L := preload("res://src/ui/FlightText.gd")
var preferences := Preferences.new()
var audio := preload("res://src/audio/FlightAudio.gd").new()
var instruments := Instruments.new()
var sky := ShaderMaterial.new()
var horizon := ShaderMaterial.new()
var field := ColorRect.new()
var gate := 0
var moored := 0
var mark_time := 0
var tick := 0
var hits := 0
var hit := 0
var target := Vector2.ZERO
var pending := Vector2.ZERO
var bullets: Array[Vector2] = []
var speeds: Array[Vector2] = []
var ages: Array[int] = []
var block_click := false
var tap := false
var fire_buffer := 0
var pulse_buffer := 0
var hit_confirm := 0
var last_tone := ""
var steady := false
var trail := preload("res://src/render/TrailView.gd").new()
var last_cursor := Vector2.INF
var aim_anchor := Vector2.INF
# The flight sprite's nose is 46 world units in front of its pivot.
const NOSE := 46.0
var transit := Vector2.ZERO
var seam_aim := Vector2.RIGHT
var approach_side := Vector2.ZERO
var pip := false
var discharge := Node2D.new()
var ordnance := Node2D.new()
var weapons := preload("res://src/render/WeaponArt.gd").new()
var stars: Array[Vector2] = []
var manual := true
var previous_pos := Vector2.ZERO
var previous_heading := Vector2.RIGHT
var previous_target := Vector2.ZERO
var fraction := 1.0
var aligned := true
var confirm := 0
var origin := Vector2.ZERO
var threat_layer := CanvasLayer.new()
var exiting := false

func _ready() -> void:
	trail.exhausted.connect(wake.quench)
	# Keep the desktop additive wakes in the palette used by the FX shaders.
	get_viewport().use_hdr_2d = false
	var bg := CanvasLayer.new()
	bg.layer = -2
	add_child(bg)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.shader = preload("res://assets/shaders/Space.gdshader")
	horizon.shader = preload("res://assets/shaders/Horizon.gdshader")
	field.material = sky
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in 670: stars.append(Vector2(rng.randf_range(-2600,2600),rng.randf_range(-2100,2100)))
	add_child(camera)
	fleet_art.lab = self
	danger_art.lab = self
	danger_art.top = true
	add_child(fleet_art)
	add_child(trail)
	add_child(wake)
	# Pilot-owned beams, pick-ups and cables pass behind the hull.
	# Gun fittings, enemy ordnance and fire-control cues keep their layers.
	discharge.draw.connect(_draw_discharge)
	add_child(discharge)
	add_child(hull)
	add_child(rings)
	# One simulated ship. Only the clipped fragments across a seam are repeated.
	for i in 3:
		var part := FlightHull.new()
		part.material = hull.skin
		part.hide()
		add_child(part)
		part.set_process(false)
		edge_hulls.append(part)
		var gauges := preload("res://src/render/DiegeticHUD.gd").new()
		gauges.hide()
		add_child(gauges)
		gauges.set_process(false)
		edge_rings.append(gauges)
	effects.lab = self
	add_child(effects)
	add_child(feedback)
	ordnance.draw.connect(_draw_ordnance)
	add_child(ordnance)
	# Keep projectiles readable over the normal HUD. Menus still cover the world.
	threat_layer.layer = 2
	threat_layer.follow_viewport_enabled = true
	add_child(threat_layer)
	threat_layer.add_child(danger_art)
	threat_layer.add_child(incoming)
	add_child(audio)
	var hud := CanvasLayer.new()
	add_child(hud)
	instruments.lab = self
	hud.add_child(instruments)
	instruments.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if manual:
		flow = Flow.new()
		var overlay := CanvasLayer.new()
		overlay.layer = 6
		add_child(overlay)
		flow.lab = self
		overlay.add_child(flow)
		flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if get_tree().current_scene==self:
			flow.session.archive.open()
			if DisplayServer.get_name()!="headless":
				preferences.open()
				apply_preferences(preferences,true)
		flow.title()
		if get_tree().current_scene==self and DisplayServer.get_name()!="headless":
			get_tree().auto_accept_quit = false
	else:
		restart()
	# Restoring a window size can emit size_changed synchronously. The
	# initial title()/restart() must attach the duel before Incoming.sync().
	get_viewport().size_changed.connect(_resize_arena)
	if DisplayServer.get_name()!="headless":
		_warm_up()

# Submit the actual materials once underneath the opaque starfield. No mock
# combat events or temporary threats enter the simulation.
func _warm_up() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -3
	add_child(layer)
	for batch: MultiMeshInstance2D in [incoming,feedback.blasts]:
		var sample := MultiMeshInstance2D.new()
		sample.material = batch.material
		sample.multimesh = MultiMesh.new()
		sample.multimesh.transform_format = MultiMesh.TRANSFORM_2D
		sample.multimesh.use_colors = true
		sample.multimesh.mesh = batch.multimesh.mesh
		sample.multimesh.instance_count = 1
		sample.multimesh.set_instance_transform_2d(0,Transform2D(0.0,Vector2(32,32)))
		sample.multimesh.set_instance_color(0,Color.WHITE)
		layer.add_child(sample)
	var flame := MeshInstance2D.new()
	flame.material = wake.material
	flame.mesh = QuadMesh.new()
	flame.position = Vector2(24,24)
	layer.add_child(flame)
	RenderingServer.frame_post_draw.connect(layer.queue_free,CONNECT_ONE_SHOT)

func change_view(use_fixed: bool, height: int) -> void:
	if not duel_mode: return
	fixed_view = use_fixed
	arena_height = height
	# Changing arena dimensions mid-salvo would move the destination edge.
	restart()
	set_halt(true)

func _resize_arena() -> void:
	if not fixed or get_viewport_rect().size.y<=0 or get_viewport_rect().size.x<=0: return
	_frame_arena()
	transit = Vector2.ZERO
	aim_anchor = Vector2.INF
	approach_side = Vector2.ZERO
	_wrap_player()
	_sync(true)

func _frame_arena() -> void:
	camera.frame_arena(maxf(850 if demo and lesson==2 else arena_height*float(Sector.ZOOM.get(stage_id,1)),900.0*get_viewport_rect().size.y/get_viewport_rect().size.x))
	duel.arena_size = get_viewport_rect().size/camera.current_zoom
	wake.repeat_size = duel.arena_size

func _wrap_player(travel := false) -> void:
	if sector and sector.boss:
		wake.repeat_size = Vector2.ZERO if sector.mirror else duel.arena_size
	if sector and sector.mirror:
		sector.reflect(ship)
		return
	var span := duel.arena_size
	var delta := ((ship.pos+span*0.5)/span).floor()*span
	if delta==Vector2.ZERO: return
	if travel:
		crossings += 1
		if manual and not demo:
			# A fast or sideways crossing can skip the approach sample.
			for axis in 2:
				if delta[axis]!=0: transit[axis] = signf(delta[axis])
			_lock_heading(get_viewport().get_mouse_position())
		if duel_mode: duel.style.wrap(ship.pos,delta)
		if fx: fx.wrap(ship.pos-delta)
	ship.pos -= delta
	previous_pos -= delta
	wake.rebase(delta)

func restart() -> void:
	slow_frames = 0
	hit_confirm = 0
	fx = null
	details.clear()
	var enabled := duel.enabled
	sector = Sector.new() if stage_id else null
	duel = sector if sector else Duel.new()
	fleet_art.queue_redraw()
	danger_art.queue_redraw()
	duel.trail_blocked.connect(trail.on_block)
	duel.style.effect.connect(_trick)
	last_cursor = Vector2.INF
	transit = Vector2.ZERO
	aim_anchor = Vector2.INF
	approach_side = Vector2.ZERO
	duel.enabled = enabled
	waiting = duel_mode and not manual
	effects.visible = duel_mode
	incoming.visible = duel_mode
	incoming.duel = duel
	feedback.clear()
	hull.clear_flash()
	effects.heat.fill(0)
	hull.show()
	rings.show()
	wake.show()
	if duel_mode: course = false
	ship = Model.new()
	ship.tune = presets[profile]
	duel.dummy = training
	var sortie := campaign
	if training or (sortie and sector):
		if sortie and sector:
			if not sortie.endless: sortie.reset_battle()
			duel.equip(sortie.p)
			fx = ModuleFX.new(self, sortie)
			duel.mods = fx
		else: duel.equip(loadout.snapshot())
		ship.equip(duel.pacts)
		if training:
			ship.tune = ship.tune.duplicate()
			ship.tune.recoil = false
			ship.tune.hitstop = false
	ship.pos = Vector2(-720,200) if course else Vector2.ZERO
	if duel_mode: ship.pos = Vector2(-300,0)
	if lesson==2: ship.pos = Vector2(-360,0)
	if lesson==3: ship.pos = Vector2(-640,-40)
	if menu: ship.pos = Vector2(480,0)
	tick = 0
	gate = 0
	crossings = 0
	hit = 0
	hits = 0
	moored = 0
	mark_time = 0
	origin = Vector2.ZERO
	target = duel.sentry if duel_mode else Vector2(-250,-300)
	if lesson==2: target = Vector2(330,0)
	aligned = true
	confirm = 0
	trail.clear()
	pending = Vector2.ZERO
	pip = false
	bullets.clear()
	speeds.clear()
	ages.clear()
	rounds.clear()
	shot_values.clear()
	wake.clear()
	wake.repeat_size = Vector2.ZERO
	if fixed: _frame_arena()
	if sector:
		if sortie:
			sector.ledger = sortie.ledger
			sector.fleet_rng = sortie.fleet_rng
			if sortie.endless: restore_endless(sortie.transition)
		if flow and campaign and campaign.run_id!="": sector.encountered.connect(flow.session.archive.discover)
		sector.setup(current_plan)
		if campaign and not campaign.endless and sector.ledger.audit:
			sector.audit = sector.ledger.audit
			sector.audit.launch(campaign)
	set_halt(false)
	if not waiting: _sync(true)

func restore_endless(state: Dictionary) -> void:
	# Preserve actual resources at the victory, not a free rest heal. Heat
	# stays at the same fraction if a new coolant threshold was equipped.
	duel.armor = minf(duel.pacts.armor,state.armor)
	duel.shield = minf(duel.pacts.shield,state.shield)
	ship.fuel = minf(duel.pacts.fuel,state.fuel)
	ship.energy = state.energy*duel.pacts.heat
	ship.locked = state.locked or (ship.energy<=0 and not ship.pacts.active(Pacts.HEAT))
	ship.quiet = state.quiet
	ship.heat_elapsed = state.heat_elapsed
	ship.heat_idle = state.heat_idle
	ship.fire_cd = state.fire_cd
	ship.boost_cd = state.boost_cd
	ship.fuel_delay = state.fuel_delay
	ship.fuel_debt = state.fuel_debt
	if fx and state.has("effects"): fx.resume_effects(state.effects)
	duel.charge = state.charge
	duel.pulse = state.pulse
	duel.pulse_duration = state.duration
	duel.base_ticks = state.base_ticks
	duel.bridge_ticks = state.bridge_ticks
	duel.borrowed_ticks = state.borrowed
	duel.sustaining_time = state.sustaining
	duel.safe_ticks = state.safe
	duel.draw_ticks = state.draw
	if state.has("motion"):
		Run.Fields.restore(ship,state.motion,Run.MOTION)
		Run.Fields.restore(duel.style,state.style,Run.STYLE)
		duel.protected_ticks = state.protection
		if fx and state.has("mods"):
			Run.Fields.restore(fx,state.mods,Run.EFFECTS)
			Run.Fields.restore(fx.flight,state.flight,Run.TRIGGERS)
			Run.Fields.restore(fx.guns,state.guns,fx.guns.SAVE)
			Run.Fields.restore(fx.heat,state.heat,fx.heat.SAVE)
			Run.Fields.restore(fx.hull,state.hull,fx.hull.SAVE)
			tick = fx.now

func set_halt(value: bool) -> void:
	if duel_mode and duel.finished: return
	halted = value
	if value and fx:
		fx.live_fire = false
		fx.etch.stop_fire()
		fx.heat.stop_fire()
	threat_layer.layer = 0 if halted else 2
	if manual: Input.set_default_cursor_shape(Input.CURSOR_ARROW if halted else Input.CURSOR_CROSS)
	tap = false
	fire_buffer = 0
	pulse_buffer = 0
	last_cursor = Vector2.INF
	if value:
		if fx: fx.live_fire = false
		_display(1.0)
		if not demo:
			ship.cancel_input()
			duel.style.waiting_dir = Vector2.ZERO
		feedback.reset_motion()
		camera.motion(Vector2.ZERO,0,0)
		_sky()
	block_click = Input.is_action_pressed("fire")
	pending = Vector2.ZERO
	activate = false
	if flow: flow.queue_redraw()
	audio.silence()
	if waiting and not value: _sync(true)
	hull.set_process(not value)
	rings.set_process(not value)
	instruments.queue_redraw()

func _exit_tree() -> void:
	if flow: flow.session.archive.flush()
	if manual: Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_lost_focus()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and not exiting and is_inside_tree() and get_tree().current_scene==self:
		exiting = true
		if flow: flow.session.before_exit()
		set_process_input(false)
		set_process(false)
		set_physics_process(false)
		await audio.shutdown()
		get_tree().quit()

func _lost_focus() -> void:
	if is_node_ready() and manual and not halted and not menu and not flow.complete:
		flow.selected = 0
		flow.option_focus = -1
		set_halt(true)

func _hold_course(cursor: Vector2, side := Vector2.ZERO) -> void:
	approach_side = side
	aim_anchor = cursor
	seam_aim = ship.aim
	last_cursor = cursor

# A fixed cursor at the exit is a direction command. Near the seam the
# relative bearing becomes ill-conditioned, even with a sizeable lateral miss.
func _exit_side(pointer: Vector2) -> Vector2:
	var half := duel.arena_size*0.5
	var ahead := pointer-ship.pos
	var reach := clampf(ship.vel.length()*0.45,320.0,520.0)
	if ahead.length_squared()>reach*reach or absf(ahead.cross(ship.aim))>145: return Vector2.ZERO
	for axis in 2:
		var sign_out := signf(pointer[axis])
		if half[axis]-absf(pointer[axis])>minf(84,half[axis]*0.1): continue
		if ship.vel[axis]*sign_out<40 or ship.aim[axis]*sign_out<0.3: continue
		if ship.pos[axis]*sign_out<=0: continue
		return Vector2(sign_out,0) if axis==0 else Vector2(0,sign_out)
	return Vector2.ZERO

func _lock_heading(cursor: Vector2) -> void:
	_hold_course(cursor)
	# Capture the drawn nose, not a mouse target that the yaw motor is
	# still tracking. Do not let residual yaw steer the emerging half.
	seam_aim = ship.heading
	ship.yaw = 0.0

# With drag alone, the axial travel left is strictly less than speed /
# linear drag. A tangential glide that cannot reach the seam (or finish
# emerging) must not trap steering until all lateral speed is gone.
func _can_cross(axis: int, side: float, remaining: float) -> bool:
	var speed := ship.vel[axis]*side
	return speed>0 and (ship.thrust[axis]*side>0 or speed>remaining*float(ship.tune.linear))

func _in_transit(cursor: Vector2) -> bool:
	if not fixed or duel.mirror:
		transit = Vector2.ZERO
		return false
	var half := duel.arena_size*0.5
	for axis in 2:
		var side := signf(ship.pos[axis])
		var gap := half[axis]-absf(ship.pos[axis])
		var projection := ship.heading[axis]*side
		if transit[axis]!=0:
			var entered := side!=transit[axis]
			# Clipping a corner may overlap two independent seams. Release
			# each on emergence, stopping or reversal, even after a bounce.
			var limit := NOSE if entered else NOSE*0.5
			var remaining := limit-gap if entered else gap
			if gap>=limit or not _can_cross(axis,transit[axis],remaining): transit[axis] = 0
		if transit[axis]==0 and projection>0 and gap<=NOSE*0.5*projection and _can_cross(axis,side,gap):
			transit[axis] = side
	if transit==Vector2.ZERO: return false
	_lock_heading(cursor)
	return true

func _mouse_aim(cursor: Vector2) -> Vector2:
	var exiting := transit!=Vector2.ZERO
	if _in_transit(cursor): return seam_aim
	if exiting:
		# Resume on the current sample. Mouse travel during the crossing
		# is not an intentional powered turn and must not award drift.
		aim_anchor = Vector2.INF
		last_cursor = cursor
	var retained := aim_anchor!=Vector2.INF
	if retained:
		var approaching := approach_side==Vector2.ZERO or ship.vel.dot(approach_side)>0
		if fixed and not duel.mirror and approaching and cursor.distance_squared_to(aim_anchor)<100:
			return seam_aim
		aim_anchor = Vector2.INF
		approach_side = Vector2.ZERO
	var pointer := camera.center+(cursor-get_viewport_rect().size*0.5)/camera.current_zoom
	var dir := pointer-ship.pos
	if not exiting and not retained and fixed and not duel.mirror and cursor.distance_squared_to(last_cursor)<=4:
		var side := _exit_side(pointer)
		if side!=Vector2.ZERO:
			_hold_course(cursor,side)
			return seam_aim
	# The ship can overtake a stationary pointer just before reaching a seam.
	if not exiting and not retained and fixed and not duel.mirror and dir.length_squared()<42*42 and ship.vel.length_squared()>22500:
		_hold_course(cursor)
		return seam_aim
	return dir.normalized() if dir.length_squared()>0.001 else ship.aim

func _look() -> Vector2:
	# The camera's cosmetic offset is never part of the aiming transform.
	return _mouse_aim(get_viewport().get_mouse_position())

func set_steady(value: bool) -> void:
	steady = value
	if steady: flow.gate.finish()
	(incoming.material as ShaderMaterial).set_shader_parameter("steady",steady)
	for settings in presets:
		settings.kick = not steady
		settings.hitstop = not steady
	ship.tune.kick = not steady
	ship.tune.hitstop = not steady and not training
	slow_frames = 0
	feedback.reset_motion()
	camera.motion(Vector2.ZERO,0,0)
	flow.hero.set_process(menu and not steady)
	flow.dock.ship.set_process(flow.dock.visible and not steady)
	instruments.queue_redraw()

func preview_mix(prefs: Preferences) -> void:
	if audio.muted!=prefs.muted:
		audio.muted = prefs.muted
		audio.silence()
	if audio.music_enabled==prefs.music_off: audio.toggle_music()
	audio.set_levels(prefs.levels)

func apply_preferences(prefs: Preferences,initial := false) -> void:
	var resize := initial or prefs.fullscreen!=preferences.fullscreen or prefs.resolution!=preferences.resolution
	preferences = prefs
	L.english = prefs.english
	flow.book.last_view = -1
	prefs.apply_controls()
	preview_mix(prefs)
	if steady!=prefs.steady: set_steady(prefs.steady)
	if get_tree().current_scene==self:
		get_window().title = "Aegis Grid  ·  Demo" if prefs.english else "星轨协议 · 试玩版"
		if resize: prefs.apply_window(get_window())
	flow.queue_redraw()
	instruments.queue_redraw()
	queue_redraw()

func toggle_sound() -> void:
	audio.muted = not audio.muted
	audio.silence()
	instruments.queue_redraw()

func _input(event: InputEvent) -> void:
	if not manual: return
	if flow.settings.visible:
		flow.settings.handle(event)
		return
	if event is InputEventKey:
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
		if event.pressed and not event.echo:
			if preferences.matches("music",event):
				audio.toggle_music()
				preferences.music_off = not audio.music_enabled
				preferences.save()
				return
			if preferences.matches("mute",event):
				toggle_sound()
				preferences.muted = audio.muted
				preferences.save()
				return
	if preferences.matches("fire",event) and not event.is_pressed(): block_click = false
	if flow.handle(event): return
	if halted or duel.finished or not event.is_pressed() or event.is_echo(): return
	if preferences.matches("fire",event) and not block_click:
		waiting = false
		tap = true
		if not ship.locked and ship.fire_cd<=5: fire_buffer = 5
	elif preferences.matches("dash",event):
		waiting = false
		pending = _look()
	elif preferences.matches("overdrive",event) and (duel_mode or lesson==2):
		if waiting: waiting = false
		else:
			activate = true
			if duel.pulse==0 and duel.charge>=95: pulse_buffer = 12

func select_preset(which: int) -> void:
	profile = which
	ship.tune = presets[which]
	instruments.queue_redraw()

func _drive() -> Vector2:
	return Vector2.UP*Input.get_action_strength("move_up")

func music_cue() -> int:
	if flow.desk.visible or flow.dock.visible or training: return Music.Cue.DOCK
	if flow.book.visible and flow.book.guide: return Music.Cue.DOCK
	if menu: return Music.Cue.TITLE
	if lesson>0 and ((demo and lesson<4) or flow.complete): return Music.Cue.DOCK
	if sector:
		if sector.voyage and sector.voyage.endless and not sector.boss: return Music.Cue.GUARD
		return Music.battle(stage_id,sector.waves[sector.wave])
	return Music.Cue.VECTOR

func _process(delta: float) -> void:
	if manual:
		var quiet := (halted and not flow.desk.visible) or duel.finished
		audio.music.grade = duel.style.rank
		audio.music.intensity = (sector.phase-1.0)/sector.boss.thresholds.size() if sector and sector.boss else 0.0
		audio.score(music_cue(),delta,duel.pulse>0 and not quiet,quiet)
	if halted: return
	if manual and tick>0 and not waiting and not duel.finished and fraction<1.0:
		var blend := Engine.get_physics_interpolation_fraction()
		if demo:
			blend = ((flow.frame%flow.demo_stride)+blend)/flow.demo_stride
		# Snap once to the resolved impact during hitstop. Never rewind on its last frame.
		_display(1.0 if feedback.stopped() else maxf(fraction,blend))
	var ending := feedback.finish_delay>0
	var displacement := feedback.advance_fx(delta,hull.position)
	if ending and feedback.finish_delay<=0:
		if campaign and campaign.endless and duel.finished and duel.armor>0 and not campaign.burden.choices.is_empty():
			flow.show_ordeal(campaign)
			return
		instruments.queue_redraw()
	if demo and lesson==3:
		# The lesson ends near the north seam. Frame it below the heading,
		# keeping all world positions and collision geometry untouched.
		camera.motion(Vector2(0,-92),0,0)
	elif fixed and manual and duel_mode and not menu and not steady:
		camera.motion(displacement.limit_length(5),0,-0.026*duel.style.speed_fx+feedback.bump*0.4)
	elif ship.tune.kick and manual and not fixed:
		camera.motion(displacement,feedback.roll,feedback.bump)
	else:
		camera.motion(Vector2.ZERO,0,0)
	_sky()

func _sky() -> void:
	if menu and flow:
		if field.material != horizon: field.material = horizon
		horizon.set_shader_parameter("canvas_size",get_viewport_rect().size)
		horizon.set_shader_parameter("clock",flow.clock)
		return
	if field.material != sky: field.material = sky
	sky.set_shader_parameter("sector_id",float(stage_id))
	var sky_time := 0.0 if steady else tick/60.0
	sky.set_shader_parameter("travel_time",sky_time)
	var scene := Vector4.ZERO
	if sector and sector.boss:
		var b := sector.boss
		var phase_blend := b.phase-1.0-b.transition/68.0
		# Bosses rotate between waves and in endless mode. Reserve zero for
		# ordinary fleets. The wave still determines scale and the star field.
		var theatre := Sector.Stats.BOSSES.find(b.core.k)+1
		scene = Vector4(theatre,phase_blend/b.thresholds.size(),sky_time,smoothstep(0.0,1.0,1-sector.intro/72.0))
	sky.set_shader_parameter("encounter",scene)
	sky.set_shader_parameter("shift",camera.position+camera.offset)
	sky.set_shader_parameter("origin",origin)
	sky.set_shader_parameter("extent",get_viewport_rect().size/camera.zoom)
	sky.set_shader_parameter("roll",camera.rotation)
	sky.set_shader_parameter("pilot",hull.position)
	sky.set_shader_parameter("wrapped",fixed and not duel.mirror)
	sky.set_shader_parameter("drift",ship.vel)
	sky.set_shader_parameter("wave_a",Vector4.ZERO if steady else feedback.waves[0])
	sky.set_shader_parameter("wave_b",Vector4.ZERO if steady else feedback.waves[1])
	sky.set_shader_parameter("impact",feedback.contrast*(0.25 if steady else 1.0))
	var critical := duel_mode and duel.armor<35 and not duel.finished
	var alarm := (0.32 if steady else 0.42+0.25*sin(tick*0.13)) if critical else 0.0
	var hurt := 0.0
	if duel_mode and duel.hit_fx>0 and not duel.finished:
		hurt = smoothstep(0,17,duel.hit_fx)*(-1.0 if duel.armor_struck else 1.0)
		if steady: hurt *= 0.44
	var burn := 0.0
	if duel_mode and not duel.finished and ship.pacts.active(Pacts.HEAT):
		var heat := ship.heat/ship.pacts.heat
		if ship.locked: burn = 0.85*heat
		elif heat>=0.75: burn = 0.25+0.75*smoothstep(0.75,1,heat)
		burn *= 0.62 if steady else 0.89+0.11*cos(tick*0.067)
	sky.set_shader_parameter("status",Vector3(hurt,feedback.surge,alarm))
	sky.set_shader_parameter("reactor",burn)
	hull.skin.set_shader_parameter("alarm",alarm)

func _physics_process(_dt: float) -> void:
	if halted or not manual or menu or waiting or duel.finished or feedback.stopped() or flow.complete: return
	if slow_frames>0:
		slow_frames -= 1
		if slow_frames%2: return
	if demo:
		flow.play_frame()
		return
	if lesson>=4 and tick==0 and _drive()==Vector2.ZERO and pending==Vector2.ZERO: return
	if lesson>=4 and flow.slow_lesson:
		flow.half_step = not flow.half_step
		if flow.half_step: return
	var firing := tap or fire_buffer>0 or (not block_click and Input.is_action_pressed("fire"))
	if pulse_buffer>0 and not ship.locked and duel.charge==100 and duel.pulse==0: activate = true
	advance(_drive(),_look(),firing and (lesson in [0,2] or flow.victory_hold>0),pending,Input.is_action_pressed("dash"))
	fire_buffer = 0 if ship.shot or ship.locked else maxi(0,fire_buffer-1)
	pulse_buffer = 0 if duel.pulse>0 else maxi(0,pulse_buffer-1)
	if lesson>0: flow.check_goal()
	tap = false
	pending = Vector2.ZERO
	activate = false

func _trick(kind: String, at: Vector2, axis: Vector2) -> void:
	feedback.accent = sector.boss.color if sector and sector.boss else AMBER
	if kind in ["slam","dash_hit"]:
		# Style events originate at the pilot. Put the pressure front on
		# the shield contact instead of flashing over the player's core.
		at = sector.ram_unit.p-axis*sector.ram_unit.radius if sector and sector.ram_unit else at+axis*Duel.HIT_RADIUS
	feedback.receive(kind,at,axis,tick,ship.tune,false)
	if kind in ["collapse","sever","stagger"] and sector and sector.boss: feedback.last_pose(sector.boss,steady)
	audio.trick(kind,duel.style.chain)

func _present(kind: String, origin: Vector2, axis: Vector2, rapid := false) -> void:
	if kind=="pulse" and lesson==0 and not training and not steady: slow_frames = 12
	audio.cue(kind,ship.energy*100/ship.pacts.heat,rapid)
	feedback.receive(kind,origin,axis,tick,ship.tune,rapid,duel.armor_struck)
	if kind=="win" and sector and sector.boss:
		feedback.finish_delay = feedback.COLLAPSE_TIME
	elif kind=="loss" or (kind=="win" and not sector):
		feedback.shatter(duel,ship.heading.angle()+PI/2)

func _rebase() -> void:
	if maxf(absf(ship.pos.x),absf(ship.pos.y))<Model.SECTOR: return
	var delta := ship.pos.snapped(Vector2.ONE*Model.SECTOR)
	origin += delta
	ship.pos -= delta
	camera.rebase(delta)
	wake.rebase(delta)
	trail.rebase(delta)
	duel.rebase(delta)
	target -= delta
	for i in bullets.size(): bullets[i] -= delta
	for event in feedback.events: event.origin -= delta
	for alert in audio.alerts: alert.global_position -= delta

func emit_shot(at: Vector2, velocity: Vector2, kind: int, amount: float) -> void:
	bullets.append(at)
	speeds.append(velocity)
	ages.append(130 if sector else 60)
	rounds.append(kind)
	shot_values.append(amount)

func star_pair(value: float,depth: int) -> void:
	for side: int in [-1,1]:
		var muzzle := ship.pos-ship.gun*13+ship.gun.orthogonal()*side*(17+depth*3)
		details.append({})
		emit_shot(muzzle,ship.gun*1920,Round.STAR,value)
	audio.notify("ping",1.22+depth*0.06)

func advance(drive: Vector2, look: Vector2, fire: bool, push: Vector2, held := false) -> void:
	if halted or duel.finished: return
	if demo and flow:
		flow.panel.sample(flow.frame,drive,look,fire,push,held,activate)
	if not fixed: _rebase()
	tick += 1
	hit_confirm = maxi(0,hit_confirm-1)
	var pre := ship.pos
	previous_pos = pre
	previous_heading = ship.heading
	previous_target = target
	var reversing := ship.reversing
	var drift_before := ship.drift_count
	var was_locked := ship.locked
	_begin_tick()
	var cursor_turn := _cursor_turn()
	if duel_mode:
		push = duel.style.begin(ship,push,duel.shield>0 and duel.pacts.active(Pacts.RAM))
	var hot := ship.pacts.active(Pacts.HEAT) and ship.energy<=ship.pacts.heat*0.25
	ship.step(drive,look,fire,push,held,duel.pulse>0,cursor_turn,duel_mode and duel.style.redirected)
	var shield_before_fire := duel.shield
	_apply_flight(pre,fire,reversing,drift_before)
	if fx: fx.firing_clock(fire,hot)
	if ship.shot: _fire_salvo(pre,shield_before_fire>0,hot)
	if fx: fx.check_peak()
	if ship.locked and not was_locked:
		audio.cue("hot")
	elif not ship.locked and was_locked and duel.pulse==0:
		audio.cue("reset")
	_advance_rounds(_move_target())
	if duel_mode:
		_resolve_combat(pre)
		_present_combat_cues()
		if duel.finished: _finish_combat()
	elif lesson in [2,3]:
		for cue in duel.cues:
			if cue in ["ready","pulse"]: _present(cue,ship.pos,ship.gun)
			else: audio.cue(cue)
	if course and gate<GATES.size() and (lesson!=1 or crossings>0):
		_update_gate(pre,drive)
	if lesson>0 and not duel_mode: _wrap_player(true)
	hull.overdrive = duel.pulse>0
	hull.pose(ship)
	wake.record(ship,hull.scale,duel.pulse>0,hull.bank)
	_sync(false)

func _begin_tick() -> void:
	var full_charge := duel.charge==100
	var sustaining := duel.sustaining_time or (duel.pulse==1 and duel.pacts.advanced(Pacts.TIME))
	var old_shield := duel.shield
	if fx: fx.now = tick
	if duel_mode:
		var half := Vector2.ZERO if fixed else get_viewport_rect().size*0.5/camera.current_zoom
		duel.begin(ship,0 if demo else tick,activate,camera.center,half)
		audio.boss = sector.boss.core.k if sector and sector.boss else ""
		if fx:
			fx.flight.begin()
			if sustaining and duel.sustaining_time: fx.paid(minf(old_shield,Pacts.TIME_DRAIN/60),false)
			fx.pulse(full_charge)
			fx.recovery()
		audio.source_pos = duel.sentry
		effects.cool()
	elif lesson in [2,3]:
		duel.begin(ship,0,activate)

func _cursor_turn() -> float:
	var cursor_turn := INF
	if manual and not demo:
		var cursor := get_viewport().get_mouse_position()
		var origin_px := get_viewport_rect().size*0.5+(ship.pos-camera.center)*camera.current_zoom
		cursor_turn = 0.0 if aim_anchor!=Vector2.INF or last_cursor==Vector2.INF else (last_cursor-origin_px).angle_to(cursor-origin_px)
		last_cursor = cursor
	return cursor_turn

func _apply_flight(pre: Vector2, fire: bool, reversing: bool, drift_before: int) -> void:
	var prior := duel.shield
	var cannon_cost := duel.fire_cost(ship)
	if sector and sector.audit and ship.spent>0: sector.audit.heat(prior,ship.spent)
	if fx:
		fx.paid(prior-duel.shield-cannon_cost,false)
		fx.paid(cannon_cost,true)
	if duel_mode and duel.style.redirected and ship.boosted:
		if fx: fx.flight.redirect()
		audio.trick("sling",duel.style.chain)
	if duel_mode: duel.style.move(ship,ship.drift_count>drift_before)
	if fx:
		if ship.drift_count>drift_before: fx.drift(trail.live())
		fx.guns.surcharge()
	trail.advance(ship,duel,tick)
	if ship.drift_count>drift_before:
		if duel_mode or lesson in [2,3]: duel.power(Duel.DRIFT_CHARGE)
		if ship.perfect_turn:
			# In a duel the style event has already sounded the turn.
			if not duel_mode: _trick("turn",ship.pos,ship.vel.normalized())
		else:
			feedback.receive("drift",ship.pos,ship.vel.normalized(),tick,ship.tune,false)
			audio.cue("vent")
	var error := absf(ship.gun.angle_to(ship.aim))
	confirm = maxi(0,confirm-1)
	if error>deg_to_rad(4.0): aligned = false
	elif not aligned and error<deg_to_rad(0.8):
		aligned = true
		confirm = 6
	if ship.boosted:
		if fx: fx.ignite()
		_present("boost",pre,ship.boost_dir)
	elif not reversing and ship.reversing: audio.cue("reverse")
	audio.burn(ship.thrust.length(),minf(1,ship.vel.length()/ship.tune.boost_speed),ship.burst)

func _fire_salvo(pre: Vector2, shielded: bool, hot: bool) -> void:
	hull.servo = ship.heading.angle_to(ship.gun)
	hull.flash_muzzles()
	_present("gun",pre,ship.gun,duel.pulse>0)
	var boost := duel.style.spend() if duel_mode else 1.0
	for i in ship.salvo.size():
		var value := ship.salvo[i]*boost
		# A fast multi-shot can cross the heat threshold inside one frame.
		if i==ship.hot_start and ship.pacts.active(Pacts.HEAT): hot = true
		emit_shot(pre+ship.gun*MUZZLE_OFFSET,ship.shot_velocity,Round.PULSE if duel.pulse>0 else Round.BASIC,value)
		if fx: details.append(fx.fire(pre+ship.gun*MUZZLE_OFFSET,ship.gun,duel.pulse>0,shielded,hot,value))
		var volley := duel.pacts.extra+(fx.drift_rounds() if fx else 0)
		for j in volley+duel.pacts.sparks(hot):
			if fx: details.append({})
			var side := (1.0 if j%2 else -1.0)*(7+floorf(j/2.0)*1.6)
			if j>=volley:
				var lane := j-volley
				side = (-1.0 if lane%2==0 else 1.0)*(18+(lane>>1)*9)
			var scale_ := 0.4 if j<volley else duel.pacts.spark_ratio()
			emit_shot(pre+ship.gun*24+ship.gun.orthogonal()*side,ship.shot_velocity,Round.SIDE if j<volley else Round.SPARK,value*scale_)

func _move_target() -> Vector2:
	if hit>0: hit -= 1
	if mark_time>0: mark_time -= 1
	var old_target := target
	if duel_mode:
		target = duel.sentry
		old_target = duel.old_sentry
		previous_target = old_target
	elif lesson==2: target = Vector2(330,sin(tick*0.024)*145)
	else: target.x = -250 + pingpong(tick*2.0,600.0)-origin.x
	return old_target

func _advance_rounds(old_target: Vector2) -> void:
	var i := 0
	while i<bullets.size():
		var start := bullets[i]
		bullets[i] += speeds[i]*Model.DT
		ages[i] -= 1
		var t := sector.trace(start,bullets[i]) if sector else Duel.contact(start-old_target,bullets[i]-start-(target-old_target),Duel.BODY+3 if duel_mode else 36)
		if (course or duel_mode or lesson==2) and t<=1:
			hit = 8
			var kind := Pacts.Source.SIDE if rounds[i]>=Round.SIDE else Pacts.Source.MAIN
			var contact := start.lerp(bullets[i],t)
			var impact := -speeds[i].normalized()
			var scored := true
			if sector:
				var victim := sector.picked
				var extra := 0.0
				if fx and kind==Pacts.Source.MAIN: extra = details[i].get("moon",0.0)+details[i].get("glass",0.0)+details[i].get("pressure",0.0)
				var success := sector.hit_unit(victim,contact,impact,rounds[i]==Round.PULSE,shot_values[i],kind,rounds[i]==Round.STAR,extra)
				scored = success
				if fx and kind==Pacts.Source.MAIN:
					if success and sector._main(victim): fx.hit(victim,victim.etch.stacks,contact,details[i])
					elif success and (victim.owner or victim.parent): fx.part_hit(victim,victim.etch.stacks,contact,details[i])
					else: fx.miss()
			elif duel_mode: duel.queue_strike(t,contact,impact,rounds[i]==Round.PULSE,shot_values[i],kind)
			else:
				if lesson==2 and rounds[i]!=Round.PULSE: duel.power(Duel.HIT_CHARGE)
				_present("hit",contact,impact,rounds[i]==Round.PULSE)
			if scored and kind==Pacts.Source.MAIN: hits += 1
			if duel_mode and scored and kind==Pacts.Source.MAIN and tick-duel.style.last_attack>=30:
				duel.style.last_attack = tick
				duel.style.add("主炮命中",18)
		elif ages[i]>0 and (not fixed or duel.inside_arena(bullets[i],12)):
			i += 1
			continue
		if fx:
			var info := details[i]
			if info.size():
				if t>1: fx.miss()
				if info.has("path"):
					var end := start.lerp(bullets[i],t) if t<=1 else fx.edge(info.start,info.dir)
					fx.heat.trace(info,end)
			details.remove_at(i)
		bullets.remove_at(i)
		speeds.remove_at(i)
		ages.remove_at(i)
		rounds.remove_at(i)
		shot_values.remove_at(i)

func _resolve_combat(pre: Vector2) -> void:
	# Resolve the real short displacement first. Never sweep the return
	# across the centre of the arena or translate a shot already in flight.
	if fx:
		fx.recovery()
		fx.step()
	if sector: sector.burn(trail)
	else: trail.damage(duel)
	var prior_blocks := trail.blocks
	var previous_plan := sector.voyage if sector else null
	duel.resolve(ship,pre,trail.first_contact)
	if trail.blocks/3.0>=floorf(prior_blocks/3.0)+1 and ship.pacts.active(Pacts.FLAME) and tick-duel.style.last_block>=30:
		ship.refuel(4)
		duel.style.last_block = tick
		duel.style.add("拦截回能",55)
	if lesson>=4 and flow: flow.school.after(self)
	if sector:
		sector.thermal(ship)
		if fx: fx.recovery()
		if sector.thermal_lock and ship.locked: audio.cue("hot")
	if fixed: _wrap_player(true)
	if campaign and flow and sector:
		if campaign.endless and previous_plan!=sector.voyage and not duel.finished:
			current_plan = sector.voyage
			campaign.capture_resources(ship,duel)
			flow.session.depart()
		# An encounter updates the codex, never the running battle snapshot.
		if flow.session.archive.dirty: flow.session.archive.flush()

func _present_combat_cues() -> void:
	var index := 0
	var signal_index := 0
	for cue in duel.cues:
		if sector: audio.source_pos = sector.alerts.get(signal_index,duel.sentry)
		signal_index += 1
		match cue:
			"hit":
				var strike := duel.impacts[index]
				index += 1
				if strike.source==Pacts.Source.MAIN:
					hit_confirm = 7
					last_tone = strike.tone
				effects.scorch(strike.point,duel.aim.angle())
				_present(strike.tone,strike.point,strike.normal,strike.rapid)
			"win": _present(cue,duel.sentry,duel.impacts.back().normal if index>0 else -ship.gun)
			"ready","pulse": _present(cue,ship.pos,ship.gun)
			"armor","break","shield","loss": _present(cue,ship.pos,Vector2.from_angle(duel.hit_angle))
			_: audio.cue(cue)

func _finish_combat() -> void:
	if sector and sector.audit:
		sector.audit.finish(sector,"lost" if duel.armor<=0 else "cleared")
		sector.audit = null
	threat_layer.layer = 0
	if campaign and flow and sector: flow.session.finish(campaign,duel,ship)
	if duel.armor<=0:
		hull.hide()
		rings.hide()
		wake.hide()
	audio.stop_engines()
	hull.set_process(false)
	rings.set_process(false)

func _update_gate(pre: Vector2, drive: Vector2) -> void:
	var point: Vector2 = GATES[gate]-origin
	var through := point.distance_to(Geometry2D.get_closest_point_to_segment(point,pre,ship.pos))<75
	if gate==3:
		if lesson==1 and point.distance_to(ship.pos)<105 and drive==Vector2.ZERO and ship.burst==0:
			ship.vel = ship.vel.move_toward(Vector2.ZERO,48.0)
		moored = moored+1 if point.distance_to(ship.pos)<105 and ship.vel.length()<35 else 0
		through = moored>=30
	if through:
		gate += 1
		mark_time = 30
		audio.cue("dock" if gate==4 else "gate")

func _sync(reset: bool) -> void:
	if reset:
		previous_pos = ship.pos
		previous_heading = ship.heading
		previous_target = target
	rings.read_ship(ship,duel.shield,tick,steady)
	hull.integrity(duel.shield,rings.heat_ratio,ship.locked,tick,steady)
	var viewport_size := get_viewport_rect().size
	var pointer := get_viewport().get_mouse_position() if manual else viewport_size*0.5
	if flow: flow.queue_redraw()
	if not fixed: camera.follow(ship,pointer,reset,waiting)
	var separation := absf(ship.vel.angle_to(ship.heading))
	pip = ship.vel.length()>(60 if pip else 80) and separation>deg_to_rad(10 if pip else 15)
	if duel_mode: incoming.sync(camera.center,viewport_size/camera.current_zoom)
	fraction = 0.0
	if reset or not manual or duel.finished:
		_display(1.0)
	if reset: _sky()
	instruments.queue_redraw()
	queue_redraw()

# The simulation owns positions. Render interpolation never writes back to aim,
# collisions or the wake's fixed-step history.
func _display(weight: float) -> void:
	fraction = weight
	camera.display(weight)
	hull.position = previous_pos.lerp(ship.pos,weight)
	hull.rotation = lerp_angle(previous_heading.angle(),ship.heading.angle(),weight)+PI/2
	rings.position = hull.position
	_display_edges()
	wake.display(hull.position,Vector2.from_angle(hull.rotation-PI/2))
	discharge.visible = fx!=null and not menu
	if discharge.visible: discharge.queue_redraw()
	ordnance.queue_redraw()
	if duel_mode:
		incoming.display(weight)
		effects.queue_redraw()
		if sector:
			fleet_art.queue_redraw()
			danger_art.queue_redraw()
	elif course or lesson==2:
		queue_redraw()

func _display_edges() -> void:
	copies.clear()
	if fixed and hull.visible and not duel.mirror:
		var span := duel.arena_size
		var offset := Vector2.ZERO
		for axis in 2:
			var coord := hull.position[axis]
			if absf(coord)+156>=span[axis]*0.5: offset[axis] = -signf(coord)*span[axis]
		if offset.x!=0: copies.append(Vector2(offset.x,0))
		if offset.y!=0: copies.append(Vector2(0,offset.y))
		if offset.x!=0 and offset.y!=0: copies.append(offset)
	for i in edge_hulls.size():
		var part := edge_hulls[i]
		var gauges := edge_rings[i]
		part.visible = i<copies.size()
		gauges.visible = part.visible
		if not part.visible: continue
		part.transform = hull.transform
		part.position += copies[i]
		part.servo = hull.servo
		part.sweep = hull.sweep
		part.glow = hull.glow
		part.bare = hull.bare
		part.jammed = hull.jammed
		part.vents = hull.vents
		part.overdrive = hull.overdrive
		part._flash = hull._flash
		part.queue_redraw()
		gauges.position = part.position
		gauges.mirror(rings)

func _draw() -> void:
	var extent := get_viewport_rect().size/camera.zoom
	var visible_rect := Rect2(camera.position-extent/2,extent).grow(60)
	# Foreground dust stretches only in the velocity direction at the periphery.
	var fast := 0.0 if fixed else smoothstep(500.0,1480.0,ship.vel.length())
	var dust := PackedVector2Array()
	var half := Vector2(2600,2100)
	var anchor := camera.position+origin
	for dot_pos in stars:
		var star := camera.position+(dot_pos-anchor+half).posmodv(half*2.0)-half
		if not visible_rect.has_point(star): continue
		var r := (star-camera.position)/extent
		var trail := 0.004+fast*smoothstep(0.045,0.29,r.length_squared())*0.055
		dust.append(star)
		dust.append(star+Vector2(1,0.45) if fixed else star-ship.vel*trail+Vector2(1,0.45))
	if not dust.is_empty(): draw_multiline(dust,Color(0.45,0.74,1,0.21+0.11*fast),1.7,true)
	if course: _course()
	if lesson==2 or (course and lesson==0): _target()

func _draw_discharge() -> void:
	if fx: fx.draw_discharge(discharge)

func _draw_ordnance() -> void:
	if fx: fx.draw(ordnance)
	weapons.c = ordnance
	var tint := weapons.shot_color(duel.pacts)
	for i in bullets.size():
		var axis := speeds[i].normalized()
		var p := bullets[i]-speeds[i]*(Model.DT*(1.0-fraction))
		match rounds[i]:
			Round.SPARK: weapons.spark_round(p,axis)
			Round.STAR: weapons.star_round(p,axis)
			Round.SIDE: weapons.bolt(p,axis,tint,0.52)
			Round.PULSE: weapons.pulse(p,axis)
			_: weapons.bolt(p,axis,tint,1.0)
		if fx and rounds[i]<Round.SIDE and details[i].has("start"):
			weapons.casing(p,axis,details[i],duel.pacts.prism>1.0,fx.r.has(106),duel.shield<duel.pacts.shield and fx.flight.eligible(106))
	weapons.flush()
	if duel.armor<=0 or menu: return
	# Hollow velocity chevron and a separate true firing axis.
	if pip:
		var axis := ship.vel.normalized()
		var tip := hull.position+axis*(85+12*minf(1,ship.vel.length()/ship.tune.boost_speed))
		var wing := axis.orthogonal()*5.0
		var tail := tip-axis*9.0
		ordnance.draw_polyline(PackedVector2Array([tail+wing,tip,tail-wing]),Color("78ffc3"),2.1,true)
	var muzzle := hull.position+ship.gun*85
	var distance := 113.0
	if manual and not demo:
		var cursor := get_viewport().get_mouse_position()-get_viewport_rect().size*0.5
		distance = maxf(distance,(cursor/camera.base_zoom+camera.position-hull.position).length())
	var center := hull.position+ship.gun*distance
	var sight := Color("a8f5ff") if not ship.locked else Color("ff996e")
	var flash := confirm/6.0 if not ship.locked else 0.0
	var radius := (8.0+4.0*flash)/camera.base_zoom.x
	ordnance.draw_line(muzzle,muzzle+ship.gun*18,Color(sight,0.65),1.4,true)
	ordnance.draw_arc(center,radius,0,TAU,28,Color("031422",0.76),4,true)
	ordnance.draw_arc(center,radius,0,TAU,28,sight.lerp(Color.WHITE,flash),1.6+flash,true)
	if not aligned or distance<=113: ordnance.draw_circle(center,1.6,sight)
	if sector and not demo and manual and not duel.finished:
		_targeting(center,radius)

# Aim guide only. Trace the visible line up to the first hull, without
# mutating Sector.picked. Actual awards use the round's own launch point.
func sight_distance(origin_at: Vector2, end: Vector2) -> float:
	var length_ := origin_at.distance_to(end)
	var first := 1.0
	for u in sector.units:
		if u.hp<=0 or not u.vulnerable: continue
		first = minf(first,Duel.contact(origin_at-u.at(fraction),end-origin_at,u.radius+3))
	return first*length_

func _range_sight(center: Vector2, radius: float, px: float) -> void:
	if sector.intro or not fx: return
	var confirmed := tick<fx.flight.ranged_until
	if not confirmed and not fx.flight.range_hint(): return
	var origin_at := hull.position+ship.gun*MUZZLE_OFFSET
	var limit := ModuleFX.Triggers.LONG_RANGE
	var ready := sight_distance(origin_at,center)>=limit
	var edge := origin_at+ship.gun*limit
	var ink := Color("93ffd0") if ready else Color("91b7d6")
	if confirmed: ink = Color("fff3ad")
	var axis := ship.gun.angle()
	for sign_: int in [-1,1]:
		var v := ship.gun.orthogonal()*sign_
		# Two small ticks indicate the actual reach along the gun axis.
		var tip := edge+v*8*px
		var wing := edge+v*16*px-ship.gun*4*px
		ordnance.draw_line(wing,tip,Color("031422",0.66),4*px,true)
		ordnance.draw_line(wing,tip,Color(ink,0.88 if ready else 0.52),2*px,true)
		if ready or confirmed:
			var a := axis+sign_*PI/2
			ordnance.draw_arc(center,radius+(6 if confirmed else 4)*px,a-0.61,a+0.61,10,ink,2*px,true)

func _targeting(center: Vector2, r: float) -> void:
	var px := 1.0/camera.base_zoom.x
	_range_sight(center,r,px)
	if hit_confirm>0:
		var tint := Color("97a6c8") if last_tone=="blocked" else (AMBER if last_tone=="weak" else AQUA)
		for i in 4:
			var v := Vector2.from_angle(PI/4+i*PI/2)
			var from := center+v*(r+px*(2+hit_confirm*0.69))
			ordnance.draw_line(from,from+v*8*px,Color(tint,hit_confirm/7.0),2.2*px,true)
	# A hollow lead cue, never an auto-aim. Use the actual speed inheritance
	# and the nearest moving hull to the cursor. Hide it across teleports.
	var best := 164.0*px
	var lead := Vector2.INF
	for u in sector.units:
		if u.hp<=0 or not sector._main(u) or sector.intro: continue
		var gap := center.distance_to(u.p)-u.radius
		if gap>best: continue
		var velocity := (u.p-u.prev)*60
		if velocity.length_squared()<130*130 or velocity.length_squared()>2100*2100: continue
		var speed := Model.MUZZLE_SPEED+Model.INHERIT*maxf(0,ship.vel.dot(ship.gun))
		var future := u.p
		for i in 3: future = u.p+velocity*clampf((ship.pos.distance_to(future)-u.radius-MUZZLE_OFFSET)/speed,0,0.72)
		if u.p.distance_to(future)<u.radius*0.69 or not duel.inside_arena(future,0): continue
		best = gap
		lead = future
	if lead==Vector2.INF: return
	for side: int in [-1,1]:
		var a := PI*0.5*side
		ordnance.draw_arc(lead,9.0*px,a-0.86,a+0.86,10,Color(AQUA,0.88),2.0*px,true)
	ordnance.draw_circle(lead,2.0*px,AQUA)

func _course() -> void:
	for i in 3:
		var p: Vector2 = GATES[i]-origin
		var next := i==gate and (lesson!=1 or crossings>0)
		var c := (AQUA if next else (Color(AQUA,0.28) if i<gate else Color(BLUE,0.53)))
		draw_circle(p,75,Color(c,0.05*c.a))
		draw_arc(p,75,0,TAU,80,Color(c,0.38*c.a),1.5,true)
		for j in 3:
			var a := j*TAU/3+tick*0.009
			draw_arc(p,75,a,a+0.72,22,c,3.5,true)
			draw_arc(p,83,a,a+0.15,8,c,1.8,true)
		if next:
			for k in 4:
				var arrow := Vector2.from_angle(k*PI/2)
				var n := arrow.orthogonal()*9
				draw_polyline(PackedVector2Array([p+arrow*101+n,p+arrow*89,p+arrow*101-n]),Color("bafff0"),3.2,true)
		L.draw(self,FONT,p+Vector2(-26,10),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,52,30 if next else 24,c)
	var center: Vector2 = GATES[3]-origin
	var ink := Color(AQUA,1.0 if gate>=3 else 0.25)
	for i in 12:
		var a := TAU*i/12
		draw_arc(center,105,a,a+0.43,12,ink,3,true)
	if moored>0: draw_arc(center,96,-PI/2,-PI/2+TAU*moored/30.0,80,AQUA,4,true)
	L.draw(self,FONT,center+Vector2(-50,7),"停泊",HORIZONTAL_ALIGNMENT_CENTER,100,19,ink)
	if mark_time>0:
		var f := mark_time/30.0
		draw_arc(GATES[gate-1]-origin,(105 if gate==4 else 75)+50*(1-f),0,TAU,70,Color(AQUA,f),3,true)

func _target() -> void:
	var mark := previous_target.lerp(target,fraction)
	var col := AMBER.lerp(Color.WHITE,hit/8.0)
	var flash := minf(hit/8.0,1.0)
	draw_circle(mark,32,Color("1a1b28"))
	draw_circle(mark,32,Color(col,0.09+flash*0.35))
	draw_arc(mark,22,0,TAU,48,Color(col,0.38),1.7,true)
	for i in 4:
		var a := i*PI/2-(0.0 if steady else tick*0.013)
		var axis := Vector2.from_angle(a)
		var wing := axis.orthogonal()*7
		draw_arc(mark,32+hit,a-0.58,a+0.58,20,col,3,true)
		draw_colored_polygon(PackedVector2Array([mark+axis*28-wing,mark+axis*18,mark+axis*28+wing]),col.darkened(0.26))
	draw_circle(mark,10+hit,Color(col,0.19))
	draw_circle(mark,6+flash*2,col)
	draw_circle(mark,3,Color.WHITE)
	var above := camera.relative(mark).y>-get_viewport_rect().size.y/2+165
	L.draw(self,FONT,mark+Vector2(-54,-50 if above else 64),L.t("靶标  %02d")%hits,HORIZONTAL_ALIGNMENT_CENTER,108,18,col)

# Orient only the two muzzle sparks with the actual firing axis.
