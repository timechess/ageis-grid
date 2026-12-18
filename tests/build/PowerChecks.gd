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
	var expected := [r.p.shot(false,true),r.p.trail,r.p.armor,r.p.shield]
	for a in 8:
		for b in range(a+1,8):
			r.exchange(a,b)
			check(expected==[r.p.shot(false,true),r.p.trail,r.p.armor,r.p.shield],"no implicit effects for adjacent kinds or part labels")
	r.p.layers[P.FLAME] = 999
	r.p.compile_stats()
	check(is_equal_approx(r.p.shot(false,true),expected[0]),"no global conversion from other layers")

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
		var total := 1624 if elite else 1218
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
			var raw := (105.0+2.0*mini(stacks,60)) if elite else (70.0+1.5*mini(stacks,60))
			check(base-a.hp==(45 if elite else 30) and other-b.hp==roundi(raw),"85 separate direct and rear values at "+str(stacks))
			check(child.hp==5000 and far.hp==5000 and behind.hp==5000 and d.charge==0,"85 one distinct rear hull, no recursion")
		jump(210)
		var before := a.hp
		hit(a)
		jump(150)
		hit(a)
		check(a.hp==before,"85 no precharge during cooldown")
	equip([85])
	b.p = Vector2(630,45)
	var leading := d.make("N",R*660,3000)
	for i in 2: hit(a)
	check(leading.hp==2993 and b.hp==3000,"85 uses the first hull surface")
	check(is_equal_approx(fx.rays.back().b.x,leading.p.x-leading.radius-3),"beam stops where the hull begins")
	equip([85])
	a.cd = 800
	b.cd = 800
	for frame in 64:
		if lab.hits==5: break
		lab.advance(Z,R,true,Z)
	check(lab.hits==5 and d.charge==5,"five real impacts, no charge from the beam")
	check(a.hp==2938 and b.hp==2972 and d.dealt[P.Source.MAIN]==50 and d.dealt[P.Source.SIDE]==40,"85 four active shots after one primer")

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
	equip([102])
	flight.dodge(true)
	check(not fx.outer and fx.guns.glass_end<0,"102 offensive glass rejects parries")
	flight.dodge(false)
	for i in 5: fx.miss()
	var info: Dictionary = fx.fire(Z,R,false,true,false,10)
	fx.hit(a,0,a.p,info)
	check(info.get("glass")==6.0 and b.hp==2994,"102 five misses do not consume piercing")
	var round_ := d.spawn(d.Kind.DIRECT,U*50,R*100,8,12,60)
	d.protected_ticks = 0
	d.shield = 40
	d._apply_contact(12,d.Kind.DIRECT,R,round_)
	check(d.shield==25 and d.armor==100,"102 premium only on the actual loss from an ordinary round")
	d.shield = 13
	d.protected_ticks = 0
	d._apply_contact(12,d.Kind.DIRECT,R,round_)
	check(d.shield==0 and d.armor==100,"102 extra loss cannot spill to armor")
	equip([104,106,103])
	d.shield = p.shield
	d.pulse = 10
	hit(b)
	hit(a)
	check(flight.eligible(106) and d.charge==0 and flight.unsettled==14,"106 full shield keeps cooldown ready, 103 stores credit")
	d.pulse = 0
	jump(12)
	d.shield -= 10
	hit(b)
	check(d.shield==p.shield-2 and d.charge==21 and not flight.unsettled,"106 can pay immediately, 103 settles once")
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

func heat_step(fire: bool, rapid := false) -> void:
	d._timers(s,false)
	s.step(Z,R,fire,Z,false,rapid)
	d.fire_cost(s)

func full_heat_combo() -> void:
	# Use live heat, real payments and recovery, including the frames between
	# the two triggers. No hand-edited energy, lock flag or quiet time.
	equip([1,19,68,101,46,80])
	for i in 600:
		heat_step(true)
		fx.recovery()
		if s.full_heat(): break
	check(p.advanced(P.HEAT) and s.full_heat() and fx.hot_peak and fx.cooling,"advanced heat reaches both trigger bands")
	var reserve := d.armor+d.shield
	for i in P.HEAT_RELEASE:
		heat_step(false)
		fx.recovery()
	check(not s.full_heat() and not s.locked and is_equal_approx(reserve-d.armor-d.shield,7.5),"manual release pays the reduced amount and avoids forced lock")
	check(not run.gains.has(68) and fx.heat.anneal_end<0,"releasing the meter alone cannot trigger either module")
	for i in 600:
		heat_step(false)
		fx.recovery()
		if s.heat<=p.heat*0.50: break
	check(s.heat>p.heat*0.45 and run.gains.get(68,0)==8 and fx.heat.anneal_end<0,"natural cooling crosses 50 percent first")
	for i in 600:
		heat_step(false)
		fx.recovery()
		if s.heat<=p.heat*0.45: break
	check(fx.heat.anneal_end>lab.tick and run.gains.get(68,0)==8,"45 percent primes the next shot without a second stack grant")
	fx.fire(Z,R,false,true,false,10)
	check(a.hp<3000 and b.hp<3000 and fx.heat.anneal_end<0,"101 pierces after a complete advanced cooling cycle")
	var cuts := PackedVector2Array()
	for ray: Dictionary in fx.rays:
		if ray.kind==101: cuts = ray.contacts
	check(cuts.size()==2 and cuts[0].is_equal_approx(a.p-R*(a.radius+3)) and cuts[1].is_equal_approx(b.p-R*(b.radius+3)), "101 marks both beam entries on the facing armor")

