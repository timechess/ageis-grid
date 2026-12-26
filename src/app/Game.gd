extends "res://src/render/FlightCanvas.gd"

const EffectArt := preload("res://src/render/ModuleRenderer.gd")
const Tuning := preload("res://src/flight/FlightTuning.gd")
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
const AutoPilot := preload("res://src/flight/AutoPilot.gd")
const PilotKey := AutoPilot.PilotKey
var pilot: AutoPilot
const ModuleFX := preload("res://src/build/ModuleFX.gd")
const FlightLog := preload("res://src/coop/FlightLog.gd")
var flight_log: FlightLog
const SECTOR_SHOT_TICKS := 130
const ClockShow := preload("res://src/render/ClockVolley.gd")
var clock_show: ClockShow
var fx: ModuleFX
var details: Array[Dictionary] = []
var fixed: bool:
	get: return menu or lesson>0 or (duel_mode and fixed_view)
var sector: Sector
var current_plan: Run.Voyage
var stage_id: int:
	get: return current_plan.id if current_plan else 0
var duel := Duel.new()
var waiting := false
var activate := false
const Pacts := preload("res://src/build/Pacts.gd")
var loadout := Pacts.new()
var training := false
var shot_values: Array[float] = []
const Round := Weapon.Round
var rounds: Array[int] = []
const Instruments := preload("res://src/ui/Instruments.gd")
const GATES := [Vector2(-400,120),Vector2(-40,-120),Vector2(430,50),Vector2(-180,260)]
const AQUA := Color("65f9e0")
const AMBER := Color("ffbc62")
const BLUE := Color("7bc5ec")
const FONT := preload("res://assets/fonts/Dock.otf")
var presets: Array[Dictionary] = [Tuning.profile(0),Tuning.profile(1)]
var profile := 0
var course := true
var halted := false
var camera := preload("res://src/render/FlightCamera.gd").new()
const Preferences := preload("Preferences.gd")
const L := preload("res://src/ui/FlightText.gd")
var preferences := Preferences.new()
var audio := preload("res://src/audio/FlightAudio.gd").new()
var instruments := Instruments.new()
var horizon := ShaderMaterial.new()
var field := ColorRect.new()
var gate := 0
var moored := 0
var mark_time := 0
var hits := 0
var pulse_hits := 0
var hit := 0
var target := Vector2.ZERO
var pending := Vector2.ZERO
var bullets: Array[Vector2] = []
var speeds: Array[Vector2] = []
var ages: Array[int] = []
var block_click := false
var block_thrust := false
var tap := false
var fire_buffer := 0
var pulse_buffer := 0
var hit_confirm := 0
var last_tone := ""
var last_cursor := Vector2.INF
var aim_anchor := Vector2.INF
# The flight sprite's nose is 46 world units in front of its pivot.
const NOSE := 46.0
const SEAM_HOLD := 15 # At most a quarter second of forced heading at 60 Hz.
var transit := Vector2.ZERO
var transit_until := -1
var seam_aim := Vector2.RIGHT
var approach_side := Vector2.ZERO
var pip := false
var stars: Array[Vector2] = []
var manual := true
var previous_pos := Vector2.ZERO
var previous_heading := Vector2.RIGHT
var previous_target := Vector2.ZERO
var aligned := true
var confirm := 0
var origin := Vector2.ZERO
var threat_layer := CanvasLayer.new()
var hud := CanvasLayer.new()
var threat_clip := Control.new()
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
	horizon.shader = preload("res://assets/shaders/Horizon.gdshader")
	field.material = sky
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in 670: stars.append(Vector2(rng.randf_range(-2600,2600),rng.randf_range(-2100,2100)))
	add_child(camera)
	# Keep projectiles readable over the normal HUD. Menus still cover the world.
	threat_layer.layer = 2
	threat_layer.follow_viewport_enabled = true
	add_child(threat_layer)
	threat_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	threat_layer.add_child(threat_clip)
	mount_flight(self,threat_clip)
	add_child(audio)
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
			flow.session.open()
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
	var strike := ColorRect.new()
	strike.material = fleet_art.contact_light.material
	strike.size = Vector2(4,4)
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(strike)
	RenderingServer.frame_post_draw.connect(layer.queue_free,CONNECT_ONE_SHOT)

func change_view(use_fixed: bool, height: int) -> void:
	if not duel_mode: return
	fixed_view = use_fixed
	arena_height = height
	# Changing arena dimensions mid-salvo would move the destination edge.
	restart()
	set_halt(true)

func _clip_threats(span := Vector2.ZERO) -> void:
	# Warnings draw above the HUD. Clip that layer to the same world bounds.
	threat_clip.clip_contents = span!=Vector2.ZERO
	threat_clip.size = span
	threat_clip.position = -span*0.5
	danger_art.position = span*0.5
	incoming.position = span*0.5

func _resize_arena() -> void:
	var size := get_viewport_rect().size
	if not fixed or size.y<=0 or size.x<=0: return
	if sector:
		# The ship and every announced attack share the original world bounds.
		var span := sector.arena_size
		camera.frame_arena(maxf(span.y,span.x*size.y/size.x))
		_clip_threats(Vector2.ZERO if (span*camera.current_zoom).is_equal_approx(size) else span)
		_sync(true)
		return
	_frame_arena()
	transit = Vector2.ZERO
	transit_until = -1
	aim_anchor = Vector2.INF
	approach_side = Vector2.ZERO
	_wrap_player()
	_sync(true)

