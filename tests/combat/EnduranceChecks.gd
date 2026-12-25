extends Node
# Real port, flight and debrief controllers. Advance by removing targets, not
# by scripting a play style. No sample here is interpreted as a win rate.
const Lab := preload("res://src/app/Game.gd")
const Run := Lab.Run
const V := Run.Voyage
const S := Lab.Sector
const P := Run.P
const R := Vector2.RIGHT
const Z := Vector2.ZERO
var lab := Lab.new()
var count := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	count += 1
	if condition: return
	if failures<10: push_error(message)
	failures += 1

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = k
	lab.flow.handle(e)

func install(r: Run, slot: int, id: int) -> void:
	r.slots[slot] = r.card(id)
	r.pool[id] -= 1

func drafts() -> void:
	var any_badge := false
	var ordinary := false
	# Cover all nine kind/grade pairs at each stop, every credential slot,
	# both mixed contracts and three of each single kind.
	for sample: int in [48,61,98,131,146,153,178,183,221,227]:
		var r := Run.new()
		r.stock_rng.seed = 211+sample*223
		r.set_bans([1,2,5,7,9,11,16])
		for i in 5: install(r,i,[1,19,46,16,43][i])
		r.rebuild()
		check(r.p.active(P.HEAT) and r.p.active(P.COOL),"active examples")
		var hull := 1.0
		var power := 1.0
		var resist := 1.0
		for w: int in [4,8,14]:
			r.wave = w
			var tier: int = {4:3,8:5,14:6}[w]
			var bank := r.p.funds
			var b := r.burden
			check(b.offer(r) and b.choices.size()==3,"three rewards at checkpoint")
			var options := b.choices.duplicate(true)
			check(b.offer(r) and b.choices==options,"reopening cannot reroll")
			var expected := r.sample_cards(3,tier,[P.HEAT,P.COOL,P.AIM])
			var matches := 0
			var names := {}
			var kinds := {}
			var grades := {}
			var j := sample%3
			for i in 3:
				var item := b.choices[i]
				var n: int = item.id
				names[n] = true
				kinds[item.kind] = true
				grades[item.grade] = true
				check(item.wave==w and Run.DATA[n].tier==tier and n not in r.blocked and r.pool[n]>0,"stock and rank")
				check(item.percent==b.SIZE[item.kind][item.grade] and item.percent>0,"each price matches its grade")
				if n==r.TRANSFER:
					any_badge = true
					j = i
					check(w==14 and item.tag in r.transfer_pool() and not r.badge_targets(item.tag).is_empty(),"legal late credential")
					if r.p.active(item.tag): matches += 1
				else:
					if w==14: ordinary = true
					for t: int in r.available_tags(n):
						if r.p.active(t):
							matches += 1
							break
			check(names.size()==3 and kinds.size()==3 and grades.size()==3,"different choices, effects and intensities")
			check(matches>=expected.size()-int(names.has(Run.TRANSFER)),"active affiliations have priority")
			var item := b.choices[j]
			var dest := r.space()
			check(b.accept(r,j) and b.choices.is_empty(),"take one")
			check(r.p.funds==bank and not b.accept(r,j) and not b.offer(r),"free once")
			if item.id==r.TRANSFER:
				check(r.at(dest)==r.TRANSFER and r.slots[dest].badge==item.tag and r.pending.is_empty(),"credential waits in cargo")
				var target: int = r.transfer_targets(dest)[0]
				check(r.transfer(dest,target) and item.tag in r.tags(target),"credential adds chosen affiliation")
			while r.pending.size(): r.choose(0)
			match int(item.kind):
				0: hull *= 1+item.percent*0.01
				1: power *= 1+item.percent*0.01
				2: resist *= 1-item.percent*0.01
			var plan := V.new(w+1,r.fleet_rng,"",b)
			for k: String in ["S","p","R","O"]:
				check(plan.hp(k)==roundi(V.Stats.ROWS[k][V.Stats.HP]*V.HULL_CURVE[w+1]*hull),"independent hull product")
				check(is_equal_approx(plan.damage(k),V.Stats.ROWS[k][V.Stats.DAMAGE]*V.HIT_CURVE[w+1]*power),"independent damage product")
			check(is_equal_approx(plan.received,resist),"independent mitigation product")
		check(r.burden.history.size()==3 and not r.burden.required(15),"no fourth contract")
	check(any_badge and ordinary,"credential optional")
	var blank := Run.new()
	blank.wave = 14
	check(blank.burden.offer(blank),"fallback when all pacts inactive")
	for item in blank.burden.choices:
		check(item.id!=Run.TRANSFER,"no unusable badge offered on empty ship")
	var arena := S.new()
	var proposal := V.new(1,blank.fleet_rng)
	proposal.received = 0.81
	arena.setup(proposal)
	var target := arena.units[0]
	var hp := target.hp
	for i in 100: arena.apply_damage(target,1,true,S.Source.DOT)
	check(hp-target.hp==81 and arena.ledger.dealt==81,"fractional resistance applies once across ticks")
	arena.apply_damage(target,1,true,S.Source.DOT)
	var remainder := target.fraction
	target.exposed = 1
	var prior := target.hp
	arena.apply_damage(target,10,true,S.Source.DOT)
	check(prior-target.hp==10 and is_equal_approx(target.fraction,remainder),"exposure bypasses prism without spending rounding credit")
	target.exposed = 0
	arena.apply_damage(target,1,true,S.Source.DOT)
	check(prior-target.hp==11 and is_equal_approx(target.fraction,0.62),"prism resumes with prior credit")
	arena.apply_damage(target,100000,true,S.Source.SIDE)
	check(target.hp==0 and arena.ledger.dealt==hp,"do not count overkill")

