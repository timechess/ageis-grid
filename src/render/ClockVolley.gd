extends Node2D

const FIRST := 0.155
const GAP := 4.0 / 60
const TAIL := 0.297
const HOLD := 0.135
const ICE := Color("91ddff")
const FROST := Color("f0fbff")
const GOLD := Color("edb570")
const STEEL := Color("7996ab")
const IRON := Color("142036")


class Gun:
	var src: Vector2
	var dst: Vector2
	var axis: Vector2
	var delay: float
	var length: float
	var played := false
	var pitch := 1.0
	var surface := ColorRect.new()
	var mat := ShaderMaterial.new()


class Scar:
	var p: Vector2
	var d: Vector2
	var at: float
	var multiple := 1


class Stage:
	extends Node2D
	var clock := 0.0
	var stored := 0
	var release := 0.
	var full := false
	var center: Vector2
	var gun: Vector2
	var rays: Array[Gun] = []
	var scars: Array[Scar] = []
	var power := 1.0
	var reduce := false
	# Group small facets in painter order. Keep the beam and the clock
	# shader separate so neither collision width nor timing is affected.
	var sparks := preload("VectorInk.gd").new()

	func line(a: Vector2, b: Vector2, c: Color, w := 1.5) -> void:
		if c.a > 0.0:
			sparks.edge(a, b, c, w)

	func shard(p: Vector2, d: Vector2, l: float, w: float, c: Color) -> void:
		if l < 0.1 or w < 0.03 or c.a <= 0.0:
			return
		var n := d.orthogonal() * w
		var tip := p + d * l
		var foot := p - d * l * 0.42
		sparks.tri(tip, p + n, foot, c, c, c)
		sparks.tri(tip, foot, p - n, c, c, c)

	func flare(p: Vector2, d: Vector2, w: float, c: Color) -> void:
		if w < 0.2:
			return
		for j in range(6, 0, -1):
			sparks.disc(p, w * (0.14 + j * .14), Color(c, 0.035))
		shard(p, d, w * 1.6, w * .054, c)
		shard(p, d.orthogonal(), w * .62, w * .073, c)
		sparks.disc(p, w * .116, FROST)

	func iris(side: int) -> void:
		var t := clock
		var ready := smoothstep(0., .42, t) if rays.is_empty() else 1.
		var close := 0.0 if stored > 0 else smoothstep(release, release + .21, t)
		if close >= 1:
			return
		var k := 1 if side > 0 else 0

		var charge := 0.0
		var recoil := Vector2.ZERO
		var facing := gun
		for ray in rays:
			var dt := t - ray.delay
			if (ray.src - center).dot(gun.orthogonal()) * side < 0:
				continue
			if dt > -.105:
				facing = ray.axis
			charge += smoothstep(-.102, -.008, dt) * (1. - smoothstep(.0, .045, dt))
			if dt >= 0:
				recoil -= ray.axis * sin(minf(dt / .12, 1) * PI) * exp(-dt * 17) * 35
		var offset := 85. * ready + sin(ready * PI) * 24.
		var p := center + (gun.orthogonal() * side * offset - gun * (1. - ready) * 36 + recoil) * (1. - close)
		var size := (.6 + .4 * ready) * (1. - close)
		var compress := charge
		var spin := side * (ready * 3.7 + compress * 1.3 + minf(t, release) * 4.6)
		var radius := (21 + 13 * ready + 8 * sin(ready * PI) - 7 * charge) * size
		if radius < 1:
			return
		sparks.flush()
		draw_circle(p, radius * .74, Color(IRON, .87))
		for j in 6:
			var a := spin + j * TAU / 6.
			var u := Vector2.from_angle(a)
			var v := u.orthogonal()
			var q := p + u * radius
			var reach := radius * .34
			var metal := STEEL if j % 2 else GOLD
			draw_colored_polygon(
				PackedVector2Array(
					[
						q - v * reach,
						q + u * 6 * size - v * reach * .5,
						q + u * 6 * size + v * reach,
						q + v * reach * .85,
						q - u * 4 * size
					]
				),
				metal.darkened(.39)
			)
			draw_line(q - v * reach, q + v * reach, metal, 2.0, true)
			draw_arc(p, radius * .72, -a, -a + .79, 10, ICE, 2.1, true)
		for j in 5:
			var x := gun.orthogonal().rotated((j - 2) * .34) * side
			var stock := stored
			line(
				p + x * (radius + 7 * size),
				p + x * (radius + 15 * size),
				GOLD if 2 * j + k < stock else STEEL.darkened(.6),
				3.
			)
		var flow := 1. - smoothstep(release - .21, release, t)
		for j in 24:
			var z := fposmod((t + 1.0) * 2.6 + j * .618, 1.)
			var a := Vector2.from_angle(j * 2.4 + z * side * 1.4)
			var dist := (1. - z) * (1. - z) * (125 + j % 5 * 19) + 8
			var pt := p + a * dist
			var dir := (p - pt).normalized().rotated(-side * .55)
			shard(pt, dir, 7 + z * 10, 1.3, Color(ICE, sin(PI * z) * flow))
		var core := (5 + ready * 7 + charge * 6) * size
		sparks.flush()
		draw_circle(p, core, ICE)
		draw_circle(p, core * .68, FROST)
		flare(p, facing, core * (1.25 + charge * 3.1), FROST)
		if rays.is_empty():
			for j in 9:
				var f := fposmod(j * .11 + t * 1.7, 1.)
				var point := center.lerp(p, f) - gun * sin(f * PI) * 29
				shard(point, (p - center).normalized(), 6, 1.6, Color(ICE, ready))

	func fire(r: Gun) -> void:
		var t := clock - r.delay
		var d := r.axis
		var n := d.orthogonal()
		if t < -.068 or t > TAIL:
			return
		var focus := smoothstep(-.065, 0, t) * (1. - smoothstep(0, .041, t))
		for side: int in [-1, 1]:
			var q := r.src + n * side * (30. - focus * 22.)
			line(q - d * 35, q + d * (16 + focus * 33), Color(ICE, focus), 2.5)
		if t < 0:
			return
		var speed := clampf(t / .085, 0, 1)
		var tip := r.src.lerp(r.dst, speed)
		if t < .085:
			line(r.src.lerp(tip, maxf(0., 1. - .014 / maxf(t, .001))), tip, Color(FROST, .84), 2.15)
		flare(tip, d, (36 + power * 37) * (1. - smoothstep(.074, .115, t)), FROST)
		var hit := 1. - smoothstep(.003, .092, t)
		flare(r.src, d, (40 + power * 53) * hit, FROST)
		sparks.flush()
		for j in 3:
			var f := clampf((t - .016 * j) / .128, 0, 1)
			if f <= 0 or f >= 1:
				continue
			var p := r.src + d * (12 + 92 * f)
			draw_set_transform(p, d.angle(), Vector2(.28, 1.0))
			draw_arc(Vector2.ZERO, 14 + f * 57, 0, TAU, 40, Color(ICE, (1. - f) * .8), 2.8, true)
			draw_set_transform(Vector2.ZERO)
		for j in 12 if reduce else 30:
			var age := t - j * .002
			if age <= 0:
				continue
			if age >= .157:
				continue
			var f := age / .157
			var x := r.src.lerp(r.dst, minf(speed, f * (.34 + .66 * fposmod(j * .618, 1.))))
			var side := 1 if j % 2 else -1
			x += n * side * (10 + f * (j % 7 + 2) * 8)
			shard(x, d, 16 + j % 9 * 4, 1.45, Color(ICE, (1. - f) * .89))

	func scar(h: Scar) -> void:
		var age := clock - h.at
		if age < 0:
			return
		var p := h.p
		var d := h.d
		var n := d.orthogonal()
		if full and clock < release:
			var b := minf(age, .115)
			var peak := 1. - smoothstep(.008, .086, b)
			var span := smoothstep(0, .03, b)
			flare(p, n, (15 + peak * 51) * span, FROST)
			for j in 11:
				var axis := d.rotated(sin(j * 7.83) * 1.36)
				var pos := p + axis * (10 + fposmod(j * .628, 1.) * 65) * (1. - exp(-b * 26))
				shard(pos, axis, 3 + peak * 15, 1.1, Color(ICE, .78))
			line(p - n * 18, p + n * 24, Color(FROST, .81), 1.3)
			return
		var t := clock - release if full else age
		var u := 1. - exp(-t * 6)
		var fade := 1. - smoothstep(.032, .46, t)
		if fade <= 0:
			return
		var size := (.69 + power * .36) * minf(1.2, 1. + h.multiple * .055)
		var pop := size * (.3 if reduce else (1.0 if full else .43)) * (1. - smoothstep(.005, .168, t))
		flare(p, n, 106 * pop, FROST)
		sparks.flush()
		for j in 5:
			var a := j * TAU / 5 + t
			draw_arc(
				p, 12 + u * 153 * size, a, a + .47 + .12 * j, 24, Color(ICE, fade * .62), 1 + 3 * pop, true
			)
		for j in 29 if full else 8:
			var f := fposmod(j * .618 + .007 * p.x, 1.)
			var axis := d.rotated(j * 2.4)
			var pos := p + (axis * (65 + f * 170) + d * (33 + f * 122)) * u * size
			var ink := GOLD if j % 3 == 0 else ICE
			shard(pos, axis.rotated(t * (j % 4) * 4), 5 + f * 19 * fade, (1 + f * 2) * fade, Color(ink, fade))
			if j % 4 == 0:
				line(pos, pos.lerp(p, fade * .46), Color(ink, fade * .63), 1.5)

	func _draw() -> void:
		sparks.c = self
		for r in rays:
			fire(r)
		for h in scars:
			scar(h)
		iris(-1)
		iris(1)
		sparks.flush()


