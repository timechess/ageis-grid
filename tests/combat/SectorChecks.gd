extends Node
const R := Vector2.RIGHT
const Z := Vector2.ZERO
var lab := preload("res://src/app/Game.gd").new()
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	push_error(label)
	failures += 1

func snap(id: String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.has_environment("AGEIS_TEST_CAPTURE"): return
	lab._display(1.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("TEMP").path_join("Sector-"+id+".png"))


const Sector := preload("res://src/combat/Sector.gd")
func fly(n: int, shoot:=false) -> void:
	for i in n:
		var d := lab.sector
		d.armor = 100
		d.shield = 50
		lab.advance(Z,lab.ship.pos.direction_to(d.units[0].p) if not d.units.is_empty() else R,shoot,Z)

const P := preload("res://src/build/Pacts.gd")

# Direct durability checks avoid random rolls and long bot fights.
func survival_checks() -> void:
	var baseline := P.new()
	baseline.compile_stats()
	for faction: int in [P.REPAIR,P.WAVE,P.FOLD]:
		var build := P.new()
		build.pieces[faction] = P.SECOND[faction]
		build.layers[faction] = 40 if faction!=P.FOLD else 200
		build.compile_stats()
		check(build.shield+build.armor>baseline.shield+baseline.armor,"survival investment "+P.NAMES[faction])
		if faction==P.REPAIR: check(build.armor_regen>0,"armor regeneration")
		if faction==P.WAVE: check(build.immune>0 and build.immune<1 and build.shield_regen>10,"partial evasion")
		if faction==P.FOLD: check(build.immune==0 and build.armor_regen==0,"offensive shields do not repair")
	var d := Sector.new()
	d.equip(baseline)
	d.hurt(70,d.Kind.FIELD,R)
	check(d.armor==90 and d.shield==0,"shield break halves spill")
	d.protected_ticks = 0
	d.hurt(70,d.Kind.FIELD,R)
	check(d.armor==20,"unshielded contact pays full amount")

func test_pack(id: int, group: String) -> Sector:
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(id))
	var d := lab.sector
	var plan := Sector.Voyage.new(id,d.fleet_rng)
	plan.groups = PackedStringArray([group,"S"])
	plan.total = plan.strength(group)+plan.hp("S")
	d.setup(plan)
	return d

func last_salvo() -> void:
	for outcome: String in ["first","last","still fighting","already lost","cooperative"]:
		var d := test_pack(2,"S")
		if outcome!="first": d._next()
		d.intro = 0
		d.armor = 0 if outcome=="already lost" else 1
		d.shield = 0
		d.voyage.cooperative = outcome=="cooperative"
		d.spawn(Sector.Kind.DIRECT,lab.ship.pos+R*65,-R*780,10,4,30)
		if outcome!="still fighting": d.kill(d.units[0])
		d.resolve(lab.ship,lab.ship.pos)
		match outcome:
			"first": check(d.armor==1 and not d.finished and d.wave==1 and d.active.is_empty(),"clear fire on transfer")
			"last": check(d.armor==1 and d.finished and d.active.is_empty() and d.cues.has("win"),"a living pilot clears the final salvo")
			_: check(d.armor==0 and d.finished and d.cues.has("loss"),"no last-shot reprieve when "+outcome)