func pressure_rules() -> void:
	var b := V.Ordeals.new()
	check(b.SIZE==[[6,10,14],[5,9,13],[6,10,14]],"three selectable burden scales")
	check("非暴露" in preload("res://src/ui/CampaignText.gd").ordeal({"kind":2,"percent":14}),"prism offer mentions its counter")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1789
	var first := {}
	var recurring := true
	for i in 19000:
		var schedule := V.draw_bosses(rng)
		first[schedule[0]] = first.get(schedule[0],0)+1
		var unique := {}
		for k: String in schedule: unique[k] = true
		if unique.size()!=4: recurring = false
	check(recurring and first.size()==7,"opening weights preserve seven contenders and no repeats")
	for key: String in V.Stats.BOSSES:
		check(abs(first[key]-(2000 if key in ["D","O"] else 3000))<240,"opening pool weight "+key)
	var v := V.new(4,rng,"K",b)
	v.received = 0.86
	v.groups = PackedStringArray(["K"])
	var sector := S.new()
	sector.setup(v)
	var core := sector.boss.core
	sector.intro = 0
	sector.boss.time = 1
	core.guard = 0
	var start := core.hp
	sector.apply_damage(core,100,false,S.Source.MAIN)
	check(start-core.hp==86,"prism applies to a protected boss")
	core.exposed = 60
	sector.hit_unit(core,core.p,R,false,100,S.Source.MAIN)
	check(start-core.hp==228,"exposed boss gets full 142 percent, no prism")
	core.exposed = 0
	sector.apply_damage(core,100,false,S.Source.DOT)
	check(start-core.hp==314,"boss prism returns after exposure")

