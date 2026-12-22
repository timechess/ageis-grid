extends "TriggerChecks.gd"

# Single event and boundary checks. No timed firing range or progression bot.
const Values := preload("res://src/build/ModuleFX.gd")

func neutral() -> void:
	var r := Lab.Run.new()
	var ids := [85,96,93,5,44,1,92,10]
	for i in 8: r.slots[i] = r.card(ids[i])
	r.p.layers[P.HEAT] = 100
	r.p.layers[P.FLAME] = 140
	r.rebuild()
	var expected := [r.p.shot(false,1.0),r.p.trail,r.p.armor,r.p.shield]
	for a in 8:
		for b in range(a+1,8):
			r.exchange(a,b)
			check(expected==[r.p.shot(false,1.0),r.p.trail,r.p.armor,r.p.shield],"no implicit effects for adjacent kinds or part labels")
	r.p.layers[P.FLAME] = 999
	r.p.compile_stats()
	check(is_equal_approx(r.p.shot(false,1.0),expected[0]),"no global conversion from other layers")

func neutral_hull() -> void:
	# Six-star and elite cards with unrelated badges must not pad basic stats.
	for elite: bool in [false,true]:
		equip([62,38,69,77,78,79],elite)
		check(p.armor==100 and d.armor==100 and p.base==10 and p.trail==10,"tier and quality give no flat hull bonuses")
		for source: int in [P.Source.MAIN,P.Source.SIDE,P.Source.TRAIL,P.Source.IMPACT]:
			var old := a.hp
			d.hit_unit(a,a.p-R*40,-R,false,10,source)
			check(old-a.hp==10,"no global damage multiplier for source "+str(source))
		equip([43,55,34,90,16,102,116,77],elite)
		p.layers[P.ETCH] = 350
		p.compile_stats()
		for i in 10: a.etch.apply()
		a.cd = 800
		b.cd = 800
		for frame in 60: lab.advance(Z,R,false,Z)
		var total := 2*roundi(10.0*(0.07+0.005*350)*1.30*10*(1.20 if elite else 1.15))
		check(a.hp==3000-total and d.dealt[P.Source.DOT]==total,"350 etch, full shield, no extra transcription while idle")

func lines() -> void:
	for elite: bool in [false,true]:
		equip([85,1],elite)
		var child := d.make("scale",R*485,5000)
		child.owner = a
		var far := d.make("S",R*850,5000)
		var behind := d.make("S",R*270,5000)
		var info: Dictionary = fx.fire(Z,R,false,true,false,100.0)
		fx.hit(a,0,a.p-R*44,info)
		fx.miss()
		hit(b)
		check(a.hp==3000 and b.hp==3000,"85 first hits on different targets")
		jump(180)
		for stacks: int in [0,10,40,60,200]:
			p.layers[P.AIM] = stacks
			p.compile_stats()
			var base := a.hp
			var other := b.hp
			fx.hit(a,0,a.p-R*44,info)
			var raw := (150.0+2.0*stacks) if elite else (100.0+1.5*stacks)
			check(base==a.hp and other-b.hp==roundi(raw),"85 linear piercing damage only on a second hull at "+str(stacks))
			check(child.hp==5000 and far.hp==5000 and behind.hp==5000 and d.charge==0,"85 one distinct rear hull, no recursion")
		jump(210)
		var before := b.hp
		hit(a)
		jump(150)
		hit(a)
		check(b.hp==before,"85 no precharge during cooldown")
	equip([85])
	b.p = Vector2(630,45)
	var leading := d.make("N",R*660,3000)
	for i in 2: hit(a)
	check(leading.hp==2990 and b.hp==3000,"85 uses the first hull surface")
	check(is_equal_approx(fx.rays.back().b.x,leading.p.x-leading.radius-3),"beam stops where the hull begins")
	equip([85])
	a.cd = 800
	b.cd = 800
	for frame in 64:
		if lab.hits==5: break
		lab.advance(Z,R,true,Z)
	check(lab.hits==5 and d.charge==5,"five real impacts, no charge from the beam")
	check(a.hp==2950 and b.hp==2960 and d.dealt[P.Source.MAIN]==50 and d.dealt[P.Source.SIDE]==40,"85 four active shots after one primer")

