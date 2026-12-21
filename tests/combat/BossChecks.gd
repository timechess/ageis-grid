extends Node

# Deterministic probes. Hit protection keeps pattern sampling independent of
# the survival benchmark, which runs with the normal shield and armor rules.
const Sector := preload("res://src/combat/Sector.gd")
const Lab := preload("res://src/app/Game.gd")
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const P := Sector.Pacts
const Zone := Sector.Zone
const R := Vector2.RIGHT
const Z := Vector2.ZERO
var count := 0
var failures := 0
var d: Sector
var s: Sector.Model
var b: Variant
var tick := 0

func check(ok: bool, msg: String) -> void:
	count += 1
	if ok: return
	push_error(msg)
	failures += 1

func arena(level: int) -> void:
	d = Sector.new()
	s = Sector.Model.new()
	var p := P.new()
	d.equip(p)
	s.equip(p)
	d.arena_size = Vector2(2240,1260)*float(Sector.ZOOM.get(level,1))
	d.setup(preload("res://tests/fixtures/BuildFixture.gd").plan(level))
	d.intro = 0
	s.pos = Vector2(-200,80)
	b = d.boss
	tick = 0

func run(frames: int) -> void:
	for i in frames:
		tick += 1
		d.protected_ticks = 90
		d.begin(s,tick,false)
		d.resolve(s,s.pos)

func zones() -> void:
	arena(4)
	var z := d.zone("rail",b.core,Zone.Shape.RAIL,-R*220,R*220,10,30,20)
	z.age = 29
	check(not z.overlaps(Z,5),"rail respects warning")
	z.age = 30
	check(z.overlaps(Z,5) and not z.overlaps(Vector2(0,16),5),"rail true footprint")
	check(z.overlaps(R*234,5) and not z.overlaps(R*236,5),"capsule end caps")
	s.pos = Z
	d.resolve_zones(s)
	var before := d.taken
	d.protected_ticks = 0
	d.resolve_zones(s)
	check(before>0 and z.spent and d.taken==before,"single payment per cast")
	z = d.zone("ring",b.core,Zone.Shape.RIPPLE,Z,R,13,20,50)
	z.reach = 960
	z.breach = 0.7
	z.age = 45
	var r := z.radius()
	check(is_equal_approx(r,550) and not z.overlaps(R*r,33) and z.overlaps(-R*r,33),"ripple gap")
	check(z.overlaps(R.rotated(0.68)*r,33),"hit radius clips breach edge")
	z.inward = true
	z.age = 21
	check(z.radius()>900 and not z.overlaps(-R*550,33),"inward geometry")
	z = d.zone("disk",b.core,Zone.Shape.DISK,R*100,Z,100,20,20)
	z.age = 20
	z.anchor = d.make("pearl",Z,30)
	check(z.overlaps(Z,2),"live disk")
	z.anchor.hp = 0
	check(z.expired() and not z.overlaps(Z,2),"destroyed anchor cancels attack")

func phases() -> void:
	for id: int in Fixture.STAGES:
		arena(id)
		var core: Sector.Unit = b.core
		var top := core.hp
		run(1)
		for bar: int in b.thresholds.size():
			var point := floori(top*b.thresholds[bar])
			d.round_at(Z,R,120,d.Path.STRAIGHT)
			d.zone("stale",core,Zone.Shape.DISK,Z,Z,1,100,1)
			core.etch.apply()
			core.scorch.times.append(1)
			d.apply_damage(core,10*top)
			var duration: int = b.transition_ticks()
			check(core.hp==point and b.phase==bar+2 and b.transition==duration and core.guard==duration,"bar cannot be skipped R%d"%id)
			check(d.active.is_empty() and d.zones==[b.phase_field] and not d.mirror,"only the new phase warning remains R%d"%id)
			check(core.etch.remaining==0 and core.etch.stacks==0 and core.scorch.times.is_empty(),"new shell clears target marks")
			d.apply_damage(core,top)
			check(core.hp==point and not d.hit_unit(core,core.p,R,false),"guard blocks shared damage")
			if id==14:
				var link := d.live("scale")[0]
				check(not d.hit_unit(link,link.p,R,false,top) and link.hp==link.cap,"no scale leak")
			run(duration+1)
			check(b.transition==0 and not b.action.is_empty() and b.skill_tick==1,"phase restarts clock")
		d.apply_damage(core,top)
		if id==15:
			check(b.pending==core.hp and core.hp>0,"final chimes credit overkill without skipping the attack")
			run(257)
			check(core.hp>0 and b.toll==11 and b.pending==core.hp,"last tower sustains the final beat")
			run(1)
			check(b.toll==12 and b.pending==0 and core.hp<=0 and not b.sealed,"last chime settles full damage")
		d.resolve(s,s.pos)
		check(d.health==0 and d.finished and d.active.is_empty() and d.zones.is_empty(),"collapse R%d"%id)
		for part in d.units: check(part.hp==0,"no orphan part")

