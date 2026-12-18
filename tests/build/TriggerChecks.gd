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

func equip(cards: Array, elite := false) -> void:
	run = Run.new()
	run.wave = 3
	run.voyage = Run.Voyage.new(3,run.fleet_rng)
	run.voyage.groups = PackedStringArray(["SS"])
	run.voyage.total = run.voyage.strength("SS")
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
	flight.fire(info)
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
	check(not s.locked and not run.uses.has(31) and fx.heat.anneal_end<0,"92 releases a locked gun without restoring annealing")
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
	fx.fire(Z,R,false,true,false,10.0)
	check(fx.heat.beam_count==1 and a.hp<3000 and b.hp<3000,"101 first sweep without any primary hit")
	var hp := a.hp
	hit(a)
	check(a.hp==hp,"101 no repeat")
	s.locked = true
	s.energy = 0
	s.quiet = 10
	fx.recovery()
	fx.wrap(Z)
	check(s.quiet==10 and p.layers[P.COOL]==3 and s.locked,"113 counts a hot crossing without changing a lock")
	s.locked = false
	s.energy = p.heat
	fx.recovery()
	fx.fire(Z,R,false,true,false,10)
	hit(a)
	check(not p.layers[P.ETCH] and a.hp<hp,"107 after lock")
	s.spent = P.HEAT_DRAIN/60.0
	hp = a.hp
	hit(a)
	check(a.hp==hp,"107 no extra paid-shot trigger")
	s.locked = true
	for i in 60: jump(1)
	check(fx.heat.hammer_left==210,"107 freezes during lock")
	s.locked = false
	for i in 210: jump(1)
	hit(a)
	check(a.hp==hp and not p.layers[P.ETCH],"107 ends after actual usable time")
	for elite: bool in [false,true]:
		equip([1,0,113,0,0,0,92],elite)
		fx.ignite()
		check(s.energy==p.heat and not s.locked,"92 ignition never adds heat")
		s.energy = 0
		s.locked = true
		fx.recovery()
		check(is_equal_approx(s.heat,p.heat*(0.75 if elite else 0.80)) and not s.locked,"92 vent preserves the hot window")
		var before := s.energy/p.heat
		fx.wrap(Z)
		check(is_equal_approx(s.energy/p.heat,before) and p.layers[P.COOL]==(5 if elite else 3),"113 awards without losing overdrive")
		s.energy = 0
		s.locked = true
		fx.recovery()
		check(s.locked and s.energy==0,"92 cooldown")
		jump(300)
		fx.recovery()
		check(s.locked,"waiting at the same peak cannot retrigger 92")
		s.energy = p.heat
		s.locked = false
		fx.recovery()
		s.energy = 0
		fx.recovery()
		check(s.energy>0,"fresh peak can vent again")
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
		equip([88,27,52,38,33,64,56,103],elite)
		d.charge = 100
		d._timers(s,true)
		fx.pulse(true)
		check(d.pulse==p.duration-120 and d.bridge_ticks==p.extension_ticks-120,"88 takes tail from bridge before base time")
		var pressure: Dictionary = fx.fire(Z,R,true,true,false,100)
		check(is_equal_approx(pressure.pressure,110 if elite else 80) and not pressure.has("dial"),"88 pressure adds direct raw damage only")
		fx.pulse_age = 241
		check(not fx.fire(Z,R,true,true,false,100).has("pressure"),"88 pressure limited to four seconds")
		var expected := (d.pulse-1)*100.0/p.duration
		d._timers(s,true)
		fx.pulse(false)
		check(not d.pulse and is_equal_approx(expected,d.charge),"88 refunds only remaining uncropped time")
		d.charge = 50.0
		d._timers(s,true)
		fx.pulse(false)
		check(d.bridge_ticks==p.extension_ticks>>1 and not s.bridge_discount,"56 half starts with full-priced base time")
		d.pulse = d.bridge_ticks+1
		d._timers(s,false)
		fx.pulse(false)
		check(s.bridge_discount and is_equal_approx(s.fuel_cost(),maxf(0.55,0.7*p.cost)),"56 enables real bridge consumption")
		d.pulse = 1
		d._timers(s,false)
		fx.pulse(false)
		check(d.sustaining_time and not s.bridge_discount,"56 no discount for shield buyback")
	equip([107,1,19,46,68,72])
	s.energy = 0
	fx.recovery()
	check(p.advanced(P.HEAT) and not s.locked and fx.heat.primed,"107 primes at full heat without lock")
	jump(60)
	fx.fire(Z,R,false,true,true,10)
	hit(a)
	check(a.hp<3000 and not fx.heat.primed,"107 fires on the next paid shot")
	s.energy = 0
	fx.recovery()
	check(not fx.heat.primed,"107 cannot loop at full heat")
	s.energy = p.heat*0.49
	fx.recovery()
	check(not run.gains.has(68),"68 requires a full cooling stroke")
	s.energy = p.heat*0.50
	fx.recovery()
	fx.recovery()
	check(run.gains.get(68,0)==8,"68 pays once exactly at half heat")
	check(not fx.heat.hammer_armed,"107 no second window in reserve")
	for i in 210: jump(1)
	s.energy = p.heat*0.3
	fx.recovery()
	s.energy = 0
	fx.recovery()
	check(fx.heat.primed,"107 cool down, then prime again")