func fire_windows() -> void:
	equip([12])
	hit(a)
	var guns: Variant = fx.guns
	s.pos = a.p-R.rotated(deg_to_rad(34))*400
	guns.clock(true,true)
	check(guns.mirror_end<0,"12 waits for 35 degrees")
	s.pos = a.p-R.rotated(deg_to_rad(35))*400
	for i in 15:
		guns.clock(true,true)
		jump(1)
	check(a.hp==2994 and guns.mirror_end>lab.tick,"12 opens by movement, not a second hit")
	var point: Vector2 = guns.mirror
	a.hp = 0
	guns.clock(true,true)
	check(guns.mirror==point and guns.mirror_end>lab.tick,"12 keeps position after death")
	equip([12])
	hit(a)
	s.pos = R*840
	fx.wrap(s.pos)
	fx.guns.clock(true,true)
	check(fx.guns.mirror_end<0,"12 teleporting over a seam is not a flank")
	for elite: bool in [false,true]:
		equip([102],elite)
		var outer := 8 if elite else 5
		flight.dodge(true)
		check(fx.outer==outer and not flight.eligible(102),"102 parry receives outer shield")
		flight.dodge(false)
		hit(a)
		check(fx.outer==outer and b.hp==3000,"102 graze shares cooldown and cannot pierce")
		var round_ := d.spawn(d.Kind.DIRECT,U*50,R*100,8,12,60)
		d.protected_ticks = 0
		d.shield = 40
		d._apply_contact(12,d.Kind.DIRECT,R,round_)
		check(d.shield==28+outer and not fx.outer and d.armor==100,"102 outer shield absorbs before base shield")
		equip([102],elite)
		flight.dodge(false)
		check(fx.outer==outer,"102 active on graze")
		jump(180)
		check(fx.absorb(10)==10 and not fx.outer,"102 effect expires at 3s")
	equip([104,106,103])
	d.shield = p.shield
	d.pulse = 10
	hit(b)
	hit(a)
	check(d.charge==0 and flight.unsettled==14,"103 stores credit")
	d.pulse = 0
	jump(12)
	d.shield -= 10
	hit(b)
	check(d.shield==p.shield-10 and d.charge==21 and not flight.unsettled,"103 settles once and 106 grants no shield")
	for j in 3:
		jump(45)
		flight.imprint()
	check(a.hp==2980 and b.hp==2980,"104 four beats with no new hits")
	equip([89])
	b.guard = 10
	var far := d.make("S",a.p+R*361,3000)
	hit(a)
	check(fx.ready(89) and b.hp==3000,"89 protected ships are not targets")
	far.p -= R
	hit(a)
	check(far.hp==2986 and not fx.ready(89),"89 finds an unprotected second choice at range 360")

func heat_step(fire: bool, activate := false) -> void:
	d._timers(s,activate)
	var was_locked := s.locked
	s.step(Z,R,fire,Z,false,d.pulse>0)
	fx.growth.thermometer(was_locked)
	d.fire_cost(s)

func full_heat_combo() -> void:
	# Use live heat, real payments and recovery, including the frames between
	# the two triggers. No hand-edited energy, lock flag or quiet time.
	equip([1,19,68,101,46,80,85])
	for i in 600:
		heat_step(true)
		fx.recovery()
		if s.full_heat(): break
	check(p.advanced(P.HEAT) and s.full_heat() and fx.hot_peak and fx.cooling,"advanced heat reaches both trigger bands")
	var reserve := d.armor+d.shield
	heat_step(false)
	fx.recovery()
	check(s.locked and s.spent==0 and is_equal_approx(reserve,d.armor+d.shield),"release locks the gun without a final payment")
	for i in s.lock_steps-1:
		heat_step(true)
		fx.recovery()
	check(not s.locked and s.energy==p.heat and not run.uses.has(68) and fx.growth.recovery_shot and fx.heat.anneal_end<0,"lock release arms 68 but does not pay")
	var round_one: Dictionary = fx.fire(Z,R,false,true,false,10)
	fx.hit(a,0,a.p,round_one)
	check(run.gains.get(68,0)==5 and not fx.growth.recovery_shot,"first successful shot after lock pays 68")
	# Stop short of overheat on the second magazine, then cool naturally.
	for i in 600:
		heat_step(true)
		fx.recovery()
		if s.heat>=p.heat*0.91: break
	for i in 600:
		heat_step(false)
		fx.recovery()
		if s.heat<=p.heat*0.45: break
	check(fx.heat.anneal_end>lab.tick and run.gains.get(68,0)==5 and run.gains.get(19,0)==5,"a natural cooldown through 60% and 45% pays 19 and primes 101 once")
	fx.fire(Z,R,false,true,false,10)
	check(a.hp<3000 and b.hp<3000 and fx.heat.anneal_end<0,"101 pierces after a natural cooling cycle")
	var cuts := PackedVector2Array()
	for ray: Dictionary in fx.rays:
		if ray.kind==101: cuts = ray.contacts
	check(cuts.size()==2 and cuts[0].is_equal_approx(a.p-R*(a.radius+3)) and cuts[1].is_equal_approx(b.p-R*(b.radius+3)), "101 marks both beam entries on the facing armor")

