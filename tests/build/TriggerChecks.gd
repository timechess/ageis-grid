extends Node

const Lab := preload("res://src/app/Game.gd")
const Run := Lab.Run
const Sector := Lab.Sector
const P := Run.P
const Z := Vector2.ZERO
const R := Vector2.RIGHT
const U := Vector2.UP
var count := 0
var failures := 0
var lab := Lab.new()
var d: Sector
var run: Run
var fx: Variant
var flight: Variant
var p: P
var s: Sector.Model
var a: Sector.Unit
var b: Sector.Unit

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	failures += 1
	push_error(label)

func equip(cards: Array, elite := false, plan := 0, group := "SS") -> void:
	run = Run.new()
	if plan: check(run.choose_strategy(plan),"strategy selected before first wave")
	run.wave = 3
	run.voyage = Run.Voyage.new(3,run.fleet_rng)
	run.voyage.groups = PackedStringArray([group])
	run.voyage.total = run.voyage.strength(group)
	for i in cards.size():
		if cards[i]: run.slots[i] = run.card(cards[i],elite)
	run.rebuild()
	run.leave()
	lab.campaign = run
	lab.flow.launch(lab.campaign.voyage)
	lab.waiting = false
	d = lab.sector
	d.intro = 0
	fx = lab.fx
	flight = fx.flight
	fx.now = 1
	lab.tick = 1
	flight.begin()
	s = lab.ship
	s.pos = Z
	p = d.pacts
	a = d.units[0]
	b = d.units[1]
	a.p = R*400
	b.p = R*650
	a.prev = a.p
	b.prev = b.p
	a.hp = 3000
	b.hp = 3000

func jump(n: int) -> void:
	lab.tick += n
	fx.now = lab.tick
	d.style.now = lab.tick
	flight.begin()

func hit(u: Sector.Unit, start := Z) -> void:
	var info := {"main":p.base,"start":start,"dir":R,"shield":true}
	fx.hit(u,u.etch.stacks,u.p,info)

func thermal() -> void:
	equip([101,92,31])
	s.energy = 0
	s.locked = true
	fx.recovery()
	jump(1)
	fx.recovery()
	s.energy = p.heat*0.60
	s.quiet = s.COOL_WAIT+1
	fx.recovery()
	check(s.locked and not run.uses.has(31) and fx.heat.anneal_end<0,"92 accelerates a lock without granting natural cooling triggers")
	equip([101,107,113])
	s.energy = p.heat*0.20
	fx.recovery()
	s.energy = p.heat*0.60
	s.quiet = s.COOL_WAIT
	fx.recovery()
	check(fx.heat.anneal_end<0,"101 demands active cooling")
	s.quiet += 1
	fx.recovery()
	check(fx.heat.anneal_end==lab.tick+240 and p.layers[P.HEAT]==0 and p.layers[P.COOL]==0,"101 primes a shot without stacks")
	fx.laser(fx.fire(Z,R,false,true,false,10.0))
	check(fx.heat.beam_count==1 and a.hp<3000 and b.hp<3000,"101 first sweep without any primary hit")
	var hp := a.hp
	hit(a)
	check(a.hp==hp,"101 no repeat")
	s.locked = true
	s.energy = 0
	s.quiet = 10
	fx.recovery()
	fx.wrap(Z)
	check(s.quiet==10 and p.layers[P.COOL]==4 and s.locked,"113 counts a hot crossing without changing a lock")
	s.locked = false
	s.energy = p.heat
	fx.recovery()
	for i in 12: hit(a)
	check(a.hp==hp and not run.progress.has("107:"),"107 inert without Redline")
	for elite: bool in [false,true]:
		equip([107,1,19],elite)
		var info := {"main":20.0,"start":Z,"dir":R,"shield":true,"hot":true}
		b.p = a.p+R*91
		for i in 9: fx.hit(a,0,a.p,info)
		hit(a)
		check(a.hp==3000 and b.hp==3000,"107 waits for ten hot shots")
		fx.part_hit(a,0,a.p,info)
		check(a.hp==(2820 if elite else 2910) and b.hp==a.hp,"107 counts a direct part hit and blasts both hulls")
		check(run.progress["107:"]<0.01 and run.uses[1]==1,"107 blast cannot proc itself or count as a gun hit")
	for elite: bool in [false,true]:
		equip([113,0,92],elite)
		var duration := 74 if elite else 130
		s.energy = 4
		s.step(Z,R,true,Z)
		check(s.locked and s.lock_steps==duration and s.quiet==0,"92 shortens overheat without Redline")
		for i in duration-1: s.step(Z,R,true,Z)
		check(s.locked and not s.shot and s.energy<p.heat,"92 still locks the gun through the penultimate tick")
		s.step(Z,R,true,Z)
		check(not s.locked and s.energy==p.heat,"92 completes recovery on time")
		s.step(Z,R,true,Z)
		check(s.shot and is_equal_approx(s.heat,4),"92 next shot uses normal heat")
		s.restore_heat(0.5,true,99)
		s.step(Z,R,false,Z)
		check(s.locked and s.energy>p.heat*0.50 and s.energy<p.heat*0.53,"92 refit preserves the cooled fraction of a longer lock")
	for elite: bool in [false,true]:
		equip([88],elite)
		fx.pulse(false)
		check(not d.charge and not fx.dial_mode,"88 no effect without a pulse")
		d.pulse = 180
		fx.pulse(true)
		var first: Dictionary = fx.fire(Z,R,true,true,false,10.0)
		var second: Dictionary = fx.fire(Z,R,true,true,false,10.0)
		check(first.has("dial") and second.has("dial") and not fx.ready(88),"88 stamps every shot at launch")
		fx.hit(a,0,a.p,second)
		check(fx.exposure(a)>1,"88 a missed first shot cannot spoil later ones")
		fx.hit(b,0,b.p,first)
		var scale_hit := 1.12 if elite else 1.08
		check(fx.exposure(b)==scale_hit and fx.exposure(a)==scale_hit and b.hp==3000,"88 target-specific mark")
		fx.damage(b,50,b.p)
		check(b.hp==3000-roundi(50*scale_hit) and not b.exposed,"88 modifies real damage without disabling AI")
		d.pulse = 0
		fx.pulse(false)
		jump(239)
		check(fx.exposure(b)==scale_hit,"88 survives manual deactivation")
		jump(1)
		check(fx.exposure(b)==1 and not fx.ready(88),"88 four seconds")
		jump(60)
		check(fx.ready(88),"88 five second cooldown")
		equip([88,109,52,38,33,64,56,103],elite)
		d.charge = 100
		d._timers(s,true)
		fx.pulse(true)
		check(d.pulse==p.duration and d.bridge_ticks==0,"88 preserves the whole Overdrive")
		var marked: Dictionary = fx.fire(Z,R,true,true,false,100)
		check(marked.has("dial") and not marked.has("pressure"),"88 same exposure in a weapon slot")
		fx.pulse_age = 241
		check(not fx.fire(Z,R,true,true,false,100).has("dial"),"88 mark limited to four seconds")
		var expected := (d.pulse-1)*100.0/p.duration
		d._timers(s,true)
		fx.pulse(false)
		check(not d.pulse and is_equal_approx(expected,d.charge),"88 refunds only remaining uncropped time")
		d.charge = 50.0
		d._timers(s,true)
		fx.pulse(false)
		check(d.bridge_ticks==0 and not s.bridge_active,"56 never extends a pulse")
		equip([56,23,31,84],elite)
		var base_shot := p.shot(true)
		var base_rate := p.fire_rate(true)
		p.layers[P.COOL] = 8
		p.layers[P.FUEL] = 12
		p.compile_stats()
		d.pulse = 120
		fx.pulse(false)
		check(s.bridge_active and is_equal_approx(p.fire_rate(true)-base_rate,20*(0.008 if elite else 0.005)),"56 active Coolant and Longburn increase fire rate")
		check(is_equal_approx(p.shot(true)-base_shot,p.base*20*(0.012 if elite else 0.008)),"56 gun damage grows only while pulsing")
		d.pulse = 0
		fx.pulse(false)
		check(not s.bridge_active and is_equal_approx(p.shot(false),p.base*(1+p.bonus)),"56 stops with overdrive")
	equip([107,1,19,46,68,72])
	s.energy = 0
	fx.recovery()
	check(p.advanced(P.HEAT) and not s.locked,"full heat is payable with advanced Redline")
	fx.growth.thermometer(false)
	check(not run.uses.has(19),"19 never pays for a full reactor")
	s.energy = p.heat*0.10
	fx.growth.thermometer(false)
	s.energy = p.heat*0.39
	s.cooled = 1
	fx.growth.thermometer(false)
	check(not run.gains.has(19),"19 waits through 61%")
	s.energy = p.heat*0.4
	s.cooled = 2
	fx.growth.thermometer(false)
	fx.growth.thermometer(false)
	check(run.gains.get(19,0)==5 and not run.gains.has(68),"19 pays once at 60%, no lock required")

