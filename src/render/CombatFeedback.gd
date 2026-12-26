extends Node2D

# Presentation time runs through short local simulation stops and the end of a duel.
const Parts := preload("DuelEffects.gd")
const Duel := preload("res://src/combat/Duel.gd")
const ICE := Color("73edff")
const GREEN := Color("55ffc0")
const VIOLET := Color("b195ff")
const ROSE := Color("ff607a")
const BRIGHT := Color("f5ffff")
const MAX_EVENTS := 24
const COLLAPSE_TIME := 1.18

class Flash:
	var kind: String
	var origin: Vector2
	var axis: Vector2
	var tint: Color
	var age := 0.0
	var life: float
	var seed_angle: float
	var facets := 0
	var pieces: Array[PackedVector2Array] = []
	var angle := 0.0
	var encounter := ""
	var radius := 0.0
	var anchors := PackedVector2Array()
	var bell_link := Vector2.ZERO
	var reduced := false

var pen := preload("VectorInk.gd").new()
var blasts := MultiMeshInstance2D.new()
var finale := preload("res://src/render/bosses/Finale.gd").new()
var events: Array[Flash] = []
var economy := false
var suppress_ram_flash := false
var stop_until := 0
var ready_at := 0
var priority := 0
# Both shield and hull share one camera gate. Enemy impacts are allowed
# every 24 steps, so the next legal hit still changes colour without
# restarting the shake. Neither recoil nor combat timing use this clock.
const HURT_INTERVAL := 42
var next_hurt_kick := 0
var hurt_kick := Vector2.ZERO
var hurt_age := 0.0
var surge := 0.0
var finish_delay := 0.0
var kick := Vector2.ZERO
var pulse_kick := Vector2.ZERO
var pulse_age := 0.0
var trauma := 0.0
var roll := 0.0
var bump := 0.0
var noise := FastNoiseLite.new()
var phase := 0.0
var crest := 0.0
var waves := [Vector4.ZERO,Vector4.ZERO]
var contrast := 0.0
var accent := Color("ffad58")

func _init() -> void:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://assets/shaders/Blast.gdshader")
	blasts.material = skin
	blasts.multimesh = MultiMesh.new()
	blasts.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	blasts.multimesh.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(348,348)
	blasts.multimesh.mesh = quad
	blasts.multimesh.instance_count = MAX_EVENTS
	blasts.multimesh.visible_instance_count = 0
	# As for the projectile batch, an empty initial MultiMesh has no useful bounds.
	const EDGE := preload("res://src/flight/FlightModel.gd").SECTOR*2
	RenderingServer.canvas_item_set_custom_rect(blasts.get_canvas_item(),true,Rect2(-EDGE,-EDGE,2*EDGE,2*EDGE))
	add_child(blasts)
	noise.seed = 274
	noise.frequency = 1.0
	noise.fractal_octaves = 2

func clear() -> void:
	events.clear()
	blasts.multimesh.visible_instance_count = 0
	waves.fill(Vector4.ZERO)
	contrast = 0.0
	finish_delay = 0
	next_hurt_kick = 0
	reset_motion()
	queue_redraw()

func reset_motion() -> void:
	phase = 0
	trauma = 0
	roll = 0
	crest = 0
	bump = 0
	stop_until = 0
	ready_at = 0
	priority = 0
	hurt_kick = Vector2.ZERO
	hurt_age = 0.0
	surge = 0.0
	kick = Vector2.ZERO
	pulse_kick = Vector2.ZERO

func stopped() -> bool:
	return Time.get_ticks_usec()<stop_until

func _stop(ms: int, rank: int) -> void:
	var now := Time.get_ticks_usec()
	if now<ready_at and rank<=priority: return
	priority = rank
	# A higher-priority cue can interrupt the cooldown, never stack durations.
	stop_until = maxi(stop_until,now+ms*1000)
	ready_at = now+250000

const CRYSTAL := 1
const ECHO := 2
const COMPACT := 4