func costs() -> void:
	equip([1,19,68])
	p.no_heat = 0.0
	var rounds := 0
	for i in 600:
		heat_step(true)
		rounds += s.salvo.size()
		if s.locked: break
	check(not p.advanced(P.HEAT) and s.locked and s.lock_steps==186 and rounds==floori(p.heat/4.0),"base Redline fires a normal magazine and locks")
	for i in s.lock_steps:
		heat_step(true,i<30)
		rounds += s.salvo.size()
	check(not s.locked and rounds==floori(p.heat/4.0) and d.shield==p.shield and d.armor==p.armor,"base overheat costs nothing and cannot fire during recovery")
	s.energy = 27
	d.heat_hit = true
	check(d.thermal(s,true) and s.locked and s.energy==0,"thermal ammunition uses the same incomplete magazine rule")
	equip([1,85,19,46,68,80])
	s.energy = 25
	d.heat_hit = true
	var firing := not d.thermal(s,true) and s.full_heat()
	d.heat_hit = true
	check(firing and d.thermal(s,false) and s.locked and s.spent==0,"advanced heat only remains live with the trigger held")
	s.equip(p)
	s.energy = 4
	p.no_heat = 0.0
	d.shield = 50
	heat_step(true)
	check(s.full_heat() and s.shot and s.spent==0 and d.shield==50,"the shot reaching full heat is still free")
	d.charge = 100
	lab._press(lab.PilotKey.PULSE)
	check(not lab.activate and not lab.pulse_buffer,"overheat does not queue an overdrive key")
	for i in 420: heat_step(true,i>=360)
	check(s.full_heat() and not d.pulse and d.charge==100 and is_equal_approx(d.shield,15) and d.safe_ticks==0,"paid fire rejects overdrive without spending charge")
	var left := d.shield
	heat_step(false)
	check(s.locked and s.quiet==1 and d.shield==left and s.spent==0,"first release immediately stops the drain")
	var protected := true
	for i in s.lock_steps-1:
		heat_step(true)
		protected = protected and not s.shot and s.spent==0
	check(protected and not s.locked and s.energy==p.heat and d.shield>=left,"repressing cannot skip cooling or restart payments")
	heat_step(true)
	check(s.shot and s.heat==4,"a cooled gun fires normally")
	s.energy = 0
	d.shield = 0.025
	d.armor = 1.01
	s.fire_cd = 0
	heat_step(true)
	check(s.locked and not s.shot and is_equal_approx(d.armor,1.01) and d.shield==0.025,"insufficient budget locks immediately without partial charge")
	d.shield = 0.5
	d.armor = 1.5
	d.pay(1.0)
	check(d.shield==0 and d.armor==1,"pay shield first and preserve last hull point")
	d.armor = 0.25
	d.shield = 2
	d.pay(1)
	check(d.armor==0.25 and d.shield==1,"a payment cannot heal a fractional hull")
	d.armor = 0
	d.pay(2)
	check(d.armor==0,"a delayed debit cannot revive a destroyed ship")
	# Hold the hot band across a target switch, a dash and a thermal hit.
	equip([1,19,46,23,68,80,85])
	d.charge = 100
	s.energy = p.heat*0.25
	var held := s.heat
	heat_step(true,true)
	d.heat_hit = true
	s.fuel = 20
	fx.ignite()
	d.thermal(s,true)
	for i in 60: heat_step(false)
	heat_step(true)
	check(d.pulse>0 and s.shot and s.hot_start==0 and s.heat==held and s.fuel>=30 and d.shield==p.shield,"Redline holds peak while turning, dodging and resuming fire")
	p.pieces[P.TIME] = 6
	d.pulse = 0
	d.charge = P.TIME_MIN
	s.energy = 0
	heat_step(true,true)
	check(not d.pulse and d.charge==P.TIME_MIN and s.spent>0,"partial Chronos activation cannot bypass full heat")
	# The two sources of shield loss share a bar, but the furnace is
	# time-based and must never count as Fold ammunition.
	equip([1,85,96,67,51,12])
	p.promoted = P.HEAT
	s.energy = 0
	d.shield = 35
	a.cd = 600
	b.cd = 600
	d.protected_ticks = 600
	for i in 8:
		s.fire_cd = 0
		lab.advance(Z,R,true,Z)
	check(run.uses.get(67,0)==1 and is_equal_approx(d.shield,27-8*P.HEAT_DRAIN/60) and not d.taken,"separate eight Fold payments and eight reactor ticks")
	equip([1,19,92,107])
	s.energy = 4
	d.shield = 18
	p.no_heat = 1.0
	s.step(Z,R,true,Z)
	fx.check_peak()
	check(s.energy==4 and not run.gains.has(19),"a heat-free round cannot cause a peak")
	p.no_heat = 0.0
	s.fire_cd = 0
	s.step(Z,R,true,Z)
	var packet: Dictionary = fx.fire(Z,R,false,true,true,p.shot(false,1.0))
	fx.check_peak()
	check(packet.hot and not run.progress.has("107:") and p.layers[P.HEAT]==0,"19 needs a natural cooldown, 107 requires a hit")
	fx.check_peak()
	check(s.locked and s.lock_steps==130 and d.shield==18 and p.layers[P.HEAT]==0,"92 makes cooling faster without natural cooling credit")
	equip([3,33,52,88,99,64])
	d.charge = 24
	d._timers(s,true)
	check(not d.pulse and d.charge==24,"no micro pulse")
	d.power(1)
	d._timers(s,true)
	check(d.pulse==120 and d.charge==0,"quarter starts a two second pulse")
	p.layers[P.TIME] = 200
	check(Values.discharge_count(run,59)==0 and Values.discharge_count(run,60)==1,"52 one beam per full second")
	check(Values.discharge_count(run,720)==10 and (run.p.base*run.magnitude(52))==120,"52 capped storage, linear power")
	d.pulse = 1
	d.borrowed_ticks = P.TIME_LIMIT-1
	d.shield = 20
	d._timers(s,false)
	check(d.sustaining_time and is_equal_approx(d.shield,20-10.0/60),"last paid tick")
	d._timers(s,false)
	check(not d.pulse and not d.sustaining_time and is_equal_approx(d.shield,20-10.0/60),"maximum three seconds even when shielded")

