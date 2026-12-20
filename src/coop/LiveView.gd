extends Node2D

# One read-only flight scene, rendered at the viewer's native frame rate.
# Only the pilot owns collisions, health, roster changes and rewards.
const Frame := preload("ViewFrame.gd")
const Span := preload("ViewSpan.gd")
const Wire := Frame.Wire
const Sector := Frame.Sector
const Fleet := preload("res://src/render/FleetArt.gd")
const Hull := preload("res://src/render/FlightHull.gd")
const Gauge := preload("res://src/render/DiegeticHUD.gd")
const Effects := preload("res://src/render/DuelEffects.gd")
const Feedback := preload("res://src/render/CombatFeedback.gd")
const Weapon := preload("res://src/render/WeaponArt.gd")
const FX := preload("res://src/build/ModuleFX.gd")
const PERIOD := 4 # physics ticks, not display frames
const MUZZLE_OFFSET := 32.0
const BUFFER := 8
const DELAY := 117.0
var frames: Array[Frame] = []
var latest: Frame
var span: Span
var received := 0
var subject := 0
var number := -1
var clock_offset := 0.0
var jitter := 0.0
var play_ms := 0.0
var play_tick := 0.0
var previous_ms := -1
var last_step := -1
var finishing := false
var collapsing := false
var delay := DELAY
var replayed := 0
var seen := {}
var viewport_size := Vector2.ZERO
var audio: Node

var hull := Hull.new()
var rings := Gauge.new()
var edge_hulls: Array[Hull] = []
var edge_rings: Array[Node2D] = []
var copies := PackedVector2Array()
var border := ColorRect.new()
var background := ColorRect.new()
var field := Node2D.new()
var sky := ShaderMaterial.new()
var fleet := Fleet.new()
var danger := Fleet.new()
var sector := Sector.new()
var duel: Sector:
	get: return sector
var ship := Frame.Model.new()
var fraction := 1.0
var steady := false
var tick := 0
var armor := 0
var shield := 0
var wake := preload("res://src/render/Wake.gd").new()
var trail := preload("res://src/render/TrailView.gd").new()
var effects := Effects.new()
var incoming := Effects.Incoming.new()
var feedback := Feedback.new()
var discharge := Node2D.new()
var ordnance := Node2D.new()
var weapons := Weapon.new()
var fx := FX.new(self,FX.Run.new())

static func capture(lab: Variant, epoch: int, stamp := -1, counts := PackedByteArray()) -> PackedByteArray:
	return Frame.capture(lab,epoch,Time.get_ticks_msec() if stamp<0 else stamp,counts)

func _ready() -> void:
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.color = Color("040b16")
	add_child(border)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.clip_contents = true
	sky.shader = preload("res://assets/shaders/Space.gdshader")
	background.material = sky
	add_child(background)
	background.add_child(field)
	fleet.lab = self
	danger.lab = self
	danger.top = true
	effects.lab = self
	field.add_child(fleet)
	field.add_child(trail)
	field.add_child(wake)
	discharge.draw.connect(_draw_discharge)
	field.add_child(discharge)
	field.add_child(hull)
	field.add_child(rings)
	for i in 3:
		var part := Hull.new()
		part.material = hull.skin
		field.add_child(part)
		part.set_process(false)
		edge_hulls.append(part)
		var gauges := Gauge.new()
		field.add_child(gauges)
		gauges.set_process(false)
		edge_rings.append(gauges)
	field.add_child(effects)
	field.add_child(feedback)
	weapons.c = ordnance
	ordnance.draw.connect(_draw_ordnance)
	field.add_child(ordnance)
	field.add_child(danger)
	field.add_child(incoming)
	reset(0)

func reset(id: int) -> void:
	subject = id
	finishing = false
	collapsing = false
	ordnance.show()
	discharge.show()
	number = -1
	received = 0
	latest = null
	frames.clear()
	span = null
	seen.clear()
	sector = Sector.new()
	previous_ms = -1
	last_step = -1
	replayed = 0
	jitter = 0.0
	delay = DELAY
	play_ms = 0.0
	play_tick = 0.0
	feedback.clear()
	trail.clear()
	wake.clear()
	hull.clear_flash()
	effects.heat.fill(0)
	incoming.duel = null
	incoming.multimesh.visible_instance_count = 0
	hide()
	set_process(false)

func accept(packet: PackedByteArray, seq: int, now: int, viewport: Vector2) -> bool:
	var data := Wire.unpack(packet,true)
	if data.size()!=Frame.LENGTH or data[0]!=seq or not data[1] is int or data[1]<=number: return false
	var frame := Frame.new()
	if not frame.decode(data,seq) or (latest and frame.stamp<=latest.stamp): return false
	# A newly subscribed pilot, a pause, or a long network stall all start
	# from an independent anchor. Never fast forward through an old battle.
	if latest and (frame.tick-number>30 or frame.stamp-latest.stamp>550 or now-received>550):
		reset(subject)
	var offset := float(now-frame.stamp)
	if latest:
		var variation := absi((now-received)-(frame.stamp-latest.stamp))
		jitter = lerpf(jitter,minf(variation,120),0.125)
		delay = clampf(DELAY+2*jitter,DELAY,190)
		clock_offset = minf(offset,clock_offset+maxi(0,now-received)*0.001)
	else:
		clock_offset = offset
		play_ms = frame.stamp
		last_step = frame.tick-1
	frames.append(frame)
	if frames.size()>BUFFER: frames.pop_front()
	latest = frame
	number = frame.tick
	received = now
	viewport_size = viewport
	if not visible:
		show()
		set_process(true)
		present(now)
	return true