func receive(kind: String, origin: Vector2, axis: Vector2, tick: int, tuning: Dictionary, charged: bool, through := false, redline := false, facets := 0) -> void:
	var tint := ICE
	var duration := 0.18
	var force := 0.0
	match kind:
		"downbeat":
			# The field draws its own impact. Keep the physical score running.
			if tuning.kick:
				trauma = minf(1.0,trauma+0.52)
				pulse_kick = -axis*3.7
				pulse_age = 0.0
			return
		"phase","stagger","collapse":
			tint = accent if kind!="stagger" else Color("ffdf7f")
			duration = COLLAPSE_TIME if kind=="collapse" else 0.64
			force = 6.2 if kind=="collapse" else 4.5
			if tuning.hitstop: _stop(82 if kind=="collapse" else 42,3)
		"sever","crack":
			tint = Color("ffba64") if kind=="crack" else Color("91e4ff")
			duration = 0.42 if kind=="crack" else 0.31
			force = 2.1
			if tuning.hitstop: _stop(24,1)
		"graze","slipgate","bloom","clock":
			tint = GREEN if kind=="graze" else accent
			duration = 0.25 if kind=="graze" else 0.51
		"weak","blocked":
			tint = Color("ffdd78") if kind=="weak" else Color("8cb5d5")
			duration = 0.18 if kind=="weak" else 0.105
		"nova":
			duration = 0.54
			tint = Color("ffad37")
			force = 5.2
			if tuning.hitstop: _stop(38,2)
		"slam","dash_hit":
			duration = 0.33
			tint = Color("65faff")
			force = 4.5 if kind=="slam" else 2.8
			if kind=="slam" and tuning.hitstop: _stop(50,2)
		"depart","emerge":
			duration = 0.19 if kind=="depart" else 0.27
			tint = Color("4cdafa") if kind=="depart" else Color("5affdc")
		"turn","warp","parry":
			duration = 0.30
			tint = Color("ffca52") if kind=="turn" else Color("a3fffa")
		"gun":
			if tuning.kick: kick = -axis*(1.8 if charged else 2.5)
			return
		"hit":
			if redline: tint = Color("ff9a43")
			elif charged: tint = VIOLET
			duration = 0.135
		"drift":
			tint = Color("a1e3f5")
			duration = 0.26
		"boost":
			tint = GREEN
			force = 1.3
		"shield","armor","break":
			var wounded := kind=="armor" or (kind=="break" and through)
			tint = ROSE if wounded else Color("80caff")
			if kind=="break": duration = 0.32
			if tuning.kick and tick>=next_hurt_kick:
				next_hurt_kick = tick+HURT_INTERVAL
				hurt_kick = -axis*(4.8 if wounded else 1.85)
				hurt_age = 0.0
				if wounded and tuning.hitstop: _stop(28,2)
		"ready":
			tint = VIOLET
			duration = 0.42
		"pulse":
			tint = VIOLET
			duration = 0.34
			force = 5.0
			if tuning.hitstop: _stop(90,1)
			if tuning.kick: surge = 1.0
		"win", "loss":
			duration = 0.35
			finish_delay = 0.30
			tint = ICE if kind=="win" else ROSE
			force = 5.0
		_: return
	if tuning.kick and force>0:
		trauma = minf(1.0,trauma+force*0.155)
		if kind=="boost": crest = -0.026
		elif kind=="pulse": crest = 0.022
		pulse_kick = -axis*force
		pulse_age = 0.0
	if events.size()>=MAX_EVENTS: events.pop_front()
	var fx := Flash.new()
	fx.kind = kind
	fx.facets = facets
	fx.origin = origin
	fx.axis = axis
	fx.tint = tint
	fx.life = duration
	fx.seed_angle = float((tick*23)%31)*0.13
	fx.reduced = not tuning.kick
	events.append(fx)
	queue_redraw()

