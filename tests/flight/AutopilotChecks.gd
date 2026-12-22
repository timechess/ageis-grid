extends Node

const Trait := preload("res://src/build/Modules.gd").Trait
const Goal := preload("res://src/build/Modules.gd").Goal
const Lab := preload("res://src/app/Game.gd")
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const Auto := Lab.AutoPilot
const Run := Lab.Run
const Sight := Auto.Sight
const Keys := Auto.PilotKey
var lab := Lab.new()
var view := SubViewport.new()
var failures := 0
var checks := 0

func check(ok: bool,why: String) -> void:
	checks += 1
	if ok: return
	if failures<5: push_error(why)
	failures += 1

func start(mode: int,index := 1,faction := 4) -> void:
	var run := Fixture.loadout(index,faction,0)
	run.p.rng.seed = 5240
	run.before.p.rng.seed = 5240
	run.mode = mode
	run.voyage.mode = mode
	lab.campaign = run
	lab.current_plan = run.voyage
	lab.flow._start(0,false)

func key(code: Key,pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	lab._input(event)

func shoot(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	lab._input(event)

func step() -> void:
	lab.feedback.stop_until = 0
	lab.slow_frames = 0
	lab._physics_process(1.0/60)

func rhythm() -> void:
	var plan := Auto.Rhythm.new()
	var weights := [0,0,0]
	for n in 10: weights[Auto.Rhythm.choose(n)] += 1
	check(weights==[6,3,1],"draw weights")
	var valid := true
	var repeats := false
	var tick := 0
	for j in 40:
		plan.sample(tick)
		var grade := plan.grade
		var next: int = tick+[600,360,300][grade]
		plan.sample(next-1)
		var resumed := Auto.Rhythm.new()
		resumed.start = tick
		resumed.sample(next-1)
		if plan.grade!=grade or plan.age!=next-1-tick or resumed.grade!=grade or resumed.age!=plan.age or resumed.bias!=plan.bias or resumed.slip!=plan.slip: valid = false
		plan.sample(next)
		if plan.start!=next or plan.age: valid = false
		if grade==plan.grade: repeats = true
		tick = next
	check(valid and repeats,"flight intervals, independent repeats and mid-segment restore")

func limits() -> void:
	start(Run.Mode.AUTO)
	var pilot := lab.pilot
	var ship := lab.ship
	var initial_fuel := ship.fuel
	shoot(true)
	key(KEY_SHIFT,true)
	key(KEY_SPACE,true)
	Input.action_press("move_up")
	Input.action_press("fire")
	Input.action_press("dash")
	for j in Auto.DELAY:
		pilot.observe(lab.sector,ship,lab.tick)
		step()
	check(lab.tick==Auto.DELAY and not pilot.active and pilot.held==0,"wait for observed data")
	check(not lab.hits and ship.fuel==initial_fuel and ship.vel==Vector2.ZERO and not lab.activate,"no manual override")
	for k: String in ["move_up","fire","dash"]: Input.action_release(k)
	shoot(false)
	key(KEY_SHIFT,false)
	key(KEY_SPACE,false)
	step()
	check(pilot.active and pilot.seen==0 and pilot.decided==Auto.DELAY,"reaction floor")
	for j in 42: step()
	check(not pilot.active and pilot.held==0,"no scenes invented between draws")
	for j in 148:
		pilot.observe(lab.sector,ship,lab.tick)
		step()
	key(KEY_ESCAPE,true)
	var frame := lab.tick
	var elapsed := lab.campaign.pilot_ticks
	for j in 100: step()
	check(lab.halted and lab.tick==frame and lab.campaign.pilot_ticks==elapsed and pilot.held==0 and pilot.history.is_empty(),"paused flight")
	key(KEY_ESCAPE,true)
	step()
	check(not lab.halted and lab.tick==frame+1 and not pilot.active,"resume with no stale dash")
	lab.flow.title()
	check(not lab.pilot,"no pilot on title")

func sight() -> void:
	start(Run.Mode.AUTO)
	var d := lab.sector
	d.intro = 0
	var craft := d.units[0]
	var z := d.zone("second",craft,Sight.Shape.RAIL,Vector2.ZERO,Vector2(740,-260),22,54,6)
	z.visible_from = 27
	var b := d.spawn(d.Kind.DIRECT,Vector2(270,80),Vector2.UP*900,8,9,120)
	var first := Sight.new()
	first.sample(d,lab.ship,0,null)
	check(first.warnings.is_empty() and first.shots[0].speed==Vector2.ZERO,"no hidden beam or future bullet velocity")
	z.age = 26
	z.b = Vector2(-775,23)
	b.pos += Vector2.UP*90
	b.velocity = Vector2.DOWN*900
	craft.v = Vector2.UP*800
	var second := Sight.new()
	second.sample(d,lab.ship,6,first)
	check(second.warnings.is_empty() and second.ships[0].speed.is_zero_approx(),"no controller motion")
	var forecast := Sight.new()
	forecast.sample(d,lab.ship,6,null,true)
	check(second.shots[0].speed==Vector2.UP*900 and forecast.shots[0].speed==Vector2.DOWN*900
		and forecast.warnings.size()==1 and second.warnings.is_empty(),"only the ace sees the turn and queued beam")
	z.age = 27
	var visible := Sight.new()
	visible.sample(d,lab.ship,12,second)
	check(visible.warnings.size()==1 and visible.warnings[0].b==z.b,"first visible sample of second rail")
	z.b = Vector2.ZERO
	check(visible.warnings[0].b!=z.b,"past observations cannot track live attacks")
	var hidden := Sight.new()
	z.passage = true
	z.age = 26
	z.b = Vector2.LEFT*750
	hidden.sample(d,lab.ship,6,null,true)
	check(hidden.warnings.is_empty(),"even an ace waits for the next visible passage")
	z.age = 27
	z.slide = Vector2(12,0)
	var sweeping := Sight.new()
	sweeping.sample(d,lab.ship,12,second)
	var mark := sweeping.warnings[0]
	check(mark.passage and is_equal_approx(mark.onset,0.5) and mark.slide==Vector2(720,0),"delayed pilot reads the visible countdown and travel")
	z.plate = Sight.Zone.new("test",craft,Sight.Shape.LANE,Vector2.ZERO,Vector2.UP,0,40,6)
	z.plate.spent = true
	var clear := Sight.new()
	clear.sample(d,lab.ship,18,sweeping)
	check(clear.warnings.is_empty(),"spent plate also releases the advancing piston")
	lab.flow.title()

func passages() -> void:
	# A regular pilot entering with lateral momentum has to brake or steer
	# even when a boss is intangible and no gun target remains.
	for key: String in Fixture.KEYS:
		for phase in range(2,Sight.Sector.Stats.PHASES[key].size()+2):
			start(Run.Mode.AUTO,Fixture.KEYS.find(key),1)
			lab.flow.gate.finish()
			lab.waiting = false
			var pilot := lab.pilot
			pilot.rhythm.seed_value = 3621
			var d := lab.sector
			d.intro = 0
			var boss := d.boss
			boss.phase = phase-1
			boss.turn = -1
			boss.core.hp = floori(boss.core.cap*boss.thresholds[phase-2])
			lab.ship.pos = Vector2(400,-200)
			lab.ship.vel = Vector2(-500,-150)
			lab.ship.heading = Vector2.RIGHT
			var observed := false
			var moved := false
			for i in 320:
				pilot.observe(d,lab.ship,lab.tick)
				step()
				if not boss.transition: break
				if pilot.active and pilot.brain.route.passage:
					observed = true
					if pilot.held & (Keys.MOVE|Keys.DASH): moved = true
			var label := key+str(phase)
			check(boss.phase==phase and not boss.transition and observed,label+" observes a complete transition")
			check(pilot.rhythm.grade==Auto.Rhythm.Grade.REGULAR and pilot.seen<=lab.tick-Auto.DELAY,label+" keeps perception delay")
			check(moved,label+" steers away without a gun target")
			check(not d.taken,label+" clears the marked attacks")
			lab.flow.title()

func loadout_changes() -> void:
	# A new pilot is created for each launch. Keep a partner in both slots
	# so a retired "must be alone" rule cannot hide behind this test.
	for fitted: bool in [false,true]:
		var r := Run.new()
		r.slots[0] = r.card(12 if fitted else 41)
		r.slots[1] = r.card(85)
		r.slots[2] = r.card(41 if fitted else 12)
		r.slots[3] = r.card(1)
		r.rebuild()
		var plan := Auto.Brain.new()
		plan.setup(r,lab.ship.tune)
		check(plan.drift_fit==fitted and plan.swivel==fitted,"only active equipment changes flight priorities")

	# Observe the real growth controller before and after it spends its cap.
	start(Run.Mode.AUTO,0,Run.P.HEAT)
	var sector := lab.sector
	sector.intro = 0
	var brain := lab.pilot.brain
	var previous: Sight
	for stage in 3:
		if stage==1: lab.campaign.award(1,lab.campaign.trigger_limit(1))
		if stage==2: lab.campaign.p.lock_layers = true
		var v := Sight.new()
		v.sample(sector,lab.ship,stage+1,previous)
		brain.route.view = v
		brain.growth.read(brain.route)
		check(v.wants(Goal.FIRE)==(stage==0) and brain.growth.fire==(stage==0),"stop seeking gun-hit stacks when unavailable")
		if stage==2: check(v.goals.is_empty(),"locked growth cannot drive the pilot")
		previous = v
	lab.flow.title()

func ram_run() -> void:
	# Put a shielded ram build on course for a visible hull. The target
	# will intersect a long projection, but there is time to ignite.
	var run := Fixture.loadout(0,Run.P.RAM,3)
	var brain := Auto.Brain.new()
	brain.setup(run,lab.ship.tune)
	var v := Sight.new()
	v.frame = 120
	v.span = Vector2(2400,1400)
	v.armor = 100
	v.shield = 80
	v.shield_max = 80
	v.fuel = 95
	v.cool = 80
	v.heading = Vector2.RIGHT
	v.gun = Vector2.RIGHT
	v.velocity = Vector2.RIGHT*540
	var hull := Sight.Contact.new()
	hull.key = 1
	hull.kind = "K"
	hull.solid = true
	hull.main = true
	hull.radius = 100
	hull.point = Vector2(430,0)
	v.ships.append(hull)
	var pilot := Auto.Rhythm.new()
	var hand := Vector2.RIGHT*205
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,v)
	check(brain.throttle and not brain.ignite and brain.direction.x>0.95,"close before committing a shielded ram")
	v.frame += 24
	hull.point = Vector2(206,0)
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,v)
	check(brain.ignite and brain.direction.x>0.95,"ignite when the target enters the collision window")
	v.frame += 24
	v.last_impact = v.frame-5
	v.velocity = Vector2.LEFT*390
	hull.point = Vector2(387,0)
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,v)
	check(brain.ignite and brain.direction.x>0.95,"spend a new ignition to redirect after rebound")
	v.frame += 24
	v.last_impact = -999
	v.velocity = Vector2.RIGHT*540
	hull.point = Vector2(430,0)
	var gauges := Sight.new()
	gauges.shield = 0
	gauges.fuel = 95
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,gauges)
	check(not brain.can_ram and brain.choice!="approach","a new shield loss overrides a delayed reading")
	v.frame += 24
	gauges.shield = 80
	gauges.fuel = 0
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,gauges)
	check(not brain.can_dash and brain.choice!="approach","reserve ignition fuel before closing")
	v.frame += 24
	v.last_impact = v.frame-5
	gauges.fuel = Auto.Brain.Model.IGNITION*brain.pact.cost-1
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,gauges)
	check(not brain.can_dash and not brain.ignite,"do not budget a free fuel refund after contact")
	v.last_impact = -999
	v.frame += 24
	hull.speed = Vector2.UP*1770
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,v)
	check(brain.choice not in ["ram","approach"],"wait for an overtaking flyby to pass")
	hull.speed = Vector2.ZERO
	v.frame += 24
	v.shield = 0
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,v)
	check(not brain.can_ram and brain.choice not in ["ram","approach"],"a broken shield cancels the attack run")
	v.frame += 24
	v.shield = v.shield_max
	hull.guarded = true
	brain.decide(v,v.frame+Auto.DELAY,[],hand,pilot,v)
	check(not brain.target and not brain.can_ram,"no run against an intangible boss")