func graze() -> void:
	equip([0,0,117,20,102,112])
	s.vel = R*440
	s.fuel = 38
	d.spawn(d.Kind.ROW,Vector2(-5,83),R*600,9,12,40)
	d.resolve(s,Z)
	var round_: Sector.Threat = d.active.front()
	check(d.style.grazes==1 and round_.grazed and s.fuel==41 and d.charge==2,"real graze rewards")
	check(not p.layers[P.RAM] and p.layers[P.FUEL]==4 and not p.layers[P.REPAIR] and not p.layers[P.WAVE] and fx.outer==5,"102 shield only, 117 feeds its partner")
	round_.pos = Vector2(-5,83)
	jump(30)
	d.resolve(s,Z)
	check(d.style.grazes==1,"one credit per projectile")
	flight.dodge(true)
	check(flight.cooldown[102]==121,"102 shared parry cooldown")
	round_.remaining = 0
	d.resolve(s,Z)
	var reused := d.spawn(d.Kind.ROW,Vector2(-5,83),R*600,9,12,40)
	check(reused==round_ and not reused.grazed,"threat pool resets")
	s.vel = R*180
	d.resolve(s,Z)
	check(d.style.grazes==1,"no slow pass")
	jump(90)
	flight.dodge(true)
	check(flight.cooldown[102]==241 and run.uses[117]==1,"parry independent after cd")
	p.immune = 0 # isolate shield break from the WAVE immunity roll
	d.hurt(100,d.Kind.DIRECT,U)
	check(d.shield<=0 and flight.bubbles.size()==3,"112 scattered on break")
	s.pos = flight.bubbles[0].pos
	fx.step()
	check(d.shield==11 and not p.layers[P.FOLD] and flight.bubbles.size()==2,"112 pickup")
	jump(300)
	fx.step()
	check(flight.bubbles.is_empty(),"112 expiry")
	equip([5,78,105,117])
	s.fuel = 21
	s.vel = R*510
	s.pos = R*(d.half_size.x+3)
	lab._wrap_player(true)
	check(flight.bubbles.size()==1 and s.pos.distance_to(flight.bubbles[0].pos)>300,"105 on actual wrap")
	s.pos = flight.bubbles[0].pos
	fx.step()
	check(s.fuel==45 and p.layers[P.FLAME]==4 and p.layers[P.FUEL]==4 and p.layers[P.ASH]==4,"105 pickup, 117 on wrap")
	flight.log_action("wrap")
	for name_: String in ["graze","drift","ram","block"]: flight.log_action(name_)
	check(run.uses[117]==4 and p.layers[P.FLAME]==16 and p.layers[P.ASH]==16 and p.layers[P.FUEL]==16 and not p.layers[P.RAM],"117 five distinct actions capped at four, partner is 105")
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
	check(not p.layers[P.AIM] and not p.layers[P.ETCH] and d.shield==20,"long shot and switch no stack riders")
	check(not b.etch.stacks and a.hp<3000 and b.hp<3000,"104 hits both ships")
	for i in 10: b.etch.apply()
	var hp := b.hp
	hit(b)
	check(b.hp==hp and b.etch.stacks==10 and fx.etch.subject==b,"116 preserves ten marks while firing")
	s.gun = R
	fx.etch.trigger(true,true)
	for i in 17: fx.etch.trigger(false,false)
	check(b.etch.stacks==10,"116 keeps marks on a short release")
	fx.etch.trigger(true,true)
	s.gun = U
	for i in 18: fx.etch.trigger(false,false)
	check(b.etch.stacks==10,"116 requires live aim")
	s.gun = R
	fx.etch.trigger(true,true)
	lab.set_halt(true)
	lab.set_halt(false)
	for i in 18: fx.etch.trigger(false,false)
	check(b.etch.stacks==10 and fx.etch.beats==0,"116 pause cannot act as release")
	fx.etch.trigger(true,true)
	for i in 18:
		jump(1)
		fx.etch.trigger(false,false)
	check(b.hp<hp and b.etch.stacks==4 and a.etch.stacks==2 and not flight.eligible(116),"116 converts six, spreads two")
	for i in 3: jump(30)
	check(b.hp==hp-4*roundi(p.tick_damage()*12) and not fx.etch.beats and b.etch.stacks==4,"116 four strikes from six spent marks only")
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
	check(a.hp==3000 and b.hp==3000 and not b.etch.stacks,"104 switch deadline")
	hit(a)
	check(a.hp<3000 and a.etch.stacks==0 and not p.layers[P.ETCH],"104 no hidden grants")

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
	jump(420)
	check(flight.motion_scale(orb)==1.0,"109 field expires")
	d.protected_ticks = 0
	d.hurt(16,d.Kind.ROW,R)
	jump(239)
	check(flight.owed==16 and d.shield==initial-2,"119 before deadline")
	jump(1)
	check(flight.owed==0 and d.shield==initial-18,"119 expiry paid")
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
	check(s.fuel==28 and not fx.ready(63),"63 initial guard only refunds next ignition")
	equip([20,63,91])
	p.layers[P.RAM] = 0
	s.fuel = 10
	d.ram_ok = true
	fx.hurt(30,30,a,true,R)
	fx.hurt(30,30,b,true,R)
	fx.hurt(30,30,a,true,R)
	check(s.fuel==14 and not fx.ready(91),"63 once per different hull and 91 spends one cooldown")
	check(is_equal_approx(p.ram(40,2)-2*p.ram_base(40),0.25*p.shield),"63 low-stack floor ignores impact multipliers")
	for gap: float in [-1,30,61]:
		equip([91])
		fx.ignite()
		var origin := a.p+U*(a.radius+58+gap)
		s.pos = origin+R*15
		fx.hull.tangent(origin-R*14)
		check(fx.ready(91)==(gap!=30),"91 checks actual closest tangent, rejecting contact and distant travel")
	equip([108])
	b.p += U*540
	fx.hurt(20,18,a,true,R)
	s.pos = U*320
	fx.step()
	s.pos = U*71
	fx.step()
	check(a.hp==2945 and fx.hull.anchor_until<0,"108 solitary return closes one tether")
	equip([110])
	var pod := d.make("pod",U*300,10,a)
	d.kill(pod,true)
	check(not fx.hull.patch and flight.eligible(110),"110 secondary destroys no patch")
	var piece := d.make("pod",U*330,10,b)
	d.kill(piece)
	d.shield = 0
	d.hurt(12,d.Kind.ROW,R)
	check(not fx.hull.patch and d.armor==p.armor-5,"110 stored repair consumed after a surviving wound")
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
	equip([114,20,63])
	d.style.perfect = true
	d.ram_ok = true
	for step: int in [36,37]:
		d.charge = 0
		flight.impact(b,25)
		d.style.redirect_press = lab.tick+step
		jump(step)
		flight.redirect()
		check(d.charge==(6 if step>36 else 0),"114 late bonus compares the press to the unextended window")
		jump(90)