func salvage() -> void:
	arena(4)
	d.voyage = Fixture.loadout(0,1).voyage
	d.armor = 30
	d.shield = 0
	b.interrupt(d,108,b.core.p)
	check(is_equal_approx(d.armor,39.8) and is_equal_approx(d.shield,11.0),"interrupt repairs part of missing armor")
	b.interrupt(d,108,b.core.p)
	check(is_equal_approx(d.armor,39.8),"no double interrupt income")
	d.armor = 0
	b.stun = 0
	b.interrupt(d,68,b.core.p)
	check(d.armor==0,"interrupt never resurrects a defeated ship")

func shell_break(part: Sector.Unit, recoil: float, shield: int) -> void:
	var floor_hp := floori(b.core.cap*b.thresholds[b.phase-1])
	b.core.hp = floor_hp+ceili(b.part_basis*recoil)
	d.shield = 10
	d.armor = 50
	d.charge = 0
	d.apply_damage(part,part.hp,false,Sector.Source.MAIN)
	check(b.breaks==1 and d.shield==shield and d.armor==57 and d.charge==8,
		"the last %s breaks the outgoing shell and pays once"%part.k)
	check(b.core.hp==floor_hp and b.transition==b.transition_ticks() and b.field_live()
		and not b.stun and not b.core.exposed,"clean transition after "+part.k)

func breaking_feedback() -> void:
	arena(14)
	run(24)
	d.apply_damage(b.joints[1],b.joints[1].hp)
	run(1)
	check(not b.breaks,"first pair is not a break")
	shell_break(b.joints[3],0.031,21)
	arena(8)
	run(65)
	var shades := d.live("shade")
	d.apply_damage(shades[0],shades[0].hp)
	check(not b.breaks,"first shade is not a break")
	shell_break(shades[1],0.065,21)
	arena(8)
	run(65)
	shades = d.live("shade")
	d.kill(shades[0])
	d.voyage.received = 0.5
	var hp: int = b.core.hp
	d.kill(shades[1])
	check(b.breaks==1 and hp-b.core.hp==floori(ceili(b.part_basis*0.065)*0.5),
		"new exposure cannot bypass armor on the hit that earned it")
	arena(15)
	run(1)
	d.apply_damage(b.core,b.core.cap)
	run(b.transition+9)
	shell_break(d.live("pendulum")[0],0.032,32)

func escort_blackout() -> void:
	arena(14)
	var escort := d.deploy("S",R*630,1)
	run(1)
	var cd := escort.cd
	d.blackout(Z,3)
	d.apply_damage(b.core,b.core.cap)
	var duration: int = b.transition
	run(3)
	check(b.transition==duration-3 and b.joints[0].stunned_until<tick,"phase releases the boss and its parts")
	check(escort.age==1 and escort.cd==cd,"independent escort retains its whole blackout")
	run(1)
	check(escort.age==2 and escort.cd==cd-1,"escort recovers normally during the phase change")

