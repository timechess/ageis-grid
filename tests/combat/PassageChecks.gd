extends Node

# Run the real sector at 60 Hz. No playback device, timeouts or user saves.
const Moves := preload("res://tests/fixtures/BossSoundFixture.gd")
const S := Moves.Sector
const Zone := S.Zone
const Sight := preload("res://src/flight/PilotSight.gd")
const Route := preload("res://src/flight/PilotRoute.gd")
const Audio := preload("res://src/audio/FlightAudio.gd")
const X := Vector2.RIGHT
const Z := Vector2.ZERO
var count := 0
var failures := 0
var sim := Moves.new()

func check(ok: bool, note: String) -> void:
	count += 1
	if ok: return
	if failures<12: push_error(note)
	failures += 1

func begin(key: String, phase: int, at := Vector2(-417,171)) -> Zone:
	sim.setup(key,phase-1)
	sim.ship.pos = at
	sim.ship.vel = Z
	sim.d.craft = sim.ship
	sim.d.boss.change_phase(sim.d)
	return sim.d.boss.phase_field

func advance(n: int) -> void:
	for i in n: sim.step()

func tagged(tag: String) -> Array:
	return sim.d.zones.filter(func(z: Zone) -> bool: return z.tag==tag)

func events(id: String) -> Array:
	var ticks := []
	for e: Array in sim.events:
		if e[1]==id: ticks.append(e[0])
	return ticks

func phrases() -> void:
	var shapes := {
		"K2":{"sun_pass":3},"J2":{},"D2":{},"D3":{"scale_fall":5},
		"O2":{"pendulum":2},"O3":{"hour_mark":10},
		"A2":{"piston":2},"A3":{"piston":4,"lateral_press":1},
		"R2":{"prelude":3,"unison":3},"R3":{"prelude":5,"unison":5},
		"Y2":{"fold":2},"Y3":{"fold":4,"prism":2}}
	for id: String in shapes:
		var key := id.left(1)
		var phase := id.right(1).to_int()
		var z := begin(key,phase)
		var ticks := sim.d.boss.transition
		var name_ := sim.d.boss.phase_call
		sim.step()
		var pattern: Dictionary = shapes[id]
		for tag: String in pattern: check(tagged(tag).size()==pattern[tag],id+" "+tag)
		var amount := 1
		for n: int in pattern.values(): amount += n
		check(sim.d.zones.size()==amount,id+" nothing unannounced")
		for line in sim.d.zones:
			check(line.hurt_scale==2.0,id+" double damage "+line.tag)
			check(line.passage and line.windup>line.visible_from and line.windup<=z.windup,id+" warning")
			check(line.shape not in [Zone.Shape.RIPPLE,Zone.Shape.DISK],id+" no recycled pulses")
		advance(ticks-1)
		check(events("rise_"+key)==[1],name_+" one entry")
		check(events("climax_"+key)==[z.windup],name_+" final note")
		check(sim.visuals.count([z.windup,"downbeat"])==1,name_+" visual on the same tick")
		check(not sim.d.boss.transition and sim.d.zones.is_empty(),name_+" no orphan contacts")
		for e: Array in sim.events:
			if not e[4]: check(e[1] in Audio.STRIKE_DB or e[1] in Audio.ALERTS,id+" known cue "+str(e[1]))
		if id=="K2":
			check(events("flyby")==[34] and events("flyby_bank")==[67] and events("flyby_dive")==[101],"each crossing speaks once")
		if id=="O3": check(events("escapement")==[32,64,88,112,136,160],"five paired hours after the pickup")
		if id=="A3": check(events("forge_hit")==[93],"horizontal press hits before the vertical")

func crossing() -> void:
	var z := Zone.new("sun_pass",null,Zone.Shape.RAIL,-X*1000,X*1000,10,1,4)
	z.flight = true
	z.age = 2
	check(z.overlaps(-X*250,30) and not z.overlaps(X*210,30),"fast head sweeps only this tick")
	check(not z.clear_course(X*210,30) and z.clear_course(-X*690,30),"warn ahead of the nose but allow crossing the wake")
	check(z.crosses(Vector2(-250,-145),Vector2(-250,145),30),"two moving bodies meet between samples")
	check(not z.crosses(Vector2(-250,-700),Vector2(-250,700),30),"a screen wrap cannot draw a phantom hit")
	var final := begin("K",2)
	sim.step()
	var passes := tagged("sun_pass")
	passes.append(final)
	for p: Zone in passes:
		check(p.flight and not sim.d.inside_arena(p.a,185) and not sim.d.inside_arena(p.b,185),"both turns are outside")
		advance(p.windup-sim.tick)
		check(sim.d.boss.core.prev.is_equal_approx(p.a),"start new motion at the entry")
		advance(5)
		check(sim.d.boss.core.p.is_equal_approx(p.point(p.age)),"the visible actor follows the damaging front")
		var sight := Sight.new()
		sight.precise = true
		sight._signal(p,sim.d.boss)
		if not p.spent:
			var mark := sight.warnings[0]
			check(Route.clearance(mark,p.point(p.age))<0.0,"pilot sees the moving front")
		advance(p.duration-6)
		check(sim.d.boss.core.p.is_equal_approx(p.b),"flight exits the arena")
	advance(sim.d.boss.transition)
	check(sim.d.inside_arena(sim.d.boss.core.p,-sim.d.boss.radius),"return in bounds")

