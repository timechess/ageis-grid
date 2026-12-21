extends "ValueChecks.gd"

# Exercise the same port, loadout and projectile paths as a live run.
const Save := preload("res://src/persistence/Checkpoint.gd")

func stock_mix() -> void:
	var counts := [0,0,0,0]
	var single_minors := {}
	for n in range(1,Run.DATA.size()):
		var m: Dictionary = Run.DATA[n]
		if n==Run.TRANSFER: continue
		counts[m.tags.size()] += 1
		if m.tags.size()==1 and m.tags[0]>=6: single_minors[m.tags[0]] = true
		check(not (P.AIM in m.tags and P.VOLLEY in m.tags and P.TIME in m.tags),"no printed triple damage engine "+str(n))
		if m.kind=="战力":
			check(m.role in ["生存续航","阵营强化","战力终端"],"combat design role "+str(n))
	check(counts[2]>counts[1]+counts[3] and absi(counts[1]-counts[3])<=2,"primarily two badges with matching tails")
	check(single_minors.size()>=6,"single-badge designs span multiple minor pacts")

func honor() -> void:
	var r := Run.new()
	r.set_bans([P.TIME,P.RAM,P.FLAME,P.FUEL,P.ASH,P.LUCK,P.COOL])
	for i in 3: r.slots[i] = r.card([124,73,57][i])
	r.rebuild()
	check(r.p.count_for(P.SEAT)==1 and r.p.pieces[P.SEAT]==3,"different honors share one seat")
	for t in 6:
		check(r.p.count_for(t)==1 and not r.p.active(t) and not r.p.pieces[t],"all major counts gain one "+str(t))
		check(not r.belongs(0,t) and t not in r.tags(0),"honor grants no membership "+str(t))
	r.slots[4] = r.card(1)
	r.slots[5] = r.card(19)
	r.rebuild()
	check(r.p.active(P.HEAT) and r.p.count_for(P.HEAT)==3 and r.p.required(P.HEAT)==3,"two real modules plus one Honor")
	var restored := Save.restore_pacts(Save.pack_pacts(r.p))
	check(restored.active(P.HEAT) and restored.honors(P.TIME),"honor state survives checkpoint")
	for i in 3: r.exchange(i,i+8)
	check(not r.p.active(P.HEAT) and r.p.count_for(P.SEAT)==0 and r.has(73),"no wildcard from working cargo")
	r = port_with({0:75,1:2},6,false)
	check(r.p.count_for(P.RAM)==3 and r.p.active(P.RAM) and r.p.count_for(P.FOLD)==1,"a real badge and the fleet count both apply")
	r = port_with({0:54,1:124,2:1,3:19,4:12,5:51},6,false)
	check(r.p.active(P.FOLD) and r.p.active(P.HEAT) and r.stack_targets(54).is_empty(),"a partner's virtual majors never receive layers")
	r.award(54)
	check(not r.uses.has(54),"no spend without recipients")
	check(r.add_badge(1,P.HEAT) and r.p.count_for(P.HEAT)==4,"real transferred badge adds to the count bonus")
	r.award(54)
	check(r.p.layers[P.HEAT]==3 and not r.p.layers[P.FOLD] and not r.p.layers[P.SEAT],"real badge alone receives the payout")
	r = port_with({0:54,1:3,2:38,3:52,4:122},6,false)
	check(r.add_badge(1,P.AIM) and r.p.active(P.TIME) and r.p.active(P.AIM) and r.p.active(P.VOLLEY),"three active damage pacts via transfer")
	r.award(54)
	check(r.p.layers[P.AIM]==3 and r.p.layers[P.VOLLEY]==3 and not r.p.layers[P.TIME],"no simultaneous boost to all three")