const NORMAL := preload("res://assets/audio/sfx/clock_ray.wav")
const VEILED := preload("res://assets/audio/sfx/clock_veil.wav")
const CATCH := preload("res://assets/audio/sfx/clock_catch.wav")
const RELEASE := preload("res://assets/audio/sfx/clock_break.wav")
var stage := Stage.new()
var post := ShaderMaterial.new()
var veil := ColorRect.new()
var speakers: Array[AudioStreamPlayer] = []
const NORMAL_PITCH := [1.0, 0.96, 1.03, 0.98]
var voice := 0
var lab: Variant
var released := true
var active := false
var freeze := false
var spectator := false
var charging_remote := false


func _ready() -> void:
	lab = get_parent()
	add_child(stage)
	stage.z_index = 50
	if spectator:
		# LiveView already lives inside the room UI layer, above the solo
		# world. Keep the post-process inside that arena and below room UI.
		add_child(veil)
		veil.z_index = 51
	else:
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		layer.add_child(veil)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.shader = preload("res://assets/shaders/ClockStop.gdshader")
	veil.material = post
	veil.hide()
	for i in 6:
		var speaker := AudioStreamPlayer.new()
		speaker.bus = "Effects"
		add_child(speaker)
		speakers.append(speaker)


func play(stream: AudioStream, db: float, pitch := 1.0) -> void:
	if lab.audio.muted:
		return
	var speaker := speakers[voice]
	voice = (voice + 1) % speakers.size()
	speaker.stream = stream
	speaker.volume_db = db
	speaker.pitch_scale = pitch
	speaker.play()


