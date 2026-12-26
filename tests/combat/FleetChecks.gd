extends Node
const Hints := preload("res://src/ui/CombatHints.gd")

const Sector := preload("res://src/combat/Sector.gd")
const Unit := Sector.Unit
const R := Vector2.RIGHT
const Z := Vector2.ZERO
const UP := Vector2.UP
var d: Sector
var s: Sector.Model
var tick := 0
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	push_error(label)
	failures += 1

func setup(key: String, delay: int) -> Unit:
	d = Sector.new()
	s = Sector.Model.new()
	d.arena_size = Vector2(2240,1260)
	d.setup(preload("res://tests/fixtures/BuildFixture.gd").plan(12))
	d.units.clear()
	d.intro = 0
	d.left = 0
	d.health = 1000
	tick = 0
	s.pos = -R*330
	var unit := d.make(key,R*420,1000)
	unit.cd = delay
	return unit

func run(n: int) -> void:
	for i in n:
		tick += 1
		d.protected_ticks = 48
		d.begin(s,tick,false)
		d.resolve(s,s.pos)

func fleet() -> void:
	var u := setup("S",96)
	u.seq = 2
	s.vel = UP*585
	var origin_s := u.p
	run(48)
	var forecast := s.pos+s.vel*0.16
	check(u.p.distance_to(origin_s)>100 and u.face.dot(u.prev.direction_to(forecast))>0.999,"S flank and bounded lead")
	run(48)
	check(d.active.size()>=4 and d.active[0].pattern==d.Path.WEAVE,"S weave")
	u.cd = 1
	d.active.clear()
	run(1)
	check(d.active.size()>6,"S row alternates")
	u = setup("B",184)
	u.face = -R
	for i in 5: d.hit_unit(u,u.p-R,R,false)
	var hp := u.hp
	run(1)
	check(u.cd==54 and u.load==5 and hp>=994,"B frontal hits force retaliation")
	run(54)
	check(u.exposed>110 and not u.load and d.active.size()==11,"B overload salvo")
	d.hit_unit(u,u.p-R,R,false)
	check(hp-u.hp==14,"B shield open after counter")
	var healer := setup("H",70)
	var heavy := d.make("B",R*210,500)
	heavy.cd = 120
	var escort := d.make("S",UP*380,500)
	escort.cd = 144
	run(1)
	check(healer.link==heavy,"H protects shield")
	escort.hp = 80
	run(1)
	check(healer.link==escort,"H favours critical ally")
	d.kill(escort)
	run(2)
	for i in 3: d.hit_unit(healer,healer.p-R,R,false)
	run(1)
	check(healer.disruption>0 and not healer.link and heavy.exposed>0,"H three hits sever")
	healer.disruption = 0
	s.pos = heavy.p.lerp(healer.p,0.5)
	s.vel = R*400
	run(1)
	check(healer.disruption>0 and not healer.link,"H high-speed cut")
	u = setup("C",1)
	var other := d.make("C",u.p+UP*265,150)
	var far := d.make("C",-R*460,150)
	other.cd = 210
	far.cd = 210
	run(1)
	check(u.ray==49 and d.active.size()==2,"C commits to a rush")
	d.kill(u)
	check(other.dead and not far.dead,"C chained fracture stays local")
	u = setup("T",161)
	run(1)
	check(u.jump>0,"T signal")
	s.pos = u.exit_point
	var origin := u.p
	run(u.jump)
	check(u.p==origin and u.exposed>0,"T interdiction")
	u = setup("L",111)
	run(1)
	check(u.link and u.link.k=="orb","L orb")
	d.kill(u.link)
	run(100)
	check(not u.link and u.disruption>0 and d.active.is_empty(),"L interrupt cancels beam")
	u = setup("V",49)
	run(1)
	var v := u.face
	s.pos = UP*450
	run(48)
	check(u.lock==v and u.ray==34 and d.active.size()==3 and d.active[0].seeking,"V cannot change lane after lock")
	run(16)
	check(u.alarm>0,"V gate")
	s.pos = u.exit_point
	s.vel = R*500
	s.fuel = 30
	run(1)
	check(u.disruption>0 and not u.ray and s.fuel==47,"V high-speed counter")