func pressure() -> void:
	var z := begin("J",2)
	sim.ship.fuel = 0
	sim.ship.pos = z.b
	advance(35)
	check(not z.carried and not z.spent,"bubble needs a beat")
	sim.step()
	check(z.carried and z.spent and is_equal_approx(sim.ship.fuel,12),"bubble gives one portable shelter")
	sim.ship.pos = Z
	advance(z.windup-sim.tick)
	check(not z.overlaps(Z,S.HIT_RADIUS) and sim.d.boss.clear_of(z,sim.d.zones,Z),"shelter travels with the pilot")
	z = begin("J",2)
	sim.ship.pos = Z
	advance(z.windup)
	check(z.spent and not z.carried and not sim.d.boss.clear_of(z,sim.d.zones,Z),"taking damage does not award a bubble")

func scales() -> void:
	for at: Vector2 in [Z,Vector2(-450,145),Vector2(1200,647),Vector2(0,-556),Vector2(545,-422)]:
		for side: int in [-1,1]:
			var z := begin("D",3,at)
			var d := sim.d
			sim.ship.pos = z.a if side>0 else z.b
			var duration := d.boss.transition
			for i in duration:
				d.begin(sim.ship,i+1,false)
				d.resolve(sim.ship,sim.ship.pos)
			check(d.taken==0,"no damage in either shelter, including first solid frame "+str(at))
			for u in d.units:
				if u==d.boss.core or u.owner==d.boss.core:
					var gap := minf(u.p.distance_to(z.a),u.p.distance_to(z.b))
					check(gap>z.reach+u.radius,"whole spine clears both shelters "+str(at))
	sim.setup("D",2)
	var boss: Variant = sim.d.boss
	sim.d.kill(boss.joints[1])
	sim.d.kill(boss.joints[3])
	boss.change_phase(sim.d)
	sim.step()
	check(tagged("scale_fall").size()==3 and boss.phase_field.reach==195,"two severed pairs affect cover and falling scales")

func press() -> void:
	var die := Zone.new("slag",null,Zone.Shape.PRESS,Z,Vector2.from_angle(0.73),0,12,22)
	die.reach = 212
	die.breach = 92
	die.age = 12
	var corner := die.b*die.reach+die.b.orthogonal()*die.breach
	check(die.overlaps(corner,8) and not die.overlaps(corner+die.b*12,8),"rotated press uses square corners")
	var plate := begin("A",2)
	advance(plate.windup-22)
	var d := sim.d
	var piston: Zone = tagged("piston")[0]
	sim.ship.pos = piston.a.lerp(piston.b,0.5).clamp(-d.half_size+Vector2.ONE*64,d.half_size-Vector2.ONE*64)
	d.protected_ticks = 0
	for i in range(sim.tick+1,plate.windup+plate.duration+1):
		d.begin(sim.ship,i,false)
		d.resolve(sim.ship,sim.ship.pos)
		if i==plate.windup-1:
			var edge := absf((piston.a-plate.a).dot(plate.b))-piston.width
			check(is_equal_approx(edge,plate.reach),"piston aligns with the locked edge")
		# Even without ship invulnerability, a moving face and its solid
		# counterpart should never both charge the same impact.
		d.protected_ticks = 0
	check(piston.spent and plate.spent and d.taken==1,"moving press and closed die charge once")
	plate = begin("A",3)
	advance(12)
	check(sim.d.boss.next_warning(sim.d.zones).tag=="lateral_press","first press owns the early cue")
	advance(96)
	check(sim.d.boss.next_warning(sim.d.zones)==plate,"second lane after the turn")

func chords() -> void:
	for id: String in ["R2","R3","Y3"]:
		var z := begin(id.left(1),id.right(1).to_int())
		advance(z.windup-3)
		var d := sim.d
		var checked := false
		for string in d.zones:
			if string==z or string.windup!=z.windup: continue
			for f: float in [0.44,0.5,0.56]:
				var p := string.a.lerp(string.b,f)
				if not d.inside_arena(p,-S.HIT_RADIUS) or not z.sheltered(p,S.HIT_RADIUS): continue
				check(not d.boss.clear_of(z,d.zones,p),id+" adjacent line invalidates green readout")
				checked = true
		check(checked,id+" has simultaneous threats")
		var open := 0
		for x in range(-960,961,80):
			for y in range(-540,541,80):
				if d.boss.clear_of(z,d.zones,Vector2(x,y)): open += 1
		check(open>45,id+" escape pockets fit the whole hull")

func openings() -> void:
	# The two sweeps sound four ticks apart at the turn. The pilot needs
	# somewhere to stand during that handoff, including the whole hull.
	sim.setup("R",3)
	var lyre: Variant = sim.d.boss
	lyre.sequence = 9
	for key: String in ["line","coda","invert"]: lyre.last[key] = lyre.sequence
	sim.step()
	var seams: Array = tagged("chord")
	check(seams.size()==4,"paired inward and outward strings")
	var gap: Vector2 = lyre.key_points[0].lerp(lyre.key_points[1],0.5)
	var open := true
	for i in 190:
		for z: Zone in seams:
			if z.active() and not z.sheltered(gap,S.HIT_RADIUS+12): open = false
		sim.step()
	check(open,"return chord has a reachable overlap with braking room")

	# A fixed angular opening could demand a full screen of travel at the rim.
	for at: Vector2 in [Vector2(86,117),Vector2(-747,222),Vector2(1180,-648)]:
		begin("Y",2,at)
		sim.step()
		var distance := INF
		for wing: Zone in tagged("fold"):
			distance = minf(distance,at.distance_to(wing.closest(at)))
		check(distance<=311,"one mirror wing is within reach at "+str(at))

func _ready() -> void:
	phrases()
	crossing()
	pressure()
	scales()
	press()
	chords()
	openings()
	print("Passage checks: ",count," failures: ",failures)
	get_tree().quit(failures)