func _frame_arena() -> void:
	var scale := 1.18 if current_plan and current_plan.light_wings() else float(Sector.ZOOM.get(stage_id,1))
	camera.frame_arena(maxf(arena_height*scale,900.0*get_viewport_rect().size.y/get_viewport_rect().size.x))
	duel.arena_size = get_viewport_rect().size/camera.current_zoom

func _wrap_player(travel := false) -> void:
	if sector and sector.mirror:
		sector.reflect(ship)
		return
	var span := duel.arena_size
	var delta := duel.crossing(ship) if travel else ((ship.pos+span*0.5)/span).floor()*span
	if delta==Vector2.ZERO: return
	if travel:
		crossings += 1
		if manual and not demo:
			# A fast or sideways crossing can skip the approach sample.
			for axis in 2:
				if delta[axis]!=0: transit[axis] = signf(delta[axis])
			_lock_heading(_pilot_cursor())
		duel.style.wrap(ship.pos,delta,span*0.5)
		if fx: fx.wrap(ship.pos-delta)
	ship.pos -= delta
	previous_pos -= delta

const DrillField := preload("res://src/training/DrillField.gd")

func _new_sector() -> Sector:
	return DrillField.new() if training else Sector.new()

func restart() -> void:
	if clock_show: clock_show.reset()
	restore_fire()
	pilot = null
	instruments.report.clear()
	_clip_threats()
	slow_frames = 0
	hit_confirm = 0
	fx = null
	flight_log = FlightLog.new() if current_plan and current_plan.cooperative else null
	clear_rounds()
	var enabled := duel.enabled
	sector = _new_sector() if stage_id else null
	duel = sector if sector else Duel.new()
	fleet_art.queue_redraw()
	danger_art.queue_redraw()
	duel.trail_blocked.connect(trail.on_block)
	if flight_log: duel.round_retired.connect(_expired_enemy_shot)
	duel.style.effect.connect(_trick)
	duel.style.visual.connect(_trick.bind(false))
	last_cursor = Vector2.INF
	transit = Vector2.ZERO
	transit_until = -1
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
	duel.dummy = training and not sector
	var sortie := campaign
	if training or (sortie and sector):
		if sortie and sector:
			if not sortie.endless: sortie.reset_battle()
			duel.equip(sortie.p)
		else: duel.equip(loadout.snapshot())
		ship.equip(duel.pacts)
		if sortie and sector:
			fx = ModuleFX.new(self, sortie)
			duel.mods = fx
			if manual and sortie.has(52) and DisplayServer.get_name()!="headless":
				if not clock_show:
					clock_show = ClockShow.new()
					add_child(clock_show)
				fx.lance_launched.connect(clock_show.launch)
		if duel.dummy:
			ship.tune = ship.tune.duplicate()
			ship.tune.recoil = false
			ship.tune.hitstop = false
	ship.pos = Vector2(-720,200) if course else Vector2.ZERO
	if duel_mode: ship.pos = Vector2(-300,0)
	if lesson==2: ship.pos = Vector2(-630,0)
	if lesson==3: ship.pos = Vector2(-640,-40)
	if menu: ship.pos = Vector2(480,0)
	tick = 0
	gate = 0
	crossings = 0
	hit = 0
	hits = 0
	pulse_hits = 0
	moored = 0
	mark_time = 0
	origin = Vector2.ZERO
	target = duel.sentry if duel_mode else Vector2(-250,-300)
	if lesson==2: target = practice_target(0)
	aligned = true
	confirm = 0
	trail.clear()
	pending = Vector2.ZERO
	pip = false
	wake.clear()
	factions.clear()
	if fixed: _frame_arena()
	if sector:
		if sortie:
			sector.ledger = sortie.ledger
			sector.fleet_rng = sortie.fleet_rng
			if sortie.endless and not sortie.transition.is_empty(): restore_endless(sortie.transition)
			elif sortie.rush and not sortie.transition.is_empty():
				restore_endless(sortie.transition)
				duel.protected_ticks = sortie.transition.protection
		if flow and campaign and campaign.run_id!="" and not campaign.cooperative:
			sector.encountered.connect(flow.session.profile(campaign.mode).discover)
		sector.setup(current_plan)
		if fx: fx.terminal.start()
		if sortie and not sortie.cooperative and sortie.uses_defense(): sortie.start_clock(tick,sector.intro)
		if sortie and sortie.mode==Run.Mode.AUTO: begin_auto_flight()
		if campaign and not campaign.endless and sector.ledger.audit:
			sector.audit = sector.ledger.audit
			sector.audit.launch(campaign)
	set_halt(false)
	if not waiting: _sync(true)

func begin_auto_flight() -> void:
	var size := get_viewport_rect().size
	var cursor := pilot.cursor if pilot else size*0.5+(ship.pos+ship.heading*240.0)*camera.current_zoom
	pilot = AutoPilot.new(campaign,ship.tune,cursor.clamp(Vector2.ZERO,size-Vector2.ONE))

