extends Node
# All maneuvers below use real Ship.step, the input buffer, sweep and meter.
const Lab := preload("res://src/app/Game.gd")
const Model := Lab.Model
const D := Lab.Duel
const R := Vector2.RIGHT
const U := Vector2.UP
const Z := Vector2.ZERO
var lab := Lab.new()
var count := 0
var failures := 0
var d: D
var ship: Model

func check(ok: bool, what: String) -> void:
	count += 1
	if ok: return
	push_error(what)
	failures += 1

func contact(side := 0.0, powered := true) -> void:
	lab.flow._start(6,false)
	d = lab.duel
	d.active.clear()
	d.shield = d.pacts.shield
	ship = lab.ship
	ship.pos = d.sentry-R*(D.BODY+D.RAM_RADIUS+4.0)
	ship.vel = R*720+U*side
	lab.advance(Z,R,false,R if powered else Z)
	check(d.ram_ok and d.style.redirect-d.style.now==36,"successful shielded impact opens exactly 36 steps")
	check(ship.rebound_left==Model.REBOUND_STEPS and ship.vel.x<0,"first impulse still bounces away")

func timing() -> void:
	for press: int in [1,4,8,17,36]:
		contact(310.0)
		var at := ship.pos
		var start := ship.fuel
		var drift := ship.drift_count
		var first := -1
		var before := 0.0
		for i in range(1,maxi(8,press)+1):
			before = at.x-ship.pos.x
			lab.advance(Z,U,false,U if i==press else Z)
			if ship.boosted and first<0: first = i
		check(first==maxi(press,8) and d.style.redirected,"re-press timing %d"%press)
		check(before>65,"no truncation of initial kick")
		check(ship.vel.is_equal_approx(U*ship.tune.boost_speed) and ship.heading==U,"full directional relaunch %d"%press)
		check(not ship.rebound_left and ship.rebound==Z and not ship.drift_ready and ship.drift_count==drift,"no residual reverse slide or accidental drift")
		check(ship.fuel<=start-Model.IGNITION+2 and ship.fuel>=start-Model.IGNITION-0.01 and d.style.redirect<0,"one ignition, normal price")
		for step in 23: lab.advance(Z,U,false,Z)
		check(d.style.counts["定向弹射"]==1 and not d.style.returning() and d.style.redirect<d.style.now,"a miss consumes the attempt")
		print("Redirect step ",press," -> ",first,", clear distance ",snappedf(before,0.1))
	contact()
	for i in 36: lab.advance(Z,U,false,Z,true)
	check(not ship.sustaining and not d.style.counts.has("定向弹射"),"holding Shift is not a new press")
	lab.advance(Z,U,false,U)
	check(ship.boosted and ship.vel.length()<500 and not d.style.redirected,"closed window is ordinary ignition")
	contact()
	lab.advance(Z,U,false,U)
	lab.set_halt(true)
	lab.set_halt(false)
	for i in 10: lab.advance(Z,U,false,Z)
	check(not ship.boosted and not d.style.counts.has("定向弹射"),"pause drops buffered input")
	contact()
	ship.fuel = 0
	for i in 9: lab.advance(Z,U,false,U if i==0 else Z)
	check(not ship.boosted and ship.rebound_left>0 and not d.style.counts.has("定向弹射"),"dry tank cannot bypass recoil")
	contact()
	lab.advance(Z,U,false,U)
	d.shield = 0
	d.safe_ticks = 0
	for i in 9: lab.advance(Z,U,false,Z)
	check(not d.style.counts.has("定向弹射"),"shield loss disarms queued launch")
	contact(0.0,false)
	check(not d.style.perfect,"ordinary impact grants control without a perfect bonus")

func repeat_hull() -> void:
	contact()
	var s := d.style
	check(is_equal_approx(s.impact_scale(1000,true,5,true),3.24),"precision, speed, drift and chain multiply")
	check(not s.repeat_contact and d.protected_ticks==24,"first hull grants the full exit guard")
	var hits := [snappedf(d.meter.sources[Lab.Pacts.Source.IMPACT],0.1)]
	for j in range(2,8):
		var prior := d.meter.sources[Lab.Pacts.Source.IMPACT]
		var last := s.last_ram
		# Isolate the seven-hit chain cap from the five-ignition tank.
		ship.fuel = 60
		var fuel := ship.fuel
		for tick in 24:
			lab.advance(Z,R,false,R if tick==2 else Z)
			if s.last_ram!=last: break
		var damage := d.meter.sources[Lab.Pacts.Source.IMPACT]-prior
		hits.append(snappedf(damage,0.1))
		check(s.last_ram>last and s.last_ram-last>=9 and s.last_ram-last<24,"deliberate return can hit same target before ordinary contact reset")
		check(s.repeat_contact and ship.fuel<=fuel-Model.IGNITION+0.01,"returning to the same hull costs fuel")
		check(d.protected_ticks==24,"same exit guard on every return")
		check(s.chain==mini(j,5) and s.peak_chain==mini(j,5),"chain grows and caps at five")
		check(damage>0 and damage<=d.pacts.ram(d.shield)*3.6+0.01,"bounded impact")
		check(ship.vel.x<0 and ship.rebound_left>0,"each hit re-arms the physical bounce")
	check(hits[1]>hits[0] and hits[2]>hits[1] and hits[3]>hits[2] and hits[4]>hits[3] and hits[4]==hits[5] and hits[5]==hits[6],"rising damage and stable cap")
	check(s.counts.get("定向弹射",0)==6 and s.counts.get("连续弹射",0)==6,"one new chain per re-press")
	for tick in 110: lab.advance(Z,R,false,Z)
	check(s.chain==0 and not s.returning(),"chain timeout")
	print("Same hull, seven impacts: ",hits)