func port_events(elite: bool) -> void:
	var q := 2 if elite else 1
	var r := port_with({},2,false)
	for i in 3:
		list_offer(r,0,122)
		r.buy(0)
		check(inventory(r) and r.p.layers[P.AIM]==[2,4,8][i],"one pickup event per purchase, elite on merge "+str(i))
	check(r.triples==1 and r.slots[8].elite and r.uses[122]==3 and not r.p.active(P.AIM),"pickup can bank layers before activation")
	r.exchange(8,0)
	r.exchange(0,1)
	r.rebuild()
	check(r.p.layers[P.AIM]==8,"movement cannot retrigger pickup")
	r = port_with({0:123,1:16,2:123,3:122},4,elite)
	r.enter()
	var gain := q*(7 if elite else 4)
	check(r.p.layers[P.ETCH]==gain and not r.p.layers[P.AIM],"first active pickup relay only")
	r.leave()
	check(r.refit() and r.p.layers[P.ETCH]==gain,"refit is not an arrival")
	r.leave()
	r.reset_battle()
	check(r.p.layers[P.ETCH]==gain,"retry does not replay pickup")
	r = port_with({0:3,1:124},4,elite)
	r.leave()
	check(r.p.layers[P.TIME]==(5 if elite else 3)*(q+1) and r.uses[3]==q+1,"honor cannot give Chronos partner credit on repeated launch")
	r = port_with({0:13,1:124},4,elite)
	r.p.funds = 5
	r.leave()
	check(r.saved==4 and r.saved_bonus==q*2 and r.p.funds==0,"repeat deposits pay their own principal")
	r.enter()
	check(r.income["本金"]==4 and r.income["利息"]==q*2,"no extra principal on arrival")
	r = port_with({0:61,1:12,2:1,3:19,4:98,5:124},6,elite)
	r.enter()
	check(r.p.layers[P.FOLD]==(11 if elite else 7) and not r.p.layers[P.HEAT],"arrival reads real shield-slot badges, not virtual majors")
	r = port_with({0:70,1:1,8:96,9:19},5,elite)
	r.sell(8)
	r.sell(9)
	check(r.p.layers[P.HEAT]==2*(10 if elite else 7) and not r.p.active(P.HEAT),"sales bank partner's printed major")
	r = port_with({0:73,1:122,2:1},6,elite)
	r.config[73] = P.AIM
	r.p.free = 1
	r.refresh()
	check(not r.uses.has(73),"free refresh is not paid")
	r.refresh()
	check(r.uses[73]==1 and r.p.layers[P.AIM]==r.stack_value(73),"paid refresh checks selected active minor")
	r = port_with({0:1,1:125,2:1,3:125},4,false)
	r.slots[2].elite = true
	r.rebuild()
	check(r.owners[1]==2 and r.partner(1)==-1 and r.trigger_limit(1)==4,"inactive duplicate cannot act as partner")
	r.exchange(1,3)
	r.exchange(1,8)
	check(r.partner(1)==3 and r.trigger_limit(1)==5,"only a live adjacent partner raises the cap")

func combat_events(elite: bool) -> void:
	var q := 2 if elite else 1
	equip([1],elite)
	for i in 5: hit(a)
	check(not run.uses.has(1),"no stack before the sixth primary hit")
	for i in 45: hit(a)
	check(p.layers[P.HEAT]==4*q and p.layers[P.AIM]==0 and run.uses[1]==4,"dial base cap, only Redline earns layers")
	equip([1,125],elite)
	for i in 48: hit(a)
	check(p.layers[P.HEAT]==q*(4+q) and not fx.growth.enabled(1),"partner bonus changes trigger count, not amount")
	equip([126,122,15],elite)
	p.layers[P.AIM] = 55
	p.layers[P.VOLLEY] = 35
	p.compile_stats()
	for t in 6: check(not p.active(t),"minor-only terminal does not need a major")
	var pod := d.make("pod",R*455,200,a)
	for i in 4: fx.fire(Z,R,i==2,true,false,10)
	check(a.hp==3000 and b.hp==3000,"laser requires five primary shots")
	fx.fire(Z,R,false,true,false,10)
	var loss := roundi(p.base*((0.90+90*0.12) if elite else (0.60+90*0.08)))
	check(a.hp==3000-loss and b.hp==3000-loss and pod.hp==200,"one lance pierces both ships without double-counting attached pods")
	check(fx.rays.back().kind==126 and d.charge==0 and is_zero_approx(run.progress["126:"]),"lane effect is visible and never feeds gun counters")
	run.exchange(1,8)
	run.exchange(2,9)
	for i in 5: fx.fire(Z,R,false,true,false,10)
	check(a.hp==3000-loss-(9 if elite else 6),"banked inactive minor levels give no power")
	equip([106],elite)
	a.p = R.rotated(deg_to_rad(6))*400
	b.p = U*680
	var info: Dictionary = fx.fire(Z,R,false,true,false,10)
	check(info.get("guide")==a and not fx.fire(Z,-R,false,true,false,10).has("guide"),"lock only inside the forward cone")
	var v := R*1500
	var prior := v
	a.p = U*400+R*88
	for i in 24:
		v = fx.guns.steer(info,Z,v)
		check(absf(prior.angle_to(v))<=deg_to_rad(0.901) and absf(v.length()-1500)<0.02,"bounded steering with constant speed")
		prior = v
	check(is_equal_approx(absf(R.angle_to(v)),deg_to_rad(12 if elite else 8)),"finite total turn budget")
	a.p = R*120
	info = fx.fire(Z,R,false,true,false,10)
	check(fx.guns.steer(info,R*130,v)==v and is_zero_approx(info.budget),"overshot target cannot pull a shot backwards")
	equip([127],elite)
	var direct := d.spawn(d.Kind.DIRECT,R*140,U*140,3,8,180)
	var strong := d.spawn(d.Kind.ROW,R*800,U*140,8,10,180,true)
	var field := d.spawn(d.Kind.FIELD,U*440,Z,40,6,180,true)
	d.shield = 1
	d.pay(1)
	check(flight.eligible(127) and strong.remaining>0,"shield payment never calls blackout")
	d.shield = 2
	d.protected_ticks = 0
	d.hurt(4,d.Kind.DIRECT,R)
	var delay := 150 if elite else 90
	check(not direct.remaining and not strong.remaining and field.remaining>0,"blackout clears the full playfield, sparing hazards")
	check(a.stunned_until==d.time+delay and b.stunned_until==a.stunned_until,"stun is applied to both live enemies")
	var point := a.p
	var age := a.age
	var start := d.time
	for i in delay: d.begin(s,start+i+1,false)
	check(a.p==point and a.age==age,"stunned units cannot attack or move")
	d.begin(s,start+delay+1,false)
	check(a.age==age+1,"activity resumes immediately after stun")
	jump(1799)
	check(not flight.eligible(127),"blackout cooldown is 30 seconds")
	jump(1)
	check(flight.eligible(127),"blackout rearms exactly at 30 seconds")

