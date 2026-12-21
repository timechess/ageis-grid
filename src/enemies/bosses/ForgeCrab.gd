extends "BossFlight.gd"

# Slow armoured foundry. It deploys real breakable pincers before closing
# a gate, and samples the player's preferred orbit to lead the next shove.
var grip := 0.0
var exhaust := 0.0
var jaws: Array[Unit] = []
var origin := Vector2.ZERO
var aim := Vector2.LEFT
var claw_end: Array[Vector2] = []
var retreat := Vector2.ZERO
var fractured := 0
var heart := Vector2.ZERO

func configure(_d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["铸港","沸铁","开炉"]
	color = Color("ff8849")
	core.p = Vector2(arena.x*0.44,0)
	core.prev = core.p

func cleanup(d: Variant) -> void:
	super.cleanup(d)
	jaws.clear()
	claw_end.clear()
	grip = 0

func hint() -> String:
	if action=="clamp" and fractured==1 and stun<=0 and transition<=0:
		return "已断一钳    ·    击断另一侧可使巨螯失衡"
	return super.hint()

func phase_attack(d: Variant, pilot: Vector2) -> void:
	origin = core.p
	aim = Vector2.DOWN if phase==2 else X
	var limit := arena.dot(aim)-246
	var offset := clampf(pilot.dot(aim)*0.49-turn*210,-limit,limit)
	forecast(d,"千吨合模" if phase==2 else "十字连铸","避开上下压板，进入青色铸道" if phase==2 else "先避上下压板，再转入纵向铸道",Zone.Shape.LANE,aim*offset,aim,183,1.35)
	phase_field.voice_at = aim*offset
	if phase==3:
		phase_field.visible_from = beat(2.5)
		heart = Vector2(0,clampf(pilot.y*0.38+turn*148,255-arena.y,arena.y-255))

func press(d: Variant, field: Zone) -> void:
	# Slide from beyond the two edges to the exact die line. The moving
	# face arrives one tick before the solid press closes on the downbeat.
	var v := field.b
	var tangent := v.orthogonal()
	var span := arena.dot(tangent.abs())+75
	for side: int in [-1,1]:
		var edge := v*side
		var start := edge*(arena.dot(v.abs())+65)
		var finish := field.a+edge*(field.reach+51)
		var wall := phase_rail(d,"piston",start-tangent*span,start+tangent*span,51,field.windup-21,21,23,field.hurt_scale)
		wall.slide = (finish-start)/(wall.duration-1)
		wall.plate = field
		if side==1:
			wall.rail_cue = "valve"
			wall.voice_at = field.a

func phase_step(d: Variant, _ship: Model, frame: int) -> void:
	if frame==1:
		press(d,phase_field)
		if phase==3:
			var first: Zone = d.zone("lateral_press",core,Zone.Shape.LANE,heart,Vector2.DOWN,0,beat(2.5),7)
			first.passage = true
			first.reach = 218
			first.hurt_scale = 0.85
			first.rail_cue = "forge_hit"
			first.voice_at = heart
			press(d,first)
	var first_press := phase==3 and frame<=beat(2.5)+6
	var tick := beat(2.5) if first_press else phase_field.windup
	var gap := heart if first_press else phase_field.a
	var along := Vector2.DOWN if first_press else aim
	var base := along*signf(origin.dot(along)-gap.dot(along))*(arena.dot(along)-radius-42)
	var pose := smoothstep(0,beat(1.5),frame)
	var clamp_ := smoothstep(tick-25,tick,frame)*(1-smoothstep(tick,tick+15,frame))
	grip = clamp_
	exhaust = clamp_
	core.p = core.p.lerp(base,0.075*pose)
	turn_to(axis(core.p,gap),0.12)
	if frame==tick: d.style.visual.emit("crack",gap,along)

func next_skill(d: Variant) -> void:
	cleanup(d)
	fractured = 0
	origin = core.p
	var selected := choose({
		"clamp":4.0+int(range_to_ship<640)*4+int(orbit_sign()!=0)*3,
		"tamp":3.0+int(still>45)*7+int(wrap_memory>0)*3,
		"boil":3.3+int(range_to_ship>730)*5,
		"charge":2.6+phase*0.85+int(absf(orbit_bias)>0.65)*3})
	if sequence==0: selected = ["clamp","charge","boil"][phase-1]
	aim = axis(core.p,predict(0.52))
	retreat = inside(origin-aim*140+aim.orthogonal()*turn*365,radius+26)
	match selected:
		"clamp":
			cast("clamp","熔铸钳门","击断一侧钳臂可撤去对应封锁",88,199)
			var center := inside(predict(0.65),288)
			for side: int in [-1,1]:
				var p := inside(center+aim.orthogonal()*side*263,92)
				var arm := summon(d,"vise",core.p+aim.orthogonal()*side*105,Stats.PART_SHARE.vise)
				arm.home = arm.p
				arm.flank = side
				arm.face = aim
				claw_end.append(p)
				jaws.append(arm)
				var cross := aim.rotated(-side*0.24)
				var z: Zone = d.zone("forge",arm,Zone.Shape.RAIL,p-cross*1500,p+cross*1500,38,windup+side*9,42)
				z.visible_from = 33
				z.hurt_scale = 1.31
		"tamp":
			cast("tamp","连环锻击","锤面交替转向，沿短边冲出去",64,219,"")
		"boil":
			cast("boil","沸铁轮舞","顺着熔臂旋转，贴近排气口反击",61,255,"valve")
			var count := 3 if phase==3 else 2
			for j in count:
				var v := aim.rotated(j*TAU/count-turn*0.65)
				var z: Zone = d.zone("smelter",core,Zone.Shape.RAIL,core.p+v*292,core.p+v*1090,44,windup,135)
				z.pivot = core.p
				z.spin = turn*0.019
				z.hurt_scale = 1.10
		"charge":
			cast("charge","破堤冲压","避开冲压线，追击裸露的炉心",77,203,"piston_drive")
			heart = inside(origin+aim*minf(1490,range_to_ship+490),radius+19)
			var z: Zone = d.zone("ram_rail",core,Zone.Shape.RAIL,origin,heart,91,77,32)
			z.hurt_scale = 1.42

func observe(_d: Variant, _ship: Model) -> void:
	exhaust = move_toward(exhaust,0.0,0.018)
	grip = move_toward(grip,0.0,0.033)

func position_at(cast_tick: int) -> Vector2:
	if action=="charge": return origin.lerp(heart,smoothstep(0,32,cast_tick-windup))
	return Vector2.INF

func execute(d: Variant, _ship: Model) -> void:
	var f := skill_tick
	turn_to(aim if f<=windup else axis(core.p,focus),0.049)
	match action:
		"clamp":
			if f==windup:
				grip = 1.0
				for arm in jaws:
					if arm.hp>0: fan(d,arm.p,aim,4+phase,0.23,385,arm.flank*0.005)
			if f==windup+47:
				for arm in jaws:
					if arm.hp>0: fan(d,arm.p,axis(arm.p,focus),3,0.26,510)
		"tamp":
			if f<136 and (f-1)%42==0:
				var hit := predict(0.36+0.05*phase)
				var direction := aim if f%4==1 else aim.orthogonal()
				var z: Zone = d.zone("slag",core,Zone.Shape.PRESS,hit,direction,0,windup,22)
				z.reach = 236+phase*21
				z.breach = 96+phase*8
				z.hurt_scale = 1.24
				z.rail_cue = "forge_hit"
				d.cue_at("forge_lock",hit)
			if f>=64 and (f-64)%42==0:
				grip = 1
				fan(d,core.p,axis(core.p,focus),phase+2,0.31,421,0.004*turn)
			slide(retreat,213)
		"boil":
			if f>windup and f<206 and (f-windup)%13==0:
				exhaust = 1.0
				for j in (3+phase):
					var a := aim.rotated(j*TAU/(3+phase)+turn*f*0.012)
					d.round_at(core.p+a*75,a,296+phase*28,d.Path.ARC,turn*0.006)
			if f==128:
				core.exposed = 92
				d.cue_at("valve",core.p)
		"charge":
			if f>=windup and f<=windup+32:
				grip = 1
				exhaust = 1
				core.p = position_at(f)
				if f%7==0:
					for side: int in [-1,1]:
						d.round_at(core.p,aim.orthogonal()*side,307,d.Path.BLOOM,0.41*side)
			elif f==windup+33:
				core.exposed = 73
				signal_fx(d,"crack",heart,-aim)
	# Contact with a weak point or vent never disables aim for the next cast.
	if f>=length-40: slide(retreat,225)

func part(_d: Variant, u: Unit, _ship: Model) -> void:
	if u.k!="vise" or claw_end.size()!=2: return
	var pos := claw_end[int(u.flank>0)]
	var span := smoothstep(0,39,skill_tick)
	if action=="clamp": span *= 1.0-smoothstep(158,198,skill_tick)
	u.p = u.home.lerp(pos,span)

func destroyed(d: Variant, u: Unit) -> void:
	if u.k!="vise": return
	fractured += 1
	core.exposed = maxi(core.exposed,68)
	sever_part(d,u,u.face,102 if fractured>=2 else 0)

func resistance(u: Unit, kind: int, side: Vector2, derived: bool) -> float:
	var factor := super.resistance(u,kind,side,derived)
	if u==core and core.exposed==0 and action=="clamp" and not fractured and skill_tick<windup:
		factor *= 0.76 if side.dot(core.face)>0 else 1.20
	return factor