func restore_endless(state: Dictionary) -> void:
	# Preserve actual resources at the victory, not a free rest heal. Heat
	# stays at the same fraction if a new coolant threshold was equipped.
	duel.armor = minf(duel.pacts.armor,state.armor)
	duel.shield = minf(duel.pacts.shield,state.shield)
	ship.fuel = minf(duel.pacts.fuel,state.fuel)
	# Older endless saves could overlap paid fire with overdrive. Let
	# the reactor cool without taking another payment on re-entry.
	var conflict: bool = state.pulse>0 and (state.energy<=0 or state.locked)
	ship.restore_heat(state.energy,state.locked or conflict,state.quiet)
	ship.fire_cd = state.fire_cd
	ship.boost_cd = state.boost_cd
	ship.fuel_delay = state.fuel_delay
	ship.fuel_debt = state.fuel_debt
	if fx and state.has("effects"): fx.resume_effects(state.effects)
	duel.charge = state.charge
	duel.pulse = 0 if conflict else state.pulse
	duel.pulse_duration = state.duration
	duel.base_ticks = state.base_ticks
	duel.bridge_ticks = state.bridge_ticks
	duel.borrowed_ticks = state.borrowed
	duel.sustaining_time = state.sustaining and not conflict
	duel.safe_ticks = state.safe
	duel.draw_ticks = state.draw
	if state.has("motion"):
		if not state.motion.has("drift_windup"): state.motion.drift_windup = 0
		Run.Fields.restore(ship,state.motion,Run.MOTION)
		Run.Fields.restore(duel.style,state.style,Run.STYLE)
		duel.protected_ticks = state.protection
		if fx and state.has("mods"):
			Run.Fields.restore(fx,state.mods,Run.EFFECTS)
			if state.has("terminal"): Run.Fields.restore(fx.terminal,state.terminal,fx.terminal.SAVE)
			if not state.flight.has("deferred"): state.flight.deferred = 0.0
			Run.Fields.restore(fx.flight,state.flight,Run.TRIGGERS)
			Run.Fields.restore(fx.guns,state.guns,fx.guns.SAVE)
			Run.Fields.restore(fx.heat,state.heat,fx.heat.SAVE)
			Run.Fields.restore(fx.hull,state.hull,fx.hull.SAVE)
			tick = fx.now

func clear_flight_input() -> void:
	tap = false
	fire_buffer = 0
	pulse_buffer = 0
	pending = Vector2.ZERO
	activate = false
	block_click = Input.is_action_pressed("fire")
	last_cursor = Vector2.INF

func set_halt(value: bool) -> void:
	if duel_mode and duel.finished: return
	halted = value
	if value and fx:
		fx.live_fire = false
		fx.heat.stop_fire()
	threat_layer.layer = 0 if halted else 2
	if manual: Input.set_default_cursor_shape(Input.CURSOR_ARROW if halted or pilot else Input.CURSOR_CROSS)
	if value and pilot: pilot.release()
	clear_flight_input()
	if value:
		if fx: fx.live_fire = false
		_display(1.0)
		if not demo:
			ship.cancel_input()
			duel.style.waiting_dir = Vector2.ZERO
		feedback.reset_motion()
		camera.motion(Vector2.ZERO,0,0)
		_sky()
	if flow: flow.halt_changed()
	audio.silence()
	if waiting and not value: _sync(true)
	hull.set_process(not value)
	rings.set_process(not value)
	instruments.queue_redraw()

func _exit_tree() -> void:
	if flow and not exiting: flow.session.flush()
	if manual: Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_lost_focus()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and not exiting and is_inside_tree() and get_tree().current_scene==self:
		exiting = true
		if flow and flow.coop.visible and flow.coop.party:
			flow.coop.leave()
			# Let the next captain acknowledge the last committed state.
			var deadline := Time.get_ticks_msec()+1250
			while flow.coop.visible and Time.get_ticks_msec()<deadline:
				await get_tree().process_frame
		if flow and not (await flow.session.confirm_exit()):
			exiting = false
			return
		set_process_input(false)
		set_process(false)
		set_physics_process(false)
		await audio.shutdown()
		get_tree().quit()

func _lost_focus() -> void:
	if flow and flow.coop.visible:
		flow.comms.cancel()
		clear_flight_input()
		return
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
	# One deadline and one cursor anchor for both sides of the crossing.
	# A very slow glide may take seconds to clear the seam.
	if transit_until<0:
		transit_until = tick+SEAM_HOLD
		# A mouse sweep on the first locked step is also a new command.
		_hold_course(last_cursor if last_cursor.is_finite() else cursor)
	if tick>=transit_until: return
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
			var limit := Tuning.EXIT+NOSE if entered else Tuning.ENTRY
			var remaining := limit-gap if entered else gap
			if gap>=limit or not _can_cross(axis,transit[axis],remaining): transit[axis] = 0
		if transit[axis]==0 and projection>0 and gap<=Tuning.ENTRY*projection and _can_cross(axis,side,gap):
			transit[axis] = side
	if transit==Vector2.ZERO: return false
	_lock_heading(cursor)
	return tick<transit_until