func award_ui() -> void:
	var f := lab.flow
	var dock := f.dock
	for scenario in 4:
		f.title()
		var r := Run.new()
		lab.campaign = r
		r.tier = 5
		r.wave = 3
		f.rest()
		if scenario in [0,3]:
			for i in range(8,18): install(r,i,[1,2,3,5,6,7,8,10,11,14][i-8])
		dock.execute("launch")
		lab.sector.finished = true
		f._choose(0)
		var item := r.burden.choices[0]
		var j: int = item.id
		var locked := r.offers.duplicate()
		var frozen := r.frozen
		key(KEY_R)
		key(KEY_F)
		dock.execute("launch")
		check(dock.drafting and locked==r.offers and r.frozen==frozen and r.wave==4,"no market while selecting")
		dock.execute("reward 0")
		check(dock.modal=="插件档案" and dock.current==j,"reward inspection")
		key(KEY_ESCAPE)
		if scenario in [0,3]:
			var old := r.slots.duplicate(true)
			dock.execute("claim 0")
			check(r.waiting.size()==1 and r.waiting[0].id==j and r.slots==old and not dock.modal_open(),"full hold never overwrites another card")
			if scenario==0:
				r.exchange(9,0)
				check(r.at(9)==j and r.at(0)==old[9].id and r.waiting.is_empty(),"making space auto-claims a prize")
			else:
				var reserved: int = r.pool[j]
				dock.execute("launch")
				check(r.waiting.is_empty() and r.slots==old and r.pool[j]==reserved+1,"launch forfeits an unclaimed prize and returns reserved stock")
		elif scenario==1:
			install(r,8,j)
			install(r,9,j)
			r.rebuild()
			dock.execute("claim 0")
			check(r.wave==4 and r.pending.size() and dock.drafting and r.slots[8].elite,"award can trigger triple discovery")
			while r.pending.size(): dock.execute("choice 0")
		else:
			key(KEY_RIGHT)
			key(KEY_ENTER)
			check(r.burden.history[0].id!=j,"keyboard claim respects selection")
		check(r.wave==5 and r.burden.history.size()==1 and not dock.drafting,"only one port advance")
	f.title()

func hostiles(d: S) -> Array[S.Unit]:
	var list: Array[S.Unit] = []
	for u in d.units:
		if d._main(u) and u.hp>0 and (not d.boss or d.boss.core!=u): list.append(u)
	return list

func endless_debt() -> void:
	const Checkpoint := preload("res://src/persistence/Checkpoint.gd")
	var r := Run.new()
	r.set_bans([1,2,5,7,9,11,16])
	r.wave = 14
	r.defense = r.defense_limit()
	r.tier = 6
	install(r,0,76)
	install(r,1,119)
	lab.campaign = r
	lab.flow.rest()
	lab.flow.dock.execute("launch")
	lab.duel.finished = true
	lab.flow._choose(0)
	lab.flow.dock.execute("launch")
	var d := lab.sector
	d.intro = 0
	d.pulse = 3
	d.base_ticks = 3
	var shield := d.shield
	d.hurt(16,S.Kind.ROW,R)
	check(lab.fx.flight.deferred==8 and lab.fx.flight.owed==8 and d.shield==shield,"new damage is deferred in endless")
	for u in hostiles(d): d.kill(u)
	lab.advance(Z,R,false,Z)
	check(d.voyage.endless==2 and lab.fx.flight.deferred==8 and lab.fx.flight.owed==8,"endless transfer retains both debts")
	var legacy := r.transition.duplicate(true)
	legacy.motion.erase("drift_windup")
	lab.restore_endless(legacy)
	check(lab.ship.drift_windup==0,"older endless checkpoints start without a pending drift")
	var restored := Checkpoint.restore(Checkpoint.capture(r,"battle"))
	check(restored!=null,"endless checkpoint can be loaded")
	if not restored: return
	lab.flow.session.restore(restored,"battle")
	d = lab.sector
	var flight := lab.fx.flight
	check(flight.deferred==8 and flight.owed==8 and flight.due==240,"endless reload retains both debts and deadline")
	for i in 3: lab.advance(Z,R,false,Z)
	check(flight.deferred==0 and d.shield==shield-8,"fresh clock damage lands when overdrive ends")
	lab.tick = flight.due
	flight.begin()
	flight.begin()
	check(d.shield==shield-16 and restored.ledger.extra_taken==16,"fresh note is paid exactly once")
	lab.flow.title()