func costs() -> void:
	equip([1,19,68])
	s.energy = 0
	d.shield = 38
	d.safe_ticks = 230
	for i in P.HEAT_WINDOW:
		heat_step(i<210,i>=120)
		check(is_equal_approx(s.spent,5.0/60) and s.energy==0 and d.safe_ticks==0,"no passive vent or regen during full heat "+str(i))
		check(s.locked==(i==299),"three-piece heat lasts exactly 300 ticks "+str(i))
	check(is_equal_approx(d.shield,13) and d.armor==p.armor,"five seconds cost 25, independent of cadence, idle and pulse")
	for i in 180: heat_step(true)
	check(s.locked and is_equal_approx(d.shield,13),"normal lock and hit recovery delay")
	for i in 6: heat_step(true)
	check(not s.locked and d.shield>13 and s.energy==p.heat,"resume normal cooling")
	equip([1,85,19,46,68,80])
	s.energy = 0
	d.shield = 50
	for i in 420: heat_step(true)
	check(not s.locked and s.energy==0 and is_equal_approx(d.shield,15),"sustained fire after five seconds")
	for i in 179: heat_step(false)
	check(s.full_heat() and s.heat_idle==179 and is_equal_approx(d.shield,15-179*2.5/60),"advanced full heat pays half during idle and does not cool early")
	d.pulse = 1
	heat_step(true)
	check(s.full_heat() and s.heat_idle==0 and d.pulse==0,"resumption resets the idle clock even on pulse exit")
	check(is_equal_approx(s.spent,5.0/60.0),"resuming pays full rate immediately")
	d.shield = 5
	for i in 180: heat_step(false)
	check(not s.locked and s.energy>0 and d.shield==0 and is_equal_approx(d.armor,p.armor-2.5),"three seconds of release costs 7.5 across shield/armor, then vents")
	check(d.safe_ticks==0 and s.heat_idle==0 and s.heat_elapsed==0,"release starts the recovery delay on the last paid tick")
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
	# The two sources of shield loss share a bar, but the furnace is
	# time-based and must never count as Fold ammunition.
	equip([1,85,96,67,51,12])
	s.energy = 0
	d.shield = 35
	a.cd = 600
	b.cd = 600
	d.protected_ticks = 600
	for i in 120: lab.advance(Z,R,false,Z)
	check(is_equal_approx(d.shield,25) and s.full_heat() and not run.uses.has(67) and not d.taken,"real idle drain is not an enemy hit or Blue Flame fire")
	for i in 8:
		s.fire_cd = 0
		lab.advance(Z,R,true,Z)
	check(run.uses.get(67,0)==1 and is_equal_approx(d.shield,17-8*P.HEAT_DRAIN/60),"separate eight Fold payments and eight reactor ticks")
	equip([1,19,92,107])
	s.energy = 4
	d.shield = 18
	# Test both outcomes of the active three-piece coolant perk explicitly.
	p.no_heat = 1.0
	s.step(Z,R,true,Z)
	fx.check_peak()
	check(s.energy==4 and fx.ready(92) and not fx.heat.primed,"a heat-free round cannot cause a vent")
	p.no_heat = 0.0
	s.fire_cd = 0
	s.step(Z,R,true,Z)
	var packet: Dictionary = fx.fire(Z,R,false,true,true,p.shot(false,true))
	fx.check_peak()
	check(not packet.has("hammer") and not s.locked and fx.heat.primed and p.layers[P.HEAT]==2,"92 does not swallow or retroactively trigger 19/107")
	check(s.full_heat() and d.shield==28,"92 sustains the full reactor without venting")
	fx.check_peak()
	check(d.shield==28,"92 does not repeat within the same peak")
	equip([3,33,52,88,99,64])
	d.charge = 24
	d._timers(s,true)
	check(not d.pulse and d.charge==24,"no micro pulse")
	d.power(1)
	d._timers(s,true)
	check(d.pulse==120 and d.charge==0,"quarter starts a two second pulse")
	p.layers[P.TIME] = 200
	check(Values.discharge_count(run,29)==0 and Values.discharge_count(run,30)==1,"52 cannot farm an exit without time")
	check(Values.discharge_count(run,480)==10,"52 has an absolute cap")
	d.pulse = 1
	d.borrowed_ticks = P.TIME_LIMIT-1
	d.shield = 20
	d._timers(s,false)
	check(d.sustaining_time and is_equal_approx(d.shield,20-10.0/60),"last paid tick")
	d._timers(s,false)
	check(not d.pulse and not d.sustaining_time and is_equal_approx(d.shield,20-10.0/60),"maximum three seconds even when shielded")

