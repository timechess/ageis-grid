extends "TriggerChecks.gd"
# Direct port and flight event fixtures. No shop bot or timed pilot.

func port_with(cards: Dictionary, tier: int, elite: bool) -> Run:
	var r := Run.new()
	r.wave = 10
	r.tier = tier
	r.p.funds = 30
	for i: int in cards:
		r.slots[i] = r.card(cards[i],elite)
		r.pool[cards[i]] -= 3 if elite else 1
	r.rebuild()
	r.refill(false)
	return r

func list_offer(r: Run, slot: int, n: int) -> void:
	if r.offers[slot]!=n: r.replace_offer(slot,n)

func inventory(r: Run) -> bool:
	var used := {}
	for n in r.offers:
		if n: used[n] = int(used.get(n,0))+1
	for i in r.slots.size():
		var n := r.at(i)
		if n: used[n] = int(used.get(n,0))+r.stock_count(i)
	for prize in r.waiting:
		if prize.stock: used[prize.id] = int(used.get(prize.id,0))+1
	for n in range(1,r.DATA.size()):
		var want := 0 if n in r.blocked else Run.Stock.supply(n)
		if r.pool[n]<0 or want!=r.pool[n]+int(used.get(n,0)): return false
	return true

func chained_discovery() -> void:
	const Save := preload("res://src/persistence/Checkpoint.gd")
	var r := Run.new()
	r.set_bans([1,3,4,8,9,14,16])
	r.wave = 12
	r.tier = 6
	r.schedule = Run.Voyage.draw_bosses(r.fleet_rng)
	r.voyage = Run.Voyage.new(r.wave,r.fleet_rng)
	r.p.funds = 10
	var held := {0:1,8:1,9:42,10:56,11:56,12:38,13:38}
	for i: int in held:
		r.slots[i] = r.card(held[i],false)
		r.pool[held[i]] -= 1
	r.rebuild()
	r.offers.resize(6)
	var shelf := [1,85,103,23,106,13]
	for i in shelf.size(): list_offer(r,i,shelf[i])
	r.stock_rng.seed = 243
	var upgraded := Save.restore(Save.capture(r,"dock"))
	r.buy(0)
	r.choose(0)
	check(r.pending[1].choices==[117,38,56] and r.pool[38]==1 and inventory(r),"nested discovery initially shares the last copy")
	r.choose(1)
	check(r.pending[0].choices==[117,56] and r.pending[0].left==1 and inventory(r),"the previous claim removed only the exhausted model")
	var old := Save.capture(r,"dock")
	old.pending[0].choices = [117,38,56]
	var loaded := Save.restore(old)
	check(loaded.pending[0].choices==[117,56] and loaded.stock_rng.state==r.stock_rng.state,"restoring an old discovery keeps valid choices without rerolling")
	loaded.choose(1)
	check(loaded.normals(56).size()==1 and loaded.pending.size()==1 and inventory(loaded),"second visible claim grants the selected model")
	r.choose(0)
	check(r.normals(117).size()==1 and r.pending[0].choices==[80,84,73] and inventory(r),"later discoveries keep their original order")
	old.pending[0].choices = [38]
	loaded = Save.restore(old)
	check(loaded.pending.size()==2 and loaded.pending[0].choices.size()==3 and 38 not in loaded.pending[0].choices,"an entirely sold-out discovery gets a new same-tier selection")
	# Two successive triples can each spend an elite Second Discovery.
	upgraded.slots[9] = upgraded.card(42,true)
	upgraded.slots[14] = upgraded.card(42,true)
	upgraded.pool[42] -= 5
	upgraded.rebuild()
	upgraded.buy(0)
	upgraded.choose(0)
	upgraded.choose(1)
	check(upgraded.pending[1].left==3 and not upgraded.pool[38] and inventory(upgraded),"second elite discovery owes three picks after the last copy is taken")
	upgraded.choose(0)
	var next: Dictionary = upgraded.pending[0]
	check(next.left==3 and next.choices.size()==3 and next.choices.slice(0,2)==[117,56] and 38 not in next.choices,"replace only the missing pick without discarding the two valid ones")
	if next.left==3:
		var replacement: int = next.choices[2]
		check(replacement not in [117,56] and upgraded.DATA[replacement].tier==6,"replacement is a different model at the same tier")
		for i in 3: upgraded.choose(0)
		check(upgraded.pending[0].choices==[80,84,73] and inventory(upgraded),"all three picks delivered before the following discovery")

