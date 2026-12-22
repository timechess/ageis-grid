extends "BossFlight.gd"

# The dragon's spine samples travelled distance, not elapsed frames. Broken
# joints stay in the path but permanently stop colliding and firing.
const LINKS := 10
const PITCH := 140.0
# Ten vertebrae and the skull tile one complete circumference.
const RING := PITCH*(LINKS+1)/TAU
const LAP := 107
const FURNACE := 163
var spine: Array[Vector2] = []
var path: Array[Vector2] = []
var joints: Array[Unit] = []
var start_pos := Z
var destination := Z
var tangent := X
var halo := Z
var theta := 0.0
var wound := 0
var surge := 0.0
var jaws := 0.0
var gap := -1
var last_relay := -1
var shared := 0
var forming := false
var approach := 0
var lap_time := 0
var seal: Zone
# The two halves of the same travelling front. Its lane and direction lock
# when the forecast appears. A subsequent sever can only widen the lane.
var gate: Array[Zone] = []
var sweep_axis := X
var gate_line := 0.0
var gate_edge := 0.0
var gate_radius := 0.0

func configure(d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["云游","衔尾","焚天"]
	color = Color("ff9051")
	core.p = Vector2(-arena.x*0.35,-arena.y*0.49)
	core.prev = core.p
	spine.append(core.p)
	path.append(core.p)
	for i in LINKS:
		var p := core.p+X*(i+1)*PITCH
		spine.append(p)
		path.append(p)
		var u := summon(d,"scale",p,Stats.PART_SHARE.scale if i<8 else Stats.LIGHT_SHARE.scale)
		u.solid = true
		u.joint = i
		u.radius = 69.0-minf(22.0,i*1.8) if i!=9 else 47.0
		u.weak = i%2==1
		joints.append(u)
	focus_point = core.p

func cleanup(_d: Variant) -> void:
	# Neither a phase transition nor stagger grows lost vertebrae back.
	for u in joints: u.alarm = 0
	forming = false
	seal = null
	gate.clear()
	lap_time = 0
	surge = 0.0

func aim_coil() -> void:
	start_pos = core.p
	halo = inside(predict(0.64),RING+155)
	theta = (core.p-halo).angle()
	destination = halo+Vector2.from_angle(theta)*RING

func change_phase(d: Variant) -> void:
	super.change_phase(d)
	if phase==2:
		# Use the phase change to swoop into position. The ship can leave
		# the announced circle during this harmless movement.
		forming = true
		aim_coil()

func approach_ring(progress: float) -> void:
	core.p = start_pos.lerp(destination,smoothstep(0,1,progress))
	if core.p!=core.prev: turn_to(axis(core.prev,core.p),0.115)

func observe(_d: Variant, _ship: Model) -> void:
	if forming and transition>0:
		var duration := transition_ticks()
		approach_ring((duration+1.0-transition)/duration)
		update_spine()

func hint() -> String:
	if field_live(): return super.hint()
	if forming: return "龙首即将衔尾，先离开金环或瞄准金色脊节"
	if not gate.is_empty() and gate[0].age<gate[0].windup+gate[0].duration:
		return "焚天火门    ·    青色缺口贯通两侧，断节越多，缺口越宽"
	if not stun and not transition and action=="coil":
		if seal and seal.active(): return "炉心喷发，绕到圈外攻击龙首"
		if lap_time>=LAP-22 and seal and seal.age<seal.windup:
			return "从断节缺口冲出火圈" if wound>0 else "击碎金色脊节突围"
	return super.hint()

func update_spine() -> void:
	if path[0].distance_squared_to(core.p)>144.0: path.push_front(core.p)
	spine[0] = core.p
	var i := 0
	var covered := 0.0
	var a := core.p
	for index in LINKS:
		var goal := (index+1)*PITCH
		while i<path.size() and covered+a.distance_to(path[i])<goal:
			covered += a.distance_to(path[i])
			a = path[i]
			i += 1
		if i<path.size(): spine[index+1] = a.move_toward(path[i],goal-covered)
		else: spine[index+1] = a+X*(goal-covered)
	if path.size()>i+3: path.resize(i+3)

func open_gate(d: Variant) -> void:
	# Cut across the pilot's established course. A hovering ship gets a
	# lateral offset on the opposite side of the arena centre.
	sweep_axis = X if absf(drift.x)>absf(drift.y)*1.3 else Vector2.DOWN
	var sign_in := signf(drift.dot(sweep_axis))
	if absf(drift.dot(sweep_axis))<120: sign_in = float(turn)
	sweep_axis *= -sign_in
	var across := sweep_axis.orthogonal()
	gate_edge = arena.dot(sweep_axis.abs())-38
	var extent := arena.dot(across.abs())
	var lateral := focus.dot(across)
	var offset := -signf(lateral) if absf(lateral)>82 else float(turn)
	gate_line = clampf(lateral+offset*335,320-extent,extent-320)
	var span := ceili(2*gate_edge/20.0)
	length = maxi(length,windup+span+18)
	for i in 2:
		var z: Zone = d.zone("fire_gate",core,Zone.Shape.RAIL,Z,Z,29,windup,span)
		z.hurt_scale = 1.18
		gate.append(z)
	sweep_gate(0)

func sweep_gate(frame: int) -> void:
	if gate.is_empty(): return
	var along := lerpf(-gate_edge,gate_edge,clampf(frame/float(gate[0].duration-1),0.0,1.0))
	var across := sweep_axis.orthogonal()
	var extent := arena.dot(across.abs())
	gate_radius = 146.0+wound*24.0
	for i in 2:
		var side := 1.0 if i else -1.0
		gate[i].a = sweep_axis*along+across*(gate_line+side*gate_radius)
		gate[i].b = sweep_axis*along+across*(extent+52)*side

func phase_attack(d: Variant, pilot: Vector2) -> void:
	# Earlier severed joints widen both scale-shaped shelters.
	var reach := (190.0 if phase==2 else 173.0)+wound*11
	var distance := maxf(415,pilot.length())
	var v := axis(Z,pilot).rotated(turn*minf(0.81,475.0/distance))
	var center := inside(v*distance,reach+12)
	forecast(d,"逆鳞焚天" if phase==2 else "万鳞天火","进入青色鳞甲，断脊可扩大安全区" if phase==2 else "避开落鳞，躲入青色鳞甲挡住天火",Zone.Shape.SHELTERS,center,-center,reach)
	phase_field.voice_at = center*0.36
	start_pos = core.p
	if phase==3:
		# Exit between the two scales. Travel at least one whole body length
		# down the centre before the downbeat, including on narrow screens.
		tangent = axis(-center,center).orthogonal()*turn
		var limit := arena-Vector2.ONE*(radius+51)
		var reach_ := minf(908,minf(limit.x/maxf(0.001,absf(tangent.x)),limit.y/maxf(0.001,absf(tangent.y))))
		destination = tangent*reach_
		focus_point = -tangent*maxf(reach_+102,LINKS*PITCH+93-reach_)

func phase_cues(frame: int, play: Callable) -> void:
	super.phase_cues(frame,play)
	if frame==beat(phase): play.call("dragon_draw",core.p)

func phase_step(d: Variant, _ship: Model, frame: int) -> void:
	var z := phase_field
	jaws = smoothstep(z.windup-56,z.windup,frame)
	if phase==2: return
	# The dragon arcs across the battle while its remaining pairs shed
	# burning scales. A pair lost on a previous shell removes a whole lane.
	if frame==1:
		var up := axis(z.b,z.a)
		for j in 5:
			if joints[2*j].hp<=0: continue
			var flank := 1 if j%2 else -1
			var n := up.orthogonal()*flank
			var p := n*(z.reach+106.0+floori(j*0.5)*235)
			var length_ := arena.length()+210
			var start := p+up*length_*flank
			var dart := phase_rail(d,"scale_fall",start,2*p-start,58,beat(2.0+j*0.53),38,58,"dragon_spit" if j%2==0 else "")
			dart.flight = true
			dart.voice_at = p.clamp(-arena*0.7,arena*0.7)
	var turn_at := beat(1.75)
	if frame<turn_at:
		var arc_ := inside((start_pos+focus_point)*0.5+z.a.normalized()*turn*534,73)
		core.p = start_pos.bezier_interpolate(arc_,arc_,focus_point,smoothstep(0,turn_at,frame))
	else:
		core.p = focus_point.lerp(destination,smoothstep(turn_at,z.windup,frame))
	if core.p.distance_squared_to(core.prev)>0.01: turn_to(axis(core.prev,core.p),0.15)
	if frame>z.windup-32: turn_to(axis(core.p,Z),0.19)
	update_spine()

func next_skill(d: Variant) -> void:
	gate.clear()
	var key := choose({"hunt":2.7 if drift.length()>370 else 0.8,
		"coil":2.9 if still>25 or range_to_ship<530 else 0.5,
		"breath":2.3 if range_to_ship>645 else 1.0,"cross":2.2 if phase==3 else 0.45})
	if sequence==0: key = ["","hunt","coil","cross"][phase]
	start_pos = core.p
	focus_point = predict(0.57)
	tangent = axis(core.p,focus_point)
	match key:
		"hunt":
			cast(key,"追云噬尾","避开龙首，瞄准任一金色脊节",62,190)
			destination = inside(focus_point+tangent*580,120)
			if destination.distance_to(core.p)<520: destination = inside(-core.p,120)
			tangent = axis(core.p,destination)
		"coil":
			approach = 0 if forming else 53
			if not forming: aim_coil()
			forming = false
			cast(key,"衔尾天牢","龙身将合拢，打断金色脊节后穿过缺口",approach+61,approach+233)
			if orbit_sign(): turn = -orbit_sign()
			seal = d.zone("furnace",core,Zone.Shape.DISK,halo,Z,159,approach+FURNACE,27)
			seal.visible_from = approach+45
			seal.hurt_scale = 1.08
		"breath":
			cast(key,"熔金吐息","龙息从口中逐道喷出，切向侧后方",74,212,"dragon_spit")
			for i in (3 if phase<3 else 5):
				var j := i-(1 if phase<3 else 2)
				var v := tangent.rotated(turn*j*0.42)
				var z: Zone = d.zone("fang",core,Zone.Shape.RAIL,core.p+v*92,core.p+v*arena.length()*1.84,37,windup+i*17,37)
				z.visible_from = i*14
				z.hurt_scale = 1.1
				if i>0:
					z.rail_cue = "dragon_spit"
					z.voice_at = core.p+v*359
		"cross":
			cast(key,"焚天火门" if phase==3 else "天门乱星","看清发光鳞片，沿弹列间隙穿行",63,186)
			if phase==3: open_gate(d)
			var delta := axis(core.p,focus)
			destination = inside(focus+delta*400+delta.orthogonal()*turn*680,160)
			for u in joints:
				if u.hp<=0 or not u.weak: continue
				u.alarm = windup
				u.lock = axis(u.p,predict(0.26))

func position_at(cast_tick: int) -> Vector2:
	var t := cast_tick-windup
	match action:
		"hunt":
			return start_pos.lerp(destination,smoothstep(0,1,clampf(t/94.0,0,1)))
		"coil":
			var lap := cast_tick-approach
			if lap<=0: return start_pos.lerp(destination,smoothstep(0,1,cast_tick/float(maxi(1,approach))))
			var path_time := minf(lap,LAP)+maxf(lap-LAP,0)*0.41
			return halo+Vector2.from_angle(theta+turn*TAU*path_time/LAP)*RING
		"cross":
			var n := axis(start_pos,destination).orthogonal()
			var control := inside(start_pos.lerp(destination,0.48)+n*turn*720,120)
			return start_pos.bezier_interpolate(control,control,destination,smoothstep(0.0,1.0,t/114.0))
	return Vector2.INF

func execute(d: Variant, _ship: Model) -> void:
	var t := skill_tick-windup
	jaws = lerpf(jaws,1.0 if t>=-35 and t<(83 if action=="breath" else 29) else 0.0,0.12)
	surge = lerpf(surge,1.0 if action=="hunt" and t>=0 and t<90 else 0.0,0.08)
	match action:
		"hunt":
			if t<=0: turn_to(tangent,0.061)
			else:
				core.p = position_at(skill_tick)
				if t in [22,52,82]:
					for side: int in [-1,1]:
						var v := tangent.orthogonal()*side
						fan(d,core.p+v*110,v,phase+1,0.30,552,-side*0.011)
				if t>=95: turn_to(axis(core.p,focus),0.042)
		"coil":
			lap_time = skill_tick-approach
			if lap_time<=0:
				approach_ring(skill_tick/float(approach))
			else:
				# The last section deliberately slows so a moving gap can
				# be threaded. All collision bodies still sample real travel.
				core.p = position_at(skill_tick)
				if lap_time in [61,105,149]:
					var v := axis(halo,core.p)
					fan(d,core.p+v*85,v,5,0.31,526)
				if lap_time==LAP: d.cue_at("pin",halo)
				if lap_time==FURNACE:
					core.exposed = maxi(core.exposed,62)
					d.cue_at("cast",halo)
				if core.p!=core.prev: turn_to(axis(core.prev,core.p),0.16)
		"breath":
			var count := 5 if phase==3 else 3
			var index := clampf(t/17.0,0,count-1)-(count-1)*0.5
			turn_to(tangent.rotated(index*turn*0.42),0.075)
			if t>=(count-1)*17+37:
				slide(inside(core.p+tangent.orthogonal()*turn*270,140),390)
				if t==105: core.exposed = 51
		"cross":
			sweep_gate(t)
			if t<=0:
				turn_to(axis(core.p,destination))
				for u in joints:
					if u.alarm>0: u.alarm -= 1
				if t==0:
					for u in joints:
						if u.hp<=0 or not u.weak: continue
						for j: int in [-1,0,1]:
							d.round_at(u.p,u.lock.rotated(j*0.24),205,d.Path.IGNITE)
			else:
				core.p = position_at(skill_tick)
				if core.p!=core.prev: turn_to(axis(core.prev,core.p),0.16)
				if phase==3 and t%28==0:
					var v := axis(core.p,focus)
					fan(d,core.p,v,5,0.34,480,turn*0.013)
	update_spine()

func part(_d: Variant, u: Unit, _ship: Model) -> void:
	u.p = spine[u.joint+1]
	u.face = axis(u.p,spine[u.joint])
	if u.weak: u.spin = time*0.07+u.joint*0.21

func resistance(u: Unit, kind: int, side: Vector2, derived: bool) -> float:
	var factor := super.resistance(u,kind,side,derived)
	if u==core and not core.exposed:
		# Each intact pair braces the skull. Breathing opens the throat.
		if action!="breath" or skill_tick<windup:
			factor *= 1.0-0.092*(5-wound)
	if u.owner==core and kind==Duel.Source.IMPACT and derived: factor *= 0.42
	return factor

func receive(d: Variant, u: Unit, amount: int) -> void:
	if u==core:
		super.receive(d,u,amount)
		return
	if transition>0 or u.hp<=0: return
	var hit := mini(amount,u.hp)
	if u.part_slot>=0: hit = queue_hit(u,hit,d.secondary_break)
	else: super.receive(d,u,hit)
	# An area hit may destroy several physical scales. Only the strongest
	# linked hit on this frame transfers to the shared spine.
	if last_relay!=time:
		last_relay = time
		shared = 0
	var pulse := roundi(hit*0.58)
	if core.hp>0 and pulse>shared:
		if u.part_slot>=0: part_hits[u.part_slot][1] += pulse-shared
		else: super.receive(d,core,pulse-shared)
		shared = pulse

func inherit_gap(u: Unit) -> void:
	u.hp = 0
	u.dead = true
	var mate := joints[u.joint^1]
	mate.hp = 0
	mate.dead = true
	gap = u.joint&~1
	wound += 1

func destroyed(d: Variant, u: Unit) -> void:
	if u.k!="scale": return
	inherit_gap(u)
	sever_feedback(d,u,u.face,Parts.RECOIL.scale,74 if wound in [2,4] else 0)
	if transition==0: core.exposed = maxi(core.exposed,57)

func collide(_d: Variant, _ship: Model, _start := _ship.pos) -> void:
	if gate.size()==2 and (gate[0].spent or gate[1].spent):
		gate[0].spent = true
		gate[1].spent = true