func cool_down() -> void:
	var brain := Auto.Brain.new()
	var growth := brain.growth
	var v := Sight.new()
	brain.route.view = v
	v.armor = 100
	v.cool = 20
	v.goals = {Goal.COOL:true,Goal.HOT_COMBO:true}
	growth.read(brain.route)
	var waits := not growth.coast(v,false)
	v.goals.erase(Goal.HOT_COMBO)
	growth.read(brain.route)
	var turns := not growth.coast(v,true) and growth.coast(v,false)
	v.urgent = true
	growth.read(brain.route)
	check(waits and turns and not growth.coast(v,false),"anneal in a firing gap after sustained heat, abandon it on a short clock")

	brain.pact = Run.P.new()
	brain.pact.pieces[Run.P.HEAT] = 6
	v.shield = 30
	v.full_heat = true
	var attack := brain._allow_fire(v,true,brain._can_spend(v))
	var leave := not brain._allow_fire(v,false,brain._can_spend(v))
	v.reserved = 22
	check(attack and leave and not brain._allow_fire(v,true,brain._can_spend(v)),"forced fire requires aim and a shield surplus after pending damage")
	brain.target = Sight.Contact.new()
	brain.route.heading = Vector2.RIGHT
	var meter := Sight.new()
	meter.charge = 100
	meter.cool = 20
	meter.urgent = true
	brain._fire(meter)
	var warm := not brain.pulse
	meter.hot = true
	brain._fire(meter)
	var peak := brain.pulse and brain.trigger
	meter.full_heat = true
	brain._fire(meter)
	check(warm and peak and not brain.pulse,"use visible overdrive charge at peak before full heat")
	brain.target = null
	brain.pact.pieces[Run.P.TIME] = 6
	brain.capabilities[Trait.DEFER_DAMAGE] = 1
	v.rapid = true
	v.pulse_left = 1
	brain._fire()
	check(brain.pulse and not brain.trigger,"cancel paid extension without a target even with deferred hits")