func last_pose(boss: Variant, reduced: bool) -> void:
	if events.is_empty() or events.back().kind not in ["collapse","sever","stagger"]: return
	var fx: Flash = events.back()
	fx.encounter = boss.core.k
	fx.angle = boss.orientation
	fx.reduced = reduced
	if fx.kind=="stagger":
		# A part breaks at its own position. The opening belongs to the
		# stunned core, which may be on the other side of the arena.
		fx.origin = boss.core.p
		fx.radius = boss.core.radius
		return
	if fx.kind=="sever":
		if fx.encounter=="O" and boss.action=="midnight":
			var axis := fx.origin.direction_to(boss.core.p)
			fx.bell_link = boss.core.p-fx.origin-axis*boss.core.radius
		if fx.encounter in ["A","R"] or fx.bell_link!=Vector2.ZERO:
			fx.life = 0.32 if reduced else 0.54
		else:
			fx.life = 0.28 if reduced else 0.42
		return
	if fx.encounter=="D":
		for link: Variant in boss.joints:
			if link.hp>0: fx.anchors.append(link.p)

func advance_fx(dt: float, player: Vector2) -> Vector2:
	finish_delay = maxf(0.0,finish_delay-dt)
	surge = maxf(0,surge-dt*18.0)
	var weight := trauma*trauma
	phase += dt*21.0
	var jitter := Vector2.ZERO
	if weight>0:
		jitter = Vector2(noise.get_noise_1d(phase),noise.get_noise_1d(phase+91.0))*weight*4.6
	roll = noise.get_noise_1d(phase+133.0)*weight*0.006 if weight>0 else 0.0
	trauma = maxf(0,trauma-dt*2.8)
	bump = lerpf(bump,crest,1-exp(-dt*42.0))
	crest *= exp(-dt*13.0)
	if absf(bump)<0.00005 and absf(crest)<0.00005: bump = 0
	var offset := jitter+kick+pulse_kick*cos(pulse_age*53.0)*exp(-pulse_age*19.0)
	if hurt_kick!=Vector2.ZERO:
		offset += hurt_kick*cos(hurt_age*63.0)*exp(-hurt_age*15.0)
		hurt_age += dt
		if hurt_age>=0.22: hurt_kick = Vector2.ZERO
	kick *= exp(-dt*43.0)
	if kick.length_squared()<0.0001: kick = Vector2.ZERO
	pulse_age += dt
	if pulse_age>0.20: pulse_kick = Vector2.ZERO
	var moving := not events.is_empty()
	waves.fill(Vector4.ZERO)
	contrast = 0
	var slot := 0
	for i in range(events.size()-1,-1,-1):
		var fx := events[i]
		fx.age += dt
		if fx.age>=fx.life:
			events.remove_at(i)
			continue
		if fx.kind in ["pulse","shield","armor","drift"]:
			fx.origin = player
		if slot<2 and fx.kind in ["boost","pulse","break","win","loss","nova","slam","collapse","phase","stagger"]:
			var t := fx.age/fx.life
			var amp := 34.0 if fx.kind=="boost" else 64.0
			var r := lerpf(34,amp*5,sqrt(t))
			if fx.kind in ["collapse","phase","stagger"]:
				amp = 93 if fx.kind=="collapse" else 54
				r = lerpf(85,740,sqrt(t))
			if fx.kind=="pulse":
				r = lerpf(158,17,t/0.32) if t<0.32 else lerpf(17,320,sqrt((t-0.32)/0.68))
				if t<0.32: amp = -amp
			waves[slot] = Vector4(fx.origin.x,fx.origin.y,r,amp*(1-t)*(1-t))
			slot += 1
			if fx.kind!="boost": contrast = maxf(contrast,1.0-smoothstep(0.02,0.072,fx.age))
	if moving: queue_redraw()
	return offset.limit_length(6.0)