func light_wing_checks() -> void:
	var plan := preload("res://tests/fixtures/BuildFixture.gd").plan(6)
	for mode: int in [Sector.Voyage.Mode.STANDARD,Sector.Voyage.Mode.AUTO,Sector.Voyage.Mode.SURVIVAL]:
		plan.mode = mode
		for coop: bool in [false,true]:
			plan.cooperative = coop
			plan.seat = 2 if coop else 0
			var field := Sector.new()
			field.arena_size = Vector2(2240,1260)
			field.setup(plan,true)
			var enabled := not coop and mode!=Sector.Voyage.Mode.SURVIVAL
			check((field.stream!=null)==enabled,"continuous formation scope")
			if coop:
				check(field.waves.size()==2 and field.escorts()==0 and field.outstanding()==6,"both personal batches begin offscreen")
				field.equip(P.new())
				var ship := Sector.Model.new()
				ship.equip(field.pacts)
				var opening := field.intro
				for tick in range(1,opening+2*Sector.Relay.GAP+1):
					field.begin(ship,tick,false)
					if tick==opening or tick==opening+Sector.Relay.GAP:
						check(field.escorts()==(1 if tick==opening else 2),"stagger personal ships")
				check(field.wave==0 and field.escorts()==3 and field.outstanding()==6 and not field.relief,"first batch complete, second still reserved")
				continue
			if not enabled:
				check(field.waves.size()==2 and field.escorts()==3 and not field.relief,"unchanged solo survival batches")
				continue
			check(field.waves==plan.groups and field.stream.roster.length()==3 and not field.wing_salvos(),"regular two-batch voyage")
			check(field.units.is_empty() and field.outstanding()==6,"reserve counts before contact")
			# Exercise a synthetic queue longer than the four-ship front.
			field.waves = PackedStringArray(["".join(plan.groups)])
			field.stream = Sector.Light.new(field.waves[0],field,true)
			for u in field.stream.entering:
				check(not field.inside_arena(u.p,0),"start beyond edge")
			var front := field.stream.entering.filter(func(u: Sector.Unit) -> bool: return u.k=="rank")[0] as Sector.Unit
			var side := field.stream.direction.orthogonal()
			var bend := 0.0
			for tick in Sector.Light.FLIGHT-1:
				field.stream.step(field)
				bend = maxf(bend,absf((front.p-front.home).dot(side)))
			check(bend>30,"column banks before crossing the firing line")
			check(field.units.is_empty() and field.left==plan.total,"no early targets or lost health")
			field.stream.step(field)
			check(front.p.is_equal_approx(front.home) and front.face.dot(Sector.Light.rank_velocity(front).normalized())>0.999,"continuous rank handoff")
			check(field.live("rank").size()==7 and field.escorts()==1,"first column")
			for tick in Sector.Light.FLIGHT: field.stream.step(field)
			check(field.live("rank").size()==14 and field.escorts()==2,"overlapping columns")
			for u in field.units:
				check(field.inside_arena(u.p,0) and u.entry_delay>0,"safe arrival")
			var scout := field.live("rank")[0]
			var lead := scout.owner as Sector.Unit
			var hp := lead.hp
			var charge := field.charge
			field.hit_unit(scout,scout.p,R,false,10000)
			check(scout.dead and lead.hp==hp-scout.cap,"no overkill transfer")
			check(field.ledger.dealt==scout.cap and field.dealt[Sector.Source.MAIN]==scout.cap,"one damage credit")
			check(field.charge==charge and field.outstanding()==6,"no extra pulse or defense credit")
			field.kill(lead)
			for u in field.units:
				if u.owner==lead: check(u.hp==0,"withdraw with the leader")
			for tick in 900: field.stream.step(field)
			check(field.escorts()==4 and field.stream.remaining()==1,"bounded pressure")
			check(field.outstanding()==5 and field.batch_id==1,"no extra wave trigger")
			check(preload("res://tests/fixtures/BuildFixture.gd").clear_stream(field)==5,"reserve replenishes")
			check(field.left==0 and field.outstanding()==0,"no phantom objectives")

	# An active ram can cross a column without spending its main-hull bounce.
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(6))
	var field := lab.sector
	field.setup(field.voyage,true)
	fly(72)
	var build := P.new()
	build.pieces[P.RAM] = P.FIRST[P.RAM]
	build.compile_stats()
	field.equip(build)
	field.intro = 0
	lab.ship.burst = 0.2
	var target := field.live("rank")[0]
	target.entry_delay = 0
	target.prev = lab.ship.pos
	target.p = lab.ship.pos
	target.hp = 1000
	target.cap = 1000
	var before := field.style.last_ram
	field.resolve(lab.ship,lab.ship.pos)
	var remaining := target.hp
	check(remaining<1000 and field.style.last_ram==before,"light hull does not consume rebound")
	field.resolve(lab.ship,lab.ship.pos)
	check(target.hp==remaining,"sustained light contact cannot hit every tick")