func relay_opening(elite: bool) -> void:
	var front := preload("res://src/coop/Front.gd").new()
	var state := {"seq":1,"field":[110],"ships":{110:{"k":"S","prize":0}},"wounds":{}}
	equip([103],elite)
	d.battle = 600
	front.enter(d,s,state)
	flight.begin()
	check(d.battle==0 and not flight.opening_hits,"relay resets both parts of the opening hit window")
	for i in 5:
		d.battle += 20 if not i else 10
		hit(d.units[0])
	check(d.charge==(40 if elite else 28),"103 grants only four hits in the new relay batch")
	state.field.append(111)
	state.ships[111] = {"k":"T","prize":0}
	front.sync(d,s,state)
	flight.begin()
	check(d.battle==60 and flight.opening_hits==4,"reserve reinforcements do not restart the window")

func market_items(elite: bool) -> void:
	var q := 2 if elite else 1
	var r := port_with({},1,false)
	list_offer(r,0,4)
	var other := r.offers[1]
	r.frozen = true
	r.buy(0)
	check(not r.has(4) and r.pending[0].type==4 and not r.offers[0],"4 selection comes before discovery")
	var choice: int = r.pending[0].choices[0]
	r.choose(0)
	while r.pending.size(): r.choose(0)
	check(r.offers[0]==choice and r.offers[1]==other and r.price(0)==1 and inventory(r),"4 uses empty shelf and price floor")
	r.p.funds = 0
	r.buy(0)
	check(r.price(0)==1 and r.offers[0]==choice,"4 failed purchase preserves discount")
	r.refill(false)
	check(r.price(0)==1 and r.offers[0]==choice and inventory(r),"4 frozen discount follows the same item")
	r.p.funds = 10
	r.buy(0)
	check(not r.discounts.has(0) and inventory(r),"4 spent discount removed")
	r = port_with({},2,false)
	list_offer(r,1,9)
	r.buy(1)
	var orders := []
	while r.pending.size():
		if r.pending[0].type==9: orders.append(r.pending[0].choices[0])
		r.choose(0)
	r.leave()
	r.reset_battle()
	r.enter()
	check(r.p.free==1 and r.orders==orders,"9 carries the reserved offer and its free roll through a restart and arrival")
	var funds := r.p.funds
	r.refresh()
	check(not r.has(9) and orders.size()==1 and r.p.funds==funds and r.paid_rolls==0,"9 covers one refresh")
	for i in orders.size(): check(r.offers[i]==orders[i],"9 orders have priority")
	check(inventory(r) and r.orders.is_empty() and r.receipts.get(0)==9,"9 redeems exactly once")
	r = port_with({6:21,2:50},6,elite)
	list_offer(r,0,105)
	list_offer(r,1,78)
	r.keep.assign([0,1])
	r.refresh()
	check(not r.has(21) and r.price(0)==1 and r.discounts.size()==q,"21 keeps and discounts the permitted count")
	r.buy(0)
	check(not r.uses.has(50),"50 cannot be spent on an already minimum price")
	list_offer(r,1,78)
	var paid := r.price(1)
	r.buy(1)
	check(paid==maxi(1,4-int(elite)-q) and r.uses.has(50),"50 is consumed only for an actual cut")
	r.refresh()
	check(r.discounts.is_empty() and inventory(r),"21 no discount after reroll")
	r = port_with({8:42,9:1,10:1},3,false)
	list_offer(r,2,1)
	r.buy(2)
	check(r.pending[0].type==0 and r.pending[0].left==2 and not r.has(42) and inventory(r),"42 opens two claims and is consumed")
	var initial: Array = r.pending[0].choices.duplicate()
	r.choose(0)
	check(r.pending[0].choices==initial.slice(1) and r.pending[0].left==1 and inventory(r),"a claim removes only its chosen item")
	r.choose(1)
	check(not r.pending.size() and r.normals(initial[0]).size()==1 and r.normals(initial[2]).size()==1 and inventory(r),"42 may select any two distinct cards")
	for i in 3:
		list_offer(r,0,85)
		r.buy(0)
	check(r.triples==2 and r.pending[0].left==1 and r.uses[42]==1,"42 does not repeat on the next discovery")
	r.choose(0)
	r = port_with({8:59,9:1,10:62},5,elite)
	var desk := lab.flow.dock
	desk.r = r
	if elite:
		desk.execute("trade 9")
		check(r.pending.is_empty() and inventory(r),"59 cannot consume an elite")
		r.pool[r.at(9)] += 2
		r.slots[9] = r.card(1)
		r.rebuild()
	var prior_rng := r.stock_rng.state
	desk.execute("trade 9")
	if elite:
		var ids: Array = r.pending[0].choices.duplicate()
		desk.execute("reselect")
		check(r.pending.is_empty() and r.stock_rng.state==prior_rng and r.at(9)==1 and r.has(59),"59 back returns to source without a purchase or new draw")
		desk.execute("trade 9")
		check(r.pending[0].choices==ids and ids.size()==2,"elite 59 previews two stable candidates")
		for n: int in ids: check(r.DATA[n].tier==2 and P.HEAT in r.DATA[n].tags,"59 ranks up within the same major")
		r.choose(0)
	else:
		check(r.pending.is_empty() and r.DATA[r.at(9)].tier==2 and P.HEAT in r.printed(9),"normal 59 immediately exchanges within its major")
	check(inventory(r) and not r.has(59) and r.uses.get(59,0)==1 and r.stock_rng.state!=prior_rng,"59 commits the draw and conserves inventory")
	desk.execute("trade 9")
	check(not r.pending.size(),"59 cannot trade twice")
	r = port_with({8:59,9:62},6,elite)
	if elite:
		r.pool[r.at(9)] += 2
		r.slots[9] = r.card(62)
		r.rebuild()
	desk.r = r
	var copies: int = r.pool[80]
	var before_trade := r.stock_rng.state
	r.pool[80] = 0
	desk.configure(59)
	desk.execute("trade 9")
	check(desk.options.is_empty() and r.pending.is_empty() and r.has(59) and r.stock_rng.state==before_trade,"59 omits out-of-stock targets without consuming or rolling")
	r.pool[80] = copies
	desk.execute("trade 9")
	if elite: r.choose(0)
	check(r.at(9)==80,"59 sixth tier has only the other major model")
	check(inventory(r),"59 at the cap conserves stock")
	r = port_with({0:1,1:19,2:92,8:82},6,elite)
	r.dispatch(82,P.HEAT)
	r.leave()
	r.enter()
	check(r.has(82) and r.config.get(82)==P.HEAT and not r.receipts.has(0),"arrival keeps an unpaid Relic Hunt without spending it")
	r.p.free = 1
	r.refresh()
	check(not r.uses.has(82) and r.config.get(82)==P.HEAT and r.note.is_empty(),"82 in cargo preserves orders on free rolls")
	r.refresh()
	for j in q: check(r.offers[j] in [62,80],"82 produces a real on-tier option")
	check(not r.has(82) and r.uses[82]==1 and (not elite or r.offers[0]!=r.offers[1]) and inventory(r),"82 stocks distinct models")
	r.refresh()
	check(r.uses[82]==1 and inventory(r),"82 single use")
	r = port_with({0:1,1:19,2:92,6:82},6,elite)
	r.config[82] = P.TIME
	r.refresh()
	check(not r.uses.has(82) and inventory(r),"82 cannot force an inactive major")
	r.exchange(6,9)
	check(r.has(82) and r.config.has(82),"82 orders stay on board when moved")
	r.sell(9)
	check(not r.config.has(82) and inventory(r),"82 sale clears the dispatch target")
	r = port_with({6:21},3,elite)
	r.keep.assign([0])
	r.frozen = true
	var marked := r.offers[0]
	r.leave()
	r.enter()
	check(r.has(21) and r.keep==[0] and r.offers[0]==marked,"a frozen offer keeps its mark across docks")
	r.leave()
	r.enter()
	check(r.has(21) and r.keep==[0] and r.offers[0]==marked,"arrival also respects a single berth mark on an unfrozen shelf")
	r.toggle_mark(1)
	check(r.keep==([0,1] if elite else [1]),"selecting another item updates the mark directly")
	r.toggle_mark(2)
	check(r.keep==([1,2] if elite else [2]),"a full reservation shifts to the new target")
	var last := r.offers[2]
	r.leave()
	r.enter()
	r.refresh()
	check(not r.has(21) and r.keep.is_empty() and r.offers[2]==last and r.discounts.size()==q and inventory(r),"21 is spent only on the next manual roll")
	r = port_with({6:21},3,elite)
	r.toggle_mark(0)
	r.sell(6)
	check(r.keep.is_empty() and inventory(r),"21 sold card no longer marks the shelf")
	r = port_with({6:83,7:118,0:1,1:85,2:19,3:92,4:5,5:2},6,elite)
	r.p.layers[P.SHARE] = 8
	r.leave()
	check(r.p.layers[P.SHARE]>10 and r.gains[118]==(22 if elite else 16)+r.p.gift_layers(),"83 enhances actual settlement on this departure")