func skill_coverage() -> void:
	var required := [["dive","molt","bank"],["veil","tide","thread"],["hunt","breath","coil","cross"],["return","hands","echo","midnight"]]
	for i in 4:
		var id: int = Fixture.STAGES[i]
		arena(id)
		var last := ""
		var bodies_inside := true
		var bounded := true
		var changing := true
		var phases_seen := 0
		var actions := 0
		for phase in range(1,b.thresholds.size()+2):
			if phase>1:
				d.apply_damage(b.core,b.core.cap)
				last = ""
				run(b.transition)
			var phase_moves := 0
			while phase_moves<6 and tick<7000:
				var angle := tick*0.013
				s.pos = Vector2(-340,95) if phase_moves%3==0 else Vector2.from_angle(angle)*460
				s.vel = Z if phase_moves%3==0 else Vector2.from_angle(angle+PI/2)*390
				run(1)
				if b.skill_tick==1 and b.transition==0:
					changing = changing and last!=b.action
					last = b.action
					phase_moves += 1
					actions += 1
					check(b.windup>=45 and b.length>b.windup and not b.hint().is_empty(),"reaction window R%d"%id)
				bodies_inside = bodies_inside and d.inside_arena(b.core.p,0) and b.core.p.is_finite()
				bounded = bounded and d.zones.size()<20 and d.units.size()<16 and d.active.size()<180
				if id==14:
					for j: int in b.joints.size():
						var link: Sector.Unit = b.joints[j]
						if link.hp>0 and link.p.distance_to(b.spine[j])>141: bodies_inside = false
			if phase_moves==6: phases_seen += 1
		check(phases_seen==b.titles.size() and changing,"no immediate repeats R%d"%id)
		check(bounded and bodies_inside,"finite bodies, continuous spine, bounded hazards R%d"%id)
		check(b.issued>=actions-b.titles.size(),"casts complete before next move")
		for key: String in required[i]: check(b.stats.has(key),"skill not reached "+key)
		print("R",id," skills ",b.stats,"  released ",b.issued)

func kite() -> void:
	arena(4)
	run(1)
	var lane: Vector2 = b.lane
	s.pos += Vector2(0,527)
	run(55)
	check(b.lane==lane,"locked lane stays committed")
	run(43)
	check(b.gate_ticks>0 and b.core.p.distance_to(b.start_pos)>520,"real high speed dive")
	s.pos = b.gate
	s.fuel = 30
	s.vel = R*190
	run(1)
	check(b.stun==0 and s.fuel==30,"slow pass excluded")
	s.vel = R*450
	run(1)
	check(b.stun>100 and b.core.exposed>100 and s.fuel>50 and b.gate_ticks==0,"slipstream counter")
	var hp: int = b.core.hp
	d.hit_unit(b.core,b.core.p,R,false,100)
	check(hp-b.core.hp==142,"stagger multiplier")
	run(120)
	check(b.action!="dive","recovery chooses another action")
	d.apply_damage(b.core,b.core.cap)
	run(b.transition+1)
	check(b.twin and d.zones.size()==2 and d.zones[0].tag=="sun_echo","phase two refracts both lanes")

func kite_recovery() -> void:
	for level: int in [Sector.Voyage.EASY,Sector.Voyage.NORMAL,Sector.Voyage.HARD]:
		arena(4)
		d.voyage.difficulty = level
		run(198)
		var left: int = b.gate_ticks
		check(left>1 and b.skill_tick==b.length,"slipstream outlasts the dive")
		s.pos = b.gate
		s.vel = R*260
		s.fuel = 30
		run(left-1)
		check(b.gate_ticks==1 and not b.breaks,"gate ticks at full speed even between actions")
		s.vel = R*450
		run(1)
		check(b.breaks==1 and b.stun==118 and not b.gate_ticks and s.fuel==54,"last gate tick still pays")
	arena(4)
	d.voyage.difficulty = Sector.Voyage.NORMAL
	run(198)
	run(b.gate_ticks)
	s.pos = b.gate
	s.vel = R*450
	run(1)
	check(not b.breaks and not b.gate_ticks and b.recovery>0,"an expired gate cannot be banked")