func ribbons() -> void:
	equip([66,39,5,35,18,78,97,29])
	fx.drift(false)
	for i in 4: fx.block(Z,1,R,false)
	check(p.layers[P.FLAME]==0 and not run.uses.has(66),"66 and 39 reject ignition-only jets")
	for i in 2:
		fx.block(Z,2,R,true)
		fx.block(Z,3,R,true)
	check(p.layers[P.FLAME]==4 and not run.uses.has(66),"66 separates consecutive drifts")
	fx.block(Z,3,R,true)
	check(p.layers[P.FLAME]==4 and p.layers[P.REPAIR]==4 and p.layers[P.WAVE]==4 and run.gains[66]==8 and run.uses[66]==1,"66 pays for the third interception from one drift")
	equip([96,85,19,1])
	p.layers[P.AIM] = 40
	p.compile_stats()
	s.energy = p.heat*0.2
	fx.recovery()
	var tracks := 0
	for i in 120:
		s.shot = i%6==0
		fx.firing_clock(true,true)
		if s.shot:
			var packet: Dictionary = fx.fire(Z,R,false,true,true,100)
			if not i: check(is_equal_approx(packet.track,280),"96 marks the first real hot path at active precision")
			fx.heat.trace(packet,a.p)
		fx.step()
		for f: Dictionary in fx.rays:
			if f.kind==96 and f.end==lab.tick+60: tracks += 1
		jump(1)
	check(tracks==4 and a.hp==3000-4*280 and b.hp==3000,"96 elapsed hot fire marks one real path every 39 ticks")
	check(not fx.marked and d.charge==0,"heat rails do not maintain a streak or feed a pulse")
	equip([96])
	s.energy = p.heat*0.24
	fx.recovery()
	var plain: Dictionary = fx.fire(Z,R,false,true,false,40)
	check(not plain.has("path") and not fx.heat.rail_wait,"96 requires Redline overload")
	plain = fx.fire(Z,R,false,true,true,40)
	check(not plain.has("path"),"96 requires Redline even when heat runs high")
	for elite: bool in [false,true]:
		equip([98,86],elite)
		fx.paid(10,false)
		check(fx.ready(98) and fx.ready(86),"98 and 86 ignore costs")
		s.shot = true
		fx.firing_clock(true,false)
		fx.hurt(10,0,null,false,R)
		var front := d.spawn(d.Kind.ROW,U*94,R*10,8,10,99)
		var side := d.spawn(d.Kind.ROW,R*72,R*20,7,10,99)
		var pierce := d.spawn(d.Kind.ROW,U*45,R*10,7,10,99,true)
		s.vel = R*450
		s.heading = U
		fx.step()
		check(front.remaining and side.remaining and pierce.remaining and d.protected_ticks==(120 if elite else 72),"86 protects the whole ship without removing bullets")
		var amount := roundi(p.shield*(0.70 if elite else 0.45))
		for i in 8:
			hit(a)
			hit(a)
			jump(24)
		check(a.hp==3000-8*amount and not fx.ready(98),"98 one payout per interval for three seconds")
		equip([101],elite)
		fx.heat.anneal()
		s.gun = U
		fx.fire(Z,U,false,true,false,10)
		for i in 179:
			jump(1)
			if i==59: s.gun = R
			fx.firing_clock(true,false)
		check(fx.heat.beam_count==12 and a.hp==3000-8*(12 if elite else 8),"101 eight usable sweeps after a wasted first second")