# End the observed fight on the last visible pose. Never run kill(), the
# pilot's reward hooks or the next incoming sample on a spectator.
func collapse() -> void:
	collapsing = true
	var boss := sector.boss
	feedback.accent = boss.color
	feedback.receive("collapse",boss.core.p,boss.core.face,tick,ship.tune,false)
	feedback.last_pose(boss,steady)
	feedback.receive("win",boss.core.p,-ship.gun,tick,ship.tune,false)
	boss.core.hp = 0
	sector.finished = true
	sector.units.clear()
	sector.zones.clear()
	sector.active.clear()
	incoming.multimesh.visible_instance_count = 0
	ordnance.hide()
	discharge.hide()
	for layer: Node2D in [fleet,danger,effects]: layer.queue_redraw()

func _process(delta: float) -> void:
	if collapsing:
		feedback.advance_fx(delta,ship.pos)
		_background()
	else:
		present(Time.get_ticks_msec())

# Sender time sets the pace. Delay absorbs ordinary jitter, never rewinds
# an already displayed action and never predicts hits beyond the last anchor.
func present(now: int) -> void:
	if frames.is_empty(): return
	var elapsed := maxi(0,now-previous_ms) if previous_ms>=0 else 0
	previous_ms = now
	var target := now-clock_offset-delay
	var previous := play_ms
	play_ms = clampf(maxf(previous,minf(target,previous+elapsed*1.18)),frames[0].stamp,latest.stamp)
	while frames.size()>1 and frames[1].stamp<=play_ms: frames.pop_front()
	var first := frames[0]
	var next := frames[1] if frames.size()>1 else first
	if not span or span.a!=first or span.b!=next:
		span = Span.new(first,next)
		replayed += span.controls_used
		sector = first.sector
		ship.tune = first.craft.tune
		first.show_trail(trail)
		wake.repeat_size = Vector2.ZERO if sector.mirror else sector.arena_size
		incoming.duel = sector
		(incoming.material as ShaderMaterial).set_shader_parameter("steady",steady)
		Frame._read(rings,Frame.RING_FIELDS,first.gauges)
		Frame._read(hull,Frame.HULL_FIELDS,first.lights)
		fx.heat.beam_live = bool(first.options&256)
		fx.heat.beam_at = first.tick+((first.options>>9)&15)
		_layout()
	elif previous==play_ms:
		if finishing: feedback.advance_fx(elapsed/1000.0,ship.pos)
		return
	var t := (play_ms-first.stamp)/maxf(1,next.stamp-first.stamp)
	play_tick = lerpf(first.tick,next.tick,t)
	tick = floori(play_tick)
	span.sample(t)
	_flight(t)
	feedback.advance_fx((play_ms-previous)/1000.0,ship.pos)
	_events(first)
	if next!=first: _events(next)
	feedback.advance_fx(0,ship.pos)
	_background()
	incoming.sync(Vector2.ZERO,background.size)
	incoming.display(1.0)
	for layer: Node2D in [fleet,danger,hull,rings,effects,ordnance,discharge]: layer.queue_redraw()

func _layout() -> void:
	position = viewport_size/2
	scale = Vector2.ONE*minf(viewport_size.x/sector.arena_size.x,viewport_size.y/sector.arena_size.y)
	# A different aspect ratio must not reveal a second copy of the arena.
	border.size = viewport_size/scale.x
	border.position = -border.size/2
	background.size = sector.arena_size
	background.position = -background.size/2
	field.position = -background.position
	sky.set_shader_parameter("sector_id",float(sector.level))
	sky.set_shader_parameter("extent",background.size)
	sky.set_shader_parameter("wrapped",not sector.mirror)

func _wrap_wake() -> void:
	if sector.mirror or wake.samples==0: return
	# Match Game._wrap_player for integer steps and for the fractional
	# display sample that may cross a seam before the next physics step.
	var tiles := ((wake.core-ship.pos)/sector.arena_size).round()
	if tiles!=Vector2.ZERO: wake.rebase(tiles*sector.arena_size)