func jelly() -> void:
	arena(8)
	run(1)
	check(b.deep and b.schools.size()==3,"positions forecast")
	s.pos = b.destination
	run(28)
	check(b.core.prev==b.core.p and b.core.p.distance_to(s.pos)>285,"no jump sweep or spawn on pilot")
	var decoys := d.live("shade")
	check(decoys.size()==2 and d.health==b.core.cap,"holograms have no budget")
	run(53)
	d.kill(decoys[0])
	check(b.core.hp<b.core.cap and b.stun==0,"one hit of feedback")
	d.kill(decoys[1])
	check(b.stun>90 and b.counter==0,"second destruction interrupts")
	run(b.stun)
	b.last.clear()
	b.last["veil"] = b.sequence-1
	b.still = 0
	b.drift = R*580
	b.range_to_ship = 850
	b.next_skill(d)
	check(b.action=="thread" and d.zones.size()==3,"thread counter to motion")
	var first := d.zones[0]
	d.kill(first.anchor)
	check(first.expired() and not d.zones[1].expired(),"individual silk released")
	d.kill(d.zones[1].anchor)
	check(d.zones.is_empty() and b.stun>0,"cut two strands to interrupt")

func dragon() -> void:
	arena(14)
	run(30)
	var hp: int = b.core.hp
	d.apply_damage(b.joints[0],100)
	d.apply_damage(b.joints[2],80)
	d.apply_damage(b.joints[4],120)
	check(hp-b.core.hp==70,"simultaneous shocks relay the strongest only")
	var link: Sector.Unit = b.joints[1]
	d.apply_damage(link,link.hp)
	check(b.joints[0].dead and b.joints[1].dead and d.live("scale").size()==8,"sever one pair")
	run(1)
	d.apply_damage(b.joints[3],b.joints[3].hp)
	check(b.stun>0 and b.wound==2,"exposed after two wounds")
	d.apply_damage(b.core,b.core.cap)
	run(b.transition+1)
	check(d.live("scale").size()==6 and b.action=="coil","persistent holes after phase change")
	var side := Vector2.UP
	var first: float = b.resistance(b.core,P.Source.IMPACT,side,false)
	var same: float = b.resistance(b.core,P.Source.IMPACT,side,false)
	var behind: float = b.resistance(b.core,P.Source.IMPACT,-side,false)
	check(is_equal_approx(same,first*0.75) and is_equal_approx(first,behind),"flank to bypass impact armor")

func moving_gate() -> void:
	for heading: Vector2 in [R,-R,Vector2.UP,Vector2.DOWN]:
		arena(14)
		b.phase = 3
		b.sequence = 0
		b.drift = heading*620
		b.focus = b.arena*0.84
		b.next_skill(d)
		check(b.action=="cross" and b.gate.size()==2 and b.windup==63,"two halves, one forecast")
		check(b.sweep_axis==-heading,"gate cuts across established flight")
		var a: Zone = b.gate[0]
		var c: Zone = b.gate[1]
		var origin := a.a
		b.sweep_gate(a.duration/2)
		check((a.a-origin).dot(-heading)>0 and is_equal_approx(a.a.distance_to(c.a),292),"gate moves without narrowing")
		check(not a.overlaps(a.a,d.HIT_RADIUS),"forecast is harmless")
		a.age = a.windup
		c.age = c.windup
		s.pos = (a.a+c.a)*0.5
		d.resolve_zones(s)
		check(not a.spent and not c.spent and d.taken==0,"full hull fits the gap")
		b.wound = 1
		b.sweep_gate(a.duration/2)
		check(is_equal_approx(a.a.distance_to(c.a),340),"severed spine widens the pass")
		s.pos = a.a
		d.resolve_zones(s)
		var damage := d.taken
		d.protected_ticks = 0
		s.pos = c.a
		d.resolve_zones(s)
		check(a.spent and c.spent and damage>0 and d.taken==damage,"gate spends both halves on a hit")
		b.interrupt(d,60,b.core.p)
		check(b.gate.is_empty() and d.zones.is_empty(),"interruption clears gate and forecast")

