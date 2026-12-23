extends Node

const EffectText := preload("res://src/ui/EffectText.gd")

const Lab := preload("res://src/app/Game.gd")
const D := Lab.Duel
const P := Lab.Pacts
const R := Vector2.RIGHT
const Z := Vector2.ZERO
var lab := Lab.new()
var errors := 0
var total := 0

func check(ok: bool, what: String) -> void:
	total += 1
	if not ok:
		errors += 1
		push_error(what)

func slow_crossing() -> void:
	for wrapped: bool in [false,true]:
		lab.flow._start(1,false)
		var center := lab.get_viewport_rect().size*0.5
		var edge := lab.duel.arena_size.x*0.5
		var cursor := center+R*(edge-2)*lab.camera.current_zoom
		lab.ship.pos = R*(edge-16)
		lab.ship.vel = R*30
		lab._mouse_aim(cursor)
		if wrapped:
			lab.ship.pos = R*(edge+1)
			lab._wrap_player(true)
		var moved := center+Vector2.UP*240
		for i in 20:
			var look := lab._mouse_aim(cursor+R*2 if i<18 else moved)
			if i==17: check(look==R,"a still pointer stays steady at low speed")
			if i>=18:
				var point := (moved-center)/lab.camera.current_zoom
				check(look.is_equal_approx(lab.ship.pos.direction_to(point)),"a long seam cannot veto new aim")
			lab.advance(Z,look,false,Z)
		check(not lab.ship.drift_count,"releasing the heading lock is not a drift")
	lab.flow._start(1,false)
	lab.ship.pos = R*(lab.duel.arena_size.x*0.5-16)
	lab.ship.vel = R*30
	lab.last_cursor = lab.get_viewport_rect().size*Vector2(0.99,0.5)
	var inward := lab.get_viewport_rect().size*0.5
	check(lab._mouse_aim(inward)==R,"first sample still protects the nose")
	lab.tick += 20
	check(lab._mouse_aim(inward)==-R,"a command on the first locked step is not forgotten")