func elite() -> void:
	var u := setup("E",105)
	s.vel = UP*370
	run(1)
	var posts := d.live("knot")
	check(posts.size()==2 and d.zones.size()==4,"E two nodes and triangle")
	check(d.health==1000 and not posts[0].solid,"E no extra hull")
	d.kill(posts[0])
	run(1)
	check(d.zones.size()==2 and not u.disruption,"E one plane removed")
	d.kill(posts[1])
	run(1)
	check(u.disruption>0 and d.zones.is_empty(),"E two nodes stop cast")
	run(135)
	check(d.active.is_empty(),"E no free bullets after interrupt")
	u.disruption = 0
	u.cd = 105
	u.load = 1
	run(1)
	d.kill(d.live("knot")[0])
	check(not u.disruption and u.load==1,"E counter resets each weave")
	u = setup("g",1)
	var pod := d.make("pod",u.p+UP*75,140,u,UP*75)
	run(1)
	check(d.live("well").size()==1 and d.zones.size()==1 and d.zones[0].inward,"g mine and gravity ring")
	d.kill(pod)
	run(1)
	check(u.exposed>0 and u.cd==222,"g exposed after pod loss")
	for moving: bool in [false,true]:
		u = setup("N",250)
		s.vel = UP*485 if moving else Z
		var heavy := d.spawn(d.Kind.DIRECT,u.p,Z,35,16,330,true)
		var shots: Array[Sector.Threat] = []
		for j in 7: shots.append(d.spawn(d.Kind.ROW,u.p+UP*(38*j),Z,9,8,350))
		run(70)
		check(heavy.remaining>0 and u.load==5 and d.live("mote").size()==5,"N cap excludes special rounds")
		check(d.active.size()==3 and d.health==1000,"N consumes exactly five and no extra HP")
		run(126)
		var chambers := d.live("mote")
		check(u.cd==54 and bool(u.alarm)==moving and chambers[0].lock.is_normalized(),"N varies aim by motion")
		var at := chambers[0].p
		var ray := chambers[0].lock
		s.pos = UP*330
		run(20)
		check(chambers[0].p==at and chambers[0].lock==ray,"N commits after warning")
		d.kill(chambers[0])
		run(34)
		check(d.live("mote").is_empty() and u.exposed>0 and d.active.size()==15,"N lost chamber reduces attack")
		check(d.active.back().pattern==(d.Path.IGNITE if moving else d.Path.ARC),"N volley type")
	u = setup("N",118)
	run(1)
	check(d.live("mote").size()==3,"N fallback chambers")
	for part in d.live("mote"): d.kill(part)
	run(75)
	check(u.disruption>0 and d.active.is_empty(),"N cut the entire magazine")
	u = setup("N",147)
	for i in 3: d.Shell.chamber(d,u,u.p+R*140)
	for part in d.live("mote"): d.kill(part)
	check(u.disruption>0 and u.load==0 and u.cd==276,"early magazine break earns the same opening")

func crossings() -> void:
	var u := setup("C",30)
	# A quick crossing where neither endpoint overlaps the shield.
	u.prev = Vector2(22,0)
	u.p = Vector2(-22,0)
	s.pos = Vector2(14,u.radius+d.HIT_RADIUS-2)
	var entry := Vector2(-14,s.pos.y)
	check(s.pos.distance_to(u.p)>u.radius+d.HIT_RADIUS and entry.distance_to(u.prev)>u.radius+d.HIT_RADIUS,"disjoint frame endpoints")
	check(u.at(0.5)==Z and u.at(0.0)==u.prev and u.at(1.0)==u.p,"display interpolation does not write to physics")
	d.resolve(s,entry)
	check(d.taken==1,"swept glancing contact")
	u = setup("S",50)
	var z := d.zone("test",u,d.Zone.Shape.DISK,s.pos,Z,24,2,1)
	d.begin(s,1,false)
	d.resolve(s,s.pos)
	check(z.age==1 and not z.active() and not z.spent and d.taken==0,"last warning frame is safe")
	d.begin(s,2,false)
	d.resolve(s,s.pos)
	check(z.age==2 and z.active() and z.spent and d.taken==1,"visible live frame deals damage")
	d.begin(s,3,false)
	d.resolve(s,s.pos)
	check(not z.active() and z.age==3,"fade frame is safe")