func endless() -> void:
	var f := lab.flow
	var dock := f.dock
	var r := Run.new()
	r.fleet_rng.seed = 76321
	r.wave = 14
	r.defense = r.defense_limit()
	r.tier = 6
	r.burden.hull = 1.11
	r.burden.power = 1.13
	r.burden.received = 0.96
	r.ledger.dealt = 741
	r.ledger.bosses = 4
	r.ledger.taken = 9.25
	for i in 4: install(r,i,[1,19,46,93][i])
	install(r,8,35)
	install(r,9,5)
	r.p.layers[P.HEAT] = 245
	r.p.layers[P.ASH] = 32
	lab.campaign = r
	f.rest()
	dock.execute("launch")
	var duel := lab.duel
	duel.finished = true
	duel.armor = 46
	duel.shield = 12.5
	duel.safe_ticks = 37
	duel.charge = 41
	lab.ship.fuel = 11.5
	lab.ship.energy = duel.pacts.heat*0.13
	lab.ship.fire_cd = 7
	lab.fx.now = 50
	lab.fx.cooldown[93] = 180
	lab.fx.flight.cooldown[119] = 377
	lab.fx.flight.owed = 4
	lab.fx.flight.due = 55
	lab.fx.flight.receipts = 2
	lab.fx.flight.deferred = 12
	f._choose(0)
	check(r.fitting and not r.endless and dock.visible and not dock.arrival.visible,"one post-game fitting period")
	for field: String in ["deferred","owed","due","paid"]:
		check(not r.transition.effects.has(field),"no refit debt field "+field)
	# A refit saved before this rule changed may still contain both kinds of debt.
	r.transition.effects.merge({"deferred":12.0,"owed":4.0,"due":5,"paid":2})
	check(not r.final_fit(lab.ship,duel),"no double fitting")
	var funds := r.p.funds
	var stock := r.pool.duplicate()
	var merchandise := r.offers.duplicate()
	var cargo := r.slots.duplicate(true)
	var frozen := r.frozen
	var layers := r.p.layers.duplicate()
	for action: String in ["roll","lock","up","offer 0","sell","dispatch","trade 9","ledger","config 28"]:
		dock.execute(action)
	r.buy(0)
	r.sell(0)
	r.upgrade()
	r.refresh()
	r.enter()
	r.leave()
	r.award(1)
	key(KEY_R)
	key(KEY_F)
	check(r.p.funds==funds and r.pool==stock and r.offers==merchandise and r.frozen==frozen,"refit does not touch shop")
	check(r.slots==cargo and not r.refit() and not r.redeem(),"no sale or rescue in refit")
	r.exchange(7,8)
	check(r.at(7)==35 and not r.at(8),"free re-equipment")
	cargo = r.slots.duplicate(true)
	dock.execute("launch")
	var d := lab.sector
	check(r.endless and not r.fitting and not r.seal() and not dock.visible and d.voyage==r.voyage,"lock the fitting once")
	check(d.armor==46 and d.shield==12.5 and d.safe_ticks==37 and d.charge==41,"hull, delay and charge carried over")
	check(lab.ship.fuel==11.5 and is_equal_approx(lab.ship.energy/r.p.heat,0.13) and lab.ship.fire_cd==7,"no refuel, heat reset or fire reset")
	check(lab.fx.cooldown.get(93)==130 and lab.fx.flight.cooldown.get(119)==327,"no free cooldown on refit")
	var flight := lab.fx.flight
	check(flight.deferred==0 and flight.owed==0 and flight.due==-1 and flight.receipts==0,"ignore old refit debts")
	lab.tick = 5
	flight.begin()
	flight.unspool()
	check(d.shield==12.5 and r.ledger.extra_taken==0 and r.ledger.taken==9.25,"old damage stays in the campaign")
	r.exchange(0,9)
	r.sell(1)
	r.refresh()
	r.p.grant(P.ASH,50,true)
	r.award(1)
	r.tick(34,1,1,"enemy")
	check(r.slots==cargo and r.p.layers==layers and r.progress.is_empty(),"locked ship, locked layers")
	check(not r.tick(93,3) and not r.tick(93,3) and r.tick(93,3),"combat counters still advance without stack awards")
	lab.fx.cooldown.clear()
	d.intro = 0
	var first := d.units[0]
	first.p = R*410
	first.guard = 0
	first.face = R
	var hp := first.hp
	lab.fx.now = lab.tick
	for i in 3: lab.fx.block(Z,i,R,true)
	check(not lab.fx.exhaust.ember.is_empty(),"third interception arms the countershot")
	for step in 12:
		if step==11:
			check(first.hp==hp and r.ledger.extra_dealt==0,"windup cannot book early damage")
		lab.tick += 1
		lab.fx.now = lab.tick
		lab.fx.step()
	check(first.hp<hp and r.ledger.extra_dealt>0 and r.ledger.dealt==741+r.ledger.extra_dealt,"live interception attack and ledger")
	check(r.p.layers==layers and lab.fx.gains.is_empty(),"interceptions do not give layers")
	var random_bosses := {}
	var id := d.get_instance_id()
	var expected_score := 0
	var score_rate := 1.0
	var damage_rate := 1.13
	for i in range(1,21):
		var v := d.voyage
		var kills := floori((i-1)/4.0)
		check(i==r.ledger.extra_wave and v.endless==i and v==r.voyage and v.cleared==kills,"seamless counter")
		check(is_equal_approx(v.hull_scale/V.HULL_CURVE[15],1+0.18*kills+0.012*kills*kills),"hull growth only after boss")
		check(is_equal_approx(v.hit_scale/V.HIT_CURVE[15],1+0.1*kills),"attack growth only after boss")
		check(v.received==0.96 and v.bonus_hull==1.11 and is_equal_approx(v.bonus_damage,damage_rate),"burdens retained independently")
		var shield := d.shield
		var armor := d.armor
		d.intro = 0
		if i%4==0:
			check(d.boss and d.boss.core.k==v.boss_key and v.enhanced==(kills>=2),"scheduled random boss")
			random_bosses[v.boss_key] = true
			for frame in 56: d.reinforce(lab.ship)
			check(d.incoming_at.size()==2 and hostiles(d).is_empty(),"safe arrival warning before adds")
			for frame in 60: d.reinforce(lab.ship)
			check(hostiles(d).size()==2 and hostiles(d)[0].guard==30,"first reinforcements")
			for frame in d.REINFORCE_TICKS: d.reinforce(lab.ship)
			check(hostiles(d).size()==4,"renewed reinforcements")
			for frame in d.REINFORCE_TICKS*2: d.reinforce(lab.ship)
			check(hostiles(d).size()==d.ADD_CAP,"cap simultaneous escorts")
			var boss := d.boss.core
			var before_retreat := r.ledger.dealt
			d.kill(boss)
			d.kill(boss)
			d.resolve(lab.ship,lab.ship.pos)
			expected_score += roundi(100.0*v.hull_scale*v.hit_scale*score_rate)
			check(d.voyage==v and d.finished and d.incoming_at.is_empty() and r.ledger.extra_bosses==kills+1,"boss counted once")
			check(d.escorts()==0 and hostiles(d).is_empty() and r.ledger.dealt==before_retreat,"escorts withdraw without credit")
			check(r.ledger.score==expected_score and r.ledger.awards.size()==kills+1,"boss, not escorts, scores one receipt")
			lab._present_combat_cues()
			lab._finish_combat()
			lab._process(lab.feedback.finish_delay)
			await get_tree().process_frame
			check(dock.visible and dock.drafting and r.burden.choices.size()==3,"challenge after the boss finale")
			var grade := kills%3
			score_rate *= 1.0+0.05*(grade+1)
			damage_rate *= 1.05+0.04*grade
			for tag: int in P.NAMES.size():
				if tag not in [P.SOLO,P.SEAT] and r.p.active(tag): layers[tag] += 5*(grade+1)
			dock.execute("claim %d"%grade)
			d = lab.sector
			id = d.get_instance_id()
			check(not dock.visible and r.burden.choices.is_empty() and r.burden.history.size()==kills+1,"choice launches next wave once")
			check(is_equal_approx(r.burden.power,damage_rate) and is_equal_approx(d.voyage.score_rate,score_rate),"new terms apply to next wave")
		else:
			check(d.boss==null and hostiles(d).size()>=4 and hostiles(d).size()<=6,"multiple random hulls")
			for u in hostiles(d): d.kill(u)
			d.resolve(lab.ship,lab.ship.pos)
			check(r.ledger.score==expected_score,"ordinary endless waves give no points")
		check(not d.finished and lab.sector.get_instance_id()==id and d.voyage.endless==i+1,"no port or reset between waves")
		check(d.shield==shield and d.armor==armor and r.p.layers==layers and r.slots==cargo,"no settlement or free healing")
	check(random_bosses.size()>=2 and r.ledger.bosses==9 and r.ledger.extra_bosses==5,"separate campaign and endless boss counters")
	d.intro = 0
	d.protected_ticks = 0
	var remaining := d.shield+d.armor
	r.defense = 1
	d.hurt(2000,S.Kind.FIELD,R)
	d.resolve(lab.ship,lab.ship.pos)
	r.breach(d)
	check(d.finished and d.armor==0 and f.exhausted() and not f.can_refit(),"destruction is final")
	check(r.ledger.extra_taken==remaining and r.ledger.taken==9.25+remaining,"only actual damage after overkill")
	f.retry()
	check(d==lab.sector and d.finished and not r.redeem() and not r.rescues,"no rescue from a key binding")
	f._choose(0)
	check(lab.menu and not lab.campaign,"leave final tally")