func triggers(elite: bool) -> void:
	equip([5,78,80,19,92],elite)
	s.energy = p.heat*0.25
	s.fuel = p.fuel
	fx.ignite()
	check(not run.uses.has(5) and not run.uses.has(80),"plain ignition gives no drift stacks")
	s.perfect_turn = false
	fx.drift(false)
	check(not p.layers[P.FLAME] and run.uses[80]==1,"80 accepts only a real hot drift")
	s.perfect_turn = true
	s.fuel = p.fuel*0.5-0.01
	fx.drift(false)
	check(run.uses[5]==1 and not run.uses.has(78),"5 perfect, 78 resource shortfall")
	s.fuel = p.fuel*0.5
	fx.drift(false)
	check(run.uses[5]==2 and run.uses[78]==1,"78 inclusive fuel edge")
	equip([43,10,16,19],elite)
	for j in 5: d.hit_unit(a,a.p,R,false,1,P.Source.MAIN)
	check(not run.uses.has(43),"43 waits for six marks")
	d.hit_unit(a,a.p,R,false,1,P.Source.MAIN)
	check(run.gains.get(43)==(10 if elite else 6) and p.layers[P.ETCH]==p.layers[P.COOL],"43 six marks pay both active tags")
	equip([6,79,94],elite)
	d.shield = 0
	fx.recovery()
	var skin := p.shield*(0.3 if elite else 0.2)
	check(is_equal_approx(fx.outer,skin),"94 grants a percentage of maximum shield even on a single large hit")
	d.shield = 0.49*p.shield
	fx.recovery()
	check(not run.uses.has(79),"79 below half does not pay")
	d.shield = 0.50*p.shield
	fx.recovery()
	check(run.uses[79]==1 and is_equal_approx(fx.outer,skin) and not run.uses.has(6),"79 pays at half")
	d.shield = 0.80*p.shield
	fx.recovery()
	check(is_equal_approx(fx.outer,skin) and not run.uses.has(6),"94 cannot stack while regenerating")
	d.shield = 0.90*p.shield
	fx.recovery()
	fx.recovery()
	check(run.uses[6]==1 and run.uses[79]==1,"6 reaches 90 percent once")
	equip([6,79,94,25],elite)
	d.shield = 2
	p.immune = 0.0
	d.protected_ticks = 0
	d.hurt(6,d.Kind.FIELD,R)
	check(d.shield==0 and fx.depleted,"25 clears bullets without reversing a shield break")
	d.shield = 0.9*p.shield
	fx.recovery()
	check(run.uses.get(79,0)==1 and run.uses.get(6,0)==1 and fx.outer>0,"79, 6 and 94 recover through regeneration")
	equip([79],elite)
	d.shield = 0
	fx.paid(1,true)
	d.shield = 0.5*p.shield
	fx.recovery()
	check(run.uses.get(79,0)==1,"79 observes zero after cannon payment before regeneration")
	equip([51,12,30],elite)
	p.layers[P.AIM] = 40
	p.layers[P.FOLD] = 200
	p.compile_stats()
	d.shield = p.shield*0.5
	check(fx.fire(Z,R,false,true,false,10.0).has("moon"),"51 activates immediately with shield")
	d.shield = 0
	var zero: Dictionary = fx.fire(Z,R,false,false,false,10.0)
	d.shield = 0.01
	var charged: Dictionary = fx.fire(Z,R,false,true,false,10.0)
	check(is_equal_approx(charged.moon,p.attached*(1.18 if elite else 0.77)),"51 linearly scales with active precision")
	d.shield = 0
	jump(60)
	check(is_equal_approx(zero.moon,charged.moon) and is_equal_approx(fx.fire(Z,R,false,false,false,10.0).moon,zero.moon),"51 full bonus at zero shield")
	d.shield = 5
	check(fx.fire(Z,R,false,true,false,10.0).has("moon"),"51 remains stable on shield recovery")
	equip([109],elite)
	d.pulse = 120
	fx.pulse(false)
	var near := d.spawn(d.Kind.ROW,R*220,R*100,6,20,90)
	var far := d.spawn(d.Kind.ROW,R*700,R*100,6,20,90)
	check(flight.motion_scale(near)<1 and flight.motion_scale(far)==1,"109 starts at the ship")
	s.pos = R*640
	check(flight.motion_scale(far)<1 and flight.motion_scale(near)==1,"109 moves without editing bullet speed")
	equip([87],elite)
	fx.drift(false)
	fx.step()
	check(a.hp==3000,"87 has to leave")
	s.pos = R*185
	fx.step()
	s.pos = Z
	b.p = R*900
	fx.step()
	fx.step()
	check(3000-a.hp==roundi(p.trail*(9 if elite else 6)) and b.hp==3000,"87 reacquires at range and pays once")
	jump(121)
	fx.drift(false)
	s.pos = R*400
	fx.step()
	jump(121)
	fx.drift(false)
	s.pos = R*541
	fx.step()
	s.pos = R*540
	fx.step()
	check(fx.exhaust.rings.size()==1 and fx.exhaust.rings[0].pos==Z,"87 reentering a newer ring fires even with the old one outside")
	s.pos = Z
	fx.step()
	check(fx.exhaust.rings.is_empty() and 3000-a.hp==3*roundi(p.trail*(9 if elite else 6)),"87 either ring can be collected first")
	equip([101,107,103,106,100],elite)
	var segment := d.make("scale",R*320,1000)
	segment.owner = a
	var pod := d.make("pod",R*440,1000,a)
	var bell := d.make("bell",R*470,1000)
	bell.owner = a
	var point := segment.p
	fx.heat.anneal_end = lab.tick+240
	var shot: Dictionary = fx.fire(Z,R,false,true,false,10)
	fx.part_hit(segment,0,point,shot)
	var ray := roundi(p.shot(false)*(1.2 if elite else 0.8))
	check(a.hp==3000-ray and b.hp==3000-ray,"101 firing releases a single beam through both ships")
	check(segment.hp==1000 and pod.hp==1000 and bell.hp==1000-ray,"101 no overlapping hull damage, free-standing objects still take damage")
	p.pieces[P.HEAT] = 3
	p.compile_stats()
	run.progress["107:"] = 9.0
	shot = fx.fire(Z,R,false,true,true,10)
	fx.part_hit(segment,0,point,shot)
	var burst := roundi(10*(6.75 if elite else 4.5))
	check(a.hp==3000-ray-burst and b.hp==3000-ray and segment.hp==1000,"107 part releases one blast, not one per hitbox")
	a.guard = 1
	fx.blast(point,115,10,"48f8cd")
	check(segment.hp<1000 and a.hp==3000-ray-burst,"a guarded hull cannot hide an exposed part")
	equip([69,20,2],elite)
	fx.drift(false)
	jump(121)
	fx.hurt(20,20,a,true,R)
	check(not run.uses.has(69),"69 expired drift")
	fx.drift(false)
	fx.hurt(0,0,a,false,R)
	check(not run.uses.has(69),"69 rejects an unshielded hit")
	jump(120)
	fx.hurt(20,20,a,true,R)
	fx.hurt(20,20,a,true,R)
	check(run.uses[69]==1,"69 shielded impact includes boundary, cannot double-pay")