func heartbeat() -> void:
	arena(15)
	s.pos = b.core.p+R*180
	run(39)
	check(not b.heart,"hub remains safe before lock")
	run(1)
	check(b.heart and b.second_hand,"close hover attracts pulse and moving hand")
	var heart: Zone = b.heart
	var hand: Zone = b.second_hand
	check(heart.windup==hand.windup and heart.windup>=60 and not heart.overlaps(s.pos,d.HIT_RADIUS),"shared clear forecast")
	heart.age = heart.windup
	hand.age = hand.windup
	var middle: Vector2 = heart.a+heart.a.direction_to(hand.a)*302
	check(heart.overlaps(s.pos,d.HIT_RADIUS) and not heart.overlaps(middle,d.HIT_RADIUS) and not hand.overlaps(middle,d.HIT_RADIUS),"annular refuge fits the hit box")
	b.interrupt(d,120,b.core.p)
	check(not b.heart and not b.second_hand and d.zones.is_empty(),"interruption cleans up both hands")
	arena(15)
	s.pos = b.core.p+R*560
	run(40)
	check(not b.heart and b.second_hand,"outer hover draws only the hand")

func reverse_ring() -> void:
	arena(15)
	run(69)
	var first: Sector.Threat = d.active.front()
	run(47)
	check(first.age==47 and b.can_reverse(),"hourglass opens only at the halt")
	s.pos = first.pos
	s.boosted = true
	b.reverse_stars(d,s)
	check(not b.reversed,"moving stars stay hostile")
	s.boosted = false
	run(1)
	s.pos = first.pos
	check(first.age==48 and first.remaining>0 and not b.reversed,"hovering is not a parry")
	var later: Sector.Threat
	var expected := 0
	for star in d.active:
		if star.age==first.age: expected += 1
		else: later = star
	d.shield = 10
	d.charge = 50
	s.fuel = 30
	s.boosted = true
	d.resolve_zones(s)
	check(b.reversed and b.rewind_path.size()==expected and first.remaining==0,"one complete stopped salvo discharged")
	check(d.cues.count("toll_12")==1 and not d.cues.has("tick")
		and d.alerts.get(d.cues.find("toll_12"))==first.pos,"the counter owns the beat at the captured star")
	check(later and later.remaining>0 and b.core.exposed==78,"other salvos survive the flash")
	check(d.charge==74 and s.fuel==42 and d.shield==28,"active counter rewards")
	if later:
		later.age = 60
		later.velocity = Z
		s.pos = later.pos
		d.resolve_zones(s)
		check(later.remaining>0 and d.charge==74 and s.fuel==42 and d.shield==28,"no second payment")
	b.change_phase(d)
	check(not b.reversed and not b.rewind_left and b.rewind_path.is_empty(),"transition removes reverse streaks")

func reverse_at_seam() -> void:
	arena(15)
	run(117)
	var star: Sector.Threat = d.active.front()
	star.pos = Vector2(0,-d.half_size.y+22)
	s.pos = Vector2(0,d.half_size.y-36)
	s.boosted = true
	d.mirror = true
	d.resolve_zones(s)
	check(not b.reversed,"reflecting boundaries keep opposite stars out of reach")
	d.mirror = false
	d.protected_ticks = 0
	s.vel = Vector2.DOWN*720
	d.resolve_zones(s)
	var stayed_local: bool = not b.reversed and star.remaining>0
	s.pos += s.vel/60
	d.resolve(s,s.pos-Vector2.DOWN*12)
	check(stayed_local and b.reversed and star.remaining==0 and not d.taken,"dash catches the far star only on the actual crossing")

func clock_unsealed() -> void:
	arena(15)
	run(1)
	for i in 2:
		d.apply_damage(b.core,b.core.cap)
		run(b.transition+1)
	run(258)
	check(b.toll==12 and not b.sealed and not b.core.exposed and b.hint()=="钟芯解封，当心回波",
		"twelfth chime unseals the core before the damage bonus")
	check(Sector.L.EN.get(b.hint())=="Core unsealed. Watch for the echo.","unseal message in English")
	run(45)
	check(b.core.exposed==70,"the damage bonus still follows the echo")