func shatter(d: Duel, heading: float) -> void:
	var fx: Flash = events.back()
	if fx.kind=="win":
		fx.angle = d.aim.angle()
		for sign_x: int in [-1,1]:
			var w := Parts.wing_shape(sign_x,sign_x*Parts.spread(d))
			fx.pieces.append(PackedVector2Array([w[0],w[1],w[5]]))
			fx.pieces.append(PackedVector2Array([w[1],w[2],w[4],w[5]]))
			fx.pieces.append(PackedVector2Array([w[2],w[3],w[4]]))
		var gem := Parts.core_shape()
		for i in 4: fx.pieces.append(PackedVector2Array([Vector2.ZERO,gem[i],gem[(i+1)%4]]))
	else:
		fx.angle = heading
		for s: int in [-1,1]:
			fx.pieces.append(PackedVector2Array([Vector2(12*s,-13),Vector2(39.5*s,13.5),Vector2(36.5*s,24.5),Vector2(13*s,15)]))
			fx.pieces.append(PackedVector2Array([Vector2(0,-52),Vector2(13.5*s,-12.5),Vector2(0,-16)]))
			fx.pieces.append(PackedVector2Array([Vector2(0,-16),Vector2(16.5*s,6),Vector2(12.8*s,24),Vector2(0,20.5)]))

func _pieces(fx: Flash, a: float, travel: float) -> void:
	for i in fx.pieces.size():
		var poly := fx.pieces[i]
		var center := Vector2.ZERO
		for v in poly: center += v
		center /= poly.size()
		var dir := center.rotated(fx.angle).normalized()
		var dest := fx.origin+center.rotated(fx.angle)+(dir*(46+i*23%63)-fx.axis*22)*travel
		var rot := fx.angle+travel*(1.8+i%3)*(1 if i%2==0 else -1)
		var size := Vector2.ONE*(0.45+0.55*a)
		draw_set_transform(dest-(center*size).rotated(rot),rot,size)
		draw_colored_polygon(poly,Color(fx.tint.lerp(Color("141632"),travel),a*0.85))
		poly.append(poly[0])
		draw_polyline(poly,Color(fx.tint.lerp(BRIGHT,a),a),1.9,true)
	draw_set_transform(Vector2.ZERO)

func _shards(fx: Flash, a: float, travel: float) -> void:
	for i in 16:
		var n := fx.axis.rotated(i*TAU/16)
		var center := fx.origin+n*(Duel.HIT_RADIUS+(26+i%4*13)*travel)-fx.axis*travel*21
		var hex := PackedVector2Array()
		for j in 6:
			hex.append(center+Vector2.from_angle(j*TAU/6+travel*(i%5-2))*(4+8*a))
		draw_colored_polygon(hex,Color(ICE,0.26*a))
		hex.append(hex[0])
		draw_polyline(hex,Color(ICE.lerp(BRIGHT,a),0.9*a),1.7,true)

# A small faceted burst, tightly confined to the contact normal. Impact
# speed decays while the bright nose and longer trailing edge separate.
func _sparks(fx: Flash,t: float,heavy: bool) -> void:
	var normal := fx.axis.normalized()
	if normal.is_zero_approx(): normal = Vector2.from_angle(fx.seed_angle)
	var a := 1.0-t
	var root := fx.origin
	var power := 1.45 if heavy else 1.0
	if fx.reduced: power *= 0.72
	var spread := 1.0-a*a*a
	var peak := 1.0-smoothstep(0.0,0.45,t)
	if not fx.reduced and not economy:
		pen.halo(root,(48+24*spread)*power,Color(fx.tint,a*a*0.73))
	if peak>0.01:
		var side := normal.orthogonal()
		var width := (19+19*peak)*power
		pen.edge(root-side*width,root+side*width,Color(fx.tint,peak*0.49),8*peak+1)
		pen.edge(root-side*width,root+side*width,Color(BRIGHT,peak),2.8)
		pen.edge(root-normal*12,root+normal*23,Color(BRIGHT,peak),2.6)
	if a<0.025: return
	var count := 7 if heavy else 4
	if economy: count = 4 if heavy else 2
	for j in count:
		var z := sin(fx.seed_angle+j*2.4)
		var angle := lerpf(-1.28,1.28,float(j)/(count-1))+0.21*z
		var axis := normal.rotated(angle)
		var tip := root+axis*(7+(59+24*z)*power*spread)
		var edge := axis.orthogonal()*(1.2+2.9*a)*power
		var tail := tip-axis*(6+30*a)*power
		var tip_ink := Color(BRIGHT,a)
		var base := Color(fx.tint,a)
		pen.tri(tail,tip-edge,tip+axis*6,Color(fx.tint,0.0),base,tip_ink)
		pen.tri(tail,tip+edge,tip+axis*6,Color(fx.tint,0.0),base,tip_ink)
		pen.edge(tip-axis*13*a,tip,tip_ink,1.3+1.3*a)