func _mouse_aim(cursor: Vector2) -> Vector2:
	var exiting := transit!=Vector2.ZERO
	if _in_transit(cursor): return seam_aim
	if exiting and transit==Vector2.ZERO:
		# Resume on the current sample. Mouse travel during the crossing
		# is not an intentional powered turn and must not award drift.
		transit_until = -1
		aim_anchor = Vector2.INF
		last_cursor = cursor
	var retained := aim_anchor!=Vector2.INF
	if retained:
		var approaching := approach_side==Vector2.ZERO or ship.vel.dot(approach_side)>0
		if fixed and not duel.mirror and approaching and cursor.distance_squared_to(aim_anchor)<100:
			return seam_aim
		if exiting: last_cursor = cursor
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

func _pilot_cursor() -> Vector2:
	if pilot: return pilot.cursor
	if flow and flow.comms.frozen_cursor.is_finite(): return flow.comms.frozen_cursor
	return get_viewport().get_mouse_position()

func _look() -> Vector2:
	# The camera's cosmetic offset is never part of the aiming transform.
	return _mouse_aim(_pilot_cursor())

func set_economy(value: bool) -> void:
	super.set_economy(value)
	if flow: flow.coop.live.set_economy(value)

func set_steady(value: bool) -> void:
	steady = value
	if steady: flow.gate.finish()
	(incoming.material as ShaderMaterial).set_shader_parameter("steady",steady)
	for settings in presets:
		settings.kick = not steady
		settings.hitstop = not steady
	ship.tune.kick = not steady
	ship.tune.hitstop = not steady and not (training and not sector)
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
	if economy!=prefs.economy: set_economy(prefs.economy)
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
	if flow.coop.visible and not flow.coop.party:
		# Text entry must never trigger a rebound music, mute or flight key.
		flow.coop.handle(event)
		return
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
	var consumed := flow.handle(event)
	if pilot: return
	# A button used to resume may also be the pilot's held thrust control.
	if not event.is_echo() and preferences.matches("move_up",event):
		block_thrust = consumed and not halted and event.is_pressed()
	if consumed:
		if event.is_pressed() and preferences.matches("fire",event): block_click = true
		return
	if campaign and campaign.rush and sector and sector.intro>0: return
	if halted or duel.finished or not event.is_pressed() or event.is_echo(): return
	if preferences.matches("fire",event) and not block_click: _press(PilotKey.FIRE)
	elif preferences.matches("dash",event): _press(PilotKey.DASH)
	elif preferences.matches("overdrive",event) and (duel_mode or lesson==2): _press(PilotKey.PULSE)

func _press(keys: int) -> void:
	if keys & PilotKey.FIRE:
		waiting = false
		tap = true
		if not ship.locked and ship.fire_cd<=5: fire_buffer = 5
	if keys & PilotKey.DASH:
		waiting = false
		pending = _look()
	if keys & PilotKey.PULSE:
		if waiting: waiting = false
		elif not ship.full_heat():
			activate = true
			if duel.pulse==0 and duel.charge>=95: pulse_buffer = 12

func select_preset(which: int) -> void:
	profile = which
	ship.tune = presets[which]
	instruments.queue_redraw()

func _drive() -> Vector2:
	if block_thrust: return Vector2.ZERO
	return Vector2.UP*Input.get_action_strength("move_up")

func music_cue() -> int:
	if flow.desk.visible or flow.dock.visible or training: return Music.Cue.DOCK
	if flow.book.visible and flow.book.guide: return Music.Cue.DOCK
	if flow.enemies.visible or flow.records.visible: return Music.Cue.ROUTE
	if menu: return Music.Cue.TITLE
	if lesson>0 and ((demo and lesson<4) or flow.complete): return Music.Cue.DOCK
	if sector:
		if sector.voyage and sector.voyage.endless and not sector.boss: return Music.Cue.GUARD
		return Music.battle(stage_id,sector.waves[sector.wave])
	return Music.Cue.VECTOR

func _process(delta: float) -> void:
	if clock_show: clock_show.present(delta)
	if manual:
		var quiet := (halted and not flow.desk.visible) or duel.finished
		audio.music.grade = duel.style.rank
		audio.music.intensity = (sector.phase-1.0)/sector.boss.thresholds.size() if sector and sector.boss else 0.0
		var cue := music_cue()
		var scored := cue>=Music.Cue.ARBITER and sector and sector.boss and sector.boss.core.k in Music.SCORES
		# Waiting for another pilot is not a pause. Only a reconnect freezes a live pickup.
		if scored and sector.boss.transition and flow.coop.visible and flow.coop.reconnecting and not flow.coop.local_done:
			quiet = true
		audio.score(cue,delta,duel.pulse>0 and not quiet,quiet,
			sector.phase if scored else 0,sector.boss.transition if scored else 0,
			sector.boss.core.k if scored else "")
		if sector and audio.crossing: audio.pan_pass(sector.zones,sector.half_size,fraction)
	if halted: return
	if pilot and not waiting and not duel.finished:
		pilot.observe(sector,ship,tick,_short_clock())
	if manual and tick>0 and not waiting and not duel.finished and fraction<1.0:
		var blend := Engine.get_physics_interpolation_fraction()
		if demo:
			blend = ((flow.frame%flow.demo_stride)+blend)/flow.demo_stride
		# Snap once to the resolved impact during hitstop. Never rewind on its last frame.
		_display(1.0 if feedback.stopped() else maxf(fraction,blend))
	var ending := feedback.finish_delay>0
	var displacement := feedback.advance_fx(delta,hull.position)
	if manual and not menu and campaign and (campaign.survival or campaign.rush) and duel.finished and feedback.finish_delay<=0:
		flow.after_challenge()
		flow.dissolve()
		return
	if ending and feedback.finish_delay<=0:
		if campaign and campaign.endless and duel.finished and duel.armor>0 and not campaign.burden.choices.is_empty():
			flow.show_ordeal(campaign)
			return
		if flow and campaign and not campaign.cooperative: flow.dissolve()
		instruments.queue_redraw()
		if flow: flow.queue_redraw()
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