func comet_lock() -> void:
	equip([111])
	s.perfect_turn = true
	s.vel = R*500
	fx.drift(false)
	check(flight.eligible(111),"111 empty arc preserves cooldown")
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
	check(b.hp==second-60 and a.hp==first,"87 a later direct target survives a miss")
	equip([1,0,87,104])
	s.pos = a.p
	fx.drift(false)
	s.pos += U*180
	fx.step()
	s.pos = a.p
	fx.step()
	check(a.hp==2970,"87 locked mode fallback detonates at origin for half")
	equip([105])
	s.fuel = p.fuel
	flight.pickup(Z,R,0,105,240)
	fx.step()
	check(flight.bubbles.size()==1,"105 leaves a full tank alone")
	s.fuel = 0
	s.fuel_debt = 4
	fx.step()
	check(flight.bubbles.is_empty() and s.fuel==20 and not s.fuel_debt,"105 pays debt before filling")

func motion() -> void:
	equip([0,0,108,114])
	s.pos = R*700
	d.ram_ok = true
	d.style.perfect = true
	fx.hurt(30,30,b,true,R)
	check(d.style.redirect==46 and fx.hull.anchor_until==91,"108/114 impact")
	s.pos = Z
	fx.step()
	check(a.hp<3000 and b.hp==3000 and not p.layers[P.FLAME],"108 tether cuts new target")
	var hp := a.hp
	fx.step()
	check(a.hp==hp,"108 single cut")
	fx.wrap(Z)
	check(fx.hull.anchor_until<0,"108 no across-screen cut")
	s.fuel = 40
	flight.redirect()
	flight.redirect()
	check(s.fuel==50 and flight.rebound_until==-1 and not p.layers[P.TIME],"114 one refund")
	flight.impact(b,30)
	check(d.style.redirect==lab.tick+45,"114 window stays open during refund cooldown")
	flight.redirect()
	check(s.fuel==50,"114 cannot refund each impact")
	jump(90)
	flight.impact(b,30)
	flight.redirect()
	check(s.fuel==60,"114 refund recovers")
	equip([120,0,111,5])
	s.vel = R*490
	s.perfect_turn = true
	s.drift_ready = true
	s.drift_count = 1
	var front := d.spawn(d.Kind.ROW,R*200,U*30,8,10,10)
	var back := d.spawn(d.Kind.ROW,-R*200,U*30,8,10,10)
	var pierce := d.spawn(d.Kind.DIRECT,R*160,U*50,35,10,10,true)
	fx.drift(false)
	check(front.remaining==0 and back.remaining>0 and pierce.remaining>0 and not p.layers[P.TIME],"111 forward arc only")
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
	r.slots[8] = r.card(13,true)
	r.slots[6] = r.card(118,true)
	r.slots[0] = r.card(12)
	r.slots[1] = r.card(30)
	r.slots[2] = r.card(6)
	r.p.funds = 8
	r.rebuild()
	r.leave()
	check(r.p.funds==0 and r.saved==2 and r.saved_bonus==2 and r.p.layers[P.FOLD]==23 and r.p.active(P.SHARE) and not r.p.layers[P.REPAIR],"118 bank first, max two plus one active cargo research bonus")
	# Clear two actual formations on every wave with an advanced major,
	# several live minors and Share. No stacker means no layers of any kind.
	r = Run.new()
	for j in 8: r.slots[j] = r.card([88,95,27,109,115,73,52,99][j])
	lab.campaign = r
	var blank := r.p.layers.duplicate()
	for i in range(1,16):
		r.enter()
		r.voyage.groups = PackedStringArray(["SS","ST"])
		r.voyage.total = r.voyage.strength("SS")+r.voyage.strength("ST")
		r.leave()
		lab.flow.launch(lab.campaign.voyage)
		check(r.p.advanced(P.TIME) and r.p.active(P.SHARE) and r.p.layers==blank,"no departure stipend")
		d = lab.sector
		for batch in 2:
			d.intro = 0
			for u in d.units: d.kill(u)
			d.resolve(lab.ship,lab.ship.pos)
			check(r.p.layers==blank and r.gains.is_empty(),"no formation stipend")
		check(d.finished and d.armor>0,"cleared without growth %d"%i)
		r.reset_battle()
		check(r.p.layers==blank,"no retry stipend")
	r = Run.new()
	r.slots[0] = r.card(103)
	r.slots[1] = r.card(103,true)
	r.slots[8] = r.card(118,true)
	r.rebuild()
	check(r.p.armor==100 and r.owners[103]==1 and r.p.pieces[P.TIME]==1 and not r.has(118),"one elite effect per model, no cargo")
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
		check(lab.bullets.size()==24 and lab.details.size()==24 and not guns.stars,"74 three wings emit twelve pairs")
		check(lab.rounds[0]==lab.Round.STAR and is_equal_approx(lab.shot_values[0],value) and lab.speeds[0].x>0 and lab.speeds[5].y<0,"74 turns only new stars")
		a.cd = 600
		b.cd = 600
		for i in 32: lab.advance(Z,R,false,Z)
		check(d.charge==0 and lab.hits==0 and not guns.stars,"74 no recursion or meter")
		equip([75],elite)
		fx.hurt(50,45,a,true,R)
		check(flight.ring_until<0,"75 shield loss prevents ring")
		fx.hurt(50,50,a,true,R)
		var cold := d.spawn(d.Kind.ROW,R*108,Z,8,10,80)
		var heavy := d.spawn(d.Kind.DIRECT,R*94,-R*600,32,10,80,true)
		var near := d.spawn(d.Kind.ROW,R*132,-R*510,9,10,80)
		var next := d.spawn(d.Kind.ROW,R*148,-R*410,9,10,80)
		fx.step()
		check(cold.remaining and heavy.remaining and not near.remaining and next.remaining,"75 reflects only the first moving ordinary round")
		check(b.hp==3000 and a.hp==3000-roundi(p.base*3*(1.45 if elite else 1.0)),"75 first target and damage floor")
		fx.step()
		check(next.remaining and flight.petals==3,"75 same tick can reflect only one")
		fx.hurt(50,50,a,true,R)
		jump(26)
		fx.step()
		check(next.remaining and flight.petals==3,"75 ring cannot refresh before cooldown")
		jump(1)
		fx.step()
		for i in 3:
			jump(27)
			var late := d.spawn(d.Kind.ROW,R*141,-R*410,9,10,80)
			fx.step()
			check((late.remaining==0)==(i<2),"75 up to four reversals")
		equip([76],elite)
		d.shield = 36
		s.fuel = 54
		d.pulse = 180
		fx.pulse(false)
		d.shield = 20
		s.fuel = 13
		d.armor = 1
		for i in 26: hit(a)
		check(not flight.reserve,"76 ignores ordinary rounds already in flight")
		var launched: Dictionary = fx.fire(Z,R,true,true,false,10)
		for i in 32: fx.count_hit(launched)
		check(not flight.reserve and flight.pressure_end==lab.tick+60,"76 simultaneous shots start only one clock")
		for i in 2:
			jump(90)
			fx.count_hit(launched)
		jump(60)
		check(flight.reserve==180,"76 three separate hits earn exactly three seconds")
		d.pulse = 0
		fx.pulse(false)
		check(d.shield==(41 if elite else 35) and s.fuel==(34 if elite else 28) and d.armor==1,"76 proportional payout without healing armor")
		d.shield = 5
		flight.unspool()
		check(d.shield==5 and not flight.reserve,"76 no duplicate settlement")
		d.pulse = 480
		fx.pulse(true)
		fx.count_hit(launched)
		jump(60)
		check(not flight.reserve,"76 rejects late arrivals from an earlier pulse")
		fx.count_hit(fx.fire(Z,R,true,true,false,10))
		jump(60)
		d.shield = 18
		s.fuel = 50
		d.pulse = 0
		fx.pulse(false)
		check(d.shield==18 and s.fuel==50 and not run.uses.has(76),"76 cooldown prevents repeated refunds")