# Two thin, edge-on flares. The departing slit contracts, the landing
# opens in the direction of travel. Leave the hull centre unobstructed.
func _seam(fx: Flash, t: float) -> void:
	var arriving := fx.kind=="emerge"
	var a := 1.0-t
	var side := fx.axis.orthogonal()
	var base := fx.origin+fx.axis*5.0
	var arc := (1.0-a*a) if arriving else a*a
	var width := 65.0 if fx.reduced else 56.0+60.0*arc
	var depth := 11.0 if fx.reduced else 12.0+13.0*arc
	var ink := fx.tint
	var fade := Color(ink,0)
	var rim := PackedVector2Array()
	for j in 29:
		var phi := PI*(j/28.0-0.5)
		rim.append(base+side*width*sin(phi)+fx.axis*depth*cos(phi))
	var strength := 0.7 if fx.reduced else 1.0
	draw_colored_polygon(rim,Color(ink,0.24*a*strength))
	for glow in 3:
		draw_polyline(rim,Color(ink,(0.05+glow*0.065)*a*strength),float(25-10*glow),true)
	draw_polyline(rim,Color(BRIGHT,a*strength),2.3,true)
	if fx.reduced: return
	for sign_side: int in [-1,1]:
		var wing := side*sign_side
		var spoke := base+wing*(35+24*arc)
		var peak := spoke+fx.axis*(54.0+49.0*arc)
		draw_polygon(PackedVector2Array([base+wing*11,peak,base+wing*width]),PackedColorArray([Color(ink,0.48*a),fade,fade]))
		for j in 4:
			var tail := spoke+wing*j*10
			var head := tail+fx.axis*(26+(106-18*j)*arc)
			draw_polygon(PackedVector2Array([tail-wing*3*a,head,tail+wing*3*a]),PackedColorArray([Color(ink,0.9*a),fade,Color(BRIGHT,a)]))
			pen.disc(head,1.9*a,Color(BRIGHT,a))

# Keep the contact flash on the target and eject metal along its tangent.
func _ram_contact(fx: Flash, t: float) -> void:
	var p := fx.origin
	var flash := exp(-7.0*t)
	pen.halo(p,96*flash,Color(ICE,flash*0.75))
	pen.disc(p,12*flash,Color(BRIGHT,flash))
	var fade := 1.0-t
	for i in (12 if economy else 26):
		var side := 1 if i%2 else -1
		var axis := fx.axis.rotated(side*PI*0.5+0.61*sin(i*4.5+fx.seed_angle))
		var q := p+axis*(15+(89+54*sin(i*7.2))*(1-exp(-5*t)))
		var tip := q+axis.rotated(t*3)*23*fade
		var wing := (tip-q).orthogonal()*0.22
		var tone := Color(ICE if i%3 else Color("e79352"),fade)
		pen.tri(q,q.lerp(tip,0.3)+wing,tip,Color("101d29",fade),tone,Color(BRIGHT,fade))
		pen.tri(q,q.lerp(tip,0.3)-wing,tip,tone,Color("354f6c",fade),tone)

func _round_impact(fx: Flash, t: float) -> void:
	var spread := 1.0-exp(-5*t)
	var fade := 1.0-t
	var axis := fx.axis.normalized()
	if fx.facets&ECHO:
		for j in 2:
			var theta := axis.angle()
			pen.arc(fx.origin+axis*13*j,14+spread*38,Color(VIOLET,fade*0.78),2.2,theta-0.93,theta+0.93)
	if fx.facets&CRYSTAL:
		for i in (5 if fx.facets&COMPACT or economy else 11):
			var dir := axis.rotated(1.57*sin(i*2.31+fx.seed_angle))
			var p := fx.origin+dir*spread*(51+27*cos(i*8.9))
			var spin := dir.rotated(3.5*t)
			var wing := spin.orthogonal()*4*fade
			var end := p+spin*19*fade
			pen.tri(p-wing,p+wing,end,Color("278da0",fade),Color("7dffdc",fade),Color(BRIGHT,fade))
			pen.edge(p+wing,end,Color(BRIGHT,fade),1.4)