func dispatch_checks() -> void:
	const Forecast := preload("res://src/ui/DockForecast.gd")
	var r := port_with({0:1,1:19,2:3,3:16,4:6,5:23,6:2,7:5,8:72},6,false)
	var fitted := Forecast.preview(r)
	fitted.exchange(8,7)
	check("差 1 件" in Forecast.spark_preview(r,false) and "过载每炮" in Forecast.mode(fitted,72),"72 gives a detailed forecast in the dossier")
	check("赤线重工  2 → 3" in Forecast.refit(r,8,7) and "过载每炮" not in Forecast.refit(r,8,7) and "差 1 件" not in Forecast.refit(r,8,0),"refit preview only shows badge changes")
	r = port_with({0:58,6:21,8:1,9:36},3,false)
	r.slots[8].elite = true
	r.uses.clear()
	r.frequency.clear()
	r.offers.assign([1,1,1,19])
	r._reward_refresh([19,1])
	check(r.uses.get(36)==1 and not r.uses.has(58),"36 matches elite cargo independently of purchase highlights, 58 rejects duplicates")
	r.offers.assign([1,2,3,19])
	r._reward_refresh([1,2])
	check(r.uses[36]==2 and r.uses.get(58)==1,"three distinct on-tier models including a retained one")
	r = port_with({0:28,1:85,6:21,7:56},3,false)
	var seed_before := r.stock_rng.state
	var offers := r.offers.duplicate()
	var slots := r.slots.duplicate(true)
	Forecast.order(r,21,0)
	Forecast.order(r,28,1)
	Forecast.transfer(r,P.FUEL,6)
	check(r.stock_rng.state==seed_before and r.slots==slots and r.keep.is_empty() and r.offers==offers and inventory(r),"dispatch forecasts do not mutate cards or consume stock")
	r = port_with({0:1,1:19,2:92,8:82,9:62,10:80},6,true)
	r.dispatch(82,P.HEAT)
	check("定向上架" not in Forecast.roll_hint(r),"all copies of both on-tier models are in the hold")
	r.refresh()
	check(r.has(82) and r.config.get(82)==P.HEAT,"out-of-stock orders wait for resupply")
	r.sell(9)
	check("定向上架" in Forecast.roll_hint(r) and inventory(r),"selling stock reactivates the standing forecast")
	r.refresh()
	check(r.receipts.get(0)==82 and r.offers[0]==62 and inventory(r),"the freed model is delivered")
	r = port_with({0:85,2:1,9:85},3,false)
	r.refresh()
	list_offer(r,1,28)
	var desk := lab.flow.dock
	desk.r = r
	desk.execute("offer 1")
	desk.execute("offer 1")
	check(r.offers[1]==28 and not r.has(28) and desk.options.size()==3,"recast waits for confirmation before charging")
	check(r.recast_targets()==[0,2,9],"28 lists both fitted and stored normal copies")
	var fee := r.price(1)
	var balance := r.p.funds
	desk.execute("recast 0")
	check(r.slots[0].elite and r.pending.front().type==0 and inventory(r),"28 copies a fitted model and immediately triggers a triple")
	check(r.p.funds==balance-fee and not r.offers[1] and not r.has(28),"28 costs exactly the displayed price")
	r.choose(0)
	list_offer(r,1,28)
	check(not r.recast(1,0) and r.offers[1]==28,"elite models cannot be copied")
	r = port_with({0:85,9:1},4,false)
	list_offer(r,0,28)
	check(r.recast(0,9) and r.normals(1).size()==2 and inventory(r),"a stored model can be copied")
	r = port_with({0:85,2:1,8:28},4,false)
	balance = r.p.funds
	check(r.recast(-1,2) and r.normals(1).size()==2 and r.p.funds==balance and not r.has(28) and inventory(r),"a legacy order can be redeemed without a second fee")
	r = port_with({0:85,9:85},4,false)
	var remaining: int = r.pool[85]
	r.reward(85,false)
	check(r.slots[0].elite and r.stock_count(0)==2 and inventory(r),"a shared prize can complete a mixed-stock triple")
	r.choose(0)
	r.sell(0)
	check(r.pool[85]==remaining+2 and inventory(r),"selling a mixed elite returns only personal originals")
	r = port_with({8:59},4,false)
	r.reward(1,false)
	remaining = r.pool[1]
	r.trade(9)
	check(r.pool[1]==remaining and inventory(r),"trading a crew gift cannot add stock")
	r = port_with({8:42,9:1,10:1},5,false)
	r.slots[8].elite = true
	r.pool[42] -= 2
	list_offer(r,0,1)
	r.buy(0)
	check(r.pending[0].left==3 and not r.has(42) and inventory(r),"elite 42 allows all three cards")
	var gifts: Array = r.pending[0].choices.duplicate()
	for j in 3: r.choose(0)
	check(r.pending.is_empty() and r.uses[42]==1 and inventory(r),"elite 42 consumes exactly one item")
	for n: int in gifts: check(r.normals(n).size()==1,"elite discovery grants all three different models")
	r = port_with({8:59,9:1},5,false)
	r.trade(8)
	check(r.has(59) and r.pending.is_empty() and inventory(r),"59 survives a refused target")
	r = port_with({0:1,1:85,6:83,7:7},3,false)
	r.leave()
	check(r.p.layers[P.VOLLEY]==4 and not r.p.layers[P.SHARE],"83 only activates its own online minor")
	r = port_with({0:54,1:85},4,false)
	r.award(54)
	check(not r.uses.has(54),"no eligible partner faction does not spend a trigger")
	r = port_with({0:46,1:1,2:85,3:7,4:13,5:22},4,false)
	r.award(46,9)
	check(r.gains[46]==20 and r.uses[46]==3 and r.p.layers[P.HEAT]==10 and r.p.layers[P.VOLLEY]==10,"one trigger per event, first research bonus per recipient")
	r = port_with({0:37,1:85,2:16,3:1,4:83},4,false)
	r.leave()
	check(r.p.layers[P.AIM]==5 and not r.p.layers[P.HEAT],"37 only feeds partner minor once per mixed pair")
	r = port_with({0:46,1:85,2:1,3:103},4,false)
	r.p.layers[P.HEAT] = 998
	r.p.layers[P.VOLLEY] = 998
	r.award(46)
	check(r.gains[46]==2 and r.uses[46]==1,"gain display counts actual layers only")