func specialist() -> void:
	for elite: bool in [false,true]:
		equip([95],elite)
		for i in 5: d.spawn(d.Kind.DIRECT,R*81,U*50,5,10,90)
		var protected_round := d.spawn(d.Kind.DIRECT,U*37,R,5,10,90,true)
		var distant := d.spawn(d.Kind.DIRECT,U*490,R,5,10,90)
		d.pulse = 240
		fx.pulse(true)
		check(not fx.outer and not fx.ready(95),"95 clears without hidden shield")
		check(d.active[0].remaining==0 and protected_round.remaining and distant.remaining,"95 respects range and piercing")
		fx.outer = 0
		fx.pulse_age = 0
		fx.pulse(true)
		check(fx.outer==0,"95 toggle cannot collect the same shots twice")
		for age: int in [30,42]:
			equip([95],elite)
			d.pulse = 240
			fx.pulse(true)
			check(fx.ready(95),"95 no cooldown with an empty field")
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
		check(d.shield==(28 if elite else 22) and a.hp==2910,"100 reverse head hits the outer rim once and catches at 72")
		jump(48)
		var launch: Dictionary = fx.fire(Z,R,false,true,false,45)
		d.shield = 0
		fx.hit(a,0,a.p,launch)
		s.pos = R*180+U*73
		jump(24)
		fx.step()
		check(d.shield==0 and a.hp==2820,"100 survives shield loss in flight but fails to catch at 73")