func clock() -> void:
	arena(15)
	run(69)
	var round_: Sector.Threat = d.active[0]
	var original := round_.departure
	run(48)
	check(round_.velocity==Z,"suspended bullet")
	run(46)
	check(round_.velocity.dot(original)<0,"returned bullet")
	for k in 157:
		s.pos = R*(-1080 if k<78 else 1080)
		run(1)
	d.apply_damage(b.core,b.core.cap)
	run(b.transition+1)
	check(b.action=="echo" and b.echo.size()==65 and not d.mirror,"records bounded trail before mirror")
	var cross := false
	for i in 199:
		run(1)
		if b.ghost_active and absf(b.ghost.x)<750: cross = true
	check(not cross and d.mirror,"no ghost line across wrap seam")
	d.kill(d.live("pendulum")[0])
	check(not d.mirror and not b.ghost_active and d.zones.is_empty(),"pendulum clears echo and boundary")
	d.apply_damage(b.core,b.core.cap)
	run(b.transition+1)
	check(b.action=="midnight" and d.zones.size()==12 and d.live("bell").size()==2,"two towers and twelve spokes")
	for i in 12:
		var z := d.zones[i]
		check(z.windup-z.visible_from>=75 and z.windup==94+i*15,"chime warning")
	run(100)
	check(b.toll==1 and d.mirror,"first chime")
	var hp: int = b.core.hp
	d.apply_damage(b.core,2200)
	check(b.pending==2200 and b.core.hp==hp,"body stores post-mitigation damage")
	run(8)
	check(b.toll==2 and b.pending==2000 and b.core.hp==hp-200,"even chime payouts")
	d.kill(d.live("bell")[0])
	run(1)
	check(d.zones.size()==6 and b.pending==1000,"single tower cancels alternating beams and pays half")
	d.kill(d.live("bell")[0])
	check(b.stun>0 and not d.mirror and d.zones.is_empty() and not b.sealed and not b.pending,"silence both bells")
	check(b.core.hp==hp-2200-2*ceili(b.core.cap*0.025),"tower feedback and stored damage are never double counted")

func pursuit() -> void:
	arena(4)
	s.pos = R*(b.arena.x-36)
	s.vel = R*750
	run(1)
	check(not b.wrap_memory and not b.ambush,"kite cannot assume a wrap before seeing it")
	s.pos = R*(-b.arena.x+47)
	run(7)
	check(b.wrap_memory>240 and not b.orbit_sign(),"seam crossing resets turn samples")
	s.vel = -R*650
	b.drift = s.vel
	b.next_skill(d)
	check(b.ambush and b.finish.x>0 and d.zones.size()==1,"kite cuts across the arena to the predicted exit")
	var trapped: Vector2 = b.finish
	s.pos = Vector2(80,-402)
	s.vel = Vector2.UP*750
	run(82)
	var cut := d.zones[0]
	check(b.finish==trapped and cut.flight and not cut.active() and cut.sheltered(s.pos,58),"feint clears the locked exit")
	run(11)
	check(cut.active() and not cut.sheltered(trapped,58) and cut.sheltered(s.pos,58),"only the announced exit is swept")
	arena(8)
	run(1)
	b.phase = 2
	b.focus = b.arena-Vector2.ONE*4
	b.drift = R*711
	b.range_to_ship = 1200
	b.next_skill(d)
	var pearls := d.live("pearl")
	var each := pearls.size()==4
	for u in pearls:
		each = each and d.inside_arena(u.p,-100)
		for v in pearls:
			if u!=v: each = each and u.p.distance_to(v.p)>300
	check(each,"thread anchors are distinct and inside at a corner")
	arena(15)
	s.pos = b.core.p+R*590
	s.vel = R*490
	run(40)
	check(not b.second_hand,"straight flight avoids a reactive sweep")
	for direction: int in [-1,1]:
		arena(15)
		for i in 40:
			var offset := Vector2.from_angle(direction*i*0.017)
			s.pos = b.core.p+offset*560
			s.vel = offset.rotated(direction*PI/2)*568
			run(1)
		check(b.orbit_sign()==direction and b.second_hand and b.hand_sign==-direction,"second hand opposes sustained orbit")
		var angle: float = b.hand_origin
		s.pos = b.core.p+R*290
		s.vel = Z
		run(76)
		check(not b.second_hand.active() and b.hand_origin==angle,"second hand remains locked")
		run(1)
		var arm: Zone = b.second_hand
		var shot: Sector.Threat = d.active[0]
		check(arm.active() and shot.velocity==Z,"second hand starts at first frozen frame")
		check(not arm.overlaps(b.core.p+Vector2.from_angle(angle)*302,d.HIT_RADIUS),"shield fits inside marked safe band")
		run(45)
		var expected := Vector2.from_angle(angle-direction*float(b.CATCH_ARC))
		check(arm.active() and (arm.b-arm.a).normalized().dot(expected)>0.999,"sweep follows the preview")
		run(1)
		check(not arm.active() and shot.velocity.dot(shot.departure)<0,"hand retires on reverse")