func _ready() -> void:
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	var comet := D.Model.new()
	comet.fuel = 20
	lab.duel.style.move(comet,true)
	check(comet.fuel==20,"no drift refund without Comet")
	comet.pacts.pieces[P.FLAME] = 3
	lab.duel.style.move(comet,true)
	lab.duel.style.move(comet,false)
	check(comet.fuel==25,"one Comet refund per drift")
	comet.perfect_turn = true
	lab.duel.style.move(comet,true)
	check(comet.fuel==38,"perfect and Comet refunds stack")
	var a := D.HeatLoad.new()
	var b := D.HeatLoad.new()
	for t: int in [0,60]:
		check(not a.feed(t),"no early blast")
	check(not b.feed(36),"independent targets")
	check(a.feed(120) and a.times.is_empty(),"third hit and reset")
	for t: int in [60,157]: check(not b.feed(t),"window expires")
	check(b.feed(180),"rolling window")
	lab.flow._start(5,false)
	for k in 140: lab.flow.school.play(lab)
	var s := lab.duel.style
	check(s.counts.get("尾迹聚爆",0)>=1,"real jet trigger")
	# The training meter sums fractional damage. Only live hulls round each hit.
	var three_hits_and_blast := (3.0+2.4)*lab.duel.pacts.trail
	var recorded: float = lab.duel.meter.sources[P.Source.TRAIL]
	check(recorded>three_hits_and_blast or is_equal_approx(recorded,three_hits_and_blast),"dummy records three hits and a 240% explosion")
	lab.flow._start(6,false)
	lab.duel.protected_ticks = 24
	lab.ship.pos = lab.duel.sentry-R*103
	lab.advance(Z,R,false,R,true)
	check(lab.duel.meter.sources[P.Source.IMPACT]>0 and lab.duel.shield>lab.duel.pacts.shield*0.65,"ram after hit and repair")
	lab.flow._start(6,false)
	lab.ship.pos = lab.duel.sentry-R*120
	lab.advance(Z,R,false,R,false)
	for i in 6: lab.advance(Z,R,false,Z)
	check(lab.duel.style.counts.has("精准冲撞"),"quick tap carries through contact")
	var build := P.new()
	for t: int in [P.RAM,P.WAVE,P.REPAIR]:
		build.pieces[t] = 6
		build.layers[t] = 200
	build.compile_stats()
	check(is_equal_approx(build.ram(build.shield),build.shield*2.32) and is_equal_approx(build.ram(build.shield/2),build.shield*2.32*0.7) and build.ram(0)==0,"damage calibration")
	var ram := D.new()
	ram.equip(build)
	ram.shield = build.shield*0.5
	ram.craft = Lab.Model.new()
	ram.ramming = true
	for tick: int in [0,24,48]:
		ram.style.now = tick
		ram.contact_id = tick
		if tick>0: ram.style.ignition = tick
		ram.hurt(30,D.Kind.CONTACT,R)
		var expected := 0.58 if tick==48 else 0.53
		check(ram.ram_ok and is_equal_approx(ram.shield,build.shield*expected),"3%% ram, 5%% precise, shared 48-step cooldown at %d"%tick)
	lab.flow._start(7,false)
	for k in 85: lab.flow.school.play(lab)
	s = lab.duel.style
	check(s.rank>=4 and s.chain>=2 and s.peak_chain<=5,"mixed chain reaches S")
	for k in 190: s.begin(lab.ship,Z)
	check(s.rank==0 and s.peak>=4,"grade decay and peak")
	var sector := Lab.Sector.new()
	sector.equip(build)
	var u := Lab.Sector.Unit.new()
	u.k = "B"
	u.hp = 5000
	u.radius = 60
	sector.ram_unit = u
	sector.style.normal = R
	check(sector.ram_target(100) and u.hp==4989,"frontal armor")
	sector.style.normal = -R
	check(sector.ram_target(100) and u.hp==4889,"rear armor")
	u.guard = 2
	check(not sector.ram_target(100) and u.hp==4889,"blocked ram gives no credit")
	build.pieces[P.FLAME] = 6
	build.pieces[P.ETCH] = 6
	build.compile_stats()
	u.guard = 0
	u.k = "S"
	u.p = Z
	u.hp = 5000
	var close := Lab.Sector.Unit.new()
	close.hp = 5000
	close.p = R*120
	var far := Lab.Sector.Unit.new()
	far.hp = 5000
	far.p = R*240
	sector.units.assign([u,close,far])
	sector.detonate(u,R)
	check(u.hp==5000-roundi(build.trail*2.4),"direct nova")
	check(close.hp==5000-roundi(build.trail*1.2) and far.hp==5000,"splash radius and falloff")
	check(close.scorch.times.is_empty() and close.etch.stacks==0,"no recursive splash")
	lab.manual = true
	lab.flow._start(1,false)
	for dir: Vector2 in [R,-R,Vector2.UP,Vector2.DOWN,Vector2.ONE.normalized()]:
		lab.ship.aim = dir
		lab.ship.heading = dir
		lab.ship.vel = dir*700
		lab.ship.pos = dir.sign()*(lab.duel.arena_size*0.5-Vector2.ONE*(lab.Tuning.ENTRY-1))
		lab._wrap_player(true)
		var mouse := lab.aim_anchor
		check(mouse.is_finite() and lab._mouse_aim(mouse+R*3).is_equal_approx(dir),"stationary mouse retains entry aim")
		var moved := mouse+Vector2.DOWN*250+R*97
		check(lab._mouse_aim(moved)==dir and lab.transit!=Z,"ignore deliberate mouse sweep during transit")
		lab.ship.pos = dir.sign()*(-lab.duel.arena_size*0.5+Vector2.ONE*(lab.Tuning.EXIT+lab.NOSE-1))
		check(lab._mouse_aim(moved)==dir,"hold until the nose clears the landing")
		lab.ship.pos += dir.sign()*2
		var expected := (lab.camera.center+(moved-lab.get_viewport_rect().size*0.5)/lab.camera.current_zoom-lab.ship.pos).normalized()
		check(lab._mouse_aim(moved).is_equal_approx(expected) and not lab.aim_anchor.is_finite() and lab.last_cursor==moved,"current pointer resumes without counting a drift")
		lab.ship.pos = dir.sign()*lab.duel.arena_size*0.5-dir*19
		lab.ship.yaw = 5.0
		lab.ship.aim = dir.rotated(0.64)
		var held := lab._mouse_aim(moved)
		lab.ship.step(Z,held,false,Z,false,false,0.0)
		check(lab.ship.heading.is_equal_approx(dir) and lab.ship.yaw==0,"nose lock arrests residual yaw")
		lab.ship.vel = -dir*180
		lab._mouse_aim(mouse)
		check(lab.transit==Z,"bounce releases the near seam")
	var near_edge := R*(lab.duel.arena_size.x*0.5-14)
	lab.ship.heading = R
	lab.ship.aim = R
	lab.ship.vel = Vector2(2,480)
	lab.ship.thrust = Z
	lab.ship.pos = near_edge
	var inside := lab.get_viewport_rect().size*0.5
	check(lab._mouse_aim(inside).x<0 and lab.transit==Z,"tangent cannot coast far enough to cross")
	lab.ship.pos = -near_edge
	lab.transit = R
	check(lab._mouse_aim(inside+Vector2.DOWN*200).y>0 and lab.transit==Z,"stall after wrapping cannot lock out steering")
	slow_crossing()
	# Drive the real yaw integrator across a seam with a slightly off-axis pointer.
	for axis: Vector2 in [R,-R,Vector2.UP,Vector2.DOWN,Vector2.ONE.normalized()]:
		for miss: float in [20.0,65.0]:
			lab.flow._start(1,false)
			var ship := lab.ship
			var edge := axis.sign()*lab.duel.arena_size*0.5
			var pointer := edge-axis*3+axis.orthogonal()*miss
			if axis.x!=0 and axis.y!=0: pointer = edge-Vector2(3,miss)
			var cursor := lab.get_viewport_rect().size/2+pointer*lab.camera.current_zoom
			ship.pos = edge-axis*300
			ship.aim = axis
			ship.heading = axis
			ship.vel = axis*850
			lab.last_cursor = cursor
			var worst := 0.0
			for step in 44:
				var aim := lab._mouse_aim(cursor)
				ship.step(Z,aim,false,Z,false,false,0.0)
				lab._wrap_player(true)
				if lab.crossings>0 and lab.transit==Z: break
				worst = maxf(worst,absf(rad_to_deg(axis.angle_to(ship.heading))))
			print("Seam ",axis," offset ",miss," peak ",worst)
			check(lab.crossings==1 and worst<1.0,"no pre-wrap yaw spike")
	lab.flow._start(1,false)
	var center := lab.get_viewport_rect().size*0.5
	var edge_x := lab.duel.arena_size.x*0.5
	var edge_mouse := center+Vector2(edge_x-2,60)*lab.camera.current_zoom
	lab.ship.pos = R*(edge_x-185)
	lab.ship.vel = R*700
	lab.ship.aim = R
	lab.last_cursor = edge_mouse
	check(lab._mouse_aim(edge_mouse)==R,"lock on approach")
	check(lab._mouse_aim(edge_mouse+Vector2.UP*2)==R,"ignore edge jitter")
	check(lab._mouse_aim(center).dot(R)<0 and not lab.aim_anchor.is_finite(),"turn inward before crossing")
	lab.last_cursor = edge_mouse
	lab._mouse_aim(edge_mouse)
	lab.ship.vel = -R*450
	check(lab._mouse_aim(edge_mouse).y>0.2 and not lab.aim_anchor.is_finite(),"abort on recoil")
	lab.ship.vel = R*700
	lab.duel.mirror = true
	check(lab._mouse_aim(edge_mouse).y>0.2 and not lab.aim_anchor.is_finite(),"reflection arena unaffected")
	lab.duel.mirror = false
	lab.ship.pos = -R*160
	lab.last_cursor = center
	check(lab._mouse_aim(center)==R and not lab.aim_anchor.is_finite(),"interior aim unaffected")
	lab.flow._start(4,false)
	check(not lab.aim_anchor.is_finite(),"restart clears seam")
	# Reach the goal, then send real input through the live physics callback.
	lab.flow._start(5,false)
	lab.manual = false
	for k in 90:
		lab.flow.school.play(lab)
		lab.flow.check_goal()
		if lab.flow.victory_hold>0: break
	lab.manual = true
	lab.feedback.reset_motion()
	check(lab.flow.victory_hold==1 and not lab.flow.complete,"goal latches once")
	var before := lab.tick
	var old_heading := lab.ship.heading
	var old_fuel := lab.ship.fuel
	lab.ship.heading = -lab._look()
	var facing := lab.ship.heading
	lab.pending = Vector2.UP
	lab.tap = true
	Input.action_press("move_up")
	lab._physics_process(1.0/60)
	Input.action_release("move_up")
	check(lab.tick==before+1 and lab.ship.boosted and lab.ship.fuel<old_fuel,"dash accepted while observing")
	check(lab.ship.shot and lab.ship.heading!=facing,"fire and steering while observing")
	check(lab.trail.last_drift>lab.flow.goal_ribbon,"new plume independent of goal")
	lab.manual = false
	for j in 300:
		if lab.flow.complete: break
		lab.advance(Z,old_heading,true,R if j%36==0 else Z)
		lab.flow.check_goal()
	check(lab.flow.complete and lab.flow.victory_hold<=260,"continued flight cannot postpone graduation")
	lab.flow._start(4,false,lab.flow.DriftDemo.WINGS)
	check(not lab.duel.ignition(lab.duel.scorch,Z,R) and lab.duel.scorch.times.is_empty(),"no heat without Comet")
	var basic := P.new()
	check(basic.ram(50)==0,"starter collision has no attack")
	basic.pieces[P.RAM] = P.FIRST[P.RAM]
	basic.compile_stats()
	check(basic.ram(0)==0 and basic.ram(50)>0,"active ram requires shield")
	for lesson: int in [6,7]:
		lab.flow._start(lesson,true)
		check(lab.duel.pacts.pieces[P.RAM]==6 and lab.duel.shield>0,"ram course loadout")
		check("破阵舰团" in lab.flow._caption(),"ram prerequisite in demo")
	for line: String in lab.flow.school.TIPS+lab.flow.school.NOTES:
		check(lab.flow.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x<1840,"caption fits")
	for line: String in lab.flow.desk.TIPS:
		var font: Font = lab.flow.desk.font
		var lines: PackedStringArray = EffectText.effect_lines(line,1728,23)
		check(830-font.get_ascent(23)+ceili(font.get_height(23))*lines.size()<lab.flow.desk.action(0).position.y,"training description fits")
		for part in lines:
			check(font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x<=1728,"training line width")
	lab.queue_free()
	await get_tree().process_frame
	print("Style checks: ",total," failures: ",errors)
	get_tree().quit(errors)