func summary() -> Array:
	return [lab.tick,lab.ship.pos,lab.ship.vel,lab.ship.heading,lab.ship.gun,lab.ship.fuel,lab.ship.energy,
		lab.duel.shield,lab.duel.armor,lab.duel.health,lab.hits,lab.ship.drift_count,lab.duel.pulse,lab.crossings]

func replay() -> void:
	start(Run.Mode.AUTO)
	var pilot := lab.pilot
	pilot.rhythm.seed_value = 50 # Regular, ace and rookie within the same replay.
	var grades := 0
	var frames: Array[Array] = []
	var previous := 0
	var actions := 0
	var pulse := false
	var bounded := true
	var delayed := true
	var cadence := true
	for i in 1900:
		if lab.duel.finished: break
		pilot.observe(lab.sector,lab.ship,lab.tick)
		var old := pilot.cursor
		var center := Vector2(view.size)*0.5+(lab.ship.pos-lab.camera.center)*lab.camera.current_zoom
		step()
		var point := pilot.cursor
		grades |= 1<<pilot.rhythm.grade
		actions |= pilot.held
		pulse = pulse or lab.duel.pulse>0
		if point.distance_to(old)>Auto.MAX_TRAVEL+0.001 or not Rect2(Vector2.ZERO,view.size).has_point(point): bounded = false
		if old.distance_to(center)>1.0 and absf((old-center).angle_to(point-center))>Auto.MAX_TURN+0.0001: bounded = false
		if pilot.active and pilot.rhythm.grade!=Auto.Rhythm.Grade.ACE and i-pilot.seen<Auto.DELAY: delayed = false
		if pilot.held!=previous and i%Auto.BEAT!=0: cadence = false
		frames.append([point,pilot.held,summary()])
		previous = pilot.held
	check(grades==7 and bounded and delayed and cadence,"all three grades respect mouse and input limits")
	check(actions==15 and pulse and lab.hits>10 and lab.ship.drift_count>0,"all four controls in real play")
	# The second flight uses a normal ship and the viewport's real cursor.
	# Supply the four buttons only. No gun bearing, dash vector or resolved
	# special move from the recording is supplied to the human input path.
	start(Run.Mode.STANDARD)
	check(not lab.pilot,"manual voyage")
	previous = 0
	var matched := 0
	var mouse := InputEventMouseMotion.new()
	for frame in frames:
		mouse.position = frame[0]
		mouse.global_position = mouse.position
		view.push_input(mouse,true)
		var mask: int = frame[1]
		for bit: int in [Keys.MOVE,Keys.DASH,Keys.FIRE,Keys.PULSE]:
			if not ((previous^mask) & bit): continue
			var down := bool(mask & bit)
			if bit!=Keys.PULSE:
				var name_: String = {Keys.MOVE:"move_up",Keys.DASH:"dash",Keys.FIRE:"fire"}[bit]
				if down: Input.action_press(name_)
				else: Input.action_release(name_)
			match bit:
				Keys.MOVE: key(KEY_W,down)
				Keys.DASH: key(KEY_SHIFT,down)
				Keys.FIRE: shoot(down)
				Keys.PULSE: key(KEY_SPACE,down)
		previous = mask
		step()
		if summary()!=frame[2]:
			print("Replay mismatch ",lab.tick," ",summary()," vs ",frame[2]," cursor ",view.get_mouse_position()," vs ",frame[0])
			break
		matched += 1
	for k: String in ["move_up","fire","dash"]: Input.action_release(k)
	check(matched==frames.size(),"identical gameplay from recorded mouse and keys for %d ticks"%frames.size())
	lab.flow.title()

func _ready() -> void:
	view.size = Vector2i(1920,1080)
	add_child(view)
	view.add_child(lab)
	lab.audio.muted = true
	lab.set_process_input(false)
	lab.set_physics_process(false)
	lab.set_process(false)
	rhythm()
	limits()
	sight()
	passages()
	loadout_changes()
	ram_run()
	cool_down()
	replay()
	view.queue_free()
	await get_tree().process_frame
	print("Autopilot checks: ",checks," failures: ",failures)
	get_tree().quit(failures)