func ribbons() -> void:
	equip([66,17,5,35,18,78,97,29])
	for i in 4: fx.block(Z,1,R,false)
	check(p.layers[P.ASH]==1 and not run.uses.has(66),"66 rejects ignition-only jets but 17 accepts them")
	for i in 2:
		fx.block(Z,2,R,true)
		fx.block(Z,3,R,true)
	check(p.layers[P.ASH]==2 and not run.uses.has(66),"66 separates consecutive drifts")
	fx.block(Z,3,R,true)
	check(p.layers[P.ASH]==3 and p.layers[P.REPAIR]==4 and p.layers[P.WAVE]==10 and run.gains[66]==8 and run.uses[66]==1,"66 pays for the third interception from one drift")
	equip([96,85,19])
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
			if not i: check(is_equal_approx(packet.track,480),"96 marks the first real hot path at active precision")
			fx.heat.trace(packet,a.p)
		fx.step()
		for f: Dictionary in fx.rays:
			if f.kind==96 and f.end==lab.tick+60: tracks += 1
		jump(1)
	check(tracks==4 and a.hp==3000-4*480 and b.hp==3000,"96 elapsed hot fire marks one real path every 39 ticks")
	check(not fx.marked and d.charge==0,"heat rails do not maintain a streak or feed a pulse")
	equip([96])
	s.energy = p.heat*0.24
	fx.recovery()
	var plain: Dictionary = fx.fire(Z,R,false,true,false,40)
	check(plain.track==40 and fx.heat.rail_left==180,"96 non-Red ignition, no Aim scaling")
	s.locked = true
	for i in 30: jump(1)
	check(fx.heat.rail_left==180,"96 lock suspends the fallback window")
	s.locked = false
	for i in 180: jump(1)
	fx.recovery()
	check(not fx.heat.rail_left and not fx.heat.rail_armed,"96 no restart in the same hot band")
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
		check(not front.remaining and side.remaining and pierce.remaining,"86 protects the nose, not the velocity")
		for i in 18:
			jump(1)
			fx.firing_clock(false,false)
		check(fx.heat.charged,"98 deliberate release charges the remaining window")
		for i in 6:
			hit(a)
			hit(a)
			jump(24)
		check(a.hp==3000-(275 if elite else 175) and not fx.ready(98),"98 literal shield budget and one payout per interval")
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
	equip([11,24,57,84,113,25,92,46])
	fx.wrap(Z)
	check(not p.layers[P.FUEL],"11 requires sustained boost")
	s._ignition(R,true)
	fx.wrap(Z)
	check(p.layers[P.FUEL]==1,"11 wrap while burning fuel")
	for i in 3: hit(a)
	check(not p.layers[P.AIM],"24 short range")
	for i in 3: hit(b)
	check(p.layers[P.AIM]==1,"24 long range")
	d.shield = 0
	fx.drift(false)
	check(p.layers[P.FUEL]==5 and not p.layers[P.REPAIR],"57 drift awards only active minor of partner")
	var near := d.spawn(d.Kind.DIRECT,R*100,Z,5,5,60)
	var far := d.spawn(d.Kind.DIRECT,R*250,Z,5,5,60)
	var heavy := d.spawn(d.Kind.DIRECT,R*120,Z,5,5,60,true)
	d.pay(1)
	check(d.shield==0 and flight.eligible(25),"25 never procs on costs")
	d.hurt(5,d.Kind.DIRECT,R)
	check(d.shield==6 and not near.remaining and far.remaining and heavy.remaining,"25 shields and clears nearby ordinary rounds only")
	equip([90,116,43,65])
	p.layers[P.ETCH] = 100
	p.compile_stats()
	for i in 9: a.etch.apply()
	a.cd = 500
	b.cd = 500
	for frame in 22:
		if lab.hits: break
		lab.advance(Z,R,true,Z)
	check(a.etch.stacks==10 and not fx.ready(90) and fx.etch.subject==a,"90 and 116 both see the tenth mark")
	for frame in 18: lab.advance(Z,R,false,Z)
	check(fx.etch.beats==3 and a.etch.stacks>=4 and a.etch.stacks<10 and not flight.eligible(116),"116 release under live aim commits the first strike")
	var before := p.layers[P.ETCH]
	fx.damage(a,5000,Z)
	fx.damage(a,5000,Z)
	check(p.layers[P.ETCH]==before+5 and run.gains[65]==5 and run.uses[65]==1,"65 only pays once for a plugin kill")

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