func graze() -> void:
	equip([0,0,117,84,92,112])
	s.vel = R*440
	s.fuel = 38
	d.spawn(d.Kind.ROW,Vector2(-5,83),R*600,9,12,40)
	d.resolve(s,Z)
	var round_: Sector.Threat = d.active.front()
	check(d.style.grazes==1 and round_.grazed and s.fuel==41 and d.charge==2,"real graze rewards")
	check(not p.layers[P.RAM] and p.layers[P.FUEL]==4 and not p.layers[P.REPAIR] and not p.layers[P.WAVE],"117 feeds its partner")
	round_.pos = Vector2(-5,83)
	jump(30)
	d.resolve(s,Z)
	check(d.style.grazes==1,"one credit per projectile")
	flight.dodge(true)
	check(fx.outer==0,"parry grants no extra barrier")
	round_.remaining = 0
	d.resolve(s,Z)
	var reused := d.spawn(d.Kind.ROW,Vector2(-5,83),R*600,9,12,40)
	check(reused==round_ and not reused.grazed,"threat pool resets")
	s.vel = R*180
	d.resolve(s,Z)
	check(d.style.grazes==1,"no slow pass")
	jump(90)
	flight.dodge(true)
	check(run.uses[117]==1,"parry independent after cd")
	p.immune = 0 # isolate shield break from the WAVE immunity roll
	d.hurt(100,d.Kind.DIRECT,U)
	check(d.shield<=0 and flight.bubbles.size()==3,"112 scattered on break")
	s.pos = flight.bubbles[0].pos
	fx.step()
	check(d.shield==11 and not p.layers[P.FOLD] and flight.bubbles.size()==2,"112 pickup")
	jump(300)
	fx.step()
	check(flight.bubbles.is_empty(),"112 expiry")
	equip([5,78,105,117,84,10])
	s.fuel = 21
	s.vel = R*510
	s.pos = R*(d.half_size.x+3)
	lab._wrap_player(true)
	check(flight.bubbles.is_empty() and s.fuel==39,"105 actual wrap refunds immediately")
	check(p.layers[P.FLAME]==4 and p.layers[P.FUEL]==4 and p.layers[P.ASH]==0,"117 on wrap feeds its partner, never its own Ash badge")
	flight.log_action("wrap")
	for name_: String in ["graze","drift","perfect","block"]: flight.log_action(name_)
	check(run.uses[117]==3 and p.layers[P.FLAME]==12 and p.layers[P.ASH]==0 and p.layers[P.FUEL]==12 and not p.layers[P.RAM],"117 five distinct actions capped at three, partner is 105")
	d.mirror = true
	jump(240)
	s.pos = R*(d.half_size.x+4)
	lab._wrap_player(true)
	check(flight.bubbles.is_empty() and s.vel.x<0,"no wrap triggers on mirror")

func aim_and_etch() -> void:
	equip([104,116,34,0,106,0,110])
	d.shield = 12
	hit(a)
	check(d.shield==12 and b.hp==3000,"104 and 106 require genuine conditions")
	hit(b)
	check(not p.layers[P.AIM] and not p.layers[P.ETCH] and d.shield==12,"long shot and switch no stack riders")
	check(not b.etch.stacks and a.hp==3000 and b.hp==3000,"104 waits for ten marks")
	for i in 10: b.etch.apply()
	var hp := b.hp
	hit(b)
	check(b.hp==hp-roundi(p.tick_damage()*40) and b.etch.stacks==10,"116 pays four ticks without spending marks")
	check(not flight.eligible(116) and not a.etch.stacks,"116 no spread to a second target")
	hp = b.hp
	hit(b)
	check(b.hp==hp,"116 cooldown")
	jump(300)
	hit(b)
	check(b.hp==hp-roundi(p.tick_damage()*40),"116 recovers and uses the current mark count")
	check(flight.eligible(110),"derived splash does not proc break")
	d.armor -= 28
	var prior := d.armor
	var child := d.make("pod",U*300,10,a)
	d.kill(child)
	check(d.armor==prior+7 and not p.layers[P.AIM],"110 part kill")
	d.disrupt(a,45)
	check(d.armor==prior+7,"110 break cooldown")
	jump(108)
	d.disrupt(b,45)
	check(d.armor==prior+14,"110 disruption")
	equip([104,106],true)
	hit(a)
	jump(181)
	hit(b)
	check(a.hp==3000 and b.hp==3000 and not b.etch.stacks,"104 does not trigger on switching targets")
	for i in 10: b.etch.apply()
	flight.spread(b)
	flight.imprint()
	check(a.hp<3000 and a.etch.stacks==1 and not p.layers[P.ETCH],"104 does not grant free faction layers")
	var anchor := b.p
	b.p += U*140
	for stroke in range(2,5):
		jump(14)
		flight.imprint()
		check(a.etch.stacks==stroke-1,"104 does not fire between strokes")
		jump(1)
		flight.imprint()
		var ink: Dictionary = fx.rays.back()
		check(ink.kind==104 and ink.life==36 and ink.slots==stroke and ink.a==anchor and ink.first and ink.b==a.p,"104 fixed origin and single survivor")
	check(flight.volleys.is_empty(),"104 ends at the fourth stamp")
	equip([104],false,0,"SSS")
	var third: Sector.Unit = d.units[2]
	third.p = R*900
	third.hp = 3000
	for i in 10: a.etch.apply()
	flight.spread(a)
	for target: Sector.Unit in [b,third,b,third]:
		flight.imprint()
		check(fx.rays.back().b==target.p,"104 alternates the two closest hulls")
		jump(15)

func timing() -> void:
	equip([0,0,0,0,119,0,103,109])
	for i in 6: hit(a)
	check(d.charge==28 and not p.layers[P.VOLLEY] and not run.uses.has(103),"103 every hit to four per batch")
	d.batch_id += 1
	flight.begin()
	d.battle = 301
	for i in 3: hit(a)
	check(d.charge==28,"103 respects window")
	d.battle = 25
	d.pulse = 120
	fx.pulse(false)
	var orb := d.spawn(d.Kind.ROW,Vector2(150,0),R*400,8,10,20)
	check(is_equal_approx(flight.motion_scale(orb),0.45) and not run.uses.has(109),"109 slow moving bullet")
	var heavy := d.spawn(d.Kind.DIRECT,R*150,R*400,35,10,20,true)
	check(flight.motion_scale(heavy)==1.0 and not run.uses.has(109),"109 excludes pierce")
	orb.pos = R*500
	check(flight.motion_scale(orb)==1.0 and orb.velocity==R*400,"109 true velocity restored")
	var initial := d.shield
	d.hurt(20,d.Kind.ROW,R)
	check(flight.owed==18 and initial-d.shield==2,"119 only immediate excess")
	for i in 3: hit(a)
	check(flight.owed==0 and not p.layers[P.WAVE] and not run.uses.has(119),"119 discharge")
	check(fx.sound_ticks.has("receipt_draw") and fx.sound_ticks.has("receipt_close") and not fx.sound_ticks.has("receipt_due"),"cleared debt has its own release")
	jump(420)
	check(flight.motion_scale(orb)==1.0,"109 field expires")
	d.protected_ticks = 0
	d.hurt(16,d.Kind.ROW,R)
	jump(239)
	check(flight.owed==16 and d.shield==initial-2,"119 before deadline")
	jump(1)
	check(flight.owed==0 and d.shield==initial-18,"119 expiry paid")
	check(fx.sound_ticks.receipt_due==lab.tick,"debit sounds exactly at settlement")
	jump(1)
	check(d.shield==initial-18,"119 settle once")
	equip([0,0,0,0,119],true)
	d.pulse = 90
	d.shield = 2
	d.armor = 2
	d.hurt(30,d.Kind.ROW,R)
	jump(240)
	check(d.armor==1 and d.shield==0,"119 nonlethal settlement")
	equip([119])
	d.pulse = 12
	d.hurt(18,d.Kind.ROW,R)
	d.pulse = 0
	hit(a)
	hit(b)
	check(flight.owed==6 and flight.receipts==2,"119 each impact repays one third even after closing")
	jump(240)
	check(d.shield==p.shield-6,"119 settlement takes only the outstanding third")