func _flight(t: float) -> void:
	var a := span.a
	var b := span.b
	hull.bank = lerpf(a.lights[0],b.lights[0],t)
	hull.sweep = lerpf(a.lights[1],b.lights[1],t)
	hull.glow = lerpf(a.lights[2],b.lights[2],t)
	hull.scale = a.lights[3].lerp(b.lights[3],t)
	hull.skin.set_shader_parameter("bank",hull.bank)
	hull.overdrive = sector.pulse>0
	# Keep the physical exhaust path at 60 Hz even on a 144 Hz display.
	for step in range(maxi(last_step+1,a.tick),tick+1):
		span.pilot(ship,step-a.tick)
		_wrap_wake()
		wake.record(ship,hull.scale,hull.overdrive,hull.bank)
		if ship.shot:
			hull.flash_muzzles()
			if audio: audio.cue("gun",100.0,hull.overdrive)
	last_step = tick
	span.pilot(ship,play_tick-a.tick)
	hull.position = ship.pos
	hull.rotation = ship.heading.angle()+PI/2
	hull.servo = ship.heading.angle_to(ship.gun)
	hull.visible = sector.armor>0
	rings.visible = hull.visible
	rings.position = ship.pos
	rings.reduced = steady
	rings.shield_ratio = lerpf(a.gauges[0],b.gauges[0],t)
	rings.heat_ratio = lerpf(a.gauges[1],b.gauges[1],t)
	rings.overload_at = Sector.Pacts.heat_threshold((a.options>>Frame.FUSE_SHIFT)&3) if a.options&Frame.REACTOR else 0.0
	rings.fuel_ratio = lerpf(a.gauges[2],b.gauges[2],t)
	rings.sweep = lerp_angle(a.gauges[6],b.gauges[6],t)
	armor = roundi(sector.armor)
	shield = roundi(sector.shield)
	hull.integrity(sector.shield,rings.heat_ratio,rings.locked,tick,steady)
	hull.display_edges(sector.arena_size,not sector.mirror,rings,copies,edge_hulls,edge_rings)
	_wrap_wake()
	wake.display(ship.pos,ship.heading)

func _events(frame: Frame) -> void:
	for id: int in frame.flashes:
		if seen.has(id): continue
		var flash: Feedback.Flash = frame.flashes[id]
		var age := flash.age+(play_ms-frame.stamp)*0.001
		if age<0: continue
		seen[id] = true
		if seen.size()>192: seen.erase(seen.keys()[0])
		if age>=flash.life: continue
		flash.age = age
		flash.reduced = steady
		if feedback.events.size()>=Feedback.MAX_EVENTS: feedback.events.pop_front()
		feedback.events.append(flash)
		if audio and age<0.1 and flash.kind in ["hit","weak","shield","armor","break","boost","pulse","nova","blocked","slam"]:
			audio.cue(flash.kind)

func _background() -> void:
	var time := 0.0 if steady else play_tick/60.0
	sky.set_shader_parameter("travel_time",time)
	sky.set_shader_parameter("pilot",ship.pos)
	sky.set_shader_parameter("drift",ship.vel)
	sky.set_shader_parameter("wave_a",Vector4.ZERO if steady else feedback.waves[0])
	sky.set_shader_parameter("wave_b",Vector4.ZERO if steady else feedback.waves[1])
	sky.set_shader_parameter("impact",feedback.contrast*(0.25 if steady else 1.0))
	var scene := Vector4.ZERO
	if sector.boss:
		var key := sector.boss.core.k
		var progress := sector.boss.transition/float(sector.boss.transition_ticks())
		var blend := (sector.boss.phase-1-progress)/float(Sector.Stats.PHASES[key].size())
		scene = Vector4(Sector.Stats.BOSSES.find(key)+1,blend,time,smoothstep(0,1,1-sector.intro/72.0))
	sky.set_shader_parameter("encounter",scene)
	var hurt := smoothstep(0,17,sector.hit_fx)*(-1.0 if sector.armor_struck else 1.0)
	var alarm := (0.32 if steady else 0.42+0.25*sin(tick*0.13)) if armor<35 else 0.0
	sky.set_shader_parameter("status",Vector3(hurt*(0.44 if steady else 1.0),feedback.surge,alarm))
	var burn := 0.0
	if span.a.options&Frame.REACTOR:
		var heat := rings.heat_ratio
		if rings.locked: burn = 0.85*heat
		elif heat>=rings.overload_at: burn = 0.25+0.75*smoothstep(rings.overload_at,1,heat)
	sky.set_shader_parameter("reactor",burn*(0.62 if steady else 0.89+0.11*cos(tick*0.067)))

func _draw_discharge() -> void:
	if not span: return
	FX.HeatArt.sweep(discharge,fx.heat)
	FX.draw_rays(discharge,span.a.beams,play_tick,fx.heat,fx.hull,steady)

func _draw_ordnance() -> void:
	if not span: return
	var flags := span.a.options
	for shot: Dictionary in span.shots.values():
		if play_tick<shot.start or play_tick>=shot.stop: continue
		var axis: Vector2 = shot.v.normalized()
		var p: Vector2 = shot.p+shot.v*((play_tick-shot.start+1)/60.0)
		weapons.projectile(shot.kind,p,axis,span.a.palette)
		if shot.kind<Weapon.Round.SIDE:
			weapons.casing(p,axis,shot.info)
	weapons.flush()
	if armor<=0: return
	var distance := lerpf(span.a.sight,span.b.sight,(play_tick-span.a.tick)/span.ticks)
	weapons.guide(ship.pos,ship.vel,ship.tune.boost_speed,ship.gun,distance,
		scale.x,bool(flags&8),bool(flags&16),rings.locked,float((flags>>5)&7))