func low_shield() -> void:
	for elite: bool in [false,true]:
		equip([81,115],elite)
		p.shield = 200
		d.shield = 0
		hit(a)
		fx.miss()
		hit(b)
		check(not flight.resonant,"81 two hits on different ships do not mark")
		hit(a)
		for i in 3: hit(b)
		check(flight.resonant==a and flight.chord_end==301,"81 preserve an existing lock")
		s.vel = R*300
		flight.step()
		check(not d.shield,"81 too far away")
		s.pos = R*(400-220-a.radius)
		s.vel = R*299
		flight.step()
		check(not d.shield,"81 requires speed")
		s.vel = R*300
		d.shield = 200
		flight.step()
		check(d.shield==200 and flight.resonant==a,"81 no consumption at full shield")
		d.shield = 0
		flight.step()
		flight.step()
		check(not flight.resonant and d.shield==(36 if elite else 24),"81 boundary from hull and single recovery")
		jump(269)
		for i in 3: hit(a)
		check(not flight.resonant,"81 cooldown")
		jump(1)
		for i in 3: hit(a)
		d.shield = 191
		flight.step()
		check(d.shield==200 and not flight.resonant,"81 no overheal")
		d.shield = 0
		jump(360)
		for i in 3: hit(a)
		jump(300)
		flight.step()
		check(not d.shield and not flight.resonant,"81 five second expiry")
		for i in 3: hit(a)
		a.hp = 0
		flight.step()
		check(not d.shield and not flight.resonant and not flight.echo_position.is_finite(),"81 withdrawal leaves no bell")
		for i in 2: hit(b)
		d.kill(b)
		flight.step()
		check(flight.echo_position.is_finite(),"81 real kill leaves a small bell")
		s.pos = b.p-R*120
		flight.step()
		check(d.shield>0 and not flight.echo_position.is_finite(),"81 collects the remnant once at range")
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
		check(flight.sand==stock and flight.sand_end==lab.tick+(300 if elite else 240),"115 ignition window")
		var plain: Dictionary = fx.fire(Z,R,false,true,false,45)
		d.pulse = 2
		fx.hit(b,0,b.p,plain)
		check(d.shield==96 and not d.charge and flight.sand==stock,"115 mode change in flight")
		var rapid: Dictionary = fx.fire(Z,R,true,true,false,45)
		fx.count_hit(rapid,true)
		fx.hit(b,0,b.p,rapid)
		check(d.shield==100 and flight.sand==stock-1,"115 parts count, no wastage at cap")
		d.pulse = 0
		fx.hit(b,0,b.p,rapid)
		fx.hit(b,0,b.p,plain)
		check(not d.charge,"115 shared 0.4 second gap")
		for i in stock-1:
			jump(24)
			fx.hit(b,0,b.p,plain)
		check(not flight.sand and d.charge==4*(stock-1),"115 both modes share one counter")
		d.shield = 0
		jump(359-24*(stock-1))
		fx.ignite()
		check(not flight.sand,"115 cooldown not reset by exhaustion")
		jump(1)
		fx.ignite()
		var lifetime := 300 if elite else 240
		jump(lifetime)
		flight.step()
		check(not flight.sand,"115 expires according to quality")
		jump(360-lifetime)
		fx.ignite()
		for i in 3:
			hit(b)
			jump(24)
		check(flight.resonant==b and flight.sand==stock-3,"81 and 115 coexist")
		d.batch_id += 1
		flight.begin()
		check(not flight.resonant and not flight.sand and not flight.eligible(115),"81 and 115 clear on batch change, cooldown preserved")
		d.batch_id -= 1