func hull_modules() -> void:
	equip([20,63])
	s.fuel = 20
	s.boost_dir = R
	d.style.ignition = d.style.now
	fx.ignite()
	d.spawn(d.Kind.ROW,R*80,-R*1350,9,5,40)
	d.spawn(d.Kind.ROW,R*77,-R*1300,9,5,40)
	d.resolve(s,Z)
	check(d.style.guards==1 and d.taken==1 and not d.ram_ok,"20 single guard without ram immunity")
	fx.ignite()
	check(s.fuel==20,"63 has no ignition refund")
	equip([20,63,91])
	p.layers[P.RAM] = 0
	s.fuel = 10
	d.ram_ok = true
	fx.hurt(30,30,a,true,R)
	fx.hurt(30,30,b,true,R)
	fx.hurt(30,30,a,true,R)
	check(s.fuel==10 and not fx.ready(91),"91 spends one cooldown, 63 no longer modifies fuel")
	check(is_equal_approx(p.ram(40,2)-2*p.ram_base(40),0.25*p.shield),"63 low-stack floor ignores impact multipliers")
	equip([91])
	fx.ignite()
	check(fx.ready(91),"91 does not trigger on a near miss")
	fx.hurt(30,25,a,true,R)
	check(not fx.ready(91) and is_equal_approx(fx.rays.back().damage,39.0),"91 uses shield before impact")
	const Bow := preload("res://src/build/BowWave.gd")
	for stacks: int in [0,120,240]:
		var age := Bow.travel(stacks)
		var reach := Bow.reach(stacks)
		var half := Bow.half_span(stacks)
		var wing := reach+Bow.profile(stacks,1).y
		check(Bow.contact(Vector2(wing,half+2),2,stacks,age).is_finite(),"91 tip grazes a hull")
		check(not Bow.contact(Vector2(wing,half+2.1),2,stacks,age).is_finite(),"91 wing limit")
		check(not Bow.contact(R*(reach+3),2,stacks,age).is_finite(),"91 no reach beyond crest")
		check(not Bow.contact(R*(reach-90),2,stacks,age).is_finite(),"91 debris has no damage")
	equip([91,2,114])
	p.layers[P.RAM] = 300
	a.p = R*129
	b.p = R*610+U*121
	fx.hull.wave(R,39)
	var wave: Dictionary = fx.rays.back()
	check(wave.radius==200 and wave.b==R*688,"91 clamps at 240 Vanguard stacks")
	for i in 36:
		jump(1)
		fx.step()
	check(a.hp==2961 and b.hp==2961 and wave.contacts.size()==2,"91 pierces both hulls once")
	check(wave.cuts.size()==2 and wave.cuts[0].x<wave.cuts[1].x,"91 impacts keep their original frame")
	wave.seen.clear()
	b.p = R*688
	jump(1)
	fx.step()
	check(b.hp==2961,"91 fading crest cannot hit")
	equip([108])
	b.p += U*540
	fx.ignite(Z)
	s.pos = a.p-R*(a.radius+d.RAM_RADIUS)
	fx.hurt(20,18,a,true,R)
	s.pos = U*320
	fx.step()
	s.pos = U*71
	fx.step()
	check(a.hp<3000 and b.hp==3000 and fx.hull.anchor_until>0,"108 cuts the contacted hull but ignores targets clear of the cable")
	equip([110])
	var pod := d.make("pod",U*300,10,a)
	d.kill(pod,true)
	check(flight.eligible(110),"110 no repair for a secondary kill")
	var piece := d.make("pod",U*330,10,b)
	d.kill(piece)
	d.shield = 0
	d.hurt(12,d.Kind.ROW,R)
	check(flight.eligible(110) and d.armor==p.armor-12,"110 no charge stored on a full hull")
	flight.break_skill()
	check(not flight.eligible(110) and d.armor==p.armor-5,"110 repairs an actual wound")
	equip([112])
	flight.broken()
	for drop: Dictionary in flight.bubbles: drop.pos = Z
	fx.step()
	check(flight.bubbles.size()==3,"112 full shield leaves the three buoys")
	d.shield -= 1
	fx.step()
	d.shield -= 5
	fx.step()
	check(flight.bubbles.size()==2 and d.shield==p.shield-5,"112 a single usable buoy per step")
	for elite: bool in [false,true]:
		equip([114,20,63],elite)
		s.fuel = 10
		d.ram_ok = true
		d.style.perfect = false
		flight.impact(b,25)
		check(s.fuel==10 and flight.eligible(114),"114 ordinary rams give no fuel")
		d.style.perfect = true
		flight.impact(b,25)
		check(s.fuel==(26 if elite else 20) and not flight.eligible(114),"114 immediate fuel on a precision ram")

func comet_lock() -> void:
	equip([5,78])
	s.perfect_turn = true
	s.vel = R*500
	s.fuel = 0.49*p.fuel
	fx.drift(false)
	check(run.uses.get(5)==1 and not run.uses.has(78),"perfect turn below half fuel earns only 5")
	equip([97])
	fx.wake_hit(a,0)
	jump(36)
	fx.step()
	check(a.hp==2960 and not p.active(P.FLAME),"97 floor does not need the major pact")
	equip([1,0,87,104])
	b.p = R*930
	fx.drift(false)
	s.pos = U*185
	fx.step()
	hit(a)
	hit(b)
	var first := a.hp
	var second := b.hp
	fx.miss()
	s.pos = Z
	fx.step()
	check(a.hp==first-60 and b.hp==second,"87 targets the nearest hull after a miss")
	equip([1,0,87,104])
	s.pos = a.p
	fx.drift(false)
	s.pos += U*180
	fx.step()
	s.pos = a.p
	fx.step()
	check(a.hp==2940,"87 full damage at the ring center")
	equip([105])
	s.fuel = p.fuel
	flight.wrap(Z)
	check(s.fuel==p.fuel and flight.bubbles.is_empty(),"105 clamps fuel to full")
	s.fuel = 0
	s.fuel_debt = 4
	flight.wrap(Z)
	check(s.fuel==0 and s.fuel_debt==4,"105 cooldown")
	jump(240)
	flight.wrap(Z)
	check(s.fuel==14 and not s.fuel_debt,"105 pays debt before filling")

func motion() -> void:
	equip([0,0,108,114])
	fx.ignite(Z)
	s.pos = b.p-R*(b.radius+d.RAM_RADIUS)
	d.ram_ok = true
	d.style.perfect = true
	s.fuel = 40
	fx.hurt(30,30,b,true,R)
	check(s.fuel==50 and fx.hull.anchor_until==lab.tick+120 and fx.hull.tether==Z,"108 links the dash origin to the ram for 2s")
	check(a.hp<3000 and b.hp<3000 and not p.layers[P.FLAME],"108 cuts all touching hulls including the rammed ship")
	var extra := d.make("S",Vector2(0,220),500)
	s.pos = Vector2(0,440)
	fx.step()
	check(extra.hp<500,"108 sweeps new targets as the endpoint follows the ship")
	var hp := a.hp
	fx.step()
	check(a.hp==hp,"108 single cut")
	fx.wrap(Z)
	check(fx.hull.anchor_until<0,"108 no across-screen cut")
	flight.impact(b,30)
	check(s.fuel==50,"114 cannot refund each impact")
	jump(90)
	flight.impact(b,30)
	check(s.fuel==60,"114 refund recovers")
	equip([120,0,78,5])
	s.vel = R*490
	s.perfect_turn = true
	s.drift_ready = true
	s.drift_count = 1
	s.fuel = p.fuel*0.5
	fx.drift(false)
	check(run.uses.get(78)==1 and run.uses.get(5)==1,"a half-full perfect drift earns both awards")
	s.exhaust_dir = -R
	lab.trail.advance(s,d,1)
	var plume := lab.trail.clouds[0]
	var seg := plume.segment
	var strength := seg.durability
	jump(30)
	fx.exhaust.turn()
	check(fx.exhaust.guide_end==lab.tick+180 and flight.eligible(120),"120 empty drift can renew an unused guide")
	hit(a)
	check(seg.target==a and seg.track==60 and not flight.eligible(120),"120 guided segment")
	for i in 27: lab.trail.advance(s,d,i+2)
	check(plume.velocity.x>0 and seg.durability==strength,"120 turns without replenishing")
	jump(17)
	hit(b)
	check(seg.target==a,"120 respects reassignment interval")
	jump(1)
	hit(b)
	check(seg.target==b and seg.track==33 and seg.durability==strength,"120 redirects without extending flight or restoring strength")
	jump(18)
	hit(a)
	plume.center = a.p
	plume.velocity = R*940
	lab.trail.advance(s,d,30)
	check(plume.through and plume.velocity==R*940,"120 coasts after crossing the target")
	plume.center = R*435
	plume.previous = R*450
	plume.velocity = -R*320
	lab.trail.displace(Z,100,10)
	check(plume.velocity==-R*320,"no disturbance outside the shock front")
	plume.center = R*120
	lab.trail.displace(Z,100,10)
	check(plume.velocity.x>0 and seg.durability==strength,"phase front scatters exhaust without consuming it")
	d.kill(a)
	lab.trail.advance(s,d,32)
	check(seg.track==0,"120 stops on target death")