func _short_clock() -> bool:
	if campaign.cooperative and flow.coop.party:
		var room := flow.coop.party.room
		return room.remaining()<=20000+room.reserve()*1000
	return campaign.clock_left(tick)<=20000+campaign.final_reserve*1000

func _sky() -> void:
	if menu and flow:
		if field.material != horizon: field.material = horizon
		horizon.set_shader_parameter("canvas_size",get_viewport_rect().size)
		horizon.set_shader_parameter("clock",flow.clock)
		horizon.set_shader_parameter("route",flow.modes.backdrop() if flow.modes.visible else 0)
		return
	if field.material != sky: field.material = sky
	sky.set_shader_parameter("sector_id",float(stage_id))
	sky.set_shader_parameter("shift",camera.position+camera.offset)
	sky.set_shader_parameter("origin",origin)
	sky.set_shader_parameter("extent",get_viewport_rect().size/camera.zoom)
	sky.set_shader_parameter("roll",camera.rotation)
	update_sky(sector,duel if duel_mode and not duel.finished else null,tick)

func _physics_process(_dt: float) -> void:
	if halted or not manual or menu or waiting or duel.finished or flow.complete: return
	if flow.coop.visible and (not flow.coop.party or flow.coop.local_done or flow.coop.party.paused): return
	if clock_show and clock_show.hold_world():
		fx.advance_frozen_lances()
		return
	# Timed combat and phase pickups keep running through local hitstop.
	if pilot or (current_plan and current_plan.cooperative) or (sector and sector.boss and sector.boss.field_live()):
		feedback.stop_until = 0
		slow_frames = 0
	elif feedback.stopped(): return
	if slow_frames>0:
		slow_frames -= 1
		if slow_frames%2: return
	if demo:
		flow.play_frame()
		return
	if lesson>=3 and tick==0 and _drive()==Vector2.ZERO and pending==Vector2.ZERO: return
	if lesson>=4 and flow.slow_lesson:
		flow.half_step = not flow.half_step
		if flow.half_step: return
	if pilot:
		var viewport := get_viewport_rect().size
		var center := viewport*0.5+(ship.pos-camera.center)*camera.current_zoom
		pilot.step(tick,viewport,camera.current_zoom.x,center,campaign.pilot_ticks,sector)
		if sector.intro==0:
			campaign.pilot_since = pilot.rhythm.start
			campaign.pilot_ticks += 1
		_press(pilot.down)
		_fly(Vector2.UP if pilot.held & PilotKey.MOVE else Vector2.ZERO,bool(pilot.held & PilotKey.FIRE),bool(pilot.held & PilotKey.DASH))
	elif flow.coop.visible and flow.coop.hands_off():
		last_cursor = Vector2.INF
		advance(Vector2.ZERO,Vector2.ZERO,false,Vector2.ZERO)
	else:
		_fly(_drive(),not block_click and Input.is_action_pressed("fire"),Input.is_action_pressed("dash"))

func _fly(drive: Vector2,shoot: bool,dash: bool) -> void:
	var firing := shoot or (not ship.full_heat() and (tap or fire_buffer>0))
	if pulse_buffer>0 and ship.can_overdrive() and duel.charge==100 and duel.pulse==0: activate = true
	advance(drive,_look(),firing and (lesson in [0,2] or flow.victory_hold>0),pending,dash)
	fire_buffer = 0 if ship.shot or ship.locked else maxi(0,fire_buffer-1)
	pulse_buffer = 0 if duel.pulse>0 or ship.full_heat() else maxi(0,pulse_buffer-1)
	if lesson>0: flow.check_goal()
	tap = false
	pending = Vector2.ZERO
	activate = false

func _trick(kind: String, at: Vector2, axis: Vector2, with_sound := true) -> void:
	# The locked field owns its animation, pickup and positional warning.
	if kind=="phase" and sector and sector.boss and sector.boss.phase_field: return
	feedback.accent = sector.boss.color if sector and sector.boss else AMBER
	if kind in ["slam","dash_hit"]:
		# Style events originate at the pilot. Put the pressure front on
		# the shield contact instead of flashing over the player's core.
		at = sector.ram_unit.p-axis*sector.ram_unit.radius if sector and sector.ram_unit else at+axis*Duel.HIT_RADIUS
	feedback.receive(kind,at,axis,tick,ship.tune,false)
	if kind in ["collapse","sever","stagger"] and sector and sector.boss: feedback.last_pose(sector.boss,steady)
	if with_sound: audio.trick(kind,duel.style.chain)