func limited_ash() -> void:
	var r := Run.new()
	r.set_bans([P.HEAT,P.RAM,P.FOLD,P.ASH,P.VOLLEY,P.PAY,P.REPAIR])
	r.enter()
	# 5 and 105 are Comet modules. 10 has no major, but Fuel is open.
	for i in 4: r.slots[i] = r.card([5,44,105,10][i])
	r.rebuild()
	r.leave()
	lab.campaign = r
	lab.flow.launch(lab.campaign.voyage)
	check(r.p.advanced(P.ASH) and r.p.active(P.FLAME),"retained minor ready for flight")
	var target: Sector.Unit = lab.sector.units[0]
	var cold := r.p.trail
	for i in 8: lab.fx.wake_hit(target,0)
	check(r.p.layers[P.ASH]==2 and r.p.trail>cold and lab.fx.gains.has(P.ASH),"restricted Ash gains and modifies real stats")
	r.exchange(0,8)
	r.exchange(1,9)
	r.exchange(2,10)
	check(not r.p.active(P.ASH) and r.p.layers[P.ASH]==2,"swaps park earned minor layers")
	r.exchange(2,10)
	check(r.p.active(P.ASH) and r.p.layers[P.ASH]==2,"reactivation reuses earned layers")

func slot_effects() -> void:
	equip([35,1,48,30])
	var pod := d.make("pod",a.p+U*88,2000,a)
	fx.drift(false)
	var carried: Dictionary = fx.fire(Z,R,true,true,false,p.base)
	fx.part_hit(pod,0,pod.p,carried)
	check(pod.hp==2000 and a.hp==3000-roundi(0.75*p.trail),"35 splash resolves attached hitboxes on the hull once")
	for i in 11:
		fx.part_hit(pod,0,pod.p,fx.fire(Z,R,true,true,false,p.base))
	check(p.layers[P.HEAT]==2 and p.layers[P.FOLD]==6 and not p.layers[P.TIME],"parts count primary hits, not separate ships")
	for elite: bool in [false,true]:
		var q := 2 if elite else 1
		equip([1,85,23,5,2,0,56,103],elite)
		check(not p.layers[P.RAM] and not p.layers[P.HEAT],"2 requires real ignition")
		d.shield = 0
		d.charge = 0
		fx.ignite()
		check(not p.layers[P.RAM] and d.charge==4*q+4,"23 charges at full engine, 2 needs shield")
		d.shield = 5
		fx.ignite()
		fx.ignite()
		check(p.layers[P.RAM]==(5 if elite else 3) and d.charge==4*q+4,"2 first dash and 23 cooldown")
		check(p.duration==p.BASE_PULSE+(240 if elite else 180),"56 counts the core partner's two minor tags")
		equip([2,85,23,0,56,103],elite)
		d.charge = 0
		fx.ignite()
		check(not p.layers[P.RAM] and d.charge==(6 if elite else 4) and p.duration==p.BASE_PULSE,"23 single engine, 2 and 56 location gates")
		jump(90)
		d.pulse = 30
		fx.ignite()
		check(fx.ready(23),"23 an ignition in the last half second spends no cooldown")
		d.pulse = 0
		fx.ignite()
		check(d.charge==(12 if elite else 8) and not fx.ready(23),"23 pays after closing")
		equip([1,85,41],elite)
		check(fx.drift_rounds()==0,"41 no free projectiles")
		fx.drift(false)
		check(fx.drift_rounds()==q+1,"41 drift projectiles")
		jump(120)
		check(not fx.drift_rounds(),"41 closes after two seconds")
		equip([1,85,41,105],elite)
		fx.drift(false)
		check(not fx.drift_rounds(),"41 solo engine")