func reset() -> void:
	if not released:
		lab.audio.music.hold_clock(false)
	for r in stage.rays:
		r.surface.queue_free()
	stage.rays.clear()
	stage.scars.clear()
	stage.hide()
	veil.hide()
	released = true
	active = false
	freeze = false
	charging_remote = false
	stage.full = false
	for speaker in speakers: speaker.stop()


func _can_hold() -> bool:
	return not spectator and not lab.pilot and not lab.demo and lab.current_plan != null and not lab.current_plan.cooperative and not (lab.sector.boss and lab.sector.boss.field_live())

func launch(info: Dictionary, index: int, total: int) -> void:
	if index == 1 or not active:
		reset()
		active = true
		stage.full = index == 1 and total == 10
		stage.clock = 0.
		if stage.full:
			released = false
			freeze = _can_hold()
			lab.audio.music.hold_clock(true)
			play(CATCH, -9)
			veil.show()
	if spectator:
		stage.power = clampf((float(info.radius)-6)/18,0,1)
		stage.stored = maxi(0,total-index)
	var r := Gun.new()
	r.pitch = NORMAL_PITCH[(index - 1) % NORMAL_PITCH.size()]
	r.src = info.a
	r.dst = info.b
	r.axis = r.src.direction_to(r.dst)
	r.length = r.src.distance_to(r.dst)
	r.delay = stage.clock
	if stage.full:
		r.delay = maxf(FIRST + (index - 1) * GAP, stage.clock)
	stage.release = r.delay + TAIL + (HOLD if stage.full else 0.)
	stage.rays.append(r)
	r.mat.shader = preload("res://assets/shaders/ClockRay.gdshader")
	r.mat.set_shader_parameter("span", r.length)
	r.mat.set_shader_parameter("shot", float(index))
	r.mat.set_shader_parameter("half_width", info.radius)
	r.surface.position = r.src - Vector2.DOWN.rotated(r.axis.angle()) * 100
	r.surface.size = Vector2(r.length, 200)
	r.surface.rotation = r.axis.angle()
	r.surface.material = r.mat
	r.surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.surface.z_index = 49
	r.surface.hide()
	add_child(r.surface)
	for p: Vector2 in info.contacts:
		var near := false
		for h in stage.scars:
			if stage.full and h.p.distance_to(p) < 44:
				h.multiple += 1
				near = true
				break
		if not near:
			var scar := Scar.new()
			scar.p = p
			scar.d = r.axis
			scar.at = r.delay + .085 * r.src.distance_to(p) / maxf(r.length, 1.)
			stage.scars.append(scar)


