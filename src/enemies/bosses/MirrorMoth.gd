extends "BossFlight.gd"

# One solid hull and one destructible reflection. The twin remembers the
# vector when it was formed. A last-second turn beats the mirror salvo.
var twin: Unit
var origin := Vector2.ZERO
var finish := Vector2.ZERO
var bearing := Vector2.RIGHT
var seam := Vector2.RIGHT
var sweep := 1.13
var fold := 0.0
var flicker := 0.0
var trails: Array[Vector2] = []
var shattered := false

func configure(_d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["入镜","叠影","万花镜"]
	color = Color("cb8cff")
	core.p = Vector2(arena.x*0.29,-arena.y*0.39)
	core.prev = core.p

func cleanup(d: Variant) -> void:
	super.cleanup(d)
	twin = null
	trails.clear()
	fold = 0
	shattered = false

func phase_attack(d: Variant, pilot: Vector2) -> void:
	origin = core.p
	seam = axis(Z,pilot).rotated(turn*0.22)
	# A fixed wedge asks the ship to travel farther than a full ignition
	# near the rim. Limit the distance to the closer wing at the tell.
	sweep = minf(1.13,0.22+asin(minf(1.0,310.0/maxf(1,pilot.length()))))
	var v := seam*(arena.length()+90)
	forecast(d,"对折镜界" if phase==2 else "万花碎影","镜翼向中线合拢，绕到翼背" if phase==2 else "两次折镜后，避开六道放射裂缝",Zone.Shape.RAIL,-v,v,0,1.21)
	phase_field.width = 74 if phase==2 else 48
	phase_field.duration = 15
	phase_field.visible_from = phase_field.windup-beat(1.6)
	# Fold onto the fracture. A pilot in one of the open facets must not
	# find the body waiting there as the next shell becomes solid.
	var limit := arena-Vector2.ONE*(radius+65)
	finish = -seam*turn*minf(592,minf(limit.x/maxf(.001,absf(seam.x)),limit.y/maxf(.001,absf(seam.y))))

func phase_step(d: Variant, _ship: Model, frame: int) -> void:
	var z := phase_field
	if frame==1:
		for pair in (2 if phase==3 else 1):
			var when := beat(1.7+2.1*pair)
			var crease := seam.orthogonal() if phase==3 and not pair else seam
			for side: int in [-1,1]:
				var v := crease.rotated(side*sweep)*z.b.length()
				var mirror := phase_rail(d,"fold",v,-v,34,when,51,beat(2),0.66,"mirror_wake" if side==1 else "")
				mirror.spin = -side*sweep/(mirror.duration-1)
		if phase==3:
			for side: int in [-1,1]:
				var v := z.b.rotated(side*PI/3)
				phase_rail(d,"prism",-v,v,z.width,z.windup,z.duration,beat(1.6),z.hurt_scale)
	var p := smoothstep(0,z.windup,frame)
	var arch := seam*minf(arena.x,arena.y)*turn*0.85
	core.p = origin.bezier_interpolate(arch,-arch,finish,p)
	turn_to(axis(core.p,Z),0.18)
	fold = absf(sin(p*TAU*(1.5 if phase==3 else 1.0)))
	if frame==z.windup: flicker = 1

func observe(_d: Variant, _ship: Model) -> void:
	flicker = maxf(0,flicker-0.044)
	fold = lerpf(fold,0.0,0.1)

func next_skill(d: Variant) -> void:
	cleanup(d)
	origin = core.p
	bearing = axis(origin,predict(0.45))
	seam = axis(Z,origin)
	var path := choose({"twin":4.2+int(still>44)*6.0,
		"swap":3.4+int(range_to_ship>925)*3.2+int(wrap_memory>0)*4.0,
		"glass_rain":3.8+int(range_to_ship<510)*5.4,"sickle":4.0+absf(orbit_bias)*6.5})
	if sequence==0: path = ["twin","swap","sickle"][phase-1]
	if core.p.length()<235:
		origin = inside(seam*357)
		# Reserve the solid endpoint against the pilot's current drift,
		# even when the last targeting sample is several ticks old.
		var ship: Model = d.craft
		if ship and Duel.contact(ship.pos-origin,ship.vel*Model.DT,radius+Duel.HIT_RADIUS)<=1:
			seam = -seam
			origin = -origin
			bearing = axis(origin,predict(0.45))
		core.p = origin
		core.prev = core.p
	finish = -origin
	if path in ["twin","swap"]:
		twin = summon(d,"twin",finish)
		twin.face = -bearing
		twin.guard = 22
	match path:
		"twin":
			cast(path,"双生折返","击碎冰蓝镜像，使本体失衡",73,232)
			var line: Zone = d.zone("looking",twin,Zone.Shape.RAIL,origin,finish,31,73,68)
			line.hurt_scale = 1.1
		"swap":
			cast(path,"对镜换位","远离互换轨迹，换位后追击金色本体",85,197)
			var z: Zone = d.zone("looking",twin,Zone.Shape.RAIL,origin,finish,65,85,27)
			z.hurt_scale = 1.23
			for p: Vector2 in [origin,finish]:
				var v := axis(Z,p).orthogonal()*415
				var wing: Zone = d.zone("shard",core,Zone.Shape.RAIL,p-v,p+v,43,112,17)
				wing.flight = true
				wing.visible_from = 54
		"glass_rain":
			cast(path,"碎镜花雨","镜片从对侧斜穿，越过长边避开碎片",69,243,"shatter")
		"sickle":
			cast(path,"反月弧刃","避开回弯的弧刃，从侧后方接近",60,227)
			finish = inside(origin.rotated(turn*1.76),radius+58)

func flare(d: Variant, at: Vector2, direction: Vector2, side: int, audible := true) -> void:
	var gap := 0.22 if phase==1 else 0.17
	fan(d,at,direction,3+phase,gap,425,0.006*side)
	d.style.visual.emit("warp",at,direction)
	flicker = 1.0
	# The first fan already has its release. Later fans use a single wake,
	# including the two simultaneous flashes when the twins swap.
	if audible and skill_tick!=windup: d.cue_at("mirror_wake",at)

func position_at(cast_tick: int) -> Vector2:
	if action=="swap": return origin.lerp(finish,smoothstep(0,27,cast_tick-windup))
	return Vector2.INF

func execute(d: Variant, _ship: Model) -> void:
	var f := skill_tick
	if f<windup: fold = maxf(fold,smoothstep(0,windup,f))
	turn_to(axis(core.p,focus),0.072)
	match action:
		"twin":
			if f in [73,104,135,166]:
				var real := f in [73,135]
				if real: flare(d,core.p,axis(core.p,focus),turn)
				elif twin and twin.hp>0: flare(d,twin.p,-bearing,-turn)
			if f>146: slide(inside(origin.rotated(turn*0.53)),267)
		"swap":
			if f>=windup and f<=windup+27:
				fold = 1.0
				core.p = position_at(f)
				if f%3==0: trails.append(core.p)
				if twin: twin.p = -core.p
			if f==windup+28:
				core.exposed = 72
				flare(d,core.p,axis(core.p,focus),turn)
				if twin and twin.hp>0: flare(d,twin.p,-bearing,-turn,false)
		"glass_rain":
			if f<150 and (f-1)%46==0:
				var p := predict(0.36)
				trails.append(p)
				var v := Vector2.from_angle(0.98*turn+floorf(f/46.0)*0.57)
				for side: int in [-1,1]:
					if side<0 and p.length()<174: continue
					var shard: Zone = d.zone("shard",core,Zone.Shape.RAIL,(p-v*746)*side,(p+v*596)*side,55,windup,27)
					shard.flight = true
			if f>=69 and (f-69)%46==0:
				var ix := floori((f-69)/46.0)
				flare(d,core.p,axis(core.p,trails[ix]),turn)
			slide(inside(origin.rotated(turn*1.23)),263)
		"sickle":
			if f>=windup and f<180 and (f-windup)%24==0:
				flare(d,core.p,bearing,turn)
				for side: int in [-1,1]:
					for i in 1+phase:
						d.round_at(core.p,bearing.rotated(side*(0.68+i*0.19)),560,d.Path.RETURN,side*(-0.018-0.003*i))
			if f>windup: slide(finish,433)
			if f==190: core.exposed = 48

func part(_d: Variant, u: Unit, _ship: Model) -> void:
	if u.k=="twin": u.face = -core.face

func destroyed(d: Variant, u: Unit) -> void:
	if u.k!="twin": return
	sever_part(d,u,u.face,116)
	shattered = true
	flicker = 1.0