func coil() -> void:
	arena(14)
	run(1)
	d.apply_damage(b.core,b.core.cap)
	check(b.forming and b.transition==161,"harmless coil approach announced")
	var center: Vector2 = b.halo
	s.pos = center+R*680
	run(b.transition)
	check(b.core.p.distance_to(b.destination)<0.1 and b.halo==center,"coil never tracks beyond its tell")
	run(b.LAP)
	var tail: Sector.Unit = b.joints.back()
	check(b.action=="coil" and tail.p.distance_to(b.core.p)<145,"swept spine closes mouth to tail")
	var closed := true
	for i in 96:
		var at := center+Vector2.from_angle(i*TAU/96.0)*float(b.RING)
		var occupied := false
		for u in d.units:
			if u.solid and u.p.distance_to(at)<=u.radius+d.HIT_RADIUS: occupied = true
		if not occupied: closed = false
	check(closed,"an intact coil is a closed physical ring")
	var pivot: Vector2 = b.spine[5].lerp(b.spine[6],0.5)
	var route := center.direction_to(pivot)
	d.apply_damage(b.joints[5],b.joints[5].hp)
	var open := true
	for u in d.units:
		if not u.solid or u.hp<=0: continue
		var closest := Geometry2D.get_closest_point_to_segment(u.p,center,center+route*480)
		if closest.distance_to(u.p)<u.radius+d.HIT_RADIUS: open = false
	check(open and b.wound==1,"breaking the gold vertebra opens a full shield-width exit")
	check(not b.seal.active() and b.seal.windup-b.seal.age>=48,"exit available before detonation")
	run(b.FURNACE-b.LAP)
	check(b.seal.active() and b.seal.overlaps(center,d.HIT_RADIUS) and b.core.exposed>55,"central blast opens the skull")
	d.apply_damage(b.joints[7],b.joints[7].hp)
	check(b.stun and not b.seal and d.zones.is_empty(),"second break dispels the furnace")

func floating_objectives() -> void:
	for kind: String in ["pendulum","bell"]:
		arena(15)
		b.time = 1
		d.style.now = 200
		d.pacts.pieces[P.RAM] = 3
		d.pacts.layers[P.RAM] = 90
		d.pacts.compile_stats()
		var part: Sector.Unit = b.summon(d,kind,s.pos,0.063)
		var shield := d.shield
		var hull := part.hp
		d.resolve(s,s.pos)
		check(part.hp==hull and d.shield==shield,"no accidental contact with "+kind)
		s.burst = 1.0
		s.boost_dir = R
		s.vel = R*800
		d.resolve(s,s.pos-R*100)
		check(part.hp<hull and d.shield>=shield,"intercept "+kind+" with an intentional ram")

