extends "BossFlight.gd"

# A manta racing the ship. The golden vortex is a slipstream, not a bullet.
var start_pos := Z
var finish := Z
var lane := X
var gate := Z
var gate_ticks := 0
var wing := 0.0
var twin := false
var dash_time := 0
var ambush := false
var origin := Z
var apex := Z
const SPLIT := 81

func configure(d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["掠日","双重折光"]
	color = Color("5fe8dc")
	core.p = arena*Vector2(0.47,-0.32)
	core.prev = core.p
	finish = core.p
	dash_time = 49

func cleanup(d: Variant) -> void:
	super.cleanup(d)
	gate_ticks = 0
	ambush = false

func phase_attack(d: Variant, pilot: Vector2) -> void:
	# Two wings meet along an oblique lane across the pilot's flight path.
	var normal := Vector2(0.47*turn,1).normalized()
	var shift := -310.0 if pilot.dot(normal)>0 else 310.0
	var center := inside(pilot+normal*shift,175)
	forecast(d,"断光双翼","进入两翼之间的青色航道",Zone.Shape.LANE,center,normal,172,1.45)

func next_skill(d: Variant) -> void:
	# Once the pilot has demonstrated a wrap, the kite can cut across the
	# arena to the predicted exit. The arc locks before the pilot commits.
	var exit_guess := focus+drift.limit_length(900)*1.06
	ambush = wrap_memory>0 and (absf(exit_guess.x)>arena.x or absf(exit_guess.y)>arena.y)
	var move := choose({"dive":2.5 if still>32 or range_to_ship>830 else 0.6,
		"bank":5.0 if ambush else (2.4 if drift.length()>380 else 1.0),"molt":2.8 if range_to_ship<480 else 0.7})
	if sequence==0: move = "dive"
	ambush = ambush and move=="bank"
	twin = phase==2
	start_pos = core.p
	origin = core.p
	focus_point = predict(0.37)
	lane = axis(start_pos,focus_point)
	match move:
		"dive":
			cast(move,"折光俯冲" if not twin else "三重剪影","横切航线，随后高速穿过金环",63 if not twin else 54,198 if not twin else 175)
			var edge := arena-Vector2.ONE*128
			var step := (edge*lane.sign()-start_pos)/Vector2(lane.x if absf(lane.x)>0.001 else 0.001,lane.y if absf(lane.y)>0.001 else 0.001)
			var reach := minf(step.x if absf(lane.x)>0.001 else INF,step.y if absf(lane.y)>0.001 else INF)
			if reach<580:
				lane = axis(start_pos,-start_pos)
				reach = maxf(680,start_pos.length()*1.72)
			finish = inside(start_pos+lane*minf(1720,reach),128)
			gate = start_pos.lerp(finish,0.39)
			dash_time = clampi(roundi(start_pos.distance_to(finish)/31.0),23,55)
			if twin:
				for side: int in [-1,1]:
					var offset := lane.orthogonal()*side*318
					var z: Zone = d.zone("sun_echo",core,Zone.Shape.RAIL,start_pos+offset,finish+offset,19,windup+19,12)
					z.hurt_scale = 0.78
		"bank":
			cast(move,"逆风折翼","羽刃会回旋，切入翼根",49,182)
			if ambush:
				for i in 2: exit_guess[i] = wrapf(exit_guess[i],-arena[i],arena[i])
				focus_point = inside(exit_guess,163)
				call = "越界截弯"
				advice = "它在封堵穿屏出口，折返或换边"
				apex = inside(origin.lerp(focus_point,0.51)+axis(origin,focus_point).orthogonal()*turn*755,153)
				finish = focus_point
				d.zone("intercept",core,Zone.Shape.DISK,finish,Z,150,64,14)
				return
			if orbit_sign(): turn = -orbit_sign()
			apex = inside(focus_point+lane.orthogonal()*turn*800,160)
			finish = inside(focus_point+lane*700,170)
			if origin.distance_to(finish)<570: finish = inside(-origin,180)
		"molt":
			cast(move,"日冕落羽","从两束羽扇之间贴近",56,169)
			finish = inside(core.p-lane*330+lane.orthogonal()*turn*245,165)

# The gate can outlive the dive while the next skill is delayed.
func check_counter(d: Variant, ship: Model) -> void:
	if gate_ticks<=0: return
	gate_ticks -= 1
	if ship.pos.distance_to(gate)<115 and ship.vel.length()>260:
		ship.refuel(24)
		d.power(12)
		interrupt(d,118,gate)

func position_at(cast_tick: int) -> Vector2:
	var t := cast_tick-windup
	if action=="dive": return start_pos.lerp(finish,clampf(t/float(dash_time),0,1))
	if action=="bank": return origin.bezier_interpolate(apex,apex,finish,clampf(t/108.0,0,1))
	return Vector2.INF

func execute(d: Variant, ship: Model) -> void:
	var t := skill_tick-windup
	var diving := action=="dive" and t>=-24 and t<dash_time
	wing = lerpf(wing,1.0 if diving else 0.0,0.185)
	check_counter(d,ship)
	if stun: return
	match action:
		"dive":
			if t<=0:
				turn_to(lane)
			elif t<=dash_time:
				core.p = position_at(skill_tick)
				if t==roundi(dash_time*0.55):
					gate_ticks = 122
					signal_fx(d,"slipgate",gate,lane)
				if t%9==0:
					for side: int in [-1,1]:
						var dir := lane.orthogonal()*side
						d.round_at(core.p+dir*92,dir,405,d.Path.ARC,0.009*side)
			else:
				turn_to(axis(core.p,focus),0.047)
				if t==dash_time+22:
					fan(d,core.p,axis(core.p,predict(0.2)),5 if twin else 3,0.22,655)
					d.cue_at("launch",core.p)
		"bank":
			if t<0: turn_to(axis(core.p,apex))
			else:
				core.p = position_at(skill_tick)
				if core.p!=core.prev: turn_to(axis(core.prev,core.p),0.14)
				if t in [0,38,76]:
					var v := axis(core.p,predict(0.26))
					for side: int in [-1,1]:
						for i in (3 if twin else 2):
							d.round_at(core.p,v.rotated(side*(0.21+i*0.37)),670,d.Path.RETURN,-side*0.029)
		"molt":
			slide(finish,345)
			if t< -18: lane = axis(core.p,predict(0.18))
			turn_to(lane)
			if t in [0,30,60]:
				for side: int in [-1,1]:
					var wingtip := core.p+lane.orthogonal()*side*116
					fan(d,wingtip,lane.rotated(side*(0.48+t*0.003)),4 if twin else 3,0.16,660,-side*0.006)
				if twin and t==60:
					ripple(d,core.p,lane,58,68,0.82,1120)