func formations() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3200
	var ok := true
	var seen := {}
	var early := 0
	var late := 0
	var patterns := {}
	for repeat in 120:
		var order := Sector.Voyage.draw_bosses(rng)
		patterns["".join(order)] = 1
		for level in range(1,16):
			var plan := Sector.Voyage.new(level,rng)
			var total := 0
			for group in plan.groups:
				total += plan.strength(group)
				var elites := 0
				for k in group:
					seen[k] = true
					if k in plan.Stats.ELITE: elites += 1
					ok = ok and group.count(k)==1 and (k!="H" or group.length()>1)
				if level<=4: early += elites
				if level>=12: late += elites
				ok = ok and elites<=(1 if level<8 else 2)
			ok = ok and total==plan.total
	check(ok and patterns.size()>80,"1800 waves with distinct random roles, variable boss schedule and stable budgets")
	check(late>early*4 and early>0,"elite presence grows")
	for k: String in Sector.Stats.ROWS: check(seen.has(k),"campaign includes "+k)

func ambushes() -> void:
	for seq in 2:
		var miner := setup("M",500)
		d.level = 5
		d.voyage = Sector.Voyage.new(5,RandomNumberGenerator.new())
		d.half_size = d.arena_size/2
		miner.seq = seq*2
		for i: int in [-1,1]: d.make("pod",miner.p+UP*i*95,100,miner,UP*i*95)
		s.vel = R*420
		d.fire(miner,s)
		check(d.zones.size()==1 and d.live("mine").size()==2,"M paired deployment")
		var z := d.zones[0]
		var a: Unit = z.owner
		var b: Unit = z.anchor
		check(not a.solid and not b.solid and a.vulnerable and b.vulnerable,"wire endpoints interceptible and harmless")
		check(absf(z.a.direction_to(z.b).dot(R))==float(seq),"wire alternates orientation")
		var mark := z.a.lerp(z.b,0.5)
		s.vel = Z
		run(54)
		check(a.p==z.a and b.p==z.b and not z.overlaps(mark,12),"endpoints arrive before arming")
		check("雷索" in Hints.describe(d),"visible wire counterplay")
		if seq:
			d.kill(b)
			check(z.expired() and miner.disruption==72,"cutting far side disrupts caster")
		else:
			z.age = z.windup
			s.pos = mark
			d.protected_ticks = 0
			check(z.overlaps(mark,12),"only the lit line damages")
			d.resolve_zones(s)
			check(z.spent and not z.overlaps(mark,12),"wire single hit")
			d.kill(miner)
			check(z.expired() and not a.hp and not b.hp,"retreat removes both anchors")
	for intercepted: bool in [true,false]:
		var jumper := setup("T",84)
		d.level = 6
		d.voyage = Sector.Voyage.new(6,RandomNumberGenerator.new())
		var point := jumper.p
		jumper.exit_point = s.pos if intercepted else UP*360
		jumper.jump = 1
		run(1)
		if intercepted:
			check(jumper.disruption>0 and jumper.p==point and d.zones.is_empty(),"block landing prevents seam")
		else:
			check(d.zones.size()==1 and "裂隙" in Hints.describe(d),"long warp leaves warning")
			var beam := d.zones[0]
			check(beam.a==point and beam.b==jumper.p and jumper.prev==jumper.p and not beam.active(),"no teleport contact through the beam")
			d.kill(jumper)
			check(beam.expired(),"kill caster cancels seam")
	var guard := setup("B",1)
	d.level = 7
	d.voyage = Sector.Voyage.new(7,RandomNumberGenerator.new())
	guard.load = 5
	run(1)
	check(d.zones.size()==1 and "缺口" in Hints.describe(d) and guard.exposed>0,"punish wall spam with a readable gap")
	var ring := d.zones[0]
	ring.age = ring.windup+21
	var edge := guard.face*ring.radius()
	check(ring.overlaps(ring.a+edge,20) and not ring.overlaps(ring.a-edge,20),"rear gap matches the guard")