func transfer() -> void:
	# Two moving hulls exercise the campaign's own sweep. Mark the first
	# with a normal hit, then turn ninety degrees toward its escort.
	for elite: bool in [false,true]:
		var r := Lab.Run.new()
		r.wave = 3
		r.voyage = Lab.Run.Voyage.new(3,r.fleet_rng)
		r.voyage.groups = PackedStringArray(["SS"])
		r.voyage.total = r.voyage.strength("SS")
		for i in 4: r.slots[i] = r.card([20,32,114,47][i],elite)
		r.rebuild()
		r.leave()
		lab.campaign = r
		lab.flow.launch(lab.campaign.voyage)
		lab.waiting = false
		var field := lab.sector
		field.intro = 0
		var first := field.units[0]
		var second := field.units[1]
		for u in field.units:
			u.cd = 300
			u.hp = 10000
			u.cap = u.hp
		ship = lab.ship
		ship.pos = Z
		ship.fuel = 50
		ship.vel = R*705
		first.p = R*(first.radius+D.RAM_RADIUS+5)
		first.prev = first.p
		second.p = U*180-R*100
		second.prev = second.p
		lab.advance(Z,R,false,R)
		var style := field.style
		check(not r.p.layers[Lab.Pacts.RAM],"47 skips departure and first contact")
		check(style.perfect and first.hp<first.cap and second.hp==second.cap,"first hull only")
		check(style.redirect-style.last_ram==style.RETURN_WINDOW,"precision ring keeps the standard rebound window")
		var expected := 50.0-Model.IGNITION*field.pacts.cost+(16 if elite else 10)
		check(is_equal_approx(ship.fuel,expected),"only the precision ring pays on contact")
		for tick in 7: lab.advance(Z,U,false,Z)
		var to := ship.pos.direction_to(second.p)
		var left := ship.fuel
		lab.advance(Z,to,false,to)
		check(style.redirected and ship.vel.normalized().is_equal_approx(to),"paid right-angle release in a fleet")
		check(is_equal_approx(ship.fuel,left-Model.IGNITION*field.pacts.cost),"no second refund on launch")
		for tick in 20:
			if second.hp<second.cap: break
			lab.advance(Z,to,false,Z)
		check(second.hp<second.cap and style.chain==2 and not style.repeat_contact,"transfer hit on moving escort")
		check(r.p.layers[Lab.Pacts.RAM]==(12 if elite else 6) and not r.p.layers[Lab.Pacts.SHARE],"47 grants only Vanguard stacks on the second impact")
		check(style.targets.size()==2 and field.protected_ticks==24 and ship.rebound_left>0,"new hull keeps guard, decay and fresh window")
		check(style.redirect>style.now,"another ignition is available")
		lab.flow.title()

func boundaries() -> void:
	contact()
	d.arena_size = Vector2(2240,1260)
	ship.pos.x = -d.arena_size.x*0.5+lab.Tuning.ENTRY+1
	var crossed := lab.crossings
	lab.advance(Z,-R,false,-R)
	if not lab.fixed: lab._wrap_player(true)
	var exit_edge := d.arena_size.x*0.5-lab.Tuning.EXIT
	check(lab.crossings==crossed+1 and ship.pos.x<=exit_edge and ship.pos.x>exit_edge-24,"a collision can rebound across a seam")
	for i in 7: lab.advance(Z,-R,false,Z)
	check(d.style.redirected and ship.vel.is_equal_approx(-R*ship.tune.boost_speed),"buffered aim survives seam crossing")
	var clock := Lab.Sector.new()
	clock.half_size = Vector2(1120,630)
	ship.pos = R*1120
	ship.vel = -R*980
	ship.rebound_from_hull(-R)
	clock.reflect(ship)
	check(ship.rebound.x<0 and ship.vel==ship.rebound,"clock boundary also mirrors decay vector")
	var last := ship.vel.length()
	for i in Model.REBOUND_STEPS:
		ship.step(Z,R,false,Z)
		check(ship.vel.length()<=last+0.001,"no phantom acceleration after mirror")
		last = ship.vel.length()
	check(last<0.01,"reflected kick decays completely")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	timing()
	repeat_hull()
	boundaries()
	transfer()
	lab.queue_free()
	await get_tree().process_frame
	print("Rebound checks: ",count," failures: ",failures)
	get_tree().quit(failures)