func _draw() -> void:
	pen.c = self
	pen.pixel = clampf(1.0/maxf(0.01,get_screen_transform().x.length()),0.8,2.4)
	var count := 0
	# Give the most recent kill full geometry. Older blasts retain their
	# shock fronts and fading cores, even in the 1500-projectile stress sample.
	for index in range(events.size()-1,-1,-1):
		var fx := events[index]
		var t := fx.age/fx.life
		var a := 1.0-t
		var spread := 1.0-a*a
		var p := fx.origin
		var c := fx.tint
		var dir := fx.axis
		var angle := dir.angle()
		match fx.kind:
			"phase","stagger","collapse","sever","crack":
				pen.flush()
				if fx.kind=="stagger" and fx.radius>0:
					var reach := fx.radius+23+a*a*(49 if fx.reduced else 153)
					for j in 4:
						var v := Vector2.from_angle(PI*0.25+j*PI/2)
						var tip := p+v*reach
						var wing := v.orthogonal()*27
						var arc := PackedVector2Array([tip+wing+v*21,tip,tip-wing+v*21])
						draw_polyline(arc,Color("070d1d",0.80*a),9.0,true)
						draw_polyline(arc,Color(c,a),5.2,true)
						pen.edge(tip,tip+v*37*a,Color(BRIGHT,a),2.9)
					continue
				if fx.kind=="sever" and fx.encounter!="":
					finale.sever(self,fx.encounter,p,angle,t,fx.reduced,fx.bell_link)
					continue
				if fx.kind=="collapse" and fx.encounter!="":
					finale.render(self,fx.encounter,p,fx.angle,t,fx.anchors,fx.reduced)
				var large := fx.kind in ["collapse","phase","stagger"]
				var scale := (1.55 if fx.kind=="collapse" else 1.40) if large else 0.64
				if fx.reduced: scale *= 0.54
				var radius := (16+137*spread)*scale
				blasts.multimesh.set_instance_transform_2d(count,Transform2D(0.0,p).scaled_local(Vector2.ONE*scale))
				blasts.multimesh.set_instance_color(count,Color(c,a))
				count += 1
				pen.edge(p-Vector2.RIGHT*radius*2,p+Vector2.RIGHT*radius*2,Color(c,0.42*a*a),maxf(1.0,a*9))
				for i in (32 if large and not fx.reduced and fx.encounter.is_empty() else 11):
					var v := Vector2.from_angle(i*2.4+fx.seed_angle)
					var rad := radius*(0.58+0.12*((i*7)%10))
					var pos := p+v*rad
					var end := pos+v*(17+36*(i%4))*a*a*scale
					pen.edge(pos,end,Color(c,a*0.42),1+5*a)
					pen.edge(pos.lerp(end,0.30),end,Color(BRIGHT,a),1.5)
					# A rigid shard spins as a unit. Rotating just its base
					# makes all three vertices collinear at a quarter turn.
					if large and i%2==0 and a>0.035:
						var shard := v.rotated(t*(2+i%4))
						var n := shard.orthogonal()*a*9
						pen.tri(pos-n,pos+n,pos+shard*26*a,Color(c,0.64*a),Color(c,0.64*a),Color(c,0.64*a))
				for i in 9:
					var theta := i*TAU/9.0+t*0.76
					pen.arc(p,radius,Color(c,a),1+a*3,theta,theta+0.43*a+0.14)
					if large: pen.arc(p,radius*1.52,Color(BRIGHT,0.6*a*a),1.8,theta,theta+0.54)
			"graze":
				for j in 5:
					var v := dir.rotated(0.21*(j-2))
					var dest := p+v*(19+spread*(24+j*12))
					pen.edge(dest,dest+v*27*a,Color(c,a),1.0+a*2)
			"slipgate","clock","bloom":
				for i in 6:
					var start := angle+i*TAU/6-0.76*t
					pen.arc(p,22+154*spread,Color(c,a),1.3+4*a,start,start+a*0.74)
			"blocked":
				pen.arc(p-dir*32,33+spread*8,Color(c,a),2+a*3,angle-0.71,angle+0.71)
				for side: int in [-1,1]:
					var q := p+dir.orthogonal()*side*39*spread
					pen.edge(q,q+dir*13*a,Color(BRIGHT,a),1.8)
			"nova":
				# Three broken arcs trace the real area of the third hit.
				var extent := 175.0*(1-exp(-8*t))
				for j in 3:
					var start := fx.seed_angle+j*TAU/3.0
					pen.arc(p,extent,Color("ffbd62",a*0.84),2+2*a,start,start+1.62)
					if not fx.reduced and not economy:
						pen.arc(p,extent*0.88,Color(BRIGHT,0.46*a),2,start+0.28,start+1.38)
				# The instance colour selects the faceted shock in the shared batch.
				blasts.multimesh.set_instance_transform_2d(count,Transform2D(0.0,p).scaled_local(Vector2.ONE*1.45))
				blasts.multimesh.set_instance_color(count,Color(1,0,1,a))
				count += 1
				for j in (8 if fx.reduced else 16):
					var v := Vector2.from_angle(fx.seed_angle+2.4*j)
					var r := 14+((j*43)%111+90)*spread
					var end := p+v*r+v.orthogonal()*sin(j*7.1)*t*21
					var root := end-v*(3+29*a*a)
					var edge := v.orthogonal()*(0.8+2.6*a)
					pen.tri(root+edge,root-edge,end,Color("c67e3f",a*0.74),Color("c67e3f",a*0.74),Color("c67e3f",a*0.74))
					pen.edge(root.lerp(end,0.28),end,Color("fff3cd",a),1.1+1.2*a)
			"slam","dash_hit":
				var r := 17+spread*(154 if fx.kind=="slam" else 99)
				_sparks(fx,t,true)
				if not fx.reduced and not suppress_ram_flash: _ram_contact(fx,t)
				# A pair of swept pressure fronts with a gap on the ship side.
				for side: int in [-1,1]:
					var start := angle+side*(0.69+0.33*t)
					var end := start+side*1.95*a
					pen.arc(p,r,Color(c,a*a*0.36),2+13*a,start,end)
					pen.arc(p,r,Color(BRIGHT,a),1+3*a,start,end)
					pen.arc(p,r*0.78,Color(c,a*0.72),1+3*a,start,end)
					for i in 4:
						var n := Vector2.from_angle(start+side*i*0.48)
						pen.edge(p+n*r*0.87,p+n*r*(1.02+0.31*a),Color(c,a),2*a+1)
			"turn":
				# Leave a cut star at the bend while the gilded wings travel on.
				for j in 4:
					var axis := dir.rotated(0.7854+PI*0.5*j)
					var length: float = (46.0 if fx.reduced else 48.0+56*spread)*a
					var base := p+axis*(14+24*t)
					if length<0.3: continue
					pen.tri(base-axis.orthogonal()*6,base+axis*length,base+axis.orthogonal()*6,Color(c,0.78*a),Color(c,0.78*a),Color(c,0.78*a))
					pen.edge(base,base+axis*length*0.75,Color(BRIGHT,a),3.8*a)
			"depart","emerge":
				pen.flush()
				_seam(fx,t)
			"warp","parry":
				for i in 3:
					var r := 33+spread*(96 if fx.kind!="parry" else 24)-i*8
					pen.arc(p,r,Color(c,a*(1.0-i*0.28)),1+3*a,angle-1.28,angle+1.28)
			"hit","weak":
				if fx.kind=="weak":
					# A cut gold star reads differently from an incoming circular shot.
					var flare := Color("ffbf4e",a)
					var light := Color("fff5ce",a)
					for i in 4:
						var ray := Vector2.from_angle(angle+PI/2*i)
						var edge := ray.orthogonal()*(2.0+3.8*a)
						var reach := (20.0 if i%2==0 else 47.0)*a
						pen.tri(p-edge,p+edge,p+ray*reach,light,light,flare)
						pen.arc(p,6+spread*28,flare,1.8,ray.angle()-0.47,ray.angle()+0.47)
				if fx.facets and not fx.reduced: _round_impact(fx,t)
				_sparks(fx,t,false)
				pen.disc(p,8*a,Color(BRIGHT,a))
				pen.arc(p,6+spread*19,Color(c,a),1.6,angle-1.18,angle+1.18)
			"drift":
				for side: int in [-1,1]:
					var arc := angle+side*PI/2
					pen.arc(p,68+spread*42,Color(c,a),1+3*a,arc-0.55*a,arc+0.55*a)
			"boost":
				var arc := 1.22*a
				for side: int in [-1,1]:
					var from := angle+side*2.1
					pen.arc(p,32+spread*62,Color(c,a*0.78),1+2*a,from-arc*0.45,from+arc*0.45)
			"shield","armor","break":
				var r := Duel.HIT_RADIUS
				var wave := 0.20+spread*1.55
				for side: int in [-1,1]:
					var center := angle+wave*side
					pen.arc(p,r,Color(c,a),2+3*a,center-0.4*a,center+0.4*a)
				pen.arc(p,r-1,Color(c,0.29*a),11*a,angle-0.85,angle+0.85)
				var contact := p+dir*r
				if not fx.reduced and not economy: pen.halo(contact,44*a,Color(c,0.83*a))
				pen.arc(p,r,Color(BRIGHT,0.94*a),2.4,angle-0.27*a,angle+0.27*a)
				pen.disc(contact,6*a,Color(BRIGHT,a))
				if fx.kind=="break":
					pen.flush()
					_shards(fx,a,spread)
				if fx.kind=="armor":
					pen.disc(p,26,Color(c,0.40*a))
					_fracture(fx,a,spread,7,13)
			"ready":
				for i in 8:
					var dir_in := Vector2.from_angle(angle+i*TAU/8)
					var tip := p+dir_in*(22+106*a*a)
					pen.edge(tip,tip+dir_in*29*a,Color(c,a),3)
					pen.disc(tip,3*a,Color(BRIGHT,a))
			"pulse":
				var r := lerpf(82.0,17.0,minf(t*3.2,1.0)) if t<0.32 else 17.0+116*smoothstep(0.32,1.0,t)
				for i in 6:
					var start := angle+i*TAU/6+t*0.6
					pen.arc(p,r,Color(c,a),1.5+3*a,start,start+0.80)
					var v := Vector2.from_angle(start)
					pen.edge(p+v*r,p+v*(r+15*a),Color(BRIGHT,a),2.3)
				pen.disc(p,23*a,Color(c,0.3*a))
			"win","loss":
				blasts.multimesh.set_instance_transform_2d(count,Transform2D(0.0,p))
				blasts.multimesh.set_instance_color(count,Color(c,a))
				if count==0:
					pen.flush()
					_pieces(fx,a,spread)
					_fracture(fx,a,spread,13,25)
				count += 1
	pen.flush()
	blasts.multimesh.visible_instance_count = count

func _fracture(fx: Flash, a: float, spread: float, count: int, radius: float) -> void:
	for i in count:
		var v := Vector2.from_angle(fx.seed_angle+i*TAU/count)
		var speed := 36+((i*41)%73)
		var p := fx.origin+v*(radius+speed*spread)-fx.axis*spread*17
		var shard := v.rotated(spread*(i%5-2)*1.2)
		var edge := shard.rotated(PI/2)*(3+8*a)
		if i%3==1 and a>0.04:
			pen.tri(p-edge,p+edge,p+shard*(10*a),Color(fx.tint,0.55*a),Color(fx.tint,0.55*a),Color(fx.tint,0.55*a))
		pen.edge(p-edge,p+edge,Color(fx.tint,a),1.2+1.5*a)
		if i%2==0: pen.edge(p+edge,p+edge-shard*9,Color(BRIGHT,a*0.8),1.6)
