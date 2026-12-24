extends Node

const Duel := preload("res://src/combat/Duel.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
var lab: Lab
var ship: Model
var d: Duel
var failures := 0
var total := 0

func check(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failures += 1
		push_error(title)

func reset() -> void:
	d = Duel.new()
	ship = Model.new()

func step(push := Z, held := false, trigger := false, pulse := false) -> void:
	var start := ship.pos
	d.begin(ship,0,pulse)
	ship.step(Z,R,trigger,push,held,d.pulse>0)
	d.resolve(ship,start)

func incoming(n: int, kind := Duel.Kind.DIRECT) -> Duel.Threat:
	return d.spawn(kind,ship.pos+R*(Duel.HIT_RADIUS+10+10*n),-R*600,10,20,100)

func boost_under_fire() -> void:
	reset()
	var flight := Model.new()
	ship.pos = -R*500
	incoming(4)
	flight.pos = ship.pos
	var same_path := true
	for i in 30:
		var push := R if i==0 else Z
		step(push,true,true)
		flight.step(Z,R,true,push,true)
		same_path = same_path and ship.pos==flight.pos and ship.vel==flight.vel and ship.fuel==flight.fuel
	check(same_path and ship.sustaining,"incoming shot does not change thrust")
	check(d.shield==30 and d.taken==1 and d.charge==0,"boost gives no protection or reward")
	reset()
	incoming(2).remaining = 1
	step(R)
	step()
	check(d.taken==0 and d.active.is_empty(),"expired before impact")
	reset()
	incoming(1,Duel.Kind.RUSH)
	step(R)
	check(d.damage_kind==Duel.Kind.RUSH and d.shield==30,"active rush hits boost")
	reset()
	d.hurt(20,Duel.Kind.DIRECT,R)
	incoming(2)
	step(R)
	check(ship.boosted and d.protected_ticks==23 and d.taken==1,"protected, no refresh")

func collision() -> void:
	check(is_equal_approx(Duel.contact(R*100,-R*200,20),0.4),"fast sweep")
	reset()
	step(R)
	for i in 20: step()
	d.spawn(Duel.Kind.DIRECT,ship.pos+R*90,-R*7200,6,14,1)
	step()
	check(d.shield==36,"fast shot hits while coasting")
	reset()
	ship.pos = R*195
	ship.vel = Vector2(500,120)
	step(R)
	check(ship.pos.distance_to(Duel.TARGET)>=Duel.BODY+Duel.HIT_RADIUS and not ship.sustaining and d.shield==38,"solid stops boost")
	check(ship.vel.y>100 and ship.vel.x< -500,"reflect normal and keep tangent")
	reset()
	ship.pos = R*199.8
	ship.vel = R*980
	for i in 34:
		var start := ship.pos
		d.begin(ship,0,false)
		ship.step(Vector2.UP,R,false,Z)
		d.resolve(ship,start)
		if i==18: check(ship.pos.x<60,"held thrust still opens room")
	check(d.taken==1 and d.protected_ticks==0 and ship.pos.x<130,"no second hit when protection ends")
	reset()
	ship.pos = R*199
	ship.vel = R*980
	d.protected_ticks = 5
	step()
	for i in 40: step()
	check(d.taken==0 and ship.pos.x>30 and ship.pos.x<55 and ship.vel.is_zero_approx(),"bounded rebound under protection, no reverse drift")
	reset()
	ship.pos = Duel.TARGET-R*(Duel.BODY+Duel.HIT_RADIUS-3)
	d.health = 10
	d.queue_strike(0.9,R*255)
	d.resolve(ship,Duel.TARGET-R*(Duel.BODY+Duel.HIT_RADIUS+4))
	check(d.shield==38 and d.health==0,"earlier contact precedes lethal shot")
	reset()
	ship.pos = R*7
	var barrier := d.spawn(Duel.Kind.FIELD,Vector2(Duel.HIT_RADIUS+5,-100),Z,4,18,100)
	barrier.end = Vector2(Duel.HIT_RADIUS+5,100)
	d.spawn(Duel.Kind.DIRECT,R*(Duel.HIT_RADIUS+18.5),-R*600,10,22,180)
	d.resolve(ship,Z)
	check(d.shield==32 and d.damage_kind==Duel.Kind.FIELD,"field entry precedes bullet")
	reset()
	var wall := d.spawn(Duel.Kind.FIELD,Vector2(3,-100),Z,4,18,100)
	wall.end = Vector2(3,100)
	step(R)
	check(d.shield==32 and d.damage_kind==Duel.Kind.FIELD,"field damages boosting ship")
	reset()
	d.hurt(10,Duel.Kind.DIRECT,R)
	wall = d.spawn(Duel.Kind.FIELD,Vector2(3,-80),Z,4,18,100)
	wall.end = Vector2(3,80)
	for j in 24: step()
	check(d.shield==22,"standing in field on hit protection end")
	for j in 30: step()
	check(d.shield==22,"one hit per entry")
	reset()
	d.hurt(50,Duel.Kind.DIRECT,R)
	check(d.shield==0 and d.armor==100 and not d.armor_struck,"exact shield break stays blue")
	reset()
	d.hurt(60,Duel.Kind.DIRECT,R)
	check(d.shield==0 and d.armor==95 and d.damage_fx=="break" and d.armor_struck,"overflow shows armor damage and broken shield")
	for i in 23: step()
	check(not d.hurt(10,Duel.Kind.DIRECT,R),"protected until 24")
	step()
	check(d.hurt(10,Duel.Kind.DIRECT,R) and d.armor==85,"full armor damage")
	for i in 180: step()
	check(d.shield==0,"regen delay")
	for i in 60: step()
	check(absf(d.shield-10)<0.001,"regeneration")
	reset()
	d.health = 0
	d.shield = 0
	d.spawn(Duel.Kind.DIRECT,Z,Z,5,100,1)
	step()
	check(d.finished and d.armor==0 and d.cues.has("loss"),"loss wins tie")

func shield_contacts() -> void:
	check(Duel.HIT_RADIUS==52 and Duel.RAM_RADIUS==58,"smaller blue ring with original active ram reach")
	reset()
	d.shield = 0
	d.spawn(Duel.Kind.ROW,R*66,Z,8,16,1)
	step()
	check(d.taken==0,"former outer six pixels are safe")
	d.spawn(Duel.Kind.ROW,R*60.1,Z,8,16,1)
	step()
	check(d.taken==0,"just outside ring")
	d.spawn(Duel.Kind.ROW,R*60,Z,8,16,1)
	step()
	check(d.taken==1,"exact ring edge even after shield breaks")
	reset()
	d.spawn(Duel.Kind.ROW,Vector2(60,60),-R*600,8,16,30)
	for j in 7: step()
	check(d.taken==1,"tangent contact at full shield")
	reset()
	incoming(1)
	var row := incoming(1,Duel.Kind.ROW)
	step(R)
	check(d.shield==30 and d.taken==1 and d.active.has(row),"one hit and no area clear")
	step()
	check(d.active.has(row) and d.protected_ticks==23,"hit protection does not consume bullets")

func resources() -> void:
	reset()
	ship.tune.recoil = false
	for i in 241: step(Z,false,true)
	check(ship.locked and ship.energy==0,"empty")
	d.health = 7
	d.strike_target(Z)
	check(d.charge==1,"partial lethal hit grants one charge packet")
	d.health = 1000
	for i in 99: d.strike_target(Z)
	check(d.charge==100 and d.cues.count("ready")==1,"charge once")
	step(Z,false,true,true)
	check(ship.locked and not ship.shot and d.charge==100 and d.pulse==0,"overdrive cannot bypass heat lock")
	for i in 185: step()
	ship.boost_cd = 13
	var shots := 0
	for i in Duel.PULSE:
		if i==18: incoming(2)
		step(R if i==18 else Z,false,true,i==0)
		if i==0: check(ship.shot and not ship.locked and ship.boost_cd==12,"instant fire, keep cooldown")
		if i==18: check(ship.boosted and ship.fuel==82,"full fuel cost in pulse")
		if ship.shot:
			shots += 1
			d.strike_target(Z)
	check(shots==60 and d.charge==0 and d.pulse==1,"six seconds rapid, no charge")
	step()
	check(not ship.locked and ship.energy>=25 and d.pulse==0,"exit pulse")
	reset()
	d.enabled = false
	incoming(1)
	step(R)
	d.strike_target(Z)
	check(d.charge==0 and ship.boosted and ship.fuel==82,"disable charge only")

func tap_and_pulse() -> void:
	reset()
	incoming(1)
	step(R)
	check(d.taken==1 and ship.fuel==82 and d.charge==0,"tap takes damage immediately without refund")
	reset()
	d.charge = 100
	step(Z,false,true,true)
	for i in Duel.PULSE: step()
	d.queue_strike(0.5,Z,R,true)
	step()
	check(d.health==990 and d.charge==0 and d.pulse_ticks==Duel.PULSE,"no charge from late rapid hit")

func play(count: int, push := Z, fire := false) -> void:
	for i in count: lab.advance(Z,R,fire,push if i==0 else Z)

func check_swept_trail() -> void:
	const Trail := preload("res://src/combat/DriftTrail.gd")
	var trail := Trail.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 13579
	check(not trail.blocker(8).is_valid(),"no trail, no interception callback")
	for i in 24:
		var c := Trail.Cloud.new()
		c.segment = Trail.Segment.new()
		c.age = i
		c.center = Vector2(i*3-45,20*sin(i))
		c.previous = c.center-Vector2(65,-16)
		c.radius = 10+i
		trail.clouds.append(c)
	var query := trail.blocker(50)
	var hits := 0
	var correct := true
	for i in 2000:
		var b := Duel.Threat.new()
		b.previous = Vector2(rng.randf_range(-700,700),rng.randf_range(-420,420))
		b.pos = -b.previous if i%7==0 else b.previous+Vector2.from_angle(i)*rng.randf_range(0,520)
		b.radius = rng.randf_range(1,28)
		var exact := trail.first_contact(b)
		var segment := trail.contact_segment
		if is_finite(exact): hits += 1
		if query.call(b)!=exact or trail.contact_segment!=segment: correct = false
	check(correct and hits>100 and hits<1500,"swept bounds keep the same intercept time and winning segment")
	for c in trail.clouds: c.segment.durability = 0
	check(not trail.blocker(50).is_valid(),"spent trail no longer blocks")
	# Multiple disjoint plumes, including a faded run and a tie. Reuse the
	# callback as Duel does when several rounds hit on the same tick.
	trail.clear()
	for j in 4:
		var segment := Trail.Segment.new()
		segment.durability = 1
		if j==1: segment.fade = 3
		trail.segments.append(segment)
		for i in 18:
			var c := Trail.Cloud.new()
			c.segment = segment
			c.age = 1
			c.center = Vector2([55,10,22,55][j],-i)
			c.previous = c.center
			c.radius = 4
			trail.clouds.append(c)
	query = trail.blocker(12)
	var shot := Duel.Threat.new()
	shot.previous = Vector2.ZERO
	shot.pos = Vector2(100,0)
	shot.radius = 1
	var expected: Array[Trail.Segment] = [trail.segments[2],trail.segments[0],trail.segments[3]]
	for winner in expected:
		var exact := trail.first_contact(shot)
		var match_found: bool = is_finite(exact) and query.call(shot)==exact and trail.contact_segment==winner
		check(match_found,"trail keeps earliest contact and stable ties after another segment is spent")
		if not match_found: break
		trail.on_block(shot.previous.lerp(shot.pos,exact),1)
		shot.previous = Vector2(50,0)
	check(query.call(shot)==INF and trail.contact_segment==null,"no stale interception after three deletions")
	trail.free()

func check_windup() -> void:
	var bend := R.rotated(deg_to_rad(55))
	for perfect: bool in [false,true]:
		lab.restart()
		lab.ship.vel = R*450
		lab.advance(Z,bend,false,bend,true)
		check(lab.ship.drift_windup==6 and not lab.trail.live() and lab.trail.clouds.is_empty(),"no blocking or damage while priming")
		var fuel := lab.ship.fuel
		var duration := 1 if perfect else 6
		for i in duration: lab.advance(Z,Vector2.DOWN if perfect else bend,false,Z)
		check(lab.ship.drift_count==1 and lab.ship.perfect_turn==perfect,"slow cursor and steady bend resolve once")
		check(lab.trail.segments.size()==1 and lab.trail.clouds.size()==duration+1,"one ribbon covers the entire bend")
		for cloud in lab.trail.clouds:
			check(cloud.segment==lab.trail.segments[0] and cloud.segment.perfect==perfect,"shared durability and quality")
		check(is_equal_approx(lab.ship.fuel,fuel+(8 if perfect else 0)),"only a perfect release refunds fuel")
		check(lab.duel.charge==Duel.DRIFT_CHARGE,"one charge reward at release")

func check_interception() -> void:
	check_windup()
	lab.restart()
	lab.ship.vel = R*600
	lab.advance(Z,Vector2.UP,false,Vector2.UP)
	var cloud := lab.trail.clouds[0]
	lab.ship.cancel_input()
	lab.ship.pos = Z
	lab.ship.vel = Z
	cloud.center = R*180
	cloud.velocity = Z
	var opponent := lab.duel
	for kind: int in [Duel.Kind.DIRECT,Duel.Kind.ROW]:
		opponent.spawn(kind,R*260,-R*15000,8,20,4)
	play(1)
	check(opponent.active.is_empty() and opponent.taken==0 and lab.trail.blocks==2,"cloud intercepts two fast rounds before shield")
	check(lab.trail.flashes.size()==2 and lab.trail.hits==0 and opponent.charge==Duel.DRIFT_CHARGE,"interception grants no extra charge")
	opponent.spawn(Duel.Kind.DIRECT,R*260,-R*15000,8,20,4,true)
	play(1)
	check(opponent.taken==1 and lab.trail.blocks==2,"piercing round reaches player")
	opponent.spawn(Duel.Kind.DIRECT,R*260,-R*15000,8,20,4)
	play(1)
	check(lab.trail.blocks==3 and cloud.segment.durability==26,"reused projectile resets cost and piercing flag")
	for j in 4:
		opponent.spawn(Duel.Kind.ROW,R*180,Z,8,20,3)
	play(1)
	check(lab.trail.blocks==6 and opponent.active.size()==1,"last contact consumes remainder, next one passes")
	check(cloud.segment.durability==0 and lab.trail.clouds.is_empty(),"depleted ribbon removed immediately")
	lab.ship.drift_ready = true
	lab.trail.advance(lab.ship,opponent,lab.tick)
	check(lab.trail.clouds.is_empty(),"no regeneration during same drift")
	for j in 4:
		lab.ship.drift_count += 1
		lab.trail.advance(lab.ship,opponent,lab.tick)
		if j==0: cloud = lab.trail.clouds.back()
	check(cloud.segment.fade>=0 and lab.trail.segments.back().durability==60,"fourth segment retires first")
	lab.ship.drift_ready = false
	for j in 12: lab.trail.advance(lab.ship,opponent,lab.tick)
	check(lab.trail.segments.size()==3 and not lab.trail.clouds.has(cloud),"retired trail fades away")
	lab.restart()
	lab.ship.vel = R*600
	lab.advance(Z,Vector2.UP,false,Vector2.UP)
	lab.ship.cancel_input()
	lab.ship.pos = Z
	lab.ship.vel = Z
	cloud = lab.trail.clouds[0]
	cloud.velocity = Z
	opponent = lab.duel
	opponent.protected_ticks = 0
	cloud.center = -R*140
	opponent.spawn(Duel.Kind.ROW,R*100,-R*16200,8,20,4)
	play(1)
	check(opponent.taken==1 and lab.trail.blocks==0,"earlier shield contact wins")
	cloud.center = R*(opponent.arena_size.x*0.5-5)
	opponent.spawn(Duel.Kind.DIRECT,-cloud.center,Z,8,20,4)
	opponent.spawn(Duel.Kind.RUSH,cloud.center,Z,8,20,4)
	play(1)
	check(lab.trail.blocks==0 and opponent.active.size()==2,"no mirrored interception or rush removal")
	lab.restart()
	check(lab.trail.blocks==0 and lab.trail.flashes.is_empty(),"restart clears block indicators")

func check_arena() -> void:
	var half := lab.duel.arena_size*0.5
	check(lab.fixed and lab.camera.center==Z and half.y==630,"fixed arena default")
	lab.ship.pos = R*(half.x-lab.Tuning.ENTRY+2)
	lab.ship.vel = Vector2(2,480)
	lab.duel.spawn(Duel.Kind.ROW,R*(-half.x+12),Z,8,16,10)
	play(1)
	check(lab.crossings==0 and lab.ship.pos.x>0 and lab.duel.taken==0,"no phantom hit on a grazing pass")
	for dir: Vector2 in [R,-R,Vector2.UP,Vector2.DOWN,Vector2.ONE,-Vector2.ONE,Vector2(1,-1),Vector2(-1,1)]:
		lab.restart()
		lab.ship.pos = (half-Vector2.ONE*(lab.Tuning.ENTRY+3))*dir
		lab.ship.vel = dir*880
		lab.duel.spawn(Duel.Kind.DIRECT,Z,Z,8,20,10)
		play(1)
		var end := lab.ship.pos
		lab._display(0.5)
		check(end.dot(dir)<0 and lab.ship.vel.dot(dir)>860 and lab.camera.position==Z and lab.duel.taken==0 and lab.hull.position.distance_to(end)<12 and lab.crossings==1,"continuous wrap "+str(dir))
	lab.restart()
	lab.ship.pos = R*(half.x-6)
	lab.ship.vel = R*650
	lab.duel.spawn(Duel.Kind.ROW,R*(-half.x+40),Z,8,16,10)
	play(1)
	check(lab.duel.taken==1 and lab.duel.shield==34 and lab.duel.active.is_empty(),"arrival side sweep hits once")
	lab.restart()
	lab.ship.pos = R*(half.x-92)
	lab.ship.vel = R*970
	lab.duel.spawn(Duel.Kind.ROW,R*(-half.x+80),Z,8,16,30)
	play(1)
	play(1,R)
	play(8)
	check(lab.duel.taken==1 and lab.ship.fuel==82,"edge hit while boosting")
	lab.restart()
	lab.ship.pos = R*(half.x-30)
	lab.duel.spawn(Duel.Kind.DIRECT,Vector2(half.x-4,180),R*1150,10,22,40)
	play(1,Z,true)
	check(lab.bullets.is_empty() and lab.duel.active.is_empty(),"both projectile types leave the arena")
	lab.change_view(true,1440)
	check(lab.duel.arena_size.y==1440 and lab.halted and lab.tick==0,"arena height restarts safely")
	lab.change_view(true,1260)

func mechanic_boundaries() -> void:
	reset()
	d.style.normal = R
	var front := d.spawn(Duel.Kind.DIRECT,R*119,Z,5,1,60)
	var rear := d.spawn(Duel.Kind.DIRECT,-R*40,Z,5,1,60)
	var far := d.spawn(Duel.Kind.DIRECT,R*121,Z,5,1,60)
	var piercing := d.spawn(Duel.Kind.DIRECT,R*40,Z,5,1,60,true)
	d.shock(Z,0)
	check(not front.remaining and rear.remaining and far.remaining and piercing.remaining,"precise ram clears blockable shots ahead only")
	d.pulse = 1
	ship.energy = 8.0
	d.begin(ship,0,false)
	check(d.pulse==0 and ship.energy==8.0,"overdrive ends without cooling")
	ship.fuel = 20
	d.pacts.pieces[Duel.Pacts.FLAME] = 3
	check(not d.has_method("intercepts") and ship.fuel==20,"Comet no longer converts interceptions into fuel")

func _ready() -> void:
	mechanic_boundaries()
	boost_under_fire()
	tap_and_pulse()
	collision()
	shield_contacts()
	resources()
	lab = preload("res://src/app/Game.tscn").instantiate()
	lab.manual = false
	add_child(lab)
	check(lab.waiting and lab.duel_mode and lab.profile==0 and lab.ship.tune.speed==800 and lab.ship.tune.wide_view and is_equal_approx(lab.camera.zoom.y,get_viewport().get_visible_rect().size.y/1260.0),"P1 default")
	lab.waiting = false
	lab.ship.vel = R*600
	lab.advance(Z,Vector2.UP,false,Vector2.UP)
	check(lab.trail.clouds.size()==1 and lab.duel.charge==5,"one drift grants 5")
	var cloud := lab.trail.clouds[0]
	var start_cloud := cloud.center
	var emitted := cloud.velocity
	lab.advance(Vector2.UP,R,false,Z)
	check(cloud.velocity.normalized().is_equal_approx(emitted.normalized()) and not cloud.velocity.normalized().is_equal_approx(lab.trail.clouds[1].velocity.normalized()),"old emission keeps direction after steering")
	check(emitted.normalized().is_equal_approx(Vector2.DOWN) and (cloud.center-start_cloud).dot(emitted)>0 and cloud.velocity.length()<emitted.length(),"outward exhaust advection and drag")
	var original := lab.duel.sentry
	var half := lab.duel.arena_size*0.5
	for side: Vector2 in [R,-R,Vector2.UP,Vector2.DOWN,Vector2.ONE]:
		cloud.center = (half-Vector2.ONE)*side
		cloud.velocity = side*420
		lab.duel.sentry = -(half-Vector2.ONE*48)*side
		play(1)
		check(cloud.center.dot(side)>0 and lab.trail.hits==0 and lab.duel.health==1000,"no mirrored cloud or damage "+str(side))
	lab.duel.sentry = original
	var exiting := lab.trail.clouds[1]
	exiting.center = R*(half.x+exiting.radius)
	exiting.velocity = R*600
	cloud.center = original
	cloud.velocity = Z
	play(1)
	check(not lab.trail.clouds.has(exiting) and lab.trail.clouds.has(cloud),"fully offscreen clouds culled independently")
	check(lab.duel.health==990 and lab.trail.hits==1 and lab.duel.charge==Duel.DRIFT_CHARGE,"trail damage grants no extra charge")
	play(11)
	check(lab.duel.health==990 and cloud.radius>30,"diffusion and shared cooldown")
	play(1)
	check(lab.duel.health==980 and cloud.segment.durability==48,"only actual damage ticks spend durability")
	lab.set_halt(true)
	var age := cloud.age
	play(2)
	check(age==cloud.age,"pause freezes diffusion")
	lab.set_halt(false)
	play(160)
	check(lab.trail.clouds.is_empty(),"trail expires")
	lab.restart()
	check(lab.trail.hits==0 and lab.trail.clouds.is_empty(),"restart clears trail")
	play(85)
	play(12,R)
	check(lab.duel.taken==1 and lab.wake.samples>1,"late boost keeps trail and takes hit")
	lab.restart()
	# Hold the relocation path fixed while measuring the first shot.
	lab.duel.rng.seed = 83
	play(58)
	play(60,Vector2.UP)
	check(lab.duel.taken==0,"early lateral boost")
	lab.restart()
	lab.duel.relocating = true
	lab.duel.destination = lab.duel.sentry+R*450
	lab.ship.pos = lab.duel.sentry+R*(Duel.BODY+Duel.HIT_RADIUS+5)
	play(1)
	check(lab.duel.taken==1 and lab.ship.pos.distance_to(lab.duel.sentry)>=Duel.BODY+Duel.HIT_RADIUS,"moving hull contact with stationary player")
	lab.restart()
	lab.duel.rng.seed = 83
	for volley in 4:
		var start_point := lab.duel.sentry
		play(Duel.WARNING+1 if volley==0 else Duel.WARNING)
		check(lab.duel.cues.has("launch") and lab.duel.sentry==start_point and lab.duel.row==(volley%2==1),"stationary attack "+str(volley))
		var goal := lab.duel.destination
		check(lab.duel.inside_arena(goal,-100) and goal.distance_to(start_point)>=380,"new interior waypoint")
		var stationary := true
		for i in 120:
			play(1)
			stationary = stationary and lab.duel.sentry==start_point and lab.duel.until_fire<0 and not lab.duel.cues.has("launch")
		check(stationary and lab.duel.hold_ticks==0,"hold position two seconds after volley")
		play(1)
		check(absf(start_point.distance_to(lab.duel.sentry)-500.0/60.0)<0.001,"move at 500 after hold")
		var clean := true
		for i in 250:
			play(1)
			clean = clean and not lab.duel.cues.has("launch") and lab.duel.old_sentry.distance_to(lab.duel.sentry)<=Duel.MOVE_SPEED*Model.DT+0.001
			if not lab.duel.relocating: break
		check(clean and lab.duel.sentry==goal and lab.duel.until_fire==Duel.WARNING,"move then fully telegraph")
	lab.restart()
	lab.restart()
	lab.duel.charge = 96
	lab.ship.vel = R*600
	lab.advance(Z,Vector2.UP,false,Vector2.UP)
	check(lab.duel.charge==100 and lab.duel.cues.count("ready")==1,"drift caps at 100 and signals once")
	lab.restart()
	lab.duel.charge = 100
	lab.activate = true
	lab.ship.vel = R*600
	lab.advance(Z,Vector2.UP,false,Vector2.UP)
	check(lab.ship.drift_count==1 and lab.duel.pulse==Duel.PULSE and lab.duel.charge==0,"no drift recharge during overdrive")
	check_interception()
	check_swept_trail()
	check_arena()
	lab.fixed_view = false
	lab.restart()
	lab.ship.pos = Vector2(Model.SECTOR+1,0)
	lab._sync(true)
	var shot := lab.duel.spawn(Duel.Kind.ROW,lab.ship.pos+R*142,-R*Duel.ROW_SPEED,8,16,90)
	var start := lab.ship.pos
	play(1)
	check(lab.origin.x==Model.SECTOR and lab.ship.pos+lab.origin==start and shot.previous==lab.ship.pos+R*142,"shield and threat align across origin shift")
	play(1,R)
	play(8)
	check(lab.duel.taken==1,"boost does not cancel rebased hit")
	lab.restart()
	lab.duel.health = 840
	for i in 900: lab.advance(Vector2.UP,-R,false,Z)
	check(lab.origin.x<0 and lab.duel.lost and lab.duel.until_fire<0,"unbounded flight and disengage")
	for i in 100:
		lab.advance(Vector2.DOWN if lab.ship.vel.length()>80 else Z,-R,false,Z)
		if not lab.duel.lost: break
	check(not lab.duel.lost and lab.duel.health==840 and lab.duel.until_fire==Duel.WARNING,"reacquire without state reset")
	lab.fixed_view = true
	lab.restart()
	# Exercise the loss and victory paths with a single real collision each.
	lab.duel.shield = 0
	lab.duel.armor = 1
	lab.duel.spawn(Duel.Kind.DIRECT,lab.ship.pos+R*(Duel.HIT_RADIUS+15),-R*600,10,20,100)
	play(2)
	check(lab.duel.finished and lab.duel.armor==0,"loss")
	var end := lab.tick
	play(20)
	check(lab.tick==end,"freeze")
	lab.restart()
	lab.duel.health = 10
	lab.duel.sentry = lab.ship.pos+R*250
	lab.duel.old_sentry = lab.duel.sentry
	play(12,Z,true)
	check(lab.duel.finished and lab.duel.health==0 and lab.duel.armor>0,"victory on lethal hit")
	lab.restart()
	check(lab.duel.active.is_empty() and lab.bullets.is_empty() and lab.duel.shield==50 and lab.duel.charge==0 and lab.tick==0 and lab.feedback.events.is_empty() and not lab.feedback.stopped() and lab.hull.visible,"clean reset")
	if DisplayServer.get_name()!="headless":
		await snap("intro")
		lab.waiting = false
		play(72)
		await snap("incoming")
		play(2)
		play(12,R)
		await snap("boost_hit")
		play(75)
		await snap("lock")
		lab.duel.power(100)
		lab.activate = true
		play(26,Z,true)
		await snap("pulse")
		# Move the world origin out of view. A valid instance count alone
		# cannot catch a whole batch being culled by the 2D canvas.
		lab.restart()
		lab.waiting = false
		lab.fixed_view = false
		lab.restart()
		lab.ship.pos = Vector2(0,1050)
		lab._sync(true)
		lab.duel.spawn(Duel.Kind.ROW,Vector2(200,850),Vector2.DOWN*Duel.ROW_SPEED,8,16,220)
		play(4)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var screen := get_viewport().get_stretch_transform()*lab.incoming.get_global_transform_with_canvas()
		var color := image.get_pixelv(Vector2i(screen*lab.duel.active[0].pos))
		check(color.r>0.8 and color.g>0.65,"gold row visible beyond origin")
	lab.queue_free()
	for j in 6: await get_tree().process_frame
	print("Duel checks: ",total," failures: ",failures)
	get_tree().quit(failures)

func snap(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TEMP").path_join("AgeisLab-"+id+".png")
	check(img.save_png(path)==OK,"preview "+id)