# Follow every actual handoff in sequence, including both recovery paths.
# Removing a wave directly isolates routing and accounting from player skill.
func all_ports() -> void:
	var f := lab.flow
	f.title()
	f.begin_voyage()
	var r := lab.campaign
	check(r.ledger.audit==null,"normal desktop launch is opt-in")
	var audit := S.Journal.Audit.new()
	r.ledger.audit = audit
	r.stock_rng.seed = 562840
	r.fleet_rng.seed = 71993
	key(KEY_ENTER)
	check(f.bans.selecting,"strategy selection follows the rolled pool")
	key(KEY_ENTER)
	var seen := []
	var contracts := 0
	for wave in range(1,16):
		check(f.dock.visible and not f.dock.drafting and r.wave==wave and not r.fitting,"one rest per wave %d"%wave)
		f.dock.arrival.finish()
		var plan := r.voyage
		var stock := r.offers.duplicate()
		check(plan.id==wave and r.burden.history.size()==contracts,"correct contract count %d"%wave)
		check(plan.bonus_hull==r.burden.hull and plan.bonus_damage==r.burden.power and plan.received==r.burden.received,"burden applied on entry %d"%wave)
		if wave in V.BOSS:
			check(plan.boss_key not in seen and plan.enhanced==(wave==15),"unrepeated boss")
			seen.append(plan.boss_key)
		f.dock.execute("launch")
		var d := lab.sector
		check(d.voyage==plan and d.ledger==r.ledger,"battle owns correct plan and log")
		check(d.audit==audit and audit.row.wave==wave and audit.row.ticks==0 and not audit.persist,"fresh in-memory flight record")
		lab.waiting = false
		if wave==15:
			d.intro = 0
			d.protected_ticks = 0
			d.hurt(5000,S.Kind.FIELD,R)
			lab.advance(Z,R,false,Z)
			check(d.finished and not f.can_refit() and r.ledger.taken>0 and r.last_loss==10,"final defeat costs ten defense")
			check(audit.last.outcome=="lost" and audit.last.enemy_armor>0 and audit.row.is_empty(),"lost attempt logged exactly once")
			lab.feedback.finish_delay = 0
			var reserve := r.defense
			f.after_breach()
			check(r.voyage==plan and stock==r.offers and not f.dock.drafting,"same plan and stock after return")
			f.dock.execute("launch")
			d = lab.sector
			lab.waiting = false
			check(not d.finished and d.voyage==plan and r.defense==reserve and r.burden.history.size()==contracts,"regroup keeps burden and depleted defense")
		for batch in d.waves.size():
			d.intro = 0
			d.protected_ticks = 99
			lab.advance(Z,R,false,Z)
			check(not d.finished and d.wave==batch,"phase entered %d/%d"%[wave,batch])
			preload("res://tests/fixtures/BuildFixture.gd").clear_stream(d)
			for u in d.units:
				if not d._main(u): continue
				if u.k in d.BOSSES: check(u.cap==plan.hp(u.k) and u.k==plan.boss_key,"same actual draw")
				d.kill(u)
			lab.advance(Z,R,false,Z)
			check(d.finished==(batch+1==d.waves.size()),"all hulls required")
		lab.feedback.finish_delay = 0
		check(r.ledger.bosses==seen.size(),"boss ledger %d"%wave)
		check(audit.last.outcome=="cleared" and audit.last.boss==plan.boss_key and audit.last.ticks==2*d.waves.size(),"separate wave log without downtime")
		check(audit.last.boss_ticks==(1 if plan.boss_key else 0),"only live boss ticks")
		f._choose(0)
		if wave in [4,8,14]:
			check(r.wave==wave and f.dock.drafting and r.burden.choices.size()==3,"claim before next shop")
			var index := 0
			if r.burden.choices[index].id==Run.TRANSFER: index = 1
			var n: int = r.burden.choices[index].id
			f.dock.execute("claim %d"%index)
			while r.pending.size(): f.dock.execute("choice 0")
			contracts += 1
			check(r.normals(n).size()==1 and r.burden.history.size()==contracts and not r.burden.required(wave),"permanent award exactly once")
	check(f.dock.visible and r.fitting and contracts==3 and seen==r.schedule and r.ledger.bosses==4,"four bosses then one last fit")
	check(r.ledger.taken>0 and r.rescues==0,"regroup retains battle statistics")
	var slots := r.slots.duplicate(true)
	f.dock.execute("launch")
	lab.waiting = false
	var d := lab.sector
	check(r.endless and d.ledger.bosses==4 and d.ledger.extra_wave==1 and r.slots==slots and r.burden.history.size()==3,"one-way handoff")
	check(not d.audit and audit.serial==16 and audit.row.is_empty(),"no endless samples in the fifteen-wave dataset")
	check(d.voyage.bonus_hull==r.burden.hull and d.voyage.received==r.burden.received and d.voyage.bonus_damage==r.burden.power,"all three contracts in endless")
	d.intro = 0
	d.protected_ticks = 0
	r.defense = 1
	d.hurt(5000,S.Kind.FIELD,R)
	lab.advance(Z,R,false,Z)
	lab.feedback.finish_delay = 0
	f._choose(1)
	if f.session.prompt=="lesson": f.session.decide(1)
	check(f.session.prompt=="difficulty","a new run after defeat offers a difficulty choice")
	key(KEY_ENTER)
	check(f.bans.visible and r!=lab.campaign and not lab.campaign.ledger.bosses and not lab.campaign.burden.history.size(),"new flight resets both ledgers")
	key(KEY_ESCAPE)

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.set_physics_process(false)
	lab.set_process(false)
	lab.fixed_view = true
	key(KEY_U)
	check(lab.flow.notes.visible and not lab.flow.hero.visible,"title log opens over the menu")
	pressure_rules()
	key(KEY_ESCAPE)
	check(not lab.flow.notes.visible and lab.flow.hero.visible,"close log")
	drafts()
	award_ui()
	all_ports()
	await endless()
	endless_debt()
	lab.queue_free()
	await get_tree().process_frame
	print("Endurance checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