func port() -> void:
	var r := Run.new()
	r.wave = 14
	for i in 8: r.slots[i] = r.card([15,64,38,43,110,16,115,103][i])
	r.rebuild()
	r.p.layers[P.TIME] = 206
	r.p.layers[P.ETCH] = 30
	r.leave()
	check(not r.uses.has(115) and r.p.layers[P.ETCH]==30,"115 has no port award")
	r = Run.new()
	r.slots[8] = r.card(160,true)
	r.slots[6] = r.card(118,true)
	r.slots[0] = r.card(51)
	r.slots[1] = r.card(30)
	r.slots[2] = r.card(6)
	r.p.funds = 8
	r.rebuild()
	r.leave()
	check(r.p.funds==0 and r.events.payments[118]==4 and r.p.layers[P.FOLD]==33 and r.p.active(P.SHARE) and not r.p.layers[P.REPAIR],"118 max two plus one active cargo research bonus")
	# Clear two actual formations on every wave with an advanced major,
	# several live minors and Share. No stacker means no layers of any kind.
	r = Run.new()
	for j in 8: r.slots[j] = r.card([88,95,132,109,103,73,52,99][j])
	lab.campaign = r
	for i in range(1,16):
		r.enter()
		r.voyage.groups = PackedStringArray(["SS","ST"])
		r.voyage.total = r.voyage.strength("SS")+r.voyage.strength("ST")
		r.leave()
		lab.flow.launch(lab.campaign.voyage)
		check(r.p.advanced(P.TIME) and r.p.active(P.SHARE) and r.p.layers[P.SHARE]==i and r.p.layers[P.TIME]==i,"one research gift per departure")
		var blank := r.p.layers.duplicate()
		d = lab.sector
		for batch in 2:
			d.intro = 0
			for u in d.units: d.kill(u)
			d.shield = 10
			d.armor = 20
			lab.ship.fuel = 25
			d.resolve(lab.ship,lab.ship.pos)
			check(d.shield==10 and d.armor==20 and lab.ship.fuel==25,"no refill between formations")
			check(r.p.layers==blank and r.gains.is_empty(),"no formation stipend")
		check(d.finished and d.armor>0,"cleared without growth %d"%i)
		r.reset_battle()
		check(r.p.layers==blank,"no retry stipend")
	r = Run.new()
	r.slots[0] = r.card(103)
	r.slots[1] = r.card(103,true)
	r.slots[8] = r.card(118,true)
	r.rebuild()
	check(r.p.armor==100 and r.owners[103]==1 and r.p.pieces[P.TIME]==1 and r.has(118),"one elite effect per model, cargo shipyard")
	r.set_bans([0,1,5,8,11,12,13])
	r.rebuild()
	r.award(103,100)
	check(r.p.layers[P.TIME]==0 and r.p.layers[0]==0 and r.p.layers[8]==0,"combat pieces cannot produce layers")

func top_tier() -> void:
	for elite: bool in [false,true]:
		equip([74],elite)
		var guns: Variant = fx.guns
		for j in 144:
			if j%80==0: hit(a)
			guns.clock(true,true)
			if j==46: check(not guns.stars,"74 no early star")
			if j==48: fx.miss()
			jump(1)
		check(guns.stars==3,"74 stores up to three actual firing intervals")
		for j in 11:
			guns.clock(false,false)
			jump(1)
		check(guns.stars==3 and not lab.bullets,"74 eleven steps of release are not a burst")
		for j in 180:
			if j==30: s.gun = U
			guns.clock(false,false)
			jump(1)
		var value := p.base*(0.5 if elite else 0.35)
		check(lab.bullets.size()==36 and lab.details.size()==36 and not guns.stars,"74 three wings emit eighteen pairs")
		check(lab.rounds[0]==lab.Round.STAR and is_equal_approx(lab.shot_values[0],value) and lab.speeds[0].x>0 and lab.speeds[7].y<0,"74 turns only new stars")
		a.cd = 600
		b.cd = 600
		for i in 32: lab.advance(Z,R,false,Z)
		check(d.charge==0 and lab.hits==0 and not guns.stars,"74 no recursion or meter")
		equip([75,2,114],elite)
		a.p = R*80
		b.p = U*390
		var heavy := d.spawn(d.Kind.DIRECT,U*90,-R*600,32,10,80,true)
		var near := d.spawn(d.Kind.ROW,R*300,-R*510,9,10,80)
		var edge := d.spawn(d.Kind.ROW,R*422,-R*410,9,10,80)
		var far := d.spawn(d.Kind.ROW,R*455,-R*410,9,10,80)
		d.ram_unit = a
		d.ramming = true
		d.style.ignition = d.style.now
		d.style.speed = 0
		var ram := p.ram(d.shield,1.2)
		check(d.style.impact(d,s,a.get_instance_id(),R),"75 precise impact lands")
		var bonus := roundi(ram*(0.75 if elite else 0.5))
		check(a.hp==3000-roundi(ram)-bonus,"75 shockwave deals secondary damage to the original hull")
		check(b.hp==3000-(bonus if elite else 0),"75 shockwave reaches the proper radius")
		check(heavy.remaining and not near.remaining and (edge.remaining==0)==elite and far.remaining,"75 clears normal rounds inside the wave")
		var ring: Dictionary = fx.rays.filter(func(ray: Dictionary) -> bool: return ray.kind==75).back()
		check(ring.contacts.size()==(2 if elite else 1) and ring.axis==R,"75 debris only for removed rounds")
		jump(299)
		check(not flight.eligible(75),"75 cooldown persists")
		jump(1)
		check(flight.eligible(75),"75 cooldown ends after five seconds")
		equip([76,31],elite)
		d.pulse = 180
		fx.pulse(false)
		p.layers[P.COOL] = 4
		p.compile_stats()
		d.shield = 36
		p.immune = 0
		for i in 2:
			d.protected_ticks = 0
			d.hurt(12,d.Kind.DIRECT,R)
		check(is_equal_approx(flight.deferred,18.0 if elite else 12.0) and d.shield==(30 if elite else 24),"76 splits each incoming hit")
		d.pulse = 0
		fx.pulse(false)
		check(is_equal_approx(d.shield,15 if elite else 14) and not flight.deferred,"76 combines two debts and deducts coolant once")
		flight.unspool()
		check(d.shield==(15 if elite else 14),"76 no duplicate settlement")
		d.pulse = 60
		fx.pulse(false)
		flight.defer_damage(2)
		d.pulse = 0
		fx.pulse(false)
		check(d.shield==(15 if elite else 14) and not flight.deferred,"76 small debts vanish without granting shields")

func specialist() -> void:
	for elite: bool in [false,true]:
		equip([95],elite)
		for i in 5: d.spawn(d.Kind.DIRECT,R*81,U*50,5,10,90)
		var protected_round := d.spawn(d.Kind.DIRECT,U*37,R,5,10,90,true)
		var distant := d.spawn(d.Kind.DIRECT,U*490,R,5,10,90)
		var field := d.spawn(d.Kind.FIELD,U*400,Z,8,10,70,true)
		d.pulse = 240
		fx.pulse(true)
		check(not fx.outer and not fx.ready(95),"95 clears without hidden shield")
		check(not d.active[0].remaining and not protected_round.remaining and not distant.remaining,"95 full field including piercing bullets")
		check(field.remaining==70,"95 leaves persistent beam hazards intact")
		check(fx.cooldown[95]-lab.tick==(600 if elite else 900),"95 cooldown depends on quality")
		fx.outer = 0
		fx.pulse_age = 0
		fx.pulse(true)
		check(fx.outer==0,"95 toggle cannot collect the same shots twice")
		for age: int in [30,42]:
			equip([95],elite)
			d.pulse = 240
			fx.pulse(true)
			check(fx.ready(95),"95 no cooldown with an empty field")
			d.spawn(d.Kind.FIELD,U*400,Z,8,10,70,true)
			fx.pulse(true)
			check(fx.ready(95),"95 field alone does not spend the pulse")
			fx.pulse_age = age
			var incoming := d.spawn(d.Kind.ROW,R*300,U,8,10,90)
			fx.pulse(true)
			check((incoming.remaining==0)==(age==30) and fx.ready(95)==(age==42),"95 waits only the first 0.6 seconds")
		equip([99],elite)
		d.shield = 10
		d.pulse = 220
		s.gun = R
		for j in 35: fx.guns.clock(true,true)
		check(a.hp==3000,"99 no early trigger")
		fx.guns.clock(true,true)
		check(d.shield==10 and a.hp==3000-3*roundi(p.base*(1.05 if elite else 0.7)) and b.hp==3000,"99 three beams on the first target")
		var chord: Dictionary = fx.rays.back()
		check(chord.kind==99 and chord.first and chord.threads==3,"99 remembers three coincident contacts")
		fx.beam(Z,fx.edge(Z,U),1,"c1b0ec",true,null,3,99)
		check(not fx.rays.back().first,"99 empty direction has no impact")
		for j in 20: fx.guns.clock(true,true)
		for j in 31: fx.guns.clock(false,false)
		check(fx.guns.voices.is_empty(),"99 clears after a half-second gap")
		var outside := R*(d.half_size.x+12)
		b.p = U*300
		check(fx.beam(outside,fx.edge(outside,-R),10,"b8c5de",true,null,3,99) and is_equal_approx(fx.rays.back().a.x,d.half_size.x),"99 prior aim can cross back in from an exposed muzzle")
		check(fx.edge(outside,R)==outside and fx.edge(outside,U)==outside,"outgoing and parallel beams have no offscreen extension")
		equip([100],elite)
		d.shield = 10
		var impact := R*(400-a.radius-3.001)
		fx.hit(a,0,impact,fx.fire(Z,R,false,false,false,45))
		check(fx.ready(100),"100 a bare shot cannot arm the return")
		fx.hit(a,0,impact,fx.fire(Z,R,false,true,false,45))
		a.p += R*6
		fx.hit(a,0,a.p,fx.fire(Z,R,false,true,false,45))
		jump(23)
		fx.step()
		check(d.shield==10 and a.hp==3000,"100 waits for return")
		s.pos = R*155+U*72
		jump(1)
		fx.step()
		check(d.shield==10 and a.hp==(2640 if elite else 2775),"100 sweeps the outer rim once with no shield refund")
		jump(48)
		var launch: Dictionary = fx.fire(Z,R,false,true,false,45)
		d.shield = 0
		fx.hit(a,0,a.p,launch)
		s.pos = R*180+U*73
		jump(24)
		fx.step()
		check(d.shield==0 and a.hp==(2280 if elite else 2550),"100 shielded shot survives loss in flight")