func _present(kind: String, origin: Vector2, axis: Vector2, rapid := false, main_round := false) -> void:
	if kind=="pulse" and lesson==0 and not (training and not sector) and not steady: slow_frames = 12
	audio.source_pos = origin
	if kind=="gun" and fx and tick<fx.guns.pierce_end:
		audio.notify("frost_ray")
	else: audio.cue(kind,ship.energy*100/ship.pacts.heat,rapid,rings.overload_at)
	var facets := 0
	if main_round:
		if ship.pacts.active(Pacts.FOLD): facets |= Feedback.CRYSTAL
		if rapid and ship.pacts.active(Pacts.TIME): facets |= Feedback.ECHO
		if facets and factions.mixed: facets |= Feedback.COMPACT
	var redline := main_round and ship.pacts.active(Pacts.HEAT)
	feedback.receive(kind,origin,axis,tick,ship.tune,rapid,duel.armor_struck,redline,facets)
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

# A side shot has an empty module stamp. Drop stamps and projectiles
# together so that a later main round always finds its own firing context.
func _expired_enemy_shot(id: int) -> void:
	if flight_log: flight_log.expire(id,tick)

func clear_rounds() -> void:
	if flight_log:
		flight_log.flying.clear()
		flight_log.expired.clear()
		flight_log.intercepts.clear()
		flight_log.controls.clear()
	bullets.clear()
	speeds.clear()
	ages.clear()
	rounds.clear()
	shot_values.clear()
	details.clear()

func emit_shot(at: Vector2, velocity: Vector2, kind: int, amount: float, info: Dictionary = {}) -> void:
	if flight_log: flight_log.launch(tick,at,velocity,kind)
	bullets.append(at)
	speeds.append(velocity)
	ages.append(SECTOR_SHOT_TICKS if sector else 60)
	rounds.append(kind)
	shot_values.append(amount)
	details.append(info)

func star_pair(value: float,depth: int) -> void:
	for side: int in [-1,1]:
		var muzzle := ship.pos-ship.gun*13+ship.gun.orthogonal()*side*(17+depth*3)
		emit_shot(muzzle,ship.gun*1920,Round.STAR,value)
	if fx: fx.accent("wing_pair")

func advance(drive: Vector2, look: Vector2, fire: bool, push: Vector2, held := false) -> void:
	if halted or duel.finished: return
	if campaign and campaign.rush and sector and sector.intro>0:
		# The reveal is presentation time only. The first controllable step
		# inherits the exact cooldowns and resources left by the last boss.
		sector.entrance_step()
		_sync(true)
		return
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
		push = duel.style.begin(ship,push,duel.shield>0 and duel.pacts.active(Pacts.RAM),duel.pulse>0)
	var hot := ship.overloaded()
	ship.fire_interval_scale = 2.0 if fx and tick<fx.guns.pierce_end else 1.0
	ship.step(drive,look,fire,push,held,duel.pulse>0,cursor_turn,duel_mode and duel.style.redirected)
	if flight_log:
		flight_log.command(ship,drive,look,fire,push,held,duel.pulse>0,duel_mode and duel.style.redirected,cursor_turn,activate)
	var shield_before_fire := duel.shield
	_apply_flight(pre,fire,reversing,drift_before)
	if fx:
		fx.growth.thermometer(was_locked)
		if was_locked and not ship.locked and fx.r.has(85):
			fx.guns.pierce_end = tick+Run.DATA[85].duration
		fx.terminal.flight_step()
		fx.firing_clock(fire,hot)
	if ship.shot: _fire_salvo(pre,shield_before_fire>0,hot)
	if fx: fx.check_peak()
	if ship.locked and not was_locked:
		audio.cue("hot")
	elif not ship.locked and was_locked and duel.pulse==0:
		audio.cue("reset")
	_advance_rounds(_move_target())
	if duel_mode:
		_resolve_combat(pre,fire)
		_present_combat_cues()
		if duel.finished: _finish_combat()
		if campaign and campaign.cooperative and flow: flow.coop.combat_step()
	elif lesson==2:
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
			# Settle deferred hits before deciding if the reactor can draw.
			ship.budget = duel.heat_budget()
		audio.source_pos = duel.sentry
		effects.cool()
	elif lesson==2:
		duel.begin(ship,0,activate)

func _cursor_turn() -> float:
	var cursor_turn := INF
	if manual and not demo:
		var cursor := _pilot_cursor()
		var origin_px := get_viewport_rect().size*0.5+(ship.pos-camera.center)*camera.current_zoom
		cursor_turn = 0.0 if aim_anchor!=Vector2.INF or last_cursor==Vector2.INF else (last_cursor-origin_px).angle_to(cursor-origin_px)
		last_cursor = cursor
	return cursor_turn