func hold_world() -> bool:
	return freeze and not released


func present(delta: float) -> void:
	if not lab.fx or (not spectator and lab.menu) or not lab.sector or lab.duel.finished:
		if active or stage.visible:
			reset()
		return
	if not spectator and lab.halted:
		return
	if not released and not lab.audio.music.clock_held:
		lab.audio.music.hold_clock(true)
	var fx: Variant = lab.fx
	var charging: bool = charging_remote if spectator else fx.pulse_age > 0 and fx.r.has(52) and fx.ready(52)
	stage.visible = active or charging
	if not stage.visible:
		stage.clock = 0
		return
	stage.center = lab.ship.pos
	stage.gun = lab.ship.gun
	stage.reduce = lab.steady
	if not spectator:
		stage.power = fx.lance_power()
		stage.stored = fx.discharge_count(fx.r, fx.pulse_age) if charging else fx.lances
	stage.clock += delta
	var t := stage.clock
	if stage.full and not released and fx.lances > 0 and fx.lances + fx.lance_fired == 10:
		stage.release = maxf(stage.release, t + HOLD)
	stage.queue_redraw()
	if not active:
		stage.release = t + 1.
		return
	for r in stage.rays:
		var age := t - r.delay
		if age >= 0 and not r.played:
			r.played = true
			if stage.full:
				play(VEILED, -17, 1.0 + 0.02 * (voice % 3))
			else:
				play(NORMAL, -9 if r == stage.rays.front() else -11, r.pitch)
		r.surface.visible = age >= 0 and age < TAIL
		if r.surface.visible:
			r.mat.set_shader_parameter("age", age)
			r.mat.set_shader_parameter("force", stage.power)
	if stage.full:
		if spectator:
			veil.size = lab.sector.arena_size
			veil.position = -veil.size*0.5
		var dt := maxf(0, t - stage.release)
		if not released and t >= stage.release:
			released = true
			lab.audio.music.hold_clock(false)
			play(RELEASE, -6)
		var shock := sin(dt * 102.) * exp(-dt * 14.)
		var punch := sin(dt * 39.) * exp(-dt * 10.)
		var zoom := smoothstep(0, .16, t) * .036 * (1. - smoothstep(0, .28, dt))
		post.set_shader_parameter("origin", get_global_transform_with_canvas() * stage.center)
		post.set_shader_parameter("zoom", zoom + .049 * punch)
		post.set_shader_parameter("weak", .16 if stage.reduce else 1.)
		post.set_shader_parameter("kick", Vector2(-13, 5) * shock)
		post.set_shader_parameter("wave", smoothstep(0, .142, t))
		post.set_shader_parameter("mono", 1. - smoothstep(.034, .079, dt))
		post.set_shader_parameter("recoil", clampf(dt * 3.85, 0, 1))
		post.set_shader_parameter(
			"cut", 0. if stage.reduce or not released or dt >= .034 else (1. if dt < .017 else 2.)
		)
	if t > stage.release + .46:
		reset()