func stream_salvos() -> void:
	var d := Sector.new()
	d.arena_size = Vector2(2240,1260)
	d.setup(preload("res://tests/fixtures/BuildFixture.gd").plan(6),true)
	d.stream.alternate_salvos = true
	var ship := Sector.Model.new()
	ship.pos = R*400
	var guard := d.deploy("B",Z,0)
	guard.face = R
	guard.load = 5
	d.fire(guard,ship)
	check(d.active.size()==5 and d.active[0].velocity==R*735 and guard.exposed>0,"directional shield counter")
	for b in d.active: check(b.trail_cost>0,"counter can be intercepted")
	d.active.clear()
	var well := d.attachment("well",Z,guard,false)
	well.age = Sector.MINE_ARM
	d.hazard(well,ship)
	check(well.lock==R and d.active.is_empty(),"well warns before firing")
	ship.pos = -R*400
	well.age = Sector.WELL_BURST
	d.hazard(well,ship)
	check(d.active.size()==3 and d.active[1].velocity==R*465 and d.active[1].lifetime==54,"well shards keep original aim and expire locally")
	d.active.clear()
	var sail := d.deploy("v",Z,0)
	sail.cd = 75
	Sector.Wing.steer(d,sail,ship)
	sail.cd = 1
	Sector.Wing.steer(d,sail,ship)
	check(d.active.size()==7 and d.active[3].curve>0 and d.zones.is_empty(),"sail sweeps without ripple")
	d.active.clear()
	var beacon := Sector.Wing.pod(d,"buoy",guard,Z,173)
	beacon.age = d.interval(54)-9
	Sector.Wing.part(d,beacon,ship)
	check(d.active.size()==3 and d.active[1].velocity==-R*420,"beacon pulses")
	d.active.clear()
	guard.hp = 0
	Sector.Wing.part(d,beacon,ship)
	check(d.active.is_empty() and beacon.hp==0,"lost host stops pulse")

func missile_checks() -> void:
	var d := Sector.new()
	d.arena_size = Vector2(2240,1260)
	d.setup(preload("res://tests/fixtures/BuildFixture.gd").plan(6),true)
	d.stream.alternate_salvos = true
	var ship := Sector.Model.new()
	ship.pos = Vector2(500,300)
	var hunter := d.deploy("V",Z,0)
	hunter.face = R
	d.fire(hunter,ship)
	check(d.active.size()==3 and hunter.ray==34,"hunter launches three seekers and dashes")
	for b in d.active: check(b.seeking and b.trail_blockable,"each seeker has a blockable head")
	for i in 10: d.steer_rounds(ship.pos)
	check(d.active[1].velocity.y<0 and d.active[2].velocity.y>0,"salvo fans out before steering")
	d.active.resize(1)
	var missile := d.active[0]
	d.steer_rounds(ship.pos)
	check(missile.velocity.y>0 and missile.velocity.length()>315 and missile.velocity.angle()<0.07,"seeker accelerates with bounded steering")
	var trail := preload("res://src/combat/DriftTrail.gd").new()
	d.trail_blocked.connect(trail.on_block)
	ship.drift_ready = true
	ship.drift_count = 1
	for i in 3: trail.advance(ship,d,i)
	for c in trail.clouds:
		c.center = missile.pos+R*42
		c.previous = c.center
	var segment := trail.segments[0]
	var before := segment.durability
	d.resolve(ship,ship.pos,trail.blocker(1))
	check(trail.blocks==1 and d.active.is_empty() and segment.durability==before-Sector.TrailRules.SEEKER,"trail consumes the missile once")
	trail.free()
	d.fire(hunter,ship)
	d.active.resize(1)
	missile = d.active[0]
	missile.age = 90
	missile.pos = R*1102
	missile.velocity = R*840
	ship.pos = -R*1050
	d.steer_rounds(ship.pos)
	check(missile.velocity.x>830,"crossing cannot reverse a missile")
	d.resolve(ship,ship.pos)
	check(d.active.is_empty() and d.taken==0,"missile breaks at the near wall without hitting the other side")
	var ordinary := d.spawn(Sector.Kind.DIRECT,Z,R*500,10,1,60)
	check(ordinary==missile and not ordinary.seeking and ordinary.wake.is_empty(),"pooled rounds lose guidance")
	d.active.clear()
	d.stream = null
	d.fire(hunter,ship)
	check(d.active.size()==3 and d.active.all(func(b: Sector.Threat) -> bool: return b.seeking),"hunter owns the seeker salvo even without a wing")

