extends "BossFlight.gd"

# The orrery never moves the player. Its clock records a sparse flight path
# and replays it backwards, splitting each jump across the world seam.
var recording: Array[Vector2] = []
var echo: Array[Vector2] = []
var ghost := Z
var ghost_dir := X
var ghost_active := false
var ghost_spent := false
var hands: Array[Zone] = []
var theta := 0.0
var sweep := 0.0
var sweep_dir := 1
var second_hand: Zone
var heart: Zone
var hand_origin := 0.0
var hand_sign := 1
const ECHO_FRAMES := 130
const ECHO_RADIUS := 39.0
const CATCH_ARC := 1.82
const CATCH_START := 48
const CATCH_SPAN := 46
var shutters := 0.0
var chime := 0
var toll := 0
var mirror_in := 0
var eclipse := 0.0
var rim := Z
var destination := Z
var hand_time := 0.0
var pending := 0
var sealed := false
var reversed := false
var rewind_left := 0
var rewind_path: Array[Vector2] = []

func configure(_d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["初刻","逆行","永夜十二响"]
	color = Color("ffcf74")
	core.p = Vector2(0,-arena.y*0.27)
	core.prev = core.p
	destination = core.p

func observe(d: Variant, ship: Model) -> void:
	if transition>0 and phase_field:
		# The core is intangible while it docks with the fixed world dial.
		# Bring it home on the first beat, without dragging the refuge.
		core.p = destination.lerp(phase_field.a,smoothstep(0,32,phase_field.age+1))
	if time%3==1:
		recording.push_front(ship.pos)
		if recording.size()>65: recording.pop_back()
	hand_time += (-0.006 if phase==2 else 0.004)*(1.8 if phase==3 else 1.0)
	shutters = lerpf(shutters,1.0 if transition>0 or stun>0 else 0.0,0.075)
	eclipse = lerpf(eclipse,1.0 if phase==3 else 0.0,0.025)
	if mirror_in>0:
		mirror_in -= 1
		if mirror_in==0:
			d.mirror = true
			# Yesterday's Route turns the dial on its existing cast frame.
			if skill_tick+1==windup and not release_cue.is_empty():
				d.style.visual.emit("clock",core.p,X)
			else:
				signal_fx(d,"clock",core.p,X)
	chime = maxi(0,chime-1)
	rewind_left = maxi(0,rewind_left-1)

func cleanup(d: Variant) -> void:
	settle(d,1)
	sealed = false
	super.cleanup(d)
	echo.clear()
	hands.clear()
	reversed = false
	rewind_left = 0
	rewind_path.clear()
	second_hand = null
	heart = null
	ghost_active = false
	mirror_in = 0
	d.mirror = false
	toll = 0
	chime = 0

func phase_attack(d: Variant, pilot: Vector2) -> void:
	# Snap to the next hour, then hold the exact same safe sector until impact.
	destination = core.p
	var hour := TAU/12.0
	var index := roundi(pilot.angle()/hour)
	var step := 1 if phase==2 else -2
	var direction := Vector2.from_angle((index+step)*hour)
	forecast(d,"逆拨合针" if phase==2 else "零时日蚀","双针向内合拢，进入青色扇区" if phase==2 else "避开交替报时的刻度，进入青色扇区",Zone.Shape.SHUTTER,Z,direction,arena.length()+180)
	phase_field.breach = 0.31 if phase==2 else 0.26

func phase_step(d: Variant, _ship: Model, frame: int) -> void:
	var z := phase_field
	if frame==1:
		if phase==2:
			# The minute and hour hands close *toward* the forecast. Stop
			# outside the refuge, even allowing for the thickness of a hand.
			for side: int in [-1,1]:
				var v := z.b.rotated(side*2.16)
				var arm := phase_rail(d,"pendulum",v*327,v*z.reach,24,beat(2),52,64)
				arm.spin = -side*1.67/(arm.duration-1)
		else:
			# The lamps strike in mirrored pairs, from the far side of
			# the dial back toward the one unlit hour. They die before totality.
			for j in 5:
				for side: int in [-1,1]:
					var v := z.b.rotated((5-j)*side*TAU/12)
					phase_rail(d,"hour_mark",v*267,v*z.reach,33,beat(2+j*0.75),14,52)
	if hammer(frame): chime = 10

func hammer(frame: int) -> int:
	if frame==beat(1): return 1
	if phase==2:
		if frame==beat(2): return 2
		if frame==beat(3): return 3
	else:
		for j in 5:
			if frame==beat(2+j*0.75): return 5-j
	return 0

func phase_cues(frame: int, play: Callable) -> void:
	super.phase_cues(frame,play)
	var hour := hammer(frame)
	if hour: play.call("escapement",phase_field.b.rotated(hour*turn*PI/6)*421)

func next_skill(d: Variant) -> void:
	cleanup(d)
	var scores := {"hands":2.7 if still>16 else 0.9,"return":2.3 if range_to_ship<625 else 0.7}
	if recording.size()>=46: scores["echo"] = 3.4 if drift.length()>320 else 1.0
	if phase==3: scores["midnight"] = 2.6
	var key := choose(scores)
	if sequence==0: key = ["","return","echo","midnight"][phase]
	focus_point = predict(0.42)
	rim = axis(core.p,focus_point)
	theta = rim.angle()
	destination = inside(-core.p*0.68+rim.orthogonal()*turn*280,285)
	match key:
		"return":
			cast(key,"折返星历","星弹停住后折返，冲刺触碰青环可逆拨一轮",69,249)
		"hands":
			cast(key,"裁时双针","冲进内圈，或顺着刻度绕行",80,231)
			sweep_dir = -orbit_sign() if orbit_sign()!=0 else turn
			sweep = PI*(1.08 if phase==3 else 0.88)
			theta -= sweep_dir*0.77
			for i in 2:
				var v := Vector2.from_angle(theta+i*PI)
				var z: Zone = d.zone("dial",core,Zone.Shape.RAIL,core.p+v*388,core.p+v*2950,16,windup,121)
				hands.append(z)
			if phase>1: mirror_in = 74
		"echo":
			cast(key,"昨日航线","避开虚线与红影，击碎金色菱形摆锤",84,242)
			echo = recording.duplicate()
			if echo.is_empty(): echo.append(focus)
			ghost_active = false
			ghost_spent = false
			ghost = echo.front()
			var point: Vector2 = echo[echo.size()>>1]
			if point.distance_to(core.p)<295:
				point = inside(core.p+axis(core.p,point)*360,106)
			summon(d,"pendulum",inside(point,89))
			if phase>1: mirror_in = 83
		"midnight":
			cast(key,"永夜十二响","紫色伤害逐响结算，击碎双塔立刻结清",94,325,"")
			sealed = true
			for side: int in [-1,1]:
				var u := summon(d,"bell",Vector2(arena.x*side*0.58,-arena.y*0.10))
				u.flank = side
				u.spin = theta
			for i in 12:
				var v := rim.rotated(turn*TAU*i/12)
				var z: Zone = d.zone("chime",core,Zone.Shape.RAIL,core.p+v*160,core.p+v*2900,22,windup+15*i,22)
				z.anchor = d.live("bell")[i%2]
				z.visible_from = maxi(0,z.windup-79)
				z.hurt_scale = 0.92
			mirror_in = 90

# A fixed forecast appears only if the pilot circles consistently or camps.
# Its sweep fits exactly between the first volley stopping and reversing.
func catch_turn(d: Variant, t: int) -> void:
	if skill_tick==40 and range_to_ship<388:
		# A pilot staying on the hub draws one short, stationary pulse. The
		# safe lane still fits the entire ship inside the sweeping second hand.
		heart = d.zone("heartbeat",core,Zone.Shape.DISK,core.p,Z,203,windup+CATCH_START-skill_tick+1,14)
		heart.hurt_scale = 1.08
		d.cue_at("pin",core.p)
	if skill_tick==40 and (orbit_sign()!=0 or still>=28):
		hand_sign = -orbit_sign() if orbit_sign()!=0 else turn
		hand_origin = axis(core.p,predict(0.4)).angle()-hand_sign*CATCH_ARC*0.5
		var v := Vector2.from_angle(hand_origin)
		second_hand = d.zone("second",core,Zone.Shape.RAIL,core.p+v*388,core.p+v*2950,13,windup+CATCH_START-skill_tick+1,CATCH_SPAN)
		second_hand.hurt_scale = 0.73
		d.cue_at("pin",core.p)
	if not second_hand or t<CATCH_START: return
	if t==CATCH_START: d.cue_at("tick",core.p)
	var q := clampf((t-CATCH_START)/float(CATCH_SPAN-1),0,1)
	var dir := Vector2.from_angle(hand_origin+hand_sign*CATCH_ARC*q)
	second_hand.a = core.p+dir*388
	second_hand.b = core.p+dir*2950

# Yesterday's Route is fixed at cast time. A seam breaks the line,
# so its echo never sweeps the whole arena in a single tick.
func echo_pose(t: int) -> Transform2D:
	var p := (echo.size()-1)*t/float(ECHO_FRAMES)
	var idx := floori(p)
	var a := echo[idx]
	var b := echo[mini(idx+1,echo.size()-1)]
	var span := a.distance_to(b)
	var facing := axis(a,b) if a!=b and span<320 else ghost_dir
	return Transform2D(facing,facing.orthogonal(),a if span>320 else a.lerp(b,p-idx))

func execute(d: Variant, _ship: Model) -> void:
	var t := skill_tick-windup
	turn_to(rim,0.045)
	match action:
		"return":
			catch_turn(d,t)
			if t in [0,34,68]:
				var count := 16 if phase==1 else 20
				for i in count:
					# Two absent spokes form a rotating lane.
					if i in [0,1]: continue
					var dir := rim.rotated(TAU*i/count+t*turn*0.014)
					d.round_at(core.p+dir*138,dir,625+phase*33,d.Path.HOUR)
				chime = 13
				if t>0: d.cue_at("tick",core.p)
			if t>100: slide(destination,292)
		"hands":
			var q := clampf(t/121.0,0,1)
			for i in hands.size():
				var v := Vector2.from_angle(theta+sweep_dir*sweep*q+i*PI)
				hands[i].a = core.p+v*388
				hands[i].b = core.p+v*2950
			if t in [28,87] and phase>1:
				for i in 8:
					var v := Vector2.from_angle(i*TAU/8+time*0.008)
					d.round_at(core.p+v*122,v,386,d.Path.ARC,0.009*turn)
		"echo":
			slide(destination,275,630)
			if t>=0 and t<ECHO_FRAMES and not echo.is_empty():
				ghost_active = true
				var pose := echo_pose(t)
				ghost = pose.origin
				ghost_dir = pose.x
				if t%24==0:
					# Retrace the small, continuous segment just vacated by
					# the ghost. Never draw or strike across a wrap.
					var other := echo_pose(maxi(0,t-23)).origin
					if ghost.distance_to(other)>320 or ghost.distance_to(other)<54:
						other = ghost-ghost_dir*105
					var cut: Zone = d.zone("echo",core,Zone.Shape.RAIL,other,ghost,39,46,16)
					cut.flight = true
					cut.rail_cue = "rewind"
			else: ghost_active = false
			if t in [21,86]:
				for j: int in [-1,1]: fan(d,core.p,rim.rotated(j*0.65),4,0.20,482,-j*0.015)
		"midnight":
			if t>=0 and t%15==0 and t<180:
				toll = 1+floori(t/15.0)
				chime = 11
				d.cue_at("toll_%d"%toll,core.p+rim.rotated(turn*TAU*(toll-1)/12)*336)
				settle(d,13-toll)
				if toll==12: sealed = false
				if core.hp<=0: return
			if t==166:
				# Only surviving towers get an answering volley. The halted
				# stars use the same return rule as the opening of the fight.
				for tower: Unit in d.live("bell"):
					for i in 7:
						var v := axis(tower.p,Z).rotated((i-3)*0.33)
						d.round_at(tower.p+v*49,v,552,d.Path.RETURN,0.017*tower.flank)
				if not d.live("bell").is_empty(): d.cue_at("rewind",core.p)
			if t>209: core.exposed = 70

# A dash across the halted stars turns back one volley. Match their
# launch group by age so the two other volleys keep their own clocks.
func can_reverse() -> bool:
	return action=="return" and not reversed and not transition and not stun and core.hp>0

func reverse_stars(d: Variant, ship: Model) -> void:
	if not can_reverse(): return
	if not ship.sustaining and not ship.boosted and d.style.now-d.style.ignition>=9: return
	var landing: Vector2 = ship.pos-d.crossing(ship)
	var best := 82.0*82
	var caught: Duel.Threat
	for star: Duel.Threat in d.active:
		if star.remaining<=0 or star.pattern!=d.Path.HOUR or star.age<CATCH_START or star.age>=CATCH_START+CATCH_SPAN: continue
		var distance := minf(ship.pos.distance_squared_to(star.pos),landing.distance_squared_to(star.pos))
		if distance<=best:
			best = distance
			caught = star
	if not caught: return
	reversed = true
	rewind_left = 26
	rewind_path.clear()
	for star: Duel.Threat in d.active:
		if star.remaining>0 and star.pattern==d.Path.HOUR and star.age==caught.age:
			rewind_path.append(star.pos)
			star.remaining = 0
	core.exposed = maxi(core.exposed,78)
	d.shield = minf(d.pacts.shield,d.shield+18)
	d.power(24)
	ship.refuel(12)
	d.style.add("逆拨星历",220)
	d.style.visual.emit("clock",caught.pos,axis(caught.pos,core.p))
	# The first frame of the catch window may already have a hand tick.
	# On a successful counter, resolve that beat at the captured star.
	var beat: int = d.cues.find("tick")
	if beat<0:
		d.cue_at("toll_12",caught.pos)
	else:
		d.cues[beat] = "toll_12"
		d.alerts[beat] = caught.pos

func collide(d: Variant, ship: Model, _start := ship.pos) -> void:
	if action=="return": reverse_stars(d,ship)
	if ghost_active and not ghost_spent and ghost.distance_to(ship.pos)<Duel.HIT_RADIUS+ECHO_RADIUS:
		ghost_spent = true
		d.hurt(d.attack(core),Duel.Kind.FIELD,ghost-ship.pos)

func part(_d: Variant, u: Unit, _ship: Model) -> void:
	u.spin += 0.022
	if u.k=="bell": u.p = u.home+Vector2(0,128*sin(time*0.023+u.flank*1.6))

# Credit all damage immediately. The twelve chimes release equal shares of
# outstanding damage. Disarming the two towers collapses the delay early.
func receive(d: Variant, u: Unit, amount: int) -> void:
	if u==core and sealed and core.hp>0:
		pending = clampi(pending+amount,0,core.hp)
	else: super.receive(d,u,amount)

func settle(d: Variant, shares: int) -> void:
	if pending<=0: return
	var n := ceili(pending/float(shares))
	pending -= n
	super.receive(d,core,n)
	pending = mini(pending,maxi(0,core.hp))

func destroyed(d: Variant, u: Unit) -> void:
	if u.k not in ["bell","pendulum"]: return
	if u.k=="bell" and sealed: settle(d,1 if d.live("bell").is_empty() else 2)
	# Turning the clock against itself gives a route through the sealed
	# phase even to a close-range ship. The reward requires a part kill.
	if not remote_break and d.voyage and d.armor>0: d.shield = minf(d.pacts.shield,d.shield+d.pacts.shield*0.22)
	if u.k=="pendulum":
		sever_feedback(d,u,axis(u.p,core.p),Parts.RECOIL.pendulum,109)
		return
	if not d.voyage or not d.voyage.cooperative:
		super.receive(d,core,d.adjusted(core,ceili(part_basis*Parts.RECOIL.bell)))
	pending = clampi(pending,0,maxi(0,core.hp))
	sever_part(d,u,axis(u.p,core.p),109 if d.live("bell").is_empty() else 0)

const MIRROR_HINT := "边界即将反弹    ·    "
const BELL_HINT := "第 %02d 响    ·    "

func hint() -> String:
	if stun or transition: return super.hint()
	if rewind_left: return "逆拨成功    ·    钟芯暴露"
	if heart and heart.age<heart.windup+heart.duration:
		return "钟芯脉冲    ·    青色环带避开钟芯和秒针"
	if second_hand and second_hand.age<second_hand.windup+second_hand.duration:
		return "星弹停住时秒针会反扫，切进青色内圈"
	if mirror_in>0: return MIRROR_HINT
	if sealed and pending>=core.hp: return "破塔结清伤害，或撑到最后一响"
	if action=="midnight" and not sealed: return "钟芯解封，当心回波"
	if chime>0 and toll>0: return BELL_HINT
	return super.hint()