func finishers() -> void:
	for elite: bool in [false,true]:
		var reward := 9 if elite else 6
		equip([77,43,34],elite)
		for i in 3: a.etch.apply()
		hit(a)
		hit(a)
		check(not p.layers[P.ETCH],"77 waits for a second marked hull")
		b.etch.apply()
		hit(b)
		check(not p.layers[P.ETCH],"77 does not pay on the first mark")
		b.etch.apply()
		hit(a)
		hit(a)
		hit(b)
		check(p.layers[P.ETCH]==reward,"77 two marks suffice, reversing the same pair shares cooldown")
		jump(180)
		hit(a)
		check(p.layers[P.ETCH]==reward*2,"77 unordered pair can pay again after three seconds")
		a.hp = 0
		hit(b)
		check(p.layers[P.ETCH]==reward*2,"77 cannot reuse a dead hull")
		reward = 9 if elite else 6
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
		check(is_equal_approx(p.sparks(true)*p.spark_ratio(),1.40 if elite else 1.12),"72 at 200 and 40")
		p.layers[P.HEAT] = 999
		p.layers[P.COOL] = 999
		p.compile_stats()
		check(p.sparks(true)==6 and is_equal_approx(p.spark_ratio(),0.36),"72 count and coefficient caps")
		equip([0,0,63,20,2],elite)
		p.layers[P.RAM] = 90
		p.compile_stats()
		var impulse := p.ram(p.shield)
		check(is_equal_approx(p.ram(p.shield,3.6)-p.ram_base(p.shield)*3.6,126 if elite else 90) and p.ram(0,3.6)==0,"63 single flat addition after scaling")
		p.shard_rank = 0
		check(is_equal_approx(impulse-p.ram(p.shield),126 if elite else 90),"63 adds only the stored ram damage")
		check(is_equal_approx(p.rush_mult,1.18 if elite else 1.12),"20 rush only")
		equip([38,64,48,27,0,0,33,52],elite)
		d.pulse = 480
		s.fuel = 0
		for i in 240: fx.pulse(true)
		check(s.fuel==0 and run.uses[64]==1 and run.uses[33]==1,"27 never wastes fuel at pulse start")
		for j in 4: fx.ignite()
		check(s.fuel==(36 if elite else 24),"27 refunds first two or three ignitions")
		for i in 24:
			var shot: Dictionary = fx.fire(Z,R,true,true,false,10.0)
			fx.hit(a,0,a.p,shot)
		check(run.uses[38]==3 and run.uses[48]==1,"38 and 48 count hits and distinct targets separately")
		p.layers[P.TIME] = 60
		p.compile_stats()
		d.pulse = 0
		fx.pulse(false)
		check(fx.lances==(6 if elite else 4),"52 beam count depends on layers")
		fx.step()
		check(a.hp<3000 and b.hp==3000 and not d.charge,"52 targets nearest enemy without charge")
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
		check(not fx.lances and not s.fuel,"27 and 52 cannot be farmed by rapid toggles")
		jump(240)
		d.pulse = 150
		for i in 180: fx.pulse(false)
		fx.ignite()
		d.pulse = 0
		fx.pulse(false)
		check(fx.lances==(6 if elite else 4) and s.fuel==12,"27 and 52 timers recover independently")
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
		check(fx.lances==(3 if elite else 2) and fx.ready(52),"52 minimum reserve and first real launch cooldown")
		fx.step()
		check(not fx.lances and fx.ready(52),"52 shared wait runs out at 0.6 s")
		equip([55,43,71],elite)
		p.layers[P.ETCH] = 80
		p.compile_stats()
		a.etch.apply()
		for shield: float in [p.shield,p.shield/2,p.shield,p.shield-0.05,0.0]:
			var events := 0
			for step in 60:
				if a.etch.advance(p,shield)>0: events += 1
			var cadence := (4 if elite else 3) if shield>=p.shield else 2
			check(events==cadence,"55 tracks current shield each step")
		fx.wake_hit(a,1)
		check(a.hp==3000-roundi(p.tick_damage()*(4 if elite else 2)) and a.etch.stacks==1,"71 settles only real stacks")
		d.observe_lens(p.shield)
		d.observe_lens(p.shield*0.95)
		check(d.afterglow==30,"55 grace starts at full")
		d.afterglow = 8
		d.observe_lens(p.shield*0.92)
		check(d.afterglow==8,"55 no refresh on shallow hits")
		d.observe_lens(p.shield*0.89)
		d.observe_lens(p.shield*0.95)
		check(d.afterglow==0,"55 no relight below full")
		p.pieces[P.AIM] = 2
		p.layers[P.AIM] = 60 if elite else 0
		p.compile_stats()
		for full: bool in [false,true]:
			var trial := P.Etching.new()
			for i in 10: trial.apply()
			var count := 0
			var last := 0
			for t in 600:
				if trial.advance(p,p.shield if full else 0)>0:
					count += 1
					last = t+1
			check(last==600 and trial.stacks==0 and count==((60 if elite else 30) if full else 20),"55 final tick lands before expiry")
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
		check(a.hp==b.hp and a.hp==3000-roundi(p.trail*(6 if elite else 4)*1.25),"97 doubles only the hull count, not the bonus")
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
		check(a.hp==3000-roundi(maxf(p.trail*(6 if elite else 4),(1.3 if elite else 0.8)*60)),"97 full value compares current pact and trail damage")
		var before := a.hp
		for i in 3: fx.block(Z,i,R,true)
		check(a.hp<before and b.hp==3000,"93 counts all segments and tracks the closest ship")
		for i in 2: fx.block(Z,i,R,true)
		jump(24)
		fx.block(Z,1,R,true)
		check(floori(run.progress["93:"])==1,"93 cooldown cannot accumulate hidden progress")
		fx.drift(false)
		jump(60)
		check(fx.fire(Z,R,false,false,false,10.0).has("ember"),"35 no charges lost to misses")
		jump(180 if elite else 120)
		check(not fx.fire(Z,R,false,false,false,10.0).has("ember"),"35 expires after three or four seconds")
		fx.drift(false)
		a.p = Z
		b.p = R*250
		var far := d.make("S",R*380,3000)
		var hp_a := a.hp
		var info35: Dictionary = fx.fire(Z,R,false,true,false,10.0)
		fx.hit(a,0,Z,info35)
		var splash := roundi(0.75*p.trail)
		check(hp_a-a.hp==splash and b.hp==3000-splash and far.hp==3000,"35 one splash per nearby hull")
		equip([12,51,89,6],elite)
		p.layers[P.FOLD] = 100
		p.compile_stats()
		check(is_equal_approx(p.prism,2.2 if elite else 1.85),"12 requires both weapon slots")
		d.shield = 0
		s.shot = true
		fx.guns.clock(true,true)
		check(not fx.guns.moon,"51 cannot charge when the last shield is spent")
		d.shield = 20
		for i in 60:
			fx.guns.clock(true,true)
			jump(1)
		var info: Dictionary = fx.fire(Z,R,false,true,false,10.0)
		check(is_equal_approx(info.moon,p.attached*(0.85 if elite else 0.55)),"51 multiplies the attachment only")
		hit(a)
		check(b.hp==3000-roundi((p.base+p.attached)*(2.2 if elite else 1.4)),"89 reflects shield damage")
		run.exchange(1,4)
		check(p.prism==1.0,"12 loses effect in wrong part")