func low_shield() -> void:
	for elite: bool in [false,true]:
		equip([81,115],elite)
		p.shield = 200
		d.shield = 0
		s.pos = a.p-R*(a.radius+221)
		hit(a)
		check(not d.shield and flight.eligible(81),"81 out of range")
		s.pos = a.p-R*(a.radius+220)
		hit(a)
		check(d.shield==(48 if elite else 24) and not flight.eligible(81),"81 exact boundary from hull edge")
		d.shield = 0
		hit(a)
		check(not d.shield,"81 cooldown")
		jump(270)
		d.shield = 199
		hit(a)
		check(d.shield==200,"81 capped at full")
		equip([81,115],elite)
		p.shield = 200
		d.intro = 1
		fx.ignite()
		d.intro = 0
		d.shield = 100
		fx.ignite()
		check(not flight.sand,"115 cannot open before combat or with half shield")
		d.shield = 96
		d.charge = 0
		fx.ignite()
		var stock := 9 if elite else 6
		check(flight.sand==stock and flight.sand_end==lab.tick+(420 if elite else 240),"115 ignition window")
		var plain: Dictionary = fx.fire(Z,R,false,true,false,45)
		d.pulse = 2
		fx.hit(b,0,b.p,plain)
		check(d.shield==101 and not d.charge and flight.sand==stock-1,"115 same heal across a mode change")
		var rapid: Dictionary = fx.fire(Z,R,true,true,false,45)
		fx.count_hit(rapid,true)
		fx.hit(b,0,b.p,rapid)
		check(d.shield==101 and flight.sand==stock-1,"115 all main impacts share a 0.4s gate")
		d.pulse = 0
		fx.hit(b,0,b.p,rapid)
		fx.hit(b,0,b.p,plain)
		check(not d.charge,"115 shared 0.4 second gap")
		for i in stock-1:
			jump(24)
			fx.hit(b,0,b.p,plain)
		check(not flight.sand and not d.charge and d.shield==96+5*stock,"115 heals only, no charge")
		d.shield = 0
		jump(359-24*(stock-1))
		fx.ignite()
		check(not flight.sand,"115 cooldown not reset by exhaustion")
		jump(1)
		fx.ignite()
		var lifetime := 420 if elite else 240
		jump(lifetime)
		flight.step()
		check(not flight.sand,"115 expires according to quality")
		jump(maxi(0,360-lifetime))
		fx.ignite()
		for i in 3:
			hit(b)
			jump(24)
		check(flight.sand==stock-3,"115 sustained fire spends one charge per interval")
		d.batch_id += 1
		flight.begin()
		check(not flight.sand and not flight.eligible(115),"115 effect clears on batch change, cooldown preserved")
		d.batch_id -= 1

func colony_contacts() -> void:
	equip([71,55,166,90,116,104])
	p.layers[P.ETCH] = 98
	p.compile_stats()
	s.drift_ready = true
	s.drift_count = 1
	for i in 3: lab.trail.advance(s,d,i)
	for cloud in lab.trail.clouds: cloud.center = a.p
	b.p = a.p
	d.burn(lab.trail)
	var dealt: int = d.dealt[P.Source.SIDE]
	check(dealt==2*roundi(p.tick_damage()*8*p.mark_multiplier(1)),"71 counts the first mark from one trail on both hulls")
	var direct: int = d.dealt[P.Source.TRAIL]
	jump(12)
	a.trail_cd = 0
	b.trail_cd = 0
	d.burn(lab.trail)
	check(d.dealt[P.Source.SIDE]==dealt and d.dealt[P.Source.TRAIL]>direct,"71 blocks only the bonus damage during cooldown")
	check(a.etch.stacks==2 and b.etch.stacks==2,"71 leaves normal trail mark application intact")

func limited_ash() -> void:
	var r := Run.new()
	r.set_bans([P.HEAT,P.RAM,P.FOLD,P.ASH,P.VOLLEY,P.PAY,P.REPAIR])
	r.enter()
	# Three retained Ash badges on unrestricted major modules.
	for i in 5: r.slots[i] = r.card([5,44,105,10,71][i])
	r.rebuild()
	r.leave()
	lab.campaign = r
	lab.flow.launch(lab.campaign.voyage)
	check(r.p.advanced(P.ASH) and r.p.active(P.FLAME),"retained minor ready for flight")
	var cold := r.p.trail
	lab.fx.drift(true)
	check(r.p.layers[P.ASH]==4 and r.p.trail>cold and lab.fx.gains.has(P.ASH),"restricted Ash gains and modifies real stats")
	r.exchange(0,8)
	r.exchange(1,9)
	r.exchange(3,10)
	check(not r.p.active(P.ASH) and r.p.layers[P.ASH]==4,"swaps park earned minor layers")
	r.exchange(1,9)
	check(r.p.active(P.ASH) and r.p.layers[P.ASH]==4,"reactivation reuses earned layers")

func slot_effects() -> void:
	equip([35,1,33,30])
	var pod := d.make("pod",a.p+U*88,2000,a)
	fx.drift(false)
	var carried: Dictionary = fx.fire(Z,R,true,true,false,p.base)
	fx.part_hit(pod,0,pod.p,carried)
	check(pod.hp==2000 and a.hp==3000-roundi(0.75*p.trail),"35 splash resolves attached hitboxes on the hull once")
	for i in 11:
		fx.part_hit(pod,0,pod.p,fx.fire(Z,R,true,true,false,p.base))
	check(p.layers[P.HEAT]==2 and p.layers[P.FOLD]==8 and not p.layers[P.TIME],"parts count primary hits, not separate ships")
	for elite: bool in [false,true]:
		var q := 2 if elite else 1
		equip([1,85,23,5,2,0,56,103],elite)
		check(not p.layers[P.RAM] and not p.layers[P.HEAT],"2 requires real ignition")
		d.shield = 0
		d.charge = 0
		s.fuel = 15
		s.energy = 10
		fx.ignite()
		check(not p.layers[P.RAM] and d.charge==0 and s.fuel==15+q*10 and s.energy==10+q*10,"23 gives fuel and cooling instead of charge")
		d.shield = 5
		fx.ignite()
		fx.ignite()
		check(p.layers[P.RAM]==(6 if elite else 3) and s.fuel==15+q*10,"2 first dash and 23 cooldown")
		check(p.duration==p.BASE_PULSE,"56 leaves duration alone")
		jump(299)
		d.pulse = 30
		fx.ignite()
		check(not fx.ready(23) and s.fuel==15+q*10,"23 no early refund")
		jump(1)
		fx.ignite()
		check(s.fuel==15+20*q and not fx.ready(23),"23 works in overdrive after five seconds")
		equip([1,85,41],elite)
		check(fx.drift_rounds()==0,"41 no free projectiles")
		fx.drift(false)
		check(fx.drift_rounds()==q*2,"41 drift projectiles")
		jump(179)
		check(fx.drift_rounds()==q*2,"41 third second")
		jump(1)
		check(not fx.drift_rounds(),"41 closes after three seconds")
		equip([1,85,41,105],elite)
		fx.drift(false)
		check(fx.drift_rounds()==q*2 and P.VOLLEY in run.tags(2),"41 works alongside a partner and carries Volley")

