extends Node
const Model := preload("res://src/flight/FlightModel.gd")
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
var lab: Lab
var failures := 0
var total := 0

func check(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failures += 1
		push_error(title)

func _ready() -> void:
	for preset in 2: cruise(preset)
	steering()
	boost()
	ember_ignition()
	recharge()
	drift_checks()
	lab = Lab.new()
	lab.manual = false
	add_child(lab)
	Input.action_press("move_up")
	Input.action_press("move_right")
	check(lab._drive()==Vector2.UP,"forward-only ignores lateral input")
	Input.action_press("move_down")
	check(lab._drive()==Vector2.UP,"forward-only ignores reverse while thrusting")
	Input.action_release("move_up")
	check(lab._drive()==Z,"forward-only coasts with side and reverse pressed")
	Input.action_press("move_up")
	Input.action_press("move_left")
	check(lab._drive()==Vector2.UP,"W remains independent")
	for action: String in ["move_up","move_down","move_left","move_right"]:
		Input.action_release(action)
	for p: Vector2 in Lab.GATES:
		lab.ship.pos = p
		lab.advance(Z,R,false,Z)
	check(lab.gate==3,"gates")
	for j in 29: lab.advance(Z,R,false,Z)
	check(lab.gate==4,"dock")
	lab.restart()
	for j in 85:
		var ahead := lab.target+R*120*(lab.target.distance_to(lab.ship.pos)-50)/Model.MUZZLE_SPEED
		lab.advance(Z,(ahead-lab.ship.pos).normalized(),true,Z)
	check(lab.hits>0,"moving target")
	lab.restart()
	check(lab.hits==0 and lab.gate==0 and lab.bullets.is_empty() and lab.wake.samples==0,"reset")
	for j in 30: lab.advance(Z,R,false,R if j==0 else Z,true)
	check(lab.camera.magnification<0.95 and lab.camera.position.x>lab.ship.pos.x,"fast camera look-ahead and zoom")
	lab.advance(Z,R,true,Z,true)
	for j in 30: lab.advance(Z,R,false,Z,true)
	check(lab.bullets[0].x>lab.ship.pos.x+150 and lab.speeds[0].y==0,"shot clears boosting hull")
	lab.restart()
	check(lab.camera.magnification==1.0 and lab.camera.lead==Z,"camera reset")
	lab.select_preset(0)
	lab.ship.tune.brake = 1.1
	lab.select_preset(1)
	check(is_equal_approx(lab.ship.tune.brake,2.2),"presets independent")
	if DisplayServer.get_name()!="headless":
		await preview()
	lab.queue_free()
	for j in 6: await get_tree().process_frame
	print("Flight checks: ",total," failures: ",failures)
	get_tree().quit(failures)

func cruise(which: int) -> void:
	var m := Model.new()
	m.tune = Model.Tuning.profile(which)
	m.vel = R*520
	for i in 140: m.step(Z,Vector2.UP,false,Z)
	check(absf(m.pos.x-741.0)<0.2 and m.vel.y==0,"coast independent of heading")
	m.pos = Z
	m.vel = R*520
	var steps := 0
	while m.vel.x>0 and steps<60:
		m.step(Vector2.DOWN,R,false,Z)
		steps += 1
	check(steps==(11 if which==0 else 9),"brake steps %d preset %d"%[steps,which])

func steering() -> void:
	var m := Model.new()
	var dv: float = m.tune.accel*Model.DT
	m.vel = R*100
	m.step(Vector2.LEFT,R,false,Z)
	check(m.vel.x>90 and m.vel.x<100 and is_equal_approx(m.vel.y,-dv),"limited lateral correction")
	var diagonal := Vector2(3,4).normalized()
	m.vel = Z
	m.step(R,diagonal,false,Z)
	check(m.thrust.is_equal_approx(Vector2(-diagonal.y,diagonal.x)),"D follows angled cursor")
	m.vel = Z
	m.step(Vector2.DOWN,Z,false,Z)
	check(m.thrust.is_equal_approx(-diagonal),"center keeps aim")
	m.vel = Z
	m.step(Vector2(1,1).normalized(),R,false,Z)
	check(m.thrust.is_equal_approx(Vector2(-1,1).normalized()),"S+D relative diagonal")
	var other := Model.new()
	m = Model.new()
	for i in 12:
		m.step(Vector2(-1,-1).normalized(),Vector2.UP,false,Z)
		other.step(Vector2(1,-1).normalized(),Vector2.UP,false,Z)
	check(absf(m.pos.length()-other.pos.length())<0.01 and m.pos.length()>15,"diagonal symmetry")
	m = Model.new()
	m.step(Vector2.UP,Vector2.UP,false,Z)
	check(m.vel.is_equal_approx(m.heading*dv) and m.vel.x>0 and m.vel.y<0,"thrust follows hull")
	check(absf(rad_to_deg(m.gun.angle_to(m.heading))-5)<0.01,"servo limit")
	var max_yaw := 0.0
	var overshoot := false
	for i in 60:
		m.step(Z,Vector2.UP,false,Z)
		max_yaw = maxf(max_yaw,absf(m.yaw))
		overshoot = overshoot or m.heading.x< -0.001
	check(not overshoot and absf(rad_to_deg(max_yaw)-m.tune.turn)<0.1 and m.heading.distance_to(Vector2.UP)<0.005,"turn cap and settling")
	m.tune.gimbal = false
	m.step(Z,Vector2.DOWN,false,Z)
	check(m.gun==m.heading,"raw aim")

func boost() -> void:
	var m := Model.new()
	m.vel = Vector2.UP*400
	m.step(Z,-R,false,R)
	check(m.vel.x>320 and m.vel.y< -380 and m.fuel==82 and not m.sustaining,"pulse and lateral momentum")
	for i in 4: m.step(Z,-R,false,Z)
	m.step(Z,-R,false,-R)
	check(not m.boosted and m.fuel==82,"cooldown")
	for i in 3: m.step(Z,R,false,Z)
	check(m.boosted and m.fuel==64 and m.boost_dir==-R,"buffer preserves pointer")
	m = Model.new()
	for i in 30: m.step(Z,R,false,R if i==0 else Z,true)
	check(m.sustaining and absf(m.fuel-63)<0.01 and absf(m.vel.x-1583)<1,"sustained burn")
	for i in 12: m.step(Z,Vector2.UP,false,Z,true)
	check(m.boost_dir.y<0 and m.vel.y<0,"steer sustained thrust")
	var left := m.fuel
	m.step(Z,R,false,Z)
	check(not m.sustaining and m.fuel==left and m.vel.length()>520,"coast without hard clamp")
	m = Model.new()
	var glide := Model.new()
	glide.vel = R*1634
	m.vel = glide.vel
	for i in 30:
		glide.step(Z,R,false,Z)
		m.step(Vector2.UP,R,false,Z)
	check(m.vel.x>=glide.vel.x-0.01 and glide.vel.x>1050,"forward thrust never brakes a fast glide")
	m = Model.new()
	m.fuel = 21
	for i in 8: m.step(Z,R,false,R if i==0 else Z,true)
	check(not m.sustaining and absf(m.fuel)<0.001,"empty fuel")
	for i in 180: m.step(Z,R,false,Z,true)
	check(not m.sustaining and m.fuel>20,"requires fresh press")
	m = Model.new()
	m.fuel = 11
	m.step(Z,R,false,R)
	check(not m.boosted and m.pos==Z,"low fuel")
	m.cancel_input()
	m.fuel = 13
	m.step(Z,R,false,R,true)
	check(m.boosted and m.fuel==0 and m.fuel_debt==5 and not m.sustaining,"reserve only funds a pulse")
	check(m.fuel_delay==30,"reserve ignition has the normal recovery delay")
	for i in 50: m.step(Z,R,false,Z,true)
	check(m.fuel_debt==0 and m.fuel==0 and not m.boosted,"reserve repaid before refill")
	m = Model.new()
	m.fuel = 18
	m.pos = Vector2(1177,0)
	m.step(Z,R,false,Vector2(1,1))
	for i in 18: m.step(Z,R,false,Z)
	check(m.fuel==0 and m.pos.x>1180 and m.vel.x>180 and m.vel.y>180,"coast through former wall")

func ember_ignition() -> void:
	const P := Model.Pacts
	for pieces: int in [2,3]:
		for rapid: bool in [false,true]:
			var m := Model.new()
			m.pacts.pieces[P.ASH] = pieces
			m.pacts.layers[P.ASH] = 250
			m.pacts.compile_stats()
			var free: bool = pieces==3 and rapid
			m.fuel = 50
			m.step(Z,R,false,R,false,rapid)
			check(m.boosted and m.fuel_spent==(0 if free else Model.IGNITION) and m.fuel==50-m.fuel_spent,"Ember ignition %s/%s"%[pieces,rapid])
			check(m.pacts.life==P.TRAIL_TICKS and m.pacts.durability==228,"Ember retains durability, not lifetime")
	var ship := Model.new()
	ship.pacts.pieces[P.ASH] = 3
	ship.fuel = 0
	ship.fuel_debt = 4
	ship.step(Z,R,false,R,true,true)
	check(ship.boosted and not ship.sustaining and ship.fuel_debt==4 and ship.fuel_spent==0,"free pulse at zero fuel preserves debt")
	ship.step(Z,R,false,R,false,true)
	check(not ship.boosted,"Ember respects cooldown")
	ship.boost_cd = 0
	ship.step(Z,R,false,R,false,false)
	check(not ship.boosted,"cost returns after Overdrive")
	ship.step(Z,R,false,Z,false,true)
	check(ship.boosted,"buffered ignition uses Overdrive on execution")
	ship.boost_cd = 0
	ship.fuel_debt = 0
	ship.fuel = 50
	ship.step(Z,R,false,R,true,true)
	check(ship.boosted and ship.sustaining and is_equal_approx(ship.fuel_spent,Model.HOLD_DRAIN*Model.DT),"held thrust pays only its continuous cost")

func recharge() -> void:
	var m := Model.new()
	m.energy = 4
	m.step(Z,R,true,Z)
	var blocked := m.locked
	for i in 185:
		m.step(Z,R,true,Z)
		blocked = blocked and m.locked and not m.shot
	check(blocked and m.heat>0,"held trigger stays locked until cold")
	m.step(Z,R,true,Z)
	check(not m.locked and m.heat==0 and not m.shot,"complete cooldown")
	m.step(Z,R,true,Z)
	check(m.shot and m.heat==4,"held trigger resumes")
	m = Model.new()
	m.vel = R*600
	m.energy = 15
	for i in 12: m.step(Vector2.DOWN,R,false,Z)
	check(m.energy==15,"braking does not accelerate recovery")

	m.step(Z,R,false,Z)
	check(m.energy==15.75,"idle cooling starts after 12 steps at 45/s")
	# Compare one full heat/cool cycle instead of running a ten-minute clock.
	var held_rate := 0.0
	for controlled: bool in [false,true]:
		m = Model.new()
		var shots := 0
		var resting := false
		var frames := 0
		while frames<450:
			if controlled and m.heat>=96: resting = true
			m.step(Z,R,not resting,Z)
			frames += 1
			if m.shot: shots += 1
			if shots and m.heat==0: break
		check(frames<450 and shots==(24 if controlled else 25),"one heat cycle")
		var cadence := float(shots)/frames
		if controlled:
			check(cadence>=held_rate*1.09 and cadence<=held_rate*1.14 and held_rate>0,"controlled burst advantage")
		else: held_rate = cadence

func drift_checks() -> void:
	var bend := R.rotated(deg_to_rad(60))
	for finish: int in [1,6,7]:
		var ship := Model.new()
		ship.vel = R*450
		ship.step(Z,bend,false,bend)
		check(ship.drift_windup==6 and not ship.drift_ready and ship.drift_count==0,"windup does not spend a drift")
		for t in range(1,8):
			ship.step(Z,bend if t<finish else Vector2.DOWN,false,Z)
			if t==mini(finish,6): check(ship.drift_left==36,"full duration starts on release")
		check(ship.drift_count==1 and ship.perfect_turn==(finish<=6),"one verdict, including last windup tick")
	var fast := Model.new()
	fast.vel = R*350
	fast.step(Z,R,false,R,true)
	for i in 6: fast.step(Z,R.rotated(deg_to_rad(100)),false,Z,true)
	check(fast.drift_count==1 and fast.perfect_turn,"slow entry cannot hide later qualifying speed")
	var interrupted := Model.new()
	interrupted.vel = R*450
	interrupted.step(Z,bend,false,bend)
	interrupted.rebound_from_hull(R)
	for i in 7: interrupted.step(Z,bend,false,Z)
	check(interrupted.drift_count==0 and interrupted.drift_windup==0,"impact cancels pending drift")
	var up := Vector2.UP
	var m := Model.new()
	m.vel = R*600
	for i in 45: m.step(up,up,false,Z)
	check(m.drift_count==0,"W alone cannot drift")
	m = Model.new()
	m.vel = R*600
	m.step(Z,R,false,R)
	check(not m.drift_ready,"straight boost")
	m = Model.new()
	m.vel = R*600
	m.step(Z,up,false,up,false,false,0.0)
	check(not m.drift_ready,"stationary cursor crossing seam")
	m = Model.new()
	m.vel = R*600
	m.step(Z,up,false,up)
	check(m.drift_ready and m.drift_count==1,"boost across velocity")
	for i in 36: m.step(Z,up,false,Z)
	check(not m.drift_ready and m.drift_count==1,"drift expires")
	m = Model.new()
	m.vel = R*1300
	m.step(Z,up,false,up)
	check(not m.drift_ready,"cursor alone insufficient without velocity deflection")
	m = Model.new()
	m.vel = R*600
	m.fuel = 0
	m.step(Z,up,false,up)
	check(not m.drift_ready,"failed ignition")
	m = Model.new()
	m.vel = R*800
	for i in 12: m.step(Z,up,false,up if i==0 else Z,true)
	check(m.drift_count==1,"held boost accumulates deflection")

func preview() -> void:
	lab.restart()
	await snap("course")
	lab.course = false
	lab.restart()
	for i in 72:
		var v := R.rotated(-0.011*i)
		lab.advance(Vector2.UP,v,false,Z)
	await snap("thrust")
	for i in 20:
		var v := R.rotated(-0.92)
		lab.advance(Vector2.UP,v,false,v if i==0 else Z)
	await snap("boost")
	for i in 23: lab.advance(Z,Vector2.UP,false,Z)
	await snap("glide")
	lab.set_halt(true)
	await snap("panel")
	lab.set_halt(false)
	lab.restart()
	lab.ship.vel = R*720
	for i in 38:
		var aim := R.rotated(-1.4-i*0.028)
		lab.advance(Z,aim,false,aim if i==0 else Z,i<21)
	check(lab.trail.clouds.size()==36,"visible drift path")
	await snap("drift")

func snap(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if get_viewport().use_hdr_2d:
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
	var path := OS.get_environment("TEMP").path_join("AgeisLab-"+id+".png")
	check(img.save_png(path)==OK,"save screenshot")
	print(path)