func transfers() -> void:
	var r := Run.new()
	r.set_bans([0,2,4,6,11,15,16])
	r.stock_rng.seed = 4737
	r.tier = 6
	r.enter()
	r.p.funds = 35
	var eligible := [1,3,5,7,8,9,10,14]
	check(r.transfer_pool()==eligible,"121 excludes all banned and five special factions")
	var seen := {}
	for j in 240:
		list_offer(r,0,Run.TRANSFER)
		r.label_offer(0)
		var tags := r.offer_tags(0)
		if tags.size()!=1 or tags[0] not in eligible: check(false,"121 must have exactly one eligible badge")
		seen[tags[0]] = true
	check(seen.size()==eligible.size() and inventory(r),"each eligible major or minor is reachable")
	var tag: int = r.badges[0]
	r.frozen = true
	r.refill(false)
	check(r.badges[0]==tag and not r.transfer(0,8) and r.p.funds==35 and inventory(r),"freeze preserves identity and an invalid target costs nothing")
	for j in 128:
		r.discover()
		check(121 not in r.pending[0].choices,"121 excluded from tier six discovery")
		r.pending.clear()
	var desk := lab.flow.dock
	desk.r = r
	r.slots[0] = r.card(16)
	r.pool[16] -= 1
	r.slots[1] = r.card(65)
	r.pool[65] -= 1
	r.rebuild()
	r.badges[0] = P.ETCH
	check(r.transfer_targets(0).is_empty(),"121 rejects existing faction")
	r.badges[0] = P.RAM
	desk.execute("offer 0")
	desk.execute("offer 0")
	check(desk.modal_open() and desk.options.size()==2 and r.p.funds==35,"121 choose before paying")
	desk.execute("close")
	check(not desk.modal_open() and r.offers[0]==Run.TRANSFER and inventory(r),"121 cancel preserves card and funds")
	desk.execute("offer 0")
	desk.execute("offer 0")
	desk.execute("transfer 0")
	check(r.tags(0)==[3,6,1] and r.p.funds==31 and r.offers[0]==0 and not r.has(Run.TRANSFER) and inventory(r),"121 paid once, disappears without overwriting original tags")
	check(r.p.active(P.AIM) and P.AIM in r.bans and r.p.pieces[P.RAM]==1,"banned minor online with a transferred major")
	r.exchange(0,9)
	check(P.RAM in r.tags(9) and not r.p.pieces[P.RAM],"transfer follows module into storage")
	list_offer(r,0,16)
	r.buy(0)
	r.exchange(8,0)
	list_offer(r,0,Run.TRANSFER)
	r.badges[0] = P.ASH
	check(r.transfer(0,0),"second copy can have a different transferred badge")
	list_offer(r,0,16)
	r.buy(0)
	check(r.quality(16)==2 and r.tags(0)==[3,6,9,1] and inventory(r),"triple retains union of the actual two fitted badges")
	r.choose(0)
	r.sell(0)
	check(not r.tags(0).size() and r.DATA[16].tags==[3,6] and inventory(r),"transfer is instance-local and ends on sale")
	r = port_with({0:46,1:1,2:85,3:29,4:13,5:22},6,false)
	list_offer(r,0,Run.TRANSFER)
	r.badges[0] = P.WAVE
	r.p.funds = 0
	check(not r.transfer(0,0) and inventory(r) and r.tags(0)==[0,7],"121 insufficient funds does not mutate")
	r.p.funds = 4
	check(r.transfer(0,0) and r.p.active(P.WAVE),"121 recomputes pieces immediately")
	r.award(46)
	check(r.p.layers[P.WAVE]==4 and r.p.layers[P.HEAT]==4 and not r.p.layers[P.VOLLEY],"121 added minor participates in multi-target growth")
	r.leave()
	check(r.refit() and r.p.active(P.WAVE) and not r.offers[0] and inventory(r),"refitting cannot refund a committed transfer")