func _ready() -> void:
	survival_checks()
	add_child(lab)
	lab.set_physics_process(false)
	lab.audio.muted = true
	last_salvo()
	light_wing_checks()
	stream_salvos()
	missile_checks()
	for id in range(1,16):
		lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(id))
		var d := lab.sector
		check(d.health==d.voyage.total,"budget")
		check(is_equal_approx(d.arena_size.y,1260.0*float(Sector.ZOOM.get(id,1.0))),"camera")
		for w in d.waves.size():
			check(d.wave==w and d.intro==72,"warp")
			fly(72)
			var budget := d.left
			for u in d.units:
				if not u.owner: budget += u.hp
			check(budget==d.health,"sum of hulls")
			# Check raw damage on an unguarded target in every wave.
			var probe := Sector.Unit.new()
			probe.hp = 100
			probe.k = "S"
			d.hit_unit(probe,Z,R,true)
			d.hit_unit(probe,Z,R,true,10,Sector.Source.TRAIL)
			check(probe.hp==80,"fixed main and trail damage R%d"%id)
			fly(40)
			if w==0: await snap(str(id)+"a")
			fly(260 if d.boss else 72,true)
			if w==0: await snap(str(id)+"b")
			if id==1: check(d.health<d.voyage.total and d.charge>0,"live fire")

			if id==4:
				check(d.boss.stats.has("dive") and d.boss.sequence>=2,"kite leads with a dive then adapts")
			if id==7:
				var group := d.live("C")
				for u in group: u.p = Z
				if group.size()>0: d.kill(group[0])
				check(d.live("C").is_empty(),"cascade")
			if id==8:
				check(d.boss.stats.has("veil") and d.boss.sequence>=2,"jellyfish leaves its school")
			if id==14:
				check(d.boss.stats.has("hunt") and d.live("scale").size()>=6,"articulated flight")
				d.boss.core.hp = floori(d.boss.core.cap*0.5)
				fly(1)
				fly(d.boss.transition+8)
				check(d.phase==2 and d.boss.action=="coil","coil phase")
			if id==15:
				check(d.boss.stats.has("return"),"time reversal")
				d.boss.core.hp = floori(d.boss.core.cap*0.59)
				fly(1)
				fly(d.boss.transition+1)
				check(d.boss.action=="echo" and not d.mirror,"mirror waits for the new shell's echo")
				fly(83)
				lab.ship.pos.x = d.half_size.x+2
				lab.ship.vel = R*100
				lab._wrap_player(true)
				check(d.mirror and lab.ship.vel.x<0 and lab.ship.pos.x>0,"reflection")
			preload("res://tests/fixtures/BuildFixture.gd").clear_stream(d)
			for u in d.units:
				if u.hp>0: d.kill(u)
			fly(1)
		check(d.finished and d.health==0 and d.armor>0,"clear "+str(id))
		lab.flow.title()
		check(lab.menu,"isolated sector returns to title")
	var test := test_pack(5,"MS")
	fly(72+132)
	await snap("pods")
	var m := test.live("M")[0]
	check(test.live("mine").size()>0,"armed mines")
	for u in test.live("pod"): test.kill(u)
	var n := test.units.size()
	test.fire(m,lab.ship)
	check(n==test.units.size(),"disarm")
	fly(1)
	check(test.wave==0 and m.hp>0,"destroying pods alone no longer wins the wave")
	test = test_pack(10,"SB")
	fly(72)
	test.battle = 72000
	fly(1)
	check(test.wave==0,"no timeout victory")
	for u: Sector.Unit in test.units.duplicate(): test.kill(u)
	fly(1)
	check(test.wave==1 and test.intro==72,"the last hull triggers the next batch")
	for armor in 2:
		lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(4,false))
		test = lab.sector
		var seen: Array[String] = []
		test.encountered.connect(func(k: String) -> void: seen.append(k))
		test.intro = 0
		test.armor = armor
		for u in test.units:
			if test._main(u): test.kill(u)
		test.resolve(lab.ship,lab.ship.pos)
		if armor==0:
			check(test.finished and test.wave==0 and not test.boss and seen.is_empty(),"a posthumous kill never deploys or records the boss")
		else:
			check(not test.finished and test.boss and seen==[test.voyage.boss_key],"a living pilot meets the boss normally")
	test = test_pack(6,"TS")
	fly(72)
	lab.ship.energy = 23
	test.protected_ticks = 0
	test.spawn(0,lab.ship.pos,Z,35,3,30,true)
	fly(1)
	check(lab.ship.locked,"heat pulse")
	fly(229)
	await snap("jump")
	var jammer := lab.sector.live("T")[0]
	check(jammer.jump>0,"jump tell")
	var goal := jammer.exit_point
	lab.ship.pos = -goal
	fly(jammer.jump)
	check(jammer.p==goal and jammer.prev==goal,"no jump sweep")
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(15))
	fly(72+137)
	await snap("clock")
	check(lab.sector.active.size()>18,"stopped and outgoing clock rounds")
	for path in range(1,6):
		test = lab.sector
		test.active.clear()
		test.round_at(Z,R,205,path,0.04)
		var b := test.active[0]
		var v := b.velocity
		for i in 51: test.steer_rounds()
		check(b.velocity!=v and b.trail_blockable,"steering and interception")
		check(b.trail_cost==[10,10,8,15,8,6][path],"pattern cost")
	test = test_pack(2,"SS")
	test.intro = 0
	var trail := lab.trail
	lab.ship.drift_ready = true
	lab.ship.drift_count = 1
	for i in 3: trail.advance(lab.ship,test,i)
	var segment := trail.segments[0]
	for c in trail.clouds: c.center = R*200
	var first := test.units[0]
	var second := test.units[1]
	first.p = R*200
	second.p = first.p
	second.guard = 30
	test.burn(trail)
	check(segment.durability==54 and trail.hits==1,"one charge per damaged target, no cost on immunity")
	test.burn(trail)
	check(segment.durability==54,"cooldown costs nothing")
	test.spawn(Sector.Kind.ROW,first.p,Z,8,5,20,false,50)
	test.resolve(lab.ship,lab.ship.pos,trail.first_contact)
	check(trail.blocks==1 and segment.durability==4,"custom round shares durability with damage")
	first.trail_cd = 0
	second.guard = 0
	second.trail_cd = 0
	test.burn(trail)
	check(second.hp==second.cap and trail.hits==2 and trail.clouds.is_empty(),"damage exhaustion stops subsequent targets")
	var pooled := test.spawn(Sector.Kind.ROW,first.p,Z,8,5,20)
	test.resolve(lab.ship,lab.ship.pos,trail.first_contact)
	check(pooled.trail_cost==10 and test.active.has(pooled),"pooled cost reset and no same-step ghost block")
	# Isolated first target versus a whole voyage including escorts.
	for mode in 2:
		for id in range(1,16):
			lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(id,mode==0))
			var d := lab.sector
			check(d.health==d.voyage.total,"fixed hull budget")
			if d.stream: fly(72)
			check(is_equal_approx(d.shot,d.voyage.damage(d.units[0].k)),"fixed enemy hit")
			var target := d.units[0]
			var hp := target.hp
			d.intro = 0
			if d.boss: d.boss.time = 1
			check(d.hit_unit(target,target.p-R*target.radius,-R,false,100) and target.hp<hp,"first primary reaches the hull")
	lab.queue_free()
	for i in 4: await get_tree().process_frame
	print("Sector checks: ",count," failures: ",failures)
	get_tree().quit(failures)