func _apply_flight(pre: Vector2, fire: bool, reversing: bool, drift_before: int) -> void:
	var prior := duel.shield
	var cannon_cost := duel.fire_cost(ship)
	if cannon_cost>0: factions.payment = tick
	if sector and sector.audit:
		if ship.spent>0: sector.audit.heat(prior,ship.spent)
		sector.audit.row.cannon_shield += cannon_cost
	if fx:
		fx.paid(prior-duel.shield-cannon_cost,false)
		fx.paid(cannon_cost,true)
	if duel_mode and duel.style.redirected and ship.boosted:
		audio.trick("sling",duel.style.chain)
	if duel_mode: duel.style.move(ship,ship.drift_count>drift_before)
	if fx:
		if ship.drift_count>drift_before: fx.drift(trail.live())
	trail.advance(ship,duel,tick)
	if ship.drift_count>drift_before:
		if duel_mode or lesson==2: duel.power(Duel.DRIFT_CHARGE)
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
		if fx: fx.ignite(pre)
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
		var muzzle := pre+ship.gun*MUZZLE_OFFSET
		var info := fx.fire(muzzle,ship.gun,duel.pulse>0,shielded,hot,value,i<ship.high_salvo.size() and ship.high_salvo[i]) if fx else {"hot":hot}
		if ship.full_start>=0 and i>=ship.full_start: info.white_core = true
		var direct := value*fx.terminal.bonus(hot) if fx else value
		if info.has("laser"): fx.laser(info)
		else: emit_shot(muzzle,ship.shot_velocity,Round.PULSE if duel.pulse>0 else Round.BASIC,direct,info)
		var volley := duel.pacts.extra+(fx.drift_rounds() if fx else 0)
		for j in volley+duel.pacts.sparks(hot):
			var side := (1.0 if j%2 else -1.0)*(7+floorf(j/2.0)*1.6)
			if j>=volley:
				var lane := j-volley
				side = (-1.0 if lane%2==0 else 1.0)*(18+(lane>>1)*9)
			var scale_ := Pacts.SIDE_RATIO if j<volley else duel.pacts.spark_ratio()
			emit_shot(pre+ship.gun*24+ship.gun.orthogonal()*side,ship.shot_velocity,Round.SIDE if j<volley else Round.SPARK,value*scale_)

static func practice_target(at: float) -> Vector2:
	return Vector2(60,145*sin(at*0.024))

func _move_target() -> Vector2:
	if hit>0: hit -= 1
	if mark_time>0: mark_time -= 1
	var old_target := target
	if duel_mode:
		target = duel.sentry
		old_target = duel.old_sentry
		previous_target = old_target
	elif lesson==2: target = practice_target(tick)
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
				var muzzle := Vector2.INF
				if fx and kind==Pacts.Source.MAIN: extra = details[i].get("moon",0.0)
				if t==0 and sector.battle==0 and kind==Pacts.Source.MAIN:
					# Unstamped rounds travel at their original velocity.
					if fx: muzzle = details[i].get("start",Vector2.INF)
					else: muzzle = bullets[i]-speeds[i]*Model.DT*(SECTOR_SHOT_TICKS-ages[i])
				var damage := shot_values[i]
				if fx and kind==Pacts.Source.MAIN: damage *= fx.guns.distance_bonus(victim.p)
				var success := sector.hit_unit(victim,contact,impact,rounds[i]==Round.PULSE,damage,
					kind,rounds[i]==Round.STAR,extra,false,muzzle)
				scored = success
				if fx and kind==Pacts.Source.MAIN:
					if success and sector._main(victim): fx.hit(victim,victim.etch.stacks,contact,details[i])
					elif success and (victim.owner or victim.parent): fx.part_hit(victim,victim.etch.stacks,contact,details[i])
					else: fx.miss()
			elif duel_mode: duel.queue_strike(t,contact,impact,rounds[i]==Round.PULSE,shot_values[i],kind)
			else:
				if lesson==2:
					if rounds[i]==Round.PULSE: pulse_hits += 1
					else: duel.power(Duel.HIT_CHARGE)
				_present("hit",contact,impact,rounds[i]==Round.PULSE)
			if scored and kind==Pacts.Source.MAIN: hits += 1
			if duel_mode and scored and kind==Pacts.Source.MAIN and tick-duel.style.last_attack>=30:
				duel.style.last_attack = tick
				duel.style.add("主炮命中",18)
		elif fx and ages[i]>0 and fixed and fx.ready(100) and details[i].get("shield",false) and not details[i].has("seam") and not duel.inside_arena(bullets[i],0):
			var span := sector.half_size*2.0
			var shift := ((bullets[i]+sector.half_size)/span).floor()*span
			var seam := fx.edge(start,speeds[i].normalized())
			details[i].seam = [seam,seam-shift]
			bullets[i] -= shift
			i += 1
			continue
		elif ages[i]>0 and (not fixed or duel.inside_arena(bullets[i],12)):
			i += 1
			continue
		if flight_log: flight_log.retire(i,tick,details[i])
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

func _resolve_combat(pre: Vector2,fire: bool) -> void:
	# Resolve the real short displacement first. Never sweep the return
	# across the centre of the arena or translate a shot already in flight.
	if fx:
		fx.recovery()
		fx.step()
	if sector: sector.burn(trail)
	else: trail.damage(duel)
	var previous_plan := sector.voyage if sector else null
	duel.resolve(ship,pre,trail.blocker(duel.active.size()))
	if lesson>=4 and flow: flow.school.after(self)
	if sector:
		if sector.thermal(ship,fire): audio.cue("hot")
		if fx: fx.recovery()
	if fixed: _wrap_player(true)
	if campaign and flow and sector and not campaign.cooperative:
		if campaign.endless and previous_plan!=sector.voyage and not duel.finished:
			current_plan = sector.voyage
			if manual: flow.wave_cue.enter(current_plan,steady,true)
			campaign.capture_resources(ship,duel)
			flow.session.depart()
			if campaign.uses_defense(): campaign.start_clock(tick,sector.intro)
		elif campaign.uses_defense(): campaign.clock_step(tick,duel)
		# An encounter updates the codex, never the running battle snapshot.
		flow.session.profile(campaign.mode).battle_step()