const Study := preload("res://tests/balance/CurveStudy.gd")
const Specialist := preload("res://tests/balance/RouteBuyer.gd")

# A bridge test, not a survival trial: open every real dock, use the
# specialist's purchases, launch the real sector and execute a flight step.
# Then credit the ideal trigger budget and move to the next rest without
# playing the whole encounter or writing a win to the game.
func port_to_sector() -> void:
	lab.flow.title()
	for t in 6:
		var r := Run.new()
		var banned := range(6)
		banned.erase(t)
		r.set_bans(banned.slice(0,3)+[7,8,12,16])
		var buyer := Specialist.new(r,t)
		lab.campaign = r
		for w in range(1,16):
			var start := r.p.layers[t]
			lab.flow.rest()
			var dock := lab.flow.dock
			dock.arrival.finish()
			buyer.shop()
			check(dock.r==r and Study.inspect(r)=="" and buyer.route==t and r.wave==w,"legal port "+str(t)+"/"+str(w))
			if w not in Run.Voyage.BOSS: check(not buyer.swaps,"no early boss swap")
			var ids := r.slots.duplicate(true)
			dock.execute("launch")
			check(lab.stage_id==w and lab.ship.pacts==r.p and lab.sector.pacts==r.p and lab.fx.r==r,"real sector uses exactly one live pact set")
			check(r.slots==ids and r.p.layers==r.before.p.layers and r.uses==r.before.uses,"no form or settlement drift on launch")
			lab.waiting = false
			lab.advance(Z,R,false,Z)
			Study.ideal(r)
			check(r.p.layers[t]>=start and r.p.funds>=0 and Study.inspect(r)=="","legal wave awards "+str(w))
			if w in r.burden.TIER: check(buyer.reward() and Study.inspect(r)=="","real draft after boss "+str(w))
		lab.flow.title()