# Compare the display geometry with live spawns. These checks cover both
# light-wing and ordinary fleets and do not substitute a second shot model.
func sights() -> void:
	const Sight := preload("res://src/render/AttackSight.gd")
	for wings: bool in [false,true]:
		for k: String in ["B","C","V"]:
			for load_: int in ([0,5] if k=="B" else [0]):
				var u := setup(k,1)
				if wings: d.stream = Sector.Light.new("SCLVTM",d,true)
				u.load = load_
				u.face = Vector2.from_angle(2.96)
				var rays := Sight.shield_fan(u.load,wings) if k=="B" else Sight.secondary(k)
				d.fire(u,s)
				var velocities := PackedFloat32Array()
				for b in d.active:
					velocities.append(u.face.angle_to(b.velocity))
					check(b.seeking==(k=="V"),k+" seeker marker matches steering")
				velocities.sort()
				check(velocities.size()==rays.size(),k+" warning counts real projectiles")
				for j in mini(rays.size(),velocities.size()):
					check(absf(velocities[j]-rays[j])<0.0001,k+" preview aligns with muzzle")
	for k: String in ["C","V"]:
		for near: bool in [true,false]:
			var u := setup(k,1)
			u.face = Vector2(-0.76,-0.65).normalized()
			u.p = Vector2(-834,-151) if near else Vector2(623,129)
			var route := Sight.rush(u.p,u.face,d.half_size,u.radius,k=="V")
			d.fire(u,s)
			u.cd=d.cycle(k)
			for i in u.ray: d.pilot(u,s)
			check(route[-1].distance_to(u.p)<0.01,k+" rush reaches predicted end even against wall")
	var mender := setup("H",1)
	for level in Sector.Voyage.LEVELS.size():
		d.voyage.difficulty = level
		mender.age = d.interval(178)-79
		check(Sight.delay(d,mender)==54,"tender warning follows difficulty")
		mender.link = Unit.new()
		check(Sight.delay(d,mender)<0,"no false ray when repairing")
		mender.link = null
		mender.age += 53
		check(Sight.delay(d,mender)==1,"last pair warning before launch")
		mender.age += 1
		d.active.clear()
		d.pilot(mender,s)
		check(Sight.delay(d,mender)<0 and d.active.size()==2,"tender arcs leave on the predicted tick")
	var sight := Sight.new()
	var sweeper := setup("S",1)
	sweeper.seq = 2
	sweeper.face = -R
	d.fire(sweeper,s)
	var trail := sight.bend(Sector.Path.WEAVE,710,0.051,60)
	var round_: Sector.Threat = d.active[2]
	var start := round_.pos
	for j in 60:
		d.steer_rounds()
		round_.pos += round_.velocity/60
		if (j+1)%3==0:
			check(round_.pos.distance_to(start-trail[(j+1)/3])<0.01,"weave forecaster follows live steering")

# Production parts are sampled before and after destruction. Director clocks,
# firing solutions and projectile positions remain owned by the encounter.
class TideProbe extends "res://src/render/bosses/Signals.gd":
	var sweeps := 0
	func tide_path(_zone: Zone) -> void: sweeps += 1

func elite_sights() -> void:
	const Bay := preload("res://src/render/Foundries.gd")
	const Tells := preload("res://src/render/EliteTells.gd")
	const Wing := preload("res://src/render/EliteArt.gd")
	var host := setup("N",118)
	run(1)
	var pearls := Sector.Shell.cartridges(d,host)
	check(pearls.size()==3 and Bay.sockets(host,d.units)==7,"new shells announce three pearls")
	if pearls.size()==3:
		d.kill(pearls[1])
		check(Bay.sockets(host,d.units)==5 and host.load==3,"missing second pearl leaves a dark socket even before sweep")
		run(Sector.Shell.LOAD-Sector.Shell.AIM)
		check(Tells.ready(pearls[0])==54 and Tells.ready(pearls[1])<0,"only surviving pearls show lock")
		d.disrupt(host,68)
		check(Tells.ready(pearls[2])<0,"interrupted pearls hide their spread")
	var loom := setup("E",105)
	run(1)
	var knots := d.live("knot")
	check(knots.size()==2 and Bay.sockets(loom,d.units)==3,"thread both live knots")
	if knots.size()==2:
		run(84)
		check(Tells.ready(knots[0])==20,"both knots carry the loom firing clock")
		d.kill(knots[0])
		check(Bay.sockets(loom,d.units)==2 and Tells.ready(knots[0])<0,"cut node loses its warning")
		run(20)
		check(d.active.size()==6,"one knot gives exactly six rounds")

	var barge := setup("g",99)
	var well := d.attachment("well",Vector2(430,-320),barge,false)
	d.stream = Sector.Light.new("SCLVTM",d,true)
	well.age = Sector.MINE_ARM-1
	well.v = Vector2(-471,286)
	s.pos = Vector2(-520,-90)
	d.active.clear()
	var aim := Z
	while well.age<Sector.WELL_BURST:
		well.age += 1
		d.hazard(well,s)
		if well.age==Sector.MINE_ARM: aim = Tells.burst_center(well)
		check(Tells.burst_center(well).distance_to(aim)<0.002,"telegraph compensates for gravity mine drift")
	check(d.active.size()==3,"armed gravity mine shatters into three")
	for i in d.active.size():
		var ray := d.active[i]
		check(ray.pos.distance_to(aim)<0.002 and ray.velocity.normalized().is_equal_approx(well.lock.rotated((i-1)*Sector.SHARD_SPREAD)),"well spawns at the predicted position and angle")

	for k: String in ["r","v","c"]:
		for wings: bool in [true,false]:
			for side: int in [-1,1]:
				var u := setup(k,1)
				if wings: d.stream = Sector.Light.new("SCLVTM",d,true)
				u.face = Vector2.from_angle(2.4)
				u.lock = Vector2.from_angle(-2.94)
				u.flank = side
				var rays := Tells.departures(u,wings)
				Sector.Wing.steer(d,u,s)
				check(d.active.size()==rays.size(),k+" exact number of launch marks")
				for i in mini(rays.size(),d.active.size()):
					check(d.active[i].velocity.normalized().is_equal_approx(rays[i]),k+" correct muzzle")
	for k: String in ["p","v","s"]:
		var u := setup(k,75)
		s.vel = Vector2(-44,642)
		Sector.Wing.steer(d,u,s)
		check(Vector2.from_angle(Wing.bearing(u)).is_equal_approx(u.lock),k+" predicted orientation")
		if k=="s":
			check(d.zones.size()==3 and d.zones[2].windup-d.zones[0].windup==42,"sentinel exposes all three times")
		if k=="v":
			var probe := TideProbe.new()
			var plane := Node2D.new()
			probe.draw(plane,d,false)
			check(not d.zones.is_empty() and probe.sweeps==0,"sail ripple cannot draw a jellyfish tentacle to map origin")
			d.zones.clear()
			d.zone("tide",u,Sector.Zone.Shape.RAIL,Z,R*400,31,95,20)
			probe.draw(plane,d,false)
			check(probe.sweeps==1,"jellyfish still shows its sweeping tentacle")
			plane.free()