func pulse_against_boss() -> void:
	const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
	run = Fixture.loadout(0,P.HEAT)
	run.slots[5] = run.card(127)
	run.rebuild()
	lab.campaign = run
	lab.flow.launch(run.voyage)
	lab.waiting = false
	s = lab.ship
	d = lab.sector
	d.intro = 0
	lab.fx.flight.begin()
	d.begin(s,1,false)
	d.protected_ticks = 0
	d.shield = 1
	d.hurt(3,d.Kind.DIRECT,R)
	var core := d.boss.core
	var cast := d.boss.time
	var hp := core.hp
	check(core.stunned_until==91 and cast>0,"the pulse reaches a boss in combat")
	d.begin(s,2,false)
	d.apply_damage(core,5)
	check(core.hp<hp and d.boss.time==cast,"stun pauses the boss without granting invulnerability")
	d.boss.receive(d,core,hp)
	var countdown := d.boss.transition
	d.begin(s,3,false)
	check(countdown>0 and d.boss.transition==countdown-1 and core.stunned_until<d.time,"a phase break releases the stun and runs its own clock")
	lab.fx.now = d.time
	lab.fx.step()
	check(not lab.fx.rays.any(func(f: Dictionary) -> bool: return f.get("target")==core),"no stun indicator over a new boss phase")

func linear_layers() -> void:
	var model := P.new()
	model.pieces.fill(6)
	var prior := PackedFloat64Array()
	var delta := PackedFloat64Array()
	for level: int in [0,100,200,300,400]:
		for t in 6: model.layers[t] = level
		model.layers[P.AIM] = level
		model.layers[P.VOLLEY] = level
		model.compile_stats()
		var values := PackedFloat64Array([model.attached,model.tick_damage(),model.fire_rate(true,1.0),model.shot(true,1.0),model.trail,model.bonus,model.rate,model.shield])
		if prior.size():
			for j in values.size():
				var gain := values[j]-prior[j]
				if level==100: delta.append(gain)
				check(gain>0 and is_equal_approx(gain,delta[j]),"constant gain per hundred layers %d / %d"%[j,level])
		prior = values

const Frame := preload("res://src/coop/ViewFrame.gd")

