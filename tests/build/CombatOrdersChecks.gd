extends "TriggerChecks.gd"

const S := Run.Strategy

func small_pacts() -> void:
	for elite: bool in [false,true]:
		equip([146,136],elite)
		p.layers[P.AIM] = 20
		for i in 3: hit(a)
		fx.miss()
		for i in 3: hit(a)
		check(not fx.terminal.shots.has(146),"a miss breaks the four-hit sequence")
		hit(a)
		var beam := p.base*(4.3 if elite else 2.9)
		check(is_equal_approx(b.hp,3000-beam),"beam hits a second hull at printed damage")
		equip([147,137],elite)
		p.layers[P.VOLLEY] = 10
		for i in 9: fx.terminal.fire(Z,R)
		check(fx.terminal.seekers.is_empty(),"no rockets early")
		fx.terminal.fire(Z,R)
		check(fx.terminal.seekers.size()==4,"four seekers")
		for i in 26:
			jump(1)
			fx.terminal.step()
		var volley := roundi(p.base*(2.28 if elite else 1.55))*4
		check(is_equal_approx(a.hp,3000-volley) and b.hp==3000,"four missiles on nearest target")
		equip([148,138],elite)
		p.layers[P.REPAIR] = 20
		s.heading = R
		a.p = -R*210
		fx.terminal.hammer()
		check(fx.ready(148),"empty cone does not consume cooldown")
		b.p = R.rotated(deg_to_rad(59))*330
		fx.terminal.hammer()
		var hammer := p.armor*(0.52 if elite else 0.35)+(21 if elite else 14)
		check(not fx.ready(148) and a.hp==3000 and is_equal_approx(b.hp,3000-roundi(hammer)),"cone follows the bow, not gun aim")
		equip([149,139],elite)
		p.layers[P.ASH] = 10
		fx.terminal.trail_contact(1,Z)
		jump(61)
		fx.terminal.trail_contact(1,Z)
		check(fx.terminal.seekers.size()==1,"an interception and hit share one drift")
		for i in 15:
			jump(1)
			fx.terminal.step()
		check(is_equal_approx(a.hp,3000-roundi(p.base*(8.2 if elite else 5.5))),"ember hit")
		equip([150,140],elite)
		s.cooled = 28
		s.heat_waivers = 1
		fx.terminal.flight_step()
		check(fx.terminal.frost==30,"coolant waiver counts twice")
		p.layers[P.COOL] = 20
		hit(a)
		check(is_equal_approx(a.hp,3000-roundi(p.base*(12.9 if elite else 8.6))) and b.hp==3000,"explosion has a radius")
		s.cooled = 100
		fx.terminal.flight_step()
		hit(a)
		check(fx.terminal.frost==30,"two rings stored at most, one spent")
		equip([151,141],elite)
		s.boost_dir = R
		s.fuel_spent = 70
		fx.terminal.ignition()
		fx.terminal.flight_step()
		check(a.hp==3000 and fx.terminal.reserve==40,"a thrust cannot pay for itself")
		p.layers[P.FUEL] = 10
		fx.terminal.ignition()
		check(is_equal_approx(a.hp,3000-roundi(p.base*(10.2 if elite else 6.8))) and b.hp==3000 and fx.terminal.reserve==20,"fuel jet length and cost")
		equip([154,144,169],elite)
		p.layers[P.WAVE] = 10
		d.shield = 11.99
		hit(a)
		check(fx.ready(154),"lance needs 12 shield")
		d.shield = 12
		hit(a)
		var lance := p.shield*(0.9 if elite else 0.6)+(18 if elite else 12)
		check(is_equal_approx(a.hp,3000-roundi(lance)) and d.shield==6 and fx.terminal.shield_cash==0,"secondary lance is not a paid cannon round")
		equip([164,137,140,101],elite)
		p.layers[P.COOL] = 10
		p.layers[P.VOLLEY] = 3
		s.energy = p.heat*0.30
		fx.terminal.flight_step()
		s.cooled = p.heat*0.29
		s.energy += s.cooled
		fx.terminal.flight_step()
		check(fx.cooldown.get(164,0)==lab.tick+180,"vent to 41 percent arms waves for three seconds")
		for i in 7: fx.terminal.fire(Z,R)
		check(is_equal_approx(b.hp,3000-6*roundi(p.base*(4.8 if elite else 3.2))),"six piercing waves scale with active Coolant")
		equip([164,137,140],elite)
		p.layers[P.COOL] = 120
		s.energy = p.heat*0.30
		fx.terminal.flight_step()
		s.cooled = p.heat*0.4
		s.energy += s.cooled
		fx.terminal.flight_step()
		fx.terminal.fire(Z,R)
		check(p.active(P.VOLLEY) and not p.active(P.COOL) and is_equal_approx(b.hp,3000-roundi(p.base*(3.6 if elite else 2.4))),"a Volley ship gets a base wave without a second Coolant module")
	for id: int in [146,147,148,149,150,151,154,164]:
		equip([id])
		d.shield = 40
		a.p = R*80
		s.cooled = 100
		s.fuel_spent = 100
		fx.terminal.flight_step()
		fx.terminal.ignition()
		fx.terminal.trail_contact(1,Z)
		for j in 10:
			fx.terminal.fire(Z,R)
			hit(a)
		check(a.hp==3000 and d.shield==40 and fx.terminal.shots.is_empty(),"no conversion below threshold %s"%id)