const Field := preload("res://src/training/DrillField.gd")
const Cast := Field.Cast
const Book := Field.Book

func prepare_drill(index: int) -> Unit:
	d = Field.new()
	s = Sector.Model.new()
	s.pos = -R*300
	d.arena_size = Vector2(2240,1260)
	d.setup(Field.plan(index))
	tick = 0
	d.intro = 0
	return d.units[0]

func drill_geometry() -> void:
	var caster := prepare_drill(1)
	var blade := Cast.scythe(caster,Z,R*960,UP*240)
	blade.age = blade.windup-1
	check(not blade.overlaps(Z,52),"the preflight trace is harmless")
	blade.age = blade.windup+52
	check(blade.point(blade.age).distance_to(blade.b)<0.01,"sickle reaches the marked apex")
	check(not blade.overlaps(R*480,52),"sickle does not fill its chord")
	check(not blade.crosses(R*480+UP*130,R*480+UP*320,52),"pilot can cross the spent wake")
	check(blade.crosses(blade.b+UP*106,blade.b-UP*106,52),"relative opposing sweep meets the blade")
	blade.age = blade.windup+78
	check(blade.overlaps(R*480-UP*240,52),"return stroke occupies the other side")
	blade.age = blade.windup+blade.duration-1
	check(blade.point(blade.age).is_zero_approx(),"blade returns to its empty cradle")
	blade.advance()
	check(not blade.overlaps(Z,52),"the recovery is harmless")

	var limit := Book.GAP-Book.RAIL-Sector.HIT_RADIUS
	for j: int in [-1,1]:
		var rail := Cast.gate(caster,Z,R,j,90)
		rail.age = rail.windup
		var n := R.orthogonal()*j
		check(not rail.overlaps(n*limit,52) and rail.overlaps(n*(limit+0.05),52),"gate endcap is open at exact tangency")
		rail.advance()
		check(rail.a.is_equal_approx(n*Book.GAP+R*Book.SLIDE),"wall travels with its endcaps")
		check(rail.crosses(rail.a+R*110,rail.a-R*115,52),"moving gate catches a fast reverse crossing")
		check(not rail.crosses(R*110,-R*115,52),"gate leaves the marked opening clear")
		check(not rail.crosses(rail.a+R*420,rail.a-R*420,52),"wrapping is not a cut through the wall")
		check(not rail.crosses(rail.b+n*71+R*120,rail.b+n*71-R*120,52),"finite wall has a route around each tip")
		caster.hp = 0
		check(rail.expired() and not rail.crosses(rail.a,rail.a,52),"destroying the emitter cancels the wall")
		caster.hp = caster.cap
	for i in 8:
		s.pos = (d.half_size-Vector2.ONE*52)*Vector2.from_angle(i*PI/4).sign()
		var normal := caster.p.direction_to(s.pos).orthogonal()
		var gap := s.pos+normal*Field._space(s.pos,normal,d.half_size-Vector2.ONE*52)
		var limit_at := d.half_size-Vector2.ONE*52
		check(gap.is_equal_approx(gap.clamp(-limit_at,limit_at)),"edge of arena leaves a reachable opening")