func finishers() -> void:
	for elite: bool in [false,true]:
		var r := Run.new()
		r.enter()
		r.slots[0] = r.card(77,elite)
		r.slots[8] = r.card(1)
		r.rebuild()
		r.sell(8)
		check(not r.uses.has(77),"77 ignores cargo from previous visits")
		for j in 4:
			r.acquire(5,0,8,false)
			r.sell(8)
		check(r.uses.get(77)==4 and r.p.layers[P.ETCH]==(32 if elite else 16),"77 rewards every fresh sale")
		r.sell(0)
		check(r.uses.get(77)==4,"77 cannot pay for itself")
		var reward := 10 if elite else 5
		equip([92,80,85],elite)
		fx.ignite()
		check(not p.layers[P.HEAT] and s.heat==0,"80 only works in overdrive")
		s.energy = p.heat*0.25
		fx.ignite()
		check(not p.layers[P.HEAT],"80 straight ignition never qualifies")
		fx.drift(false)
		check(p.layers[P.HEAT]==reward,"80 drift at high heat")
		jump(90)
		s.locked = true
		fx.drift(false)
		check(p.layers[P.HEAT]==reward,"80 blocked during forced cooling")
		equip([72],elite)
		check(not p.sparks(true),"72 requires an active major")
		equip([72,46,19],elite)
		check(p.sparks(true)==1 and not p.sparks(false) and is_equal_approx(p.spark_ratio(),0.12),"72 entry spark only in overdrive")
		var spark_step := 45 if elite else 60
		for m in range(1,6):
			p.layers[P.HEAT] = spark_step*m-1
			check(p.sparks(true)==m,"72 before breakpoint")
			p.layers[P.HEAT] += 1
			check(p.sparks(true)==m+1,"72 exact breakpoint")
		p.layers[P.HEAT] = 200
		p.layers[P.COOL] = 40
		p.compile_stats()
		check(is_equal_approx(p.sparks(true)*p.spark_ratio(),1.10 if elite else 0.88),"72 at 200 and 40")
		p.layers[P.HEAT] = 999
		p.layers[P.COOL] = 999
		p.compile_stats()
		check(p.sparks(true)==(8 if elite else 6) and is_equal_approx(p.spark_ratio(),2.6175),"72 physical limit and linear coefficient")
		equip([0,0,63,20,2],elite)
		p.layers[P.RAM] = 90
		p.compile_stats()
		var impulse := p.ram(p.shield)
		check(is_equal_approx(p.ram(p.shield,3.6)-p.ram_base(p.shield)*3.6,135+p.shield*0.35 if elite else 90+p.shield*0.25) and p.ram(0,3.6)==0,"63 single flat addition after scaling")
		p.shard_rank = 0
		check(is_equal_approx(impulse-p.ram(p.shield),135+p.shield*0.35 if elite else 90+p.shield*0.25),"63 adds only the stored ram damage")
		check(is_equal_approx(p.ram(p.shield,2.0),p.ram_base(p.shield)*2.0),"20 does not change damage")
		equip([38,64,48,3,0,0,33,52],elite)
		d.pulse = 480
		s.fuel = 0
		for i in 240: fx.pulse(true)
		check(run.uses.get(64)==1 and not run.uses.has(33) and run.events.chronos,"33 is reserved for the next port")
		var bank := p.layers[P.TIME]
		for i in 24:
			var shot: Dictionary = fx.fire(Z,R,true,true,false,10.0)
			fx.hit(a,0,a.p,shot)
		check(run.uses.get(38)==1 and run.uses.get(48)==1 and p.layers[P.TIME]==bank,"38 and 48 settle before battle only")
		p.layers[P.TIME] = 60
		p.compile_stats()
		d.pulse = 0
		fx.pulse(false)
		check(fx.lances==4 and is_equal_approx(fx.lance_damage,p.shot(true,s.redline())*(7.0 if elite else 5.0)),"52 shots follow time and damage follows stacks")
		fx.step()
		check((a.hp<3000 or b.hp<3000) and not d.charge,"52 auto-aim without gaining charge")
		a.hp = 0
		jump(4)
		fx.step()
		check(b.hp<3000,"52 retargets if enemy dies")
		fx.lances = 0
		s.fuel = 0
		d.pulse = 150
		fx.pulse(false)
		d.pulse = 0
		fx.pulse(false)
		check(not fx.lances and not s.fuel,"52 cannot be farmed by rapid toggles")
		jump(240)
		d.pulse = 150
		for i in 180: fx.pulse(false)
		fx.ignite()
		d.pulse = 0
		fx.pulse(false)
		check(fx.lances==3 and not s.fuel,"52 resumes with new pulse time")
		run.enter()
		check(run.uses.get(33)==1 and p.layers[P.TIME]==60+(12 if elite else 6),"33 pays on arrival for the previous pairing")
		equip([52],elite)
		d.pulse = 240
		for i in 180: fx.pulse(true)
		d.pulse = 0
		a.hp = 0
		b.hp = 0
		fx.pulse(false)
		for i in 35:
			fx.step()
			jump(1)
		check(fx.lances==3 and fx.ready(52),"52 three seconds stored and first real launch cooldown")
		fx.step()
		check(not fx.lances and fx.ready(52),"52 shared wait runs out at 0.6 s")
		equip([52],elite)
		s.gun = R
		# Their centres are 94 px apart. Both hulls fit inside the same beam,
		# but aiming directly at either centre catches only that ship.
		a.p = Vector2(500,-38)
		b.p = Vector2(500,-132)
		fx.lances = 1
		fx.lance_damage = 10
		fx.fire_lance()
		check(a.hp==2990 and b.hp==2990 and not fx.lances,"52 finds a penetrating angle between staggered hulls")
		jump(12)
		var fresh := d.make("S",Vector2(-310,320),500)
		fx.lances = 1
		fx.fire_lance()
		check(fresh.hp==490,"52 covers an untouched ship on the next discharge")
		equip([52],elite)
		p.layers[P.TIME]=0
		check(fx.lance_radius()==6.0,"52 base diameter")
		for layers in range(0,241,60):
			p.layers[P.TIME]=layers
			check(fx.lance_radius()*2==12+9*(layers/60),"52 gains nine pixels per sixty layers")
		p.layers[P.TIME]=400
		check(fx.lance_radius()==24.0,"52 maximum radius")
		var outside := d.make("S",Vector2(520,69),500)
		b.p = Vector2(650,67)
		fx.beam(Z,R*950,10,"c2acef",false,null,fx.lance_radius(),52)
		check(a.hp==2990 and b.hp==2990 and outside.hp==500,"52 pierces through both hulls but not the halo")
		equip([52],elite)
		fx.pulse_age=599
		fx.pulse(false)
		fx.fire_lance()
		for i in 4: fx.advance_frozen_lances()
		check(fx.lances==8 and fx.lance_fired==1,"52 nine stored beams use the ordinary clock")
		jump(11)
		fx.fire_lance()
		check(fx.lance_fired==1,"52 ordinary volley holds for eleven ticks")
		jump(1)
		fx.fire_lance()
		check(fx.lance_fired==2,"52 ordinary volley fires every twelve ticks")
		equip([52],elite)
		fx.pulse_age=600
		fx.pulse(false)
		fx.fire_lance()
		for i in 35: fx.advance_frozen_lances()
		check(fx.lance_fired==9 and fx.lances==1,"52 ten-beam burst keeps four-tick intervals")
		fx.advance_frozen_lances()
		check(fx.lance_fired==10 and fx.lances==0 and fx.now==1 and fx.rays.back().radius==fx.lance_radius(),"52 final beam uses the same core without advancing flight time")
		equip([55,43,71],elite)
		p.layers[P.ETCH] = 80
		p.compile_stats()
		var cap := 16 if elite else 14
		check(p.etch_limit()==cap,"55 raises the local cap once")
		for i in 20: a.etch.apply(R,p.etch_limit())
		check(a.etch.stacks==cap,"55 no spill above the new cap")
		var mark_scale := 1.0+(0.03 if elite else 0.015)*cap
		var expected := roundi(p.tick_damage()*cap*mark_scale)
		for step in 600:
			var tick := a.etch.advance(p)
			check(roundi(tick)==(expected if (step+1)%30==0 else 0),"55 stable tick cadence and amplification")
		check(a.etch.stacks==0,"55 final tick lands before expiry")
		var burst := roundi(p.tick_damage()*(16 if elite else 8)*p.mark_multiplier(1))
		fx.wake_hit(a,0)
		a.etch.apply()
		a.guard = 1
		fx.wake_hit(a,1)
		check(a.hp==3000,"71 ignores unmarked and guarded targets")
		a.guard = 0
		fx.wake_hit(a,1)
		check(a.hp==3000-burst and a.etch.stacks==1,"71 settles current marks without consuming them")
		fx.wake_hit(a,1)
		b.etch.apply()
		fx.wake_hit(b,1)
		check(a.hp==3000-burst and b.hp==3000-burst,"71 hits two ships in one frame, never the same ship twice")
		jump(299)
		a.etch = P.Etching.new()
		a.etch.apply()
		fx.wake_hit(a,1)
		check(a.hp==3000-burst,"71 replacing marks cannot bypass the five-second cooldown")
		jump(1)
		fx.wake_hit(a,1)
		check(a.hp==3000-2*burst,"71 can trigger again on frame 300 even after intervening hits")
		jump(12)
		fx.wake_hit(b,1)
		fx.wake_hit(a,1)
		check(a.hp==3000-2*burst and b.hp==3000-2*burst,"71 later cooldowns remain independent")
		equip([90],elite)
		b.p = R*805
		hit(a)
		jump(30)
		jump(30)
		jump(12)
		hit(b)
		jump(18)
		for i in 3: jump(30)
		var per := 9 if elite else 6
		check(not fx.etch.tremors and a.hp==3000-2*per and b.hp==3000-4*per and not fx.ready(90),"90 six unmarked pulses retain age when migrating")
		equip([93,44,97,35],elite)
		fx.wake_hit(a,0)
		check(fx.exhaust.charges.size()==1,"97 baseline without layers")
		b.p = a.p+R*125
		jump(36)
		fx.step()
		check(a.hp==b.hp and a.hp==3000-roundi(p.trail*(8 if elite else 4)),"97 pays the same amount per target")
		equip([93,44,97,35],elite)
		p.layers[P.FLAME] = 60
		p.compile_stats()
		fx.wake_hit(a,0)
		a.p = U*440
		jump(35)
		fx.step()
		check(a.hp==3000 and fx.exhaust.charges[0].pos==a.p,"97 follows a moving target")
		jump(1)
		fx.step()
		check(a.hp==3000-roundi(p.trail*(8 if elite else 4)+((1.3 if elite else 0.8)*60)),"97 full value adds current pact and trail damage")
		check(fx.rays.back().radius==165 and fx.rays.back().a==a.p,"97 burst matches collision circle")
		var before := a.hp
		for i in 3:
			fx.block(Z,i,R,true)
			check(fx.exhaust.ember.is_empty()==(i<2),"93 only charges on the third block")
		check(a.hp==before,"93 no damage before release")
		a.p += R*80
		jump(12)
		fx.step()
		check(fx.rays.back().first and fx.rays.back().b.x>0,"93 aims at the current position on release")
		check(fx.rays.back().contacts==[fx.rays.back().b],"93 sparks stop at the first contact")
		check(a.hp<before and b.hp==3000,"93 counts all segments and tracks the closest ship")
		for i in 2: fx.block(Z,i,R,true)
		jump(12)
		fx.block(Z,1,R,true)
		check(floori(run.progress["93:"])==1,"93 cooldown cannot accumulate hidden progress")
		fx.drift(false)
		jump(60)
		check(fx.fire(Z,R,false,false,false,10.0).has("ember"),"35 no charges lost to misses")
		jump(180)
		check(not fx.fire(Z,R,false,false,false,10.0).has("ember"),"35 expires after four seconds")
		fx.wrap(Z)
		check(fx.fire(Z,R,false,false,false,10.0).has("ember"),"35 wrapping opens a new splash window")
		a.p = Z
		b.p = R*250
		var far := d.make("S",R*380,3000)
		var hp_a := a.hp
		var info35: Dictionary = fx.fire(Z,R,false,true,false,10.0)
		fx.hit(a,0,Z,info35)
		var splash := roundi(0.75*p.trail)
		check(hp_a-a.hp==splash and b.hp==3000-splash and far.hp==3000,"35 one splash per nearby hull")
		fx.drift(false)
		fx.wrap(Z)
		fx.hit(a,0,Z,info35)
		check(hp_a-a.hp==splash,"35 refreshes share the same cooldown")
		equip([30,51,89,6],elite)
		p.layers[P.FOLD] = 100
		p.compile_stats()
		check(is_equal_approx(p.attached,p.shield*0.1+30.0),"30 no passive Fold multiplier")
		d.shield = 0
		check(fx.fire(Z,R,false,false,false,10).has("moon"),"51 preserves the bonus at zero shield")
		d.shield = 20
		var info: Dictionary = fx.fire(Z,R,false,true,false,10.0)
		check(is_equal_approx(info.moon,p.attached*(0.70 if elite else 0.45)),"51 multiplies the attachment only")
		hit(a)
		check(b.hp==3000-roundi((p.base+p.attached)*(2.8 if elite else 1.4)),"89 reflects shield damage")
		var before_move := p.attached
		run.exchange(0,4)
		check(p.attached==before_move and not run.where(30,0),"30 does not modify Fold outside weapon slots")