func utility() -> void:
	for elite: bool in [false,true]:
		equip([166,16,10],elite)
		check(d.hit_unit(a,a.p,-R,true,10,P.Source.MAIN),"etch contact")
		check(a.etch.stacks==(4 if elite else 3),"extra marks before the first main mark")
		fx.terminal.begin_etch(b,R)
		check(b.etch.stacks==(3 if elite else 2),"separate mark cooldown")
		equip([169],elite)
		d.shield = 10
		fx.paid(6,false)
		fx.paid(5,true)
		check(d.shield==10,"only paid main salvos count")
		fx.paid(1,true)
		fx.paid(6,true)
		check(d.shield==(15 if elite else 13) and fx.terminal.shield_cash==0,"valve ignores shots in cooldown")

func generic() -> void:
	equip([1,2,19,47,62,53],false,S.CROSS)
	check(d.charge==30,"three cross-major bridges")
	equip([146,136,147,137,148,138,149,139],false,S.FIREPOWER)
	check(is_equal_approx(fx.terminal.bonus(false),1.12),"four combat factions")
	equip([146,136,147,137,7,142,160,143],false,S.FIREPOWER)
	check(fx.terminal.bonus(false)==1.0,"economy is not firepower")
	equip([],false,S.TURRET)
	fx.terminal.trail_contact(1,Z)
	check(a.hp==3000,"no turret proc on block")
	fx.terminal.trail_contact(1,a.p,a)
	check(a.hp==2990,"one extra direct main hit")
	jump(120)
	fx.terminal.trail_contact(1,a.p,a)
	check(a.hp==2990,"same drift not reused")
	fx.terminal.trail_contact(2,a.p,a)
	check(a.hp==2980,"next drift")
	equip([],false,S.BARRIER)
	fx.terminal.step()
	check(fx.outer==0,"boss only")
	d.boss = Sector.Boss.new()
	d.boss.core = a
	d.battle = 1
	fx.terminal.step()
	check(fx.outer==10 and fx.until==fx.now+480,"protection at boss entry")
	fx.outer = 0
	d.battle += 899
	fx.terminal.step()
	check(fx.outer==0,"no early renewal")
	d.battle += 1
	fx.terminal.step()
	check(fx.outer==10,"renew exactly at fifteen seconds")

func flip() -> void:
	equip([1,19,46,62,68],false,S.FURNACE)
	check(fx.terminal.bonus(true)==1 and run.actions.before_flip(S.FURNACE),"no upgrade before six")
	equip([1,19,46,62,68,80],false,S.FURNACE)
	check(fx.terminal.bonus(true)==1.25 and fx.terminal.bonus(false)==1,"overload only")
	run.slots[5] = {}
	run.rebuild()
	check(not run.actions.battle(S.FURNACE) and not run.actions.before_flip(S.FURNACE),"losing the sixth pauses the upgrade without restoring the discount")
	equip([2,14,32,47,53,131],false,S.SALVAGE)
	d.ram_unit = a
	d.ramming = true
	d.style.ignition = d.style.now
	d.style.speed = 0
	var ram := p.ram(d.shield,1.2)
	check(d.style.impact(d,s,a.get_instance_id(),R) and a.hp==3000-roundi(ram*1.5),"precise ram bonus")
	equip([3,33,38,48,64,132],false,S.DELIVERY)
	d.pulse = 300
	for j in 3: fx.terminal.overdrive()
	check(d.pulse==540 and fx.terminal.bursts==2,"first two overdrives only")
	equip([10,16,34,43,65,77],false,S.ANALYSIS)
	for j in p.etch_limit(): a.etch.apply(R,p.etch_limit())
	hit(a)
	check(a.hp==3000-roundi(p.tick_damage()*p.etch_limit()*2),"additional mark damage")
	equip([5,11,39,44,60,134],false,S.FORECAST)
	s.drift_count = 1
	s.drift_ready = true
	s.perfect_turn = true
	lab.trail.advance(s,d,1)
	check(lab.trail.segments.size()>0 and lab.trail.segments.back().power==lab.trail.PERFECT_POWER*1.5,"perfect ignition")
	equip([6,24,30,45,61,67],false,S.PRISM)
	d.shield = 0
	for j in 6: hit(a)
	check(not fx.terminal.shield_hits and a.hp==3000,"unshielded hits excluded")
	d.shield = 2
	var paid := 0
	for j in 18:
		hit(a)
		# Live Fold layers change the bonus while the streak continues.
		if (j+1)%6==0: paid += roundi(p.attached)
		check(a.hp==3000-paid and d.shield==2+4*((j+1)/6),"six-hit cadence %d"%(j+1))
	check(d.shield==14 and fx.terminal.shots[-S.PRISM]==3,"prism repeats instead of expiring after six hits")
	run.endless = true
	fx.terminal.frost = 34.0
	fx.terminal.reserve = 18.5
	run.capture_resources(s,d)
	fx.terminal.frost = 0.0
	fx.terminal.reserve = 0.0
	fx.terminal.shield_hits = 0
	lab.restore_endless(run.transition)
	check(fx.terminal.frost==34 and fx.terminal.reserve==18.5 and fx.terminal.shield_hits==18,"endless restores resources and cadence")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	small_pacts()
	utility()
	generic()
	flip()
	lab.queue_free()
	await get_tree().process_frame
	print("CombatOrders checks: ",count," failures: ",failures)
	get_tree().quit(failures)