func jobs() -> void:
	equip([24,30,57,84,113,86,92,89])
	fx.wrap(Z)
	check(not p.layers[P.REPAIR],"113 requires high heat")
	s.energy = p.heat*0.25
	fx.wrap(Z)
	check(p.layers[P.REPAIR]==3 and not p.layers[P.COOL],"113 uses the inclusive threshold and active minors only")
	for i in 3: hit(a)
	check(run.gains.get(24,0)==1,"24 counts short-range hits too")
	for i in 3: hit(b)
	check(run.gains.get(24,0)==2,"24 counts each sequence of three")
	d.shield = 0
	fx.drift(false)
	check(p.layers[P.FUEL]==4 and p.layers[P.REPAIR]==3,"57 drift awards only active minor of partner")
	d.shield = 1
	d.pay(1)
	check(d.shield==0 and fx.ready(86) and d.protected_ticks==0,"86 ignores shield payments")
	d.shield = 1
	d.hurt(5,d.Kind.DIRECT,R)
	check(d.shield==0 and not fx.ready(86) and d.protected_ticks==72,"86 protects for 1.2 seconds after a real shield break")
	equip([90,116,43,65])
	p.layers[P.ETCH] = 100
	p.compile_stats()
	for i in 9: a.etch.apply()
	a.cd = 500
	b.cd = 500
	for frame in 22:
		if lab.hits: break
		lab.advance(Z,R,true,Z)
	# The primary hit itself moves the ship from nine to ten marks.
	check(a.etch.stacks==10 and not fx.ready(90) and fx.etch.hub==a,"90 tracks the hit target")
	var extra := roundi(4.0*10*p.tick_damage())
	check(not flight.eligible(116) and a.hp==3000-roundi(p.base)-extra,"116 immediately pays four ticks without consuming marks")
	var before := p.layers[P.ETCH]
	fx.damage(a,5000,Z)
	fx.damage(a,5000,Z)
	check(p.layers[P.ETCH]==before+5 and run.gains[65]==10 and p.layers[P.AIM]>=5 and run.uses[65]==1,"65 only pays once for a plugin kill")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	neutral()
	neutral_hull()
	lines()
	fire_windows()
	costs()
	full_heat_combo()
	ribbons()
	jobs()
	lab.queue_free()
	await get_tree().process_frame
	print("Power checks: ",count," failures: ",failures)
	get_tree().quit(failures)