func growth_windows() -> void:
	equip([49,1,32,45,30,6])
	fx.ignite()
	flight.dodge(false)
	flight.dodge(true)
	check(run.uses.get(32)==1 and not run.uses.has(45),"32 counts once per shielded ignition, graze still sampling")
	jump(54)
	fx.hurt(40,35,null,false,R)
	jump(6)
	fx.growth.step()
	check(run.uses[45]==1,"45 damage supersedes pending graze and starts shared cooldown")
	jump(174)
	flight.dodge(false)
	jump(60)
	fx.growth.step()
	check(run.uses[45]==2,"45 a safe second counts without losing shield")
	hit(a)
	jump(66)
	fx.miss()
	hit(a)
	jump(54)
	fx.growth.step()
	check(run.uses[49]==1,"49 miss retains two seconds of real tracking")
	hit(b)
	jump(91)
	hit(b)
	jump(38)
	fx.growth.step()
	check(run.uses[49]==1,"49 expired tracking cannot resume from ninety ticks")
	equip([46,1,19,15])
	for i in 120: fx.growth.fire_clock(true,true)
	var shot: Dictionary = fx.fire(Z,R,false,false,true,10)
	check(not run.uses.has(46),"46 cannot pay for firing into space")
	fx.hit(a,0,a.p,shot)
	check(run.uses[46]==1,"46 late hit redeems this overdrive only")
	fx.growth.fire_clock(false,false)
	for i in 120: fx.growth.fire_clock(true,true)
	fx.hit(a,0,a.p,shot)
	check(run.uses[46]==1,"46 previous overdrive shot does not prepay the next")
	equip([43,65,34])
	for i in 12: d.hit_unit(a,a.p,R,false,1,P.Source.MAIN)
	a.etch.stacks = 5
	for i in 5: d.hit_unit(a,a.p,R,false,1,P.Source.MAIN)
	check(run.uses.get(43)==2,"43 awards at six and ten, once per hull and threshold")
	fx.growth.decode(a)
	d.kill(a)
	check(run.uses.get(65)==1,"65 interrupted ship and its death share credit")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	limited_ash()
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
	lab.queue_free()
	await get_tree().process_frame
	print("Trigger checks: ",count," failures: ",failures)
	get_tree().quit(failures)