func audit_samples() -> void:
	equip([1,85,19,46,68,80])
	var meter := Sector.Journal.Audit.new()
	d.audit = meter
	meter.launch(run)
	d.shield = 0.025
	s.energy = 0
	d.protected_ticks = 9
	lab.advance(Z,R,true,Z)
	check(meter.row.heat_breaks==1 and is_equal_approx(meter.row.heat_shield,0.025) and is_equal_approx(meter.row.heat_armor,5.0/60-0.025),"only actual paid heat contributes")
	check(meter.row.enemy_armor==0 and meter.row.enemy_shield==0,"self cost is not incoming damage")
	s.pos = Z
	d.shield = 0
	d.protected_ticks = 0
	var z := d.zone("test",a,Sector.Zone.Shape.DISK,R*75,Z,25,0,30)
	d.resolve_zones(s)
	check(z.spent and meter.row.bare_fields==1 and meter.row.edge_fields==1,"bare zone hit beyond radius 40")
	d.protected_ticks = 0
	var b1 := d.spawn(d.Kind.DIRECT,Vector2(30,54),Vector2(-1200,0),6,3,70)
	d.resolve(s,s.pos)
	check(b1.remaining<=0 and meter.row.bare_shots==1 and meter.row.edge_shots==1,"bare shot grazing the boundary")
	d.protected_ticks = 0
	d.spawn(d.Kind.ROW,Vector2(69,0),Vector2(-1200,0),6,3,70)
	d.resolve(s,s.pos)
	check(meter.row.bare_shots==2 and meter.row.edge_shots==1,"a direct hit at first contact is not a graze")
	meter.finish(d,"abandoned")
	d.audit = null
	check(meter.last.enemy_armor>0 and not meter.persist and JSON.parse_string(JSON.stringify(meter.last)).wave==3,"anonymous record roundtrip")

