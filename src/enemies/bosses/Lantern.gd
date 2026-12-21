extends "BossFlight.gd"

# A swimming glass bell and its school. The pupil stays amber on the real bell.
var center := Z
var bearing := 0.0
var destination := Z
var breath := 0.0
var gate := X
var schools: Array[Vector2] = []
var deep := false
var counter := 0
var pupil := 0.0

func configure(_d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["荧海","深潜"]
	color = Color("f290dc")
	core.p = arena*Vector2(0.30,-0.17)
	core.prev = core.p

func cleanup(d: Variant) -> void:
	super.cleanup(d)
	schools.clear()
	counter = 0
	deep = false

func hint() -> String:
	if action=="thread" and counter==1 and stun<=0 and transition<=0:
		return "已碎一颗    ·    再击碎一颗灯珠可断招"
	return super.hint()

func phase_attack(d: Variant, pilot: Vector2) -> void:
	# Alternating inner and outer pressure makes a stationary orbit unsafe.
	var zone_radius := pilot.length()
	zone_radius += -310 if zone_radius>620 else 270
	zone_radius = clampf(zone_radius,310.0,arena.length()*0.79)
	forecast(d,"深海潮压","留在青环，或触碰气泡带走庇护",Zone.Shape.BAND,Z,X,zone_radius,1.75)
	phase_field.breach = 133
	phase_field.b = phase_field.refuge(pilot,arena,Duel.HIT_RADIUS)
	center = core.p

func phase_cues(frame: int, play: Callable) -> void:
	super.phase_cues(frame,play)
	if frame==beat(1): play.call("lantern_jet",phase_field.b)
	elif frame==beat(3): play.call("lantern_jet",-phase_field.b)

func phase_step(d: Variant, ship: Model, frame: int) -> void:
	var z := phase_field
	breath = cos(TAU*frame/beat(1))
	core.p = center.lerp(Z,smoothstep(0,beat(2),frame))
	pupil = lerp_angle(pupil,axis(core.p,ship.pos).angle(),0.08)
	if frame<beat(1) or frame>=z.windup or z.spent: return
	if minf(ship.pos.distance_squared_to(z.b),ship.pos.distance_squared_to(-z.b))<97*97:
		z.spent = true
		z.carried = true
		ship.refuel(12)
		phase_hint = "已携气泡，可以离开青环"
		signal_fx(d,"bloom",ship.pos,axis(Z,ship.pos))

# A pair of travelling tentacle curtains. Their two halves leave a real
# channel all the way across the arena. No tracking after the first tell.
func current(d: Variant, side: int, split: float, delay: int) -> void:
	var across := clampf(split,325-arena.x,arena.x-325)
	var distance := arena.y+48
	var span := ceili(2*distance/22.0)+1
	length = maxi(length,delay+span+14)
	for i: int in [-1,1]:
		var base := Vector2(across+i*(212 if phase==1 else 182),-side*distance)
		var z: Zone = d.zone("tide",core,Zone.Shape.RAIL,base,Vector2(i*(arena.x+95),base.y),31,delay,span)
		z.slide = Vector2.DOWN*side*2.0*distance/(span-1)
		z.visible_from = maxi(0,delay-80)
		z.hurt_scale = 0.93
		if i==side:
			z.rail_cue = "undertow"
			z.voice_at = Vector2(across,base.y*0.7)

func next_skill(d: Variant) -> void:
	cleanup(d)
	var key := choose({"veil":2.7 if still>25 else 0.8,"tide":2.75 if range_to_ship<590 else 0.9,
		"thread":2.8 if drift.length()>400 else 1.0})
	if sequence==0: key = "veil" if phase==1 else "tide"
	center = core.p
	focus_point = predict(0.48)
	gate = axis(core.p,focus_point)
	destination = inside(core.p+gate.orthogonal()*turn*365-gate*140,230)
	match key:
		"veil":
			cast(key,"千灯幻海","金色双瞳是真身，击破幻灯可反噬",82,270 if phase==1 else 241)
			var n := 3 if phase==1 else 4
			var best := -INF
			for i in n:
				var angle := i*TAU/n+0.52*turn+time*0.009
				var pos := arena*Vector2(cos(angle)*0.55,sin(angle)*0.60)
				schools.append(pos)
				var score := pos.distance_to(focus)+pos.distance_to(core.p)*0.25-300*facing.dot(axis(focus,pos))
				if score>best:
					best = score
					destination = pos
			deep = true
		"tide":
			cast(key,"翻涌帘幕","穿过触须间的水道，再横移接下一浪",70,264,"")
			if orbit_sign(): turn = -orbit_sign()
			var side := 1 if focus.y>=0 else -1
			var channel := clampf(focus_point.x,-arena.x*0.49,arena.x*0.49)
			current(d,side,channel+turn*196,windup)
			current(d,-side,channel-turn*196,windup+96)
		"thread":
			cast(key,"牵魂丝","击碎光丝上的两颗金色灯珠可断招",96,228)
			var normal := axis(core.p,focus_point).orthogonal()
			var count := 4 if phase==2 else 3
			var spread := 335.0 if phase==1 else 305.0
			# Shift the whole formation inward at the edges. Clamping pearls
			# individually can collapse several parry targets into one.
			var edge := arena-Vector2.ONE*106-normal.abs()*spread*(count-1)*0.5
			edge = edge.max(Vector2.ONE)
			var aim := focus_point.clamp(-edge,edge)
			if absf((aim-core.p).dot(gate))<252:
				var a := (aim+gate*330).clamp(-edge,edge)
				var b := (aim-gate*330).clamp(-edge,edge)
				aim = a if absf((a-core.p).dot(gate))>absf((b-core.p).dot(gate)) else b
			for i in count:
				var knot := aim+normal*(i-(count-1)*0.5)*spread
				var u := summon(d,"pearl",knot)
				u.joint = i
				u.face = axis(core.p,knot)
				var z: Zone = d.zone("silk",core,Zone.Shape.RAIL,core.p,knot+u.face*300,17,windup+i*13,35)
				z.anchor = u
				if i>0:
					z.rail_cue = "silk_pull"
					z.voice_at = knot

func execute(d: Variant, _ship: Model) -> void:
	var t := skill_tick-windup
	breath = sin(time*0.072)+0.34*sin(time*0.14)
	pupil = lerp_angle(pupil,axis(core.p,focus).angle(),0.055)
	turn_to(axis(core.p,focus),0.022)
	match action:
		"veil":
			if t==-53:
				# Never materialise a blocking hull on a ship that flew into the tell.
				if destination.distance_to(_ship.pos)<285:
					for candidate in schools:
						if candidate.distance_squared_to(_ship.pos)>destination.distance_squared_to(_ship.pos):
							destination = candidate
				core.guard = 29
				for p in schools:
					if p==destination: continue
					var decoy := summon(d,"shade",p)
					decoy.guard = 22
					decoy.face = axis(p,focus)
				core.p = destination
				core.prev = core.p
				trail.clear()
				travel = Z
				deep = false
				signal_fx(d,"bloom",core.p,core.face)
			if t>=-52:
				slide(destination+Vector2(90*cos(t*0.026),72*sin(t*0.039)),178)
			if t in [0,61,122]:
				for u: Unit in d.units:
					if u.k!="shade" and u!=core or u.hp<=0: continue
					var dir := axis(u.p,predict(0.19))
					if u==core:
						for i in 9:
							var v := Vector2.from_angle(i*TAU/9+time*0.009)
							d.round_at(u.p+v*67,v,430,d.Path.ARC,0.009*turn)
					else: fan(d,u.p,dir,3,0.29,448)
				if t>0: d.cue_at("lantern_jet",core.p)
		"tide":
			if t in [12,63,137]:
				for side: int in [-1,1]:
					fan(d,core.p,gate.rotated(side*1.24),5,0.28,425,side*turn*0.012)
			if phase==2 and t in [64,114]:
				for i in 5:
					var v := gate.rotated((i-2)*0.39)
					d.round_at(core.p+v*79,v,323,d.Path.BLOOM,turn*0.38)
		"thread":
			if t>85: slide(destination,230)
			if t==60:
				for u: Unit in d.units:
					if u.k=="pearl" and u.hp>0:
						for i in 6:
							var v := Vector2.from_angle(i*TAU/6+u.joint)
							d.round_at(u.p,v,295,d.Path.BLOOM,0.32*turn)

func part(_d: Variant, u: Unit, _ship: Model) -> void:
	if u.k=="shade":
		u.p = u.home+Vector2(90*cos((u.age-53)*0.026),72*sin((u.age-53)*0.039))
		u.face = axis(u.p,focus)

func destroyed(d: Variant, u: Unit) -> void:
	if u.k not in ["shade","pearl"]: return
	counter += 1
	var recoil := 0.065 if u.k=="shade" else 0.032
	sever_feedback(d,u,axis(u.p,core.p),recoil,106 if counter>=2 else 0)