func phase_fields() -> void:
	for index in 4:
		var id: int = Fixture.STAGES[index]
		for step in (2 if index>=2 else 1):
			arena(id)
			d.voyage = Fixture.loadout(index,1).voyage
			d.craft = s
			d.shot = 20
			s.pos = Vector2(-560,290)
			b.phase = step+1
			b.time = 60
			b.change_phase(d)
			var z: Zone = b.phase_field
			check(z!=null and d.zones.size()==1 and b.field_live(),"single transition field "+str(id))
			check(z.windup>=126 and z.windup+z.duration<b.transition,"complete warning inside transition")
			check(b.hint()==b.phase_hint and not b.phase_call.is_empty(),"HUD uses the live tell")
			var safe := z.a
			var danger := s.pos
			match z.shape:
				Zone.Shape.RAIL:
					safe = z.refuge(s.pos,d.half_size,58)
					danger = z.point(z.windup+5)
					z.age = z.windup
					check(z.flight and not z.overlaps(danger,58),"the approaching wing does not hit the whole course")
				Zone.Shape.LANE:
					danger = safe+z.b*z.reach
					z.age = z.windup
					check(z.overlaps(safe+z.b*(z.reach-57),58) and not z.overlaps(safe+z.b*(z.reach-59),58),"lane accounts for whole ship")
				Zone.Shape.BAND:
					safe = z.a+R*z.reach
					danger = z.a
					z.age = z.windup
					check(z.overlaps(safe+R*(z.breach-57),58) and not z.overlaps(safe-R*(z.breach-59),58),"both edges of tide")
				Zone.Shape.SHELTERS:
					danger = Z
					z.age = z.windup
					check(not z.overlaps(z.b,58) and z.overlaps(z.b+R*(z.reach-57),58),"both scale shelters are real")
				Zone.Shape.SHUTTER:
					check(z.windup==[128,192][step] and b.transition-z.windup==32,"four or six beats to dodge, one to recover")
					safe = z.a+z.b*422
					danger = z.a-z.b*422
					z.age = z.windup
					check(z.overlaps(z.a,58),"pivot is unsafe")
			check(d.inside_arena(safe,-58) and not z.overlaps(safe,58),"safe route reachable on screen")
			var lock := [z.a,z.b,z.reach,z.breach]
			s.pos = danger
			z.age = z.windup-1
			d.resolve_zones(s)
			check(not d.taken and not z.spent,"no early damage")
			z.age += 1
			if z.flight: z.age += 5
			s.pos = safe
			d.resolve_zones(s)
			check(not d.taken and not z.spent,"safe route accepts a ship")
			s.pos = danger
			d.shield = 0
			d.resolve_zones(s)
			check(d.taken==1 and is_equal_approx(d.armor,100.0-b.core.attack*z.hurt_scale) and z.spent,"exposed ship pays once")
			d.protected_ticks = 0
			d.resolve_zones(s)
			check(d.taken==1 and lock==[z.a,z.b,z.reach,z.breach],"no homing or repeated damage")
			z.spent = false
			z.age = z.windup+z.duration
			d.resolve_zones(s)
			check(d.taken==1 and not b.field_live(),"fade is harmless")
			b.transition = 1
			b.step(d,s)
			check(b.phase_field==null,"field detached on normal combat")
			z.age += 15
			d.resolve_zones(s)
			check(d.zones.is_empty(),"expired field retired")

func clock_countdown() -> void:
	for phase: int in [2,3]:
		arena(15)
		d.craft = s
		b.phase = phase-1
		b.time = 10
		b.core.p = Vector2(490,-165)
		b.change_phase(d)
		var z: Zone = b.phase_field
		var safe := z.b*422
		run(32)
		check(b.core.p==z.a and z.b.is_equal_approx(safe.normalized()),"core docks without dragging safe wedge")
		run(z.windup-33)
		check(not z.active() and z.age==z.windup-1 and b.transition==33,"every warning tick is safe")
		s.pos = safe
		run(1)
		check(z.active() and not z.overlaps(s.pos,Sector.HIT_RADIUS) and z.overlaps(-safe,Sector.HIT_RADIUS),"strike on downbeat")
		run(7)
		check(not z.active() and b.transition==25,"only seven contact ticks")
		run(25)
		check(not b.transition and not b.phase_field and d.zones.is_empty(),"recovery retires the dial")

func _ready() -> void:
	clock_countdown()
	phase_fields()
	zones()
	floating_objectives()
	phases()
	salvage()
	breaking_feedback()
	escort_blackout()
	skill_coverage()
	kite()
	kite_recovery()
	jelly()
	dragon()
	moving_gate()
	heartbeat()
	reverse_ring()
	reverse_at_seam()
	clock_unsealed()
	clock()
	pursuit()
	coil()
	await get_tree().process_frame
	print("Boss checks: ",count," failures: ",failures)
	get_tree().quit(failures)