func drill_timing() -> void:
	for key: String in Book.HULLS:
		check(key not in Sector.Stats.ROWS and key not in Sector.Stats.PARTS,"no campaign or archive slot for "+key)
	var u := prepare_drill(1)
	run(u.cd-Book.READY)
	check(d.zones.size()==1 and d.zones[0].age==1 and d.cues.has("warn"),"sickle cues when the path appears")
	run(Book.READY-1)
	check(not d.zones[0].active() and u.alarm==0,"blade has a complete warning")
	run(1)
	check(d.zones[0].active() and u.alarm==Book.RETURN_TIME and d.cues.has("launch"),"weapon release matches the first swept tick")
	run(58)
	check(d.zones[0].spent and (d.zones[0] as Cast).contact_tick>=0 and u.exposed>0,"only one scored contact and a real counter window")

	u = prepare_drill(2)
	run(u.cd-Field.TRACK+1)
	var spot := s.pos
	s.pos += R*300
	run(Book.STAMP_STEP)
	s.pos += UP*340
	run(Book.STAMP_STEP)
	check(d.zones.size()==3 and d.zones[0].a==spot and d.zones[1].a==spot+R*300 and d.zones[2].a==s.pos,"press records each position independently")
	for i in 3:
		run(u.cd-(2-i)*Book.STAMP_STEP)
		var found := 0
		for zone in d.zones:
			if zone.age==zone.windup: found+=1
		check(found==1 and d.cues.has("launch"),"each press begins once and on cue")
	check(u.exposed>0 and u.cd==d.cycle("U"),"heavy breech opens after the third strike")

	u = prepare_drill(3)
	run(u.cd)
	check(d.zones.size()==2 and d.zones[0].active() and d.zones[1].active(),"gate halves start together")
	s.pos=(d.zones[0].a+d.zones[1].a)/2
	run(1)
	check(not d.zones[0].spent and not d.zones[1].spent,"pass through gate at full shield radius")
	s.pos=d.zones[0].a
	run(1)
	check(d.zones[0].spent and not d.zones[1].spent,"contact consumes only the touched half")
	d.kill(u)
	d.resolve_zones(s)
	check(d.zones.is_empty(),"destroyed caster leaves no live rails")

	u = prepare_drill(4)
	run(u.cd-Book.SCAN+48)
	check(u.load>0 and u.load<Book.ACQUIRE,"lamp bank fills inside the cone")
	s.pos=u.p+R*300
	run(16)
	check(u.load==0,"acquisition drains outside the scan")
	run(48)
	check(not u.alarm and d.active.is_empty() and u.exposed>0,"broken track has no outgoing volley")

	u = prepare_drill(4)
	run(u.cd-Book.SCAN)
	for i in Book.SCAN:
		run(1)
		if u.alarm: break
	check(u.alarm==Field.VOLLEY and u.load==Book.ACQUIRE and d.cues.has("pin"),"four lights pin the old position")
	var fixed := u.face
	s.pos+=UP*340
	run(Book.FIXED-1)
	check(d.active.is_empty(),"full warning delay after lock")
	for i in 3:
		run(1 if i==0 else Book.BURST_STEP)
		check(d.active.size()==i+1 and d.active.back().velocity.normalized().is_equal_approx(fixed),"burst does not retarget a dodge")
	check(u.exposed>0 and not u.alarm and not u.load,"tracking resets after volley")

	prepare_drill(5)
	check(d.waves==PackedStringArray(["FW","UI"]) and d.outstanding()==4,"a tandem drill has two finite groups")
	run(66)
	for ship in d.units: d.kill(ship)
	run(1)
	check(d.wave==1 and d.outstanding()==2 and d.zones.is_empty() and d.intro==72,"second flight gets a clean entrance")
	check(d.health==d.voyage.strength("UI"),"remaining hull budget belongs to flight two")

func _ready() -> void:
	drill_geometry()
	drill_timing()
	elite_sights()
	sights()
	fleet()
	ambushes()
	elite()
	crossings()
	formations()
	print("Fleet checks: ",count," failures: ",failures)
	get_tree().quit(failures)