func heat_bands(rank: int) -> void:
	equip([1,19,85,31,128 if rank else 0,80],rank==2)
	# Use a larger magazine to exercise each exact cap at four heat per shot.
	p.layers[P.COOL] = 65
	p.compile_stats()
	check(is_equal_approx(p.heat,160.0) and is_zero_approx(p.no_heat),"fixed coolant fixture")
	var gate: float = [0.75,0.50,0.30][rank]
	var rounds := ceili(p.heat*gate/4.0)
	var consistent := true
	var shots := 0
	for tick in 400:
		var before := s.heat
		s.step(Z,R,true,Z)
		if not s.shot: continue
		var power := minf(1.0,before/(p.heat*gate))
		consistent = consistent and is_equal_approx(s.heat-before,4.0) and s.overloaded()==(shots+1>=rounds)
		consistent = consistent and s.salvo.size()==1 and is_equal_approx(s.salvo[0],p.shot(false,power))
		shots += 1
		if shots==rounds:
			check(is_equal_approx(s.heat/p.heat,gate),"overload at configured percentage")
			fx.recovery()
			check(fx.heat.warm and fx.cooling==(rank==0),"overload is independent from the literal 75% cooling trigger")
			lab.rings.read_ship(s,d.shield,lab.tick,true)
			check(is_equal_approx(lab.rings.overload_at,gate),"local heat marker")
			fx.drift(false)
			check(run.uses.get(80,0)==1,"drifting at the actual threshold triggers the overdrive award")
			var snap := Frame.new()
			check(snap.decode(Frame.Wire.unpack(Frame.capture(lab,390,3000),true),390) and (snap.options>>Frame.FUSE_SHIFT)&3==rank,"spectator heat marker")
		if shots>=rounds+3: break
	check(consistent and shots==rounds+3,"four heat and linear damage before and after cap at rank %d"%rank)
	var copy := Save.restore_pacts(Save.pack_pacts(p))
	check(copy.fuse_rank==rank and is_equal_approx(copy.redline(0.30),p.redline(0.30)),"fuse survives retry")
	# Crossing inside a multi-shot tick must not stamp the whole salvo hot.
	var remaining := p.heat*(1.0-gate)
	s.energy = remaining+4
	s.fire_cd = 0
	s.interval_error = 0.0
	p.rate = 12.0
	s.step(Z,R,true,Z)
	check(s.salvo.size()==2 and s.hot_start==1 and is_equal_approx(s.energy,remaining-4),"mixed hot/cold salvo")
	check(s.salvo[0]<s.salvo[1],"only the second round reaches peak power")

func ember(rank: int) -> void:
	equip([35,11,105,129 if rank else 0],rank==2)
	var path := lab.trail
	s.drift_count = 1
	s.drift_ready = true
	s.exhaust_dir = R
	path.advance(s,d,1)
	var ribbon := path.segments.back() as Sector.Trail.Segment
	var first := path.clouds.back() as Sector.Trail.Cloud
	first.center = a.p
	first.previous = a.p
	ribbon.durability = 1
	var bullet := d.spawn(d.Kind.ROW,a.p,R*100,4,10,90)
	check(is_finite(path.first_contact(bullet)),"first bullet intercepted")
	path.on_block(a.p,10)
	check(not is_finite(path.first_contact(bullet)) and path.blocks==1,"same-tick second bullet passes through")
	if not rank:
		check(not path.live() and path.covered(a.p,a.radius).is_empty(),"ordinary jet lost with durability")
		return
	check(path.live() and path.covered(a.p,a.radius).size()==1 and ribbon.durability==0,"spent jet is still a damage zone")
	var power := 1.25*(1.25 if rank==2 else 1.0)
	var damage_ := roundi(power*p.trail)
	for i in 3:
		a.trail_cd = 0
		d.burn(path)
		check(a.hp==3000-damage_*(i+1) and is_equal_approx(ribbon.power,power),"damage persists without repeated amplification")
	a.trail_cd = 0
	d.burn(path)
	check(a.hp<3000-damage_*4 and not ribbon.durability,"depleted jets still trigger Comet bursts")
	check(path.guide_to(a,60),"guided spent jet can still be redirected")
	var snap := Frame.new()
	check(snap.decode(Frame.Wire.unpack(Frame.capture(lab,394,3100),true),394),"spent ribbon decodes in spectator frame")
	var replica := Sector.Trail.new()
	snap.show_trail(replica)
	check(replica.clouds.size()==path.clouds.size() and replica.clouds[0].segment.jet and replica.clouds[0].segment.durability==0,"spectator sees spent flame")
	replica.free()
	s.drift_ready = false
	for i in 240: path.advance(s,d,2+i)
	check(path.clouds.is_empty() and path.segments.is_empty(),"spent jets exit arena normally")
	check(Save.restore_pacts(Save.pack_pacts(p)).ember_rank==rank,"ember rank survives retry")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	stock_mix()
	honor()
	pulse_against_boss()
	linear_layers()
	for rank in 3:
		heat_bands(rank)
		ember(rank)
	for elite: bool in [false,true]:
		port_events(elite)
		combat_events(elite)
	lab.queue_free()
	await get_tree().process_frame
	print("Relay checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