func joint_defense() -> void:
	equip([1,32,45,65,126])
	run.cooperative = true
	p.pieces[P.SHARE] = 2
	p.grant(P.SHARE,25,true)
	check(p.active(P.SHARE) and p.gift_layers()==2,"joint defense test includes shared bonuses")
	check(fx.growth.earn(1),"normal flight grants layers before joint defense")
	fx.ignite()
	flight.dodge(false)
	var totals := p.layers.duplicate()
	var uses := run.uses.duplicate()
	var gains := run.gains.duplicate()
	var count_before: int = fx.growth.seals.size()
	var shared := run.shared.duplicate()
	p.lock_layers = true
	check(not fx.growth.enabled(1) and fx.growth.opportunities().is_empty(),"no autopilot growth goals on defense")
	check(not fx.growth.earn(1) and not run.tick(1,1),"defender cannot trigger a stacking module")
	run.award(65)
	run._obtain(16,false)
	p.grant(P.SHARE,100,true)
	jump(60)
	fx.growth.step()
	check(p.layers==totals and run.uses==uses and run.gains==gains and run.shared==shared,"direct, delayed and shared gains freeze without spending triggers")
	check(fx.growth.seals.size()<=count_before and not run.progress.has("1:"),"no joint defense receipt or counter progress")
	check(run.tick(126,5,5),"ordinary combat counters still work in defense")
	p.lock_layers = false
	check(fx.growth.earn(1) and run.uses[1]==int(uses[1])+1,"normal flight can earn again")

func growth_windows() -> void:
	equip([24,1,32,45,30,6,84])
	fx.ignite()
	flight.dodge(false)
	flight.dodge(true)
	check(run.uses.get(32)==1 and not run.uses.has(45),"32 counts once per shielded ignition, no reuse before first flight")
	hit(a)
	hit(a)
	fx.miss()
	hit(a)
	check(not run.uses.has(24),"24 resets after a miss")
	hit(b)
	hit(a)
	hit(a)
	check(not run.uses.has(24),"24 cannot alternate hulls")
	hit(a)
	check(run.uses.get(24)==1,"24 pays on the third consecutive hit")
	run.enter()
	run.leave()
	check(run.gains.get(45)==8,"45 recognizes both shield slots on the next departure")
	equip([46,1,19,15])
	for i in 2: fx.hit(a,0,a.p,fx.fire(Z,R,false,true,true,10,true))
	fx.miss()
	var shot: Dictionary = fx.fire(Z,R,false,true,true,10,true)
	fx.hit(a,0,a.p,shot)
	check(not run.uses.has(46),"46 needs three consecutive hot hits")
	for i in 5: fx.hit(b,0,b.p,fx.fire(Z,R,false,true,true,10,true))
	check(run.uses.get(46)==1 and p.layers[P.VOLLEY]==4,"46 only pays one streak before cooling")
	s.energy = p.heat*0.4
	s.cooled = 2
	fx.growth.thermometer(false)
	for i in 3: fx.hit(a,0,a.p,fx.fire(Z,R,false,true,true,10,true))
	check(run.uses.get(46)==2 and p.layers[P.VOLLEY]==8,"46 refreshes after natural cooling")
	equip([43,65,34])
	for i in 12: d.hit_unit(a,a.p,R,false,1,P.Source.MAIN)
	a.etch.stacks = 5
	for i in 5: d.hit_unit(a,a.p,R,false,1,P.Source.MAIN)
	check(run.uses.get(43)==2,"43 awards at six and ten, once per hull and threshold")
	d.disrupt(b,95)
	check(not run.uses.has(65),"65 ignores an unmarked interruption")
	d.disrupt(a,95)
	check(run.uses.get(65)==1,"65 pays on interruption before the marked hull dies")
	d.disrupt(a,95)
	d.kill(a)
	check(run.uses.get(65)==1,"65 interrupted ship and its death share credit")