func live_guides() -> void:
	equip([24,106])
	d.shield = 0
	hit(b)
	hit(b)
	hit(a)
	check(not p.layers[P.AIM],"24 switches targets without keeping the previous hits")
	hit(a)
	fx.miss()
	hit(a)
	hit(a)
	check(not p.layers[P.AIM],"24 resets on a miss")
	hit(a)
	check(p.layers[P.AIM]==1 and d.shield==0,"24 counts three consecutive hits at any range")
	equip([30,51,12,6,79,24])
	d.shield = 0
	for i in 10: hit(a)
	check(not p.layers[P.FOLD],"zero-shield hits cannot advance 30")
	d.shield = 0.1
	for i in 5: hit(a)
	check(p.layers[P.FOLD]==4 and p.advanced(P.FOLD),"30 advances in the free low-shield band")
	var prior := d.shield
	s.salvo.assign([10.0])
	var cost := d.fire_cost(s)
	s.shot = true
	fx.guns.clock(true,true)
	check(cost==0 and d.shield==prior and fx.fire(Z,R,false,true,false,10.0).has("moon"),"51 works with free Fold shots below half")
	equip([46,1,19,15])
	var dock := lab.flow.dock
	dock.r = run
	check(dock.receivers(46)=="赤线重工、连珠","inspector follows both live tags")
	run.exchange(3,9)
	check(dock.receivers(46)=="赤线重工","inactive adaptive recipient omitted")
	run.exchange(0,8)
	check(dock.receivers(1)=="赤线重工（预存）","fixed awards visibly bank before activation")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	dispatch_checks()
	chained_discovery()
	transfers()
	live_guides()
	audit_samples()
	for elite: bool in [false,true]:
		relay_opening(elite)
		market_items(elite)
		triggers(elite)
	port_to_sector()
	equip([0,0,0,0,117,125,102])
	for action: String in ["drift","graze","block","wrap","ram"]: flight.log_action(action)
	check(run.uses[117]==5 and run.gains[117]==20 and fx.growth.seals.size()==5,"117 with 125 earns and displays all five receipts")
	lab.ordnance.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	lab.queue_free()
	await get_tree().process_frame
	print("Value checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