func _present_combat_cues() -> void:
	var index := 0
	var signal_index := 0
	for cue in duel.cues:
		if campaign and campaign.cooperative and cue in ["win","loss"]: continue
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
				_present(strike.tone,strike.point,strike.normal,strike.rapid,strike.source==Pacts.Source.MAIN)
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
	if manual and campaign and duel.armor>0: retire_fire()
	if flow: flow.combat_finished()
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
	factions.read(ship.pacts,duel.pulse,duel.sustaining_time,duel.shield,tick)
	rings.read_ship(ship,duel.shield,tick,steady,duel.pulse>0)
	hull.integrity(duel.shield,rings.heat_ratio,ship.locked,tick,steady,rings.overload_at,ship.pacts.active_layers(Pacts.HEAT),duel.hit_fx>0)
	var viewport_size := get_viewport_rect().size
	var pointer := _pilot_cursor() if manual else viewport_size*0.5
	if flow: flow.queue_redraw()
	if not fixed: camera.follow(ship,pointer,reset,waiting)
	var separation := absf(ship.vel.angle_to(ship.heading))
	pip = ship.vel.length()>(60 if pip else 80) and separation>deg_to_rad(10 if pip else 15)
	if duel_mode: incoming.sync(camera.center,viewport_size/camera.current_zoom)
	fraction = 0.0
	if reset or not manual or duel.finished:
		_display(1.0)
	if reset: _sky()
	# Crossed strings and facets can cover the countdown. The phase
	# matte has a ship-sized cutout, so keep that callout readable.
	var layer := 3 if sector and sector.boss and sector.boss.transition else 1
	if hud.layer!=layer: hud.layer = layer
	instruments.queue_redraw()
	queue_redraw()

# The simulation owns positions. Render interpolation never writes back to aim,
# collisions or the wake's fixed-step history.
func _display(weight: float) -> void:
	fraction = weight
	feedback.suppress_ram_flash = steady or duel.hit_fx>0
	camera.display(weight)
	hull.position = previous_pos.lerp(ship.pos,weight)
	hull.rotation = lerp_angle(previous_heading.angle(),ship.heading.angle(),weight)+PI/2
	rings.position = hull.position
	wake.display(hull.position,Vector2.from_angle(hull.rotation-PI/2))
	discharge.visible = not menu and (fx!=null or ship.pacts.active(Model.Pacts.RAM) or factions.fold>0 or factions.chrono>0)
	if discharge.visible:
		if fx: fx.panel = fx.DisplayState.sample(fx)
		discharge.queue_redraw()
	ordnance.queue_redraw()
	if duel_mode:
		incoming.display(weight)
		effects.queue_redraw()
		if sector:
			fleet_art.queue_redraw()
			danger_art.queue_redraw()
	elif course or lesson==2:
		queue_redraw()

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
	if fx: EffectArt.discharge(discharge,fx)
	if duel.armor>0:
		factions.c = discharge
		factions.ship_fx(hull,wake,tick,duel.pulse>0,duel.hit_fx,steady,ship.gun)
	if duel.shield>0 and duel.armor>0:
		var code := Sonic.state(ship.pacts,duel.ramming,duel.style.now-duel.style.last_ram)
		sonic.draw_wake(hull,code,ship.vel.length(),tick/60.0,0,duel.hit_fx,steady)

func aim_distance() -> float:
	if not manual or demo: return 113.0
	var cursor := _pilot_cursor()-get_viewport_rect().size*0.5
	return maxf(113.0,(cursor/camera.base_zoom+camera.position-hull.position).length())

func _draw_ordnance() -> void:
	if campaign and campaign.cooperative and duel.finished and sector and sector.boss and sector.boss.core.dead: return
	if fx: EffectArt.draw(ordnance,fx)
	factions.c = ordnance
	var tint := weapons.shot_color(duel.pacts)
	var visible_area := visible_rounds()
	for i in bullets.size():
		var p := bullets[i]-speeds[i]*(Model.DT*(1.0-fraction))
		if not visible_area.has_point(p): continue
		var axis := speeds[i].normalized()
		weapons.projectile(rounds[i],p,axis,tint)
		if rounds[i]<Round.SIDE and (fx or details[i].get("hot",false)):
			weapons.casing(p,axis,details[i],hull.redline_growth,(SECTOR_SHOT_TICKS if sector else 60)-ages[i]-1+fraction,steady)
		if rounds[i]<Round.SIDE: factions.round_fx(p,axis,rounds[i]==Round.PULSE,steady)
	weapons.flush()
	factions.flush()
	if duel.armor<=0 or menu: return
	var distance := aim_distance()
	var radius := weapons.guide(hull.position,ship.vel,ship.tune.boost_speed,ship.gun,distance,
		camera.base_zoom.x,pip,aligned,ship.locked,confirm)
	var center := hull.position+ship.gun*distance
	if sector and not demo and manual and not duel.finished:
		_targeting(center,radius)

func _targeting(center: Vector2, r: float) -> void:
	var px := 1.0/camera.base_zoom.x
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