func entry_lance() -> void:
	equip([126,106])
	var cruiser := d.deploy("B",R*220,0)
	cruiser.face = -R
	d.intro = 2
	for i in 4: fx.fire(Z,R,false,true,false,10)
	lab.advance(Z,R,true,Z)
	check(d.intro==1 and not lab.details[0].has("guide") and lab.bullets.size()==1,
		"pre-fire still launches without automatic steering")
	check(fx.rays.is_empty() and is_zero_approx(run.progress["126:"]),
		"the early fifth shot spends its beam without marking a contact")
	check(cruiser.hp==cruiser.cap and cruiser.load==0 and a.hp==3000 and b.hp==3000,
		"entry protects the shield and every hull in the beam")
	lab.advance(Z,R,false,Z)
	for i in 4: fx.fire(Z,R,false,true,false,10)
	check(d.intro==0 and cruiser.load==0 and a.hp==3000 and b.hp==3000,"no deferred beam on entry")
	fx.fire(Z,R,false,true,false,10)
	check(cruiser.load==1 and a.hp==2994 and b.hp==2994 and fx.rays.back().contacts.size()==3,
		"the next fifth shot penetrates immediately on the first vulnerable tick")

func entry_shield() -> void:
	for stamped: bool in [true,false]:
		for dir: Vector2 in [R,-R]:
			equip([])
			if not stamped:
				lab.campaign = null
				lab.flow.launch(run.voyage)
				lab.waiting = false
				d = lab.sector
			var cruiser := d.deploy("B",Vector2(0,300),0)
			var muzzle := cruiser.p-dir*95
			d.intro = 5
			var info: Dictionary = fx.fire(muzzle,dir,false,false,false,10) if stamped else {}
			lab.emit_shot(muzzle,dir*1500,Lab.Round.BASIC,10,info)
			for frame in 4: lab.advance(Z,R,false,Z,false)
			var point := cruiser.p+dir*5
			check(cruiser.hp==cruiser.cap and lab.bullets[0].is_equal_approx(point),
				"pre-fired round passes the center without hitting during entry")
			lab.advance(Z,R,false,Z,false)
			check(cruiser.load==int(dir==R) and cruiser.cap-cruiser.hp==(1 if dir==R else 10)
				and d.impacts[0].point.is_equal_approx(point),"shield uses entry side and keeps impact "+str(dir))

func boss_transition() -> void:
	for stage: int in Run.Voyage.BOSS:
		var run := Run.new()
		run.enter()
		run.wave = stage
		run.voyage = Run.Voyage.new(stage,run.fleet_rng)
		lab.campaign = run
		run.leave()
		lab.flow.launch(run.voyage)
		var sector := lab.sector
		sector.intro = 0
		for unit in sector.units: sector.kill(unit)
		sector.shield = 10
		sector.armor = 20
		lab.ship.fuel = 25
		sector.resolve(lab.ship,lab.ship.pos)
		check(sector.boss!=null and sector.shield==10 and sector.armor==20 and lab.ship.fuel==25,"no free boss supplies at wave %d"%stage)

func event_rewards() -> void:
	equip([5,78])
	s.perfect_turn = true
	s.fuel = p.fuel*0.49
	fx.drift(false)
	check(run.uses.get(5)==1 and not run.uses.has(78),"one turn, different fuel requirements")
	s.fuel = p.fuel*0.5
	fx.drift(false)
	check(run.uses.get(5)==2 and run.uses.get(78)==1,"both listeners receive the same turn")
	equip([1,30,15])
	for i in 5:
		fx.growth.record(Run.Catalog.Event.DIRECT_HIT)
		fx.growth.record(Run.Catalog.Event.SHIELDED_HIT)
	check(run.uses.get(30)==1 and not run.uses.has(1) and not run.uses.has(15),"independent hit counters never synthesize a shot")
	fx.growth.record(Run.Catalog.Event.DIRECT_HIT)
	check(run.uses.get(1)==1 and run.uses.get(30)==1,"sixth direct hit pays only its own listener")

func visible_receipts() -> void:
	const Bank := Lab.ModuleFX.Bank
	const M := Lab.ModuleFX.DisplayState
	equip([74])
	fx.accent("wing_pair")
	var start := lab.tick
	for j in range(1,Bank.spacing("wing_pair")):
		jump(1)
		fx.accent("wing_pair")
		check(fx.sound_ticks.wing_pair==start,"an intermediate shot cannot overwrite the audible pair")
	jump(1)
	fx.accent("wing_pair")
	check(fx.sound_ticks.wing_pair==lab.tick,"the next audible pair has a new stamp")
	equip([169],true)
	d.shield = p.shield
	fx.terminal.paid(6)
	check(not fx.sound_ticks.has("valve_lift") and fx.rays.is_empty(),"a full shield cannot produce a false refund")
	equip([169],true)
	d.shield = p.shield-1.5
	fx.terminal.paid(5.9)
	check(fx.rays.is_empty(),"fractional shield spend does not open the valve early")
	fx.terminal.paid(.1)
	check(fx.rays.back().kind==169 and is_equal_approx(fx.rays.back().radius,1.5)
			and fx.sound_ticks.has("valve_lift"),"valve shows only the recovered amount")
	equip([114])
	d.ram_ok = true
	d.style.perfect = true
	s.fuel = p.fuel
	flight.impact(a,25)
	check(fx.rays.is_empty(),"no gear return with a full tank")
	equip([115],true)
	d.shield = p.shield*.5
	flight.flip()
	check(not M.sample(fx)[M.SAND] and not fx.sound_ticks.has("glass_flip"),"half a shield does not flip the glass")
	d.shield -= 1
	flight.flip()
	var m := M.sample(fx)
	check(m[M.SAND]==9 and m[M.SAND_LEFT]==140 and m[M.SAND_GRADE]==2,"the whole seven-second window is visible")
	jump(420)
	check(not M.sample(fx)[M.SAND],"unused grains expire")
	equip([119])
	d.pulse = 80
	d.shield = 0
	d.armor = 1
	flight.defer_damage(12)
	jump(240)
	check(d.armor==1 and not fx.sound_ticks.has("receipt_due"),"no debit sound at the nonlethal floor")
	equip([166],true)
	p.pieces[P.ETCH] = P.FIRST[P.ETCH]
	for j in p.etch_limit()-1: a.etch.apply(U,p.etch_limit())
	fx.terminal.begin_etch(a,R)
	check(fx.rays.size()==1 and fx.rays.back().slots==1 and fx.rays.back().axis==R,"the last open cut takes only one tooth")
	fx.terminal.begin_etch(a,U)
	check(fx.rays.size()==1,"a full engraving cannot grow a cosmetic cut")
	equip([106],true)
	a.p = R*400
	hit(a)
	check(fx.rays.is_empty(),"near shots have no long-range glint")
	a.p = R*600
	hit(a)
	check(fx.rays.back().kind==106 and is_equal_approx(fx.rays.back().radius,.5),"distance optics read the damage curve")
	equip([147])
	for j in 4: fx.terminal.seek(a,Z,R,50,147)
	check(fx.terminal.seekers.size()==4 and fx.sound_ticks.size()==1,"four seekers share one launch cue")
	a.hp = 0
	fx.terminal.step()
	check(fx.terminal.seekers.is_empty() and fx.rays.is_empty(),"no fake hit when the seeker loses its target")
	for n: int in [146,164]:
		equip([n],true)
		a.entry_delay = 0
		b.entry_delay = 0
		a.guard = 0
		b.guard = 0
		var radius := 8 if n==146 else 6
		var tag := P.AIM if n==146 else P.COOL
		p.pieces[tag] = P.FIRST[tag]
		p.layers[tag] = 240
		check(not fx.beam(Z,Z,7,"ffffff",false,null,radius,n) and fx.rays.is_empty(),"zero-length beam skips sound and light")
		fx.beam(Z,U*700,7,"ffffff",false,null,radius,n)
		check(fx.rays.back().contacts.is_empty(),"a miss keeps its path without a contact flash")
		a.hp = 1
		fx.beam(Z,R*760,7,"ffffff",false,null,radius,n)
		var ray: Dictionary = fx.rays.back()
		p.layers[tag] = 0
		check(ray.radius==radius and ray.layers==120 and ray.petals==2,"a beam keeps its original width and growth")
		check(ray.contacts.size()==2 and is_equal_approx(ray.contacts[0].x,400-a.radius-radius),
				"lethal entry point and second hull are both retained")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	event_rewards()
	boss_transition()
	entry_lance()
	entry_shield()
	limited_ash()
	colony_contacts()
	joint_defense()
	growth_windows()
	slot_effects()
	finishers()
	thermal()
	graze()
	aim_and_etch()
	timing()
	hull_modules()
	comet_lock()
	motion()
	top_tier()
	specialist()
	low_shield()
	port()
	visible_receipts()
	lab.queue_free()
	await get_tree().process_frame
	print("Trigger checks: ",count," failures: ",failures)
	get_tree().quit(failures)
