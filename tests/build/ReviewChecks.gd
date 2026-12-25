extends "TriggerChecks.gd"

const S := Run.Strategy
const Save := preload("res://src/persistence/Checkpoint.gd")

func dock(ids: Array = [],plan := 0) -> Run:
	var r := Run.new()
	if plan: check(r.choose_strategy(plan),"active strategy %d"%plan)
	r.set_bans([1,2,5,8,9,10,14])
	r.enter()
	for i in ids.size():
		if ids[i]: r.slots[i] = r.card(ids[i])
	r.rebuild()
	r.p.funds = 100
	return r

func vouchers() -> void:
	var r := dock([1])
	r.tier = 6
	r.replace_offer(0,121)
	r.badges[0] = P.ETCH
	var price := r.price(0)
	r.buy(0)
	check(r.at(8)==121 and r.p.funds==100-price and not r.belongs(0,P.ETCH),"buy now, choose later")
	check(not r.transfer(8,1) and r.at(8)==121,"invalid target keeps the certificate")
	r.leave()
	r.enter()
	check(r.tags(8)==[P.ETCH] and r.transfer_targets(8)==[0],"badge survives the next port")
	r = Save.restore(Save.capture(r,"dock"))
	check(r and r.transfer_targets(8)==[0] and r.tags(8)==[P.ETCH],"badge survives a checkpoint")
	check(r.transfer(8,0) and r.belongs(0,P.ETCH) and not r.at(8),"spend the selected certificate")
	r.replace_offer(1,28)
	r.buy(1)
	check(r.at(8)==28 and r.recast(8,0) and r.at(8)==1 and not r.belongs(8,P.ETCH),"recast copies only the model")
	for plan: int in [S.RELIEF,S.COPY]:
		r = dock([1],plan)
		for wave in range(2,16):
			r.leave()
			r.enter()
			var expected := wave/4 if plan==S.RELIEF else mini(2,wave/5)
			var held := 0
			for i in range(8,18):
				if r.at(i)==(121 if plan==S.RELIEF else 28):
					held += 1
					check(r.stock_count(i)==0,"free token is not shop supply")
			check(held==expected and r.pending.is_empty(),"no forced selection at port %d"%wave)

	r = dock([1],S.RELIEF)
	for i in range(8,18): r.slots[i] = r.card(5)
	r.wave = 3
	r.rebuild()
	r.leave()
	r.enter()
	check(r.waiting.size()==1 and not r.expiring_rewards() and not r.pending.size(),"hold full, grant waits without a modal")
	var badge: int = r.waiting[0].badge
	r.reward(28,false)
	r.reward(19,false)
	check(r.expiring_rewards()==1,"count only expiring rewards")
	r.leave()
	r.enter()
	check(r.waiting.size()==2 and not r.expiring_rewards(),"tokens survive departure while queued")
	r.exchange(8,1)
	check(r.at(8)==121 and r.tags(8)==[badge],"queued badge retained")
	r.exchange(8,2)
	check(r.at(8)==121 and not r.at(2),"tokens cannot be equipped")
	r.sell(9)
	check(r.at(9)==28 and r.waiting.is_empty(),"queued recast enters the next free slot")

func consumables() -> void:
	var ids := []
	for n: int in Run.DATA:
		if Run.DATA[n].get("consume",false): ids.append(n)
	check(ids==[4,28,42,59,82,121],"exercise every consumable")
	for n: int in ids:
		var r := dock([1,19,62,136])
		r.tier = 6
		var ui := lab.flow.dock
		ui.r = r
		var instant: bool = Run.DATA[n].get("instant",false)
		var ranked: bool = n in [42,59]
		check(Run.Catalog.has_elite(Run.DATA[n])==ranked and ranked==(Run.DATA[n].normal!=Run.DATA[n].elite),"elite effect matches merge eligibility %d"%n)
		for purchase in 3:
			r.replace_offer(0,n)
			ui.offer = 0
			ui.armed_id = n
			var merge := ranked and purchase==2
			if merge:
				for k in range(10,18): r.slots[k] = r.card(5)
				r.rebuild()
			check(r.offers[0]==n and ui.delivery_slot()==(-1 if instant else (8 if merge else 8+purchase)),"delivery preview %d"%n)
			var before := r.p.funds
			var cost := r.price(0)
			if n==82: check(r.direct_buy(0,P.HEAT),"immediate reroll")
			else: r.buy(0)
			if n==4: r.choose(0)
			if merge:
				check(r.p.funds==before-cost and r.triples==1 and r.at(8)==n and r.slots[8].elite and not r.at(9),"third ranked consumable merges even with full cargo %d"%n)
				check(r.pending.size()==1 and r.pending[0].left==1 and not r.uses.has(42),"self merge grants ordinary discovery %d"%n)
				check(r.gains.get(136)==10,"two repeat buys plus one triple bonus")
				continue
			check(r.p.funds==before-cost and r.pending.is_empty(),"paid once, no discovery %d"%n)
			check(not r.triples and r.triple_parts(n).size()==(purchase+1 if ranked else 0) and not r.uses.has(42),"no triple effects %d"%n)
			if not instant: check(r.at(8+purchase)==n and not r.slots[8+purchase].elite,"independent copies %d"%n)
		if instant:
			check(r.space()==8,"never stored %d"%n)
			continue
		if ranked: continue
		for i in range(11,18): r.slots[i] = r.card(5)
		r.rebuild()
		r.replace_offer(0,n)
		var credits := r.p.funds
		r.buy(0)
		check(r.p.funds==credits and r.offers[0]==n and not r.triples,"full cargo blocks purchase %d"%n)
		r.reward(n,false)
		check(r.waiting.size()==1 and not r.triples,"full cargo queues %d"%n)
		r.sell(17)
		check(not r.waiting.size() and r.at(17)==n and not r.triples,"reward takes one slot %d"%n)
	var r := dock([1,1,0,0,0,0,0,0,42,42,0,28])
	check(r.recast(11,0) and r.triples==1 and r.slots[0].elite,"recasting a permanent module still merges")
	check(r.pending[0].left==2 and r.normals(42).size()==1,"one Second Look per actual triple")
	r = dock([1,0,0,0,0,0,0,0,42,42,28])
	check(r.recast(10,8) and r.triples==1 and r.quality(42)==2 and r.pending[0].left==1,"recast merges Second Look without spending it")
	r.choose(0)
	r.reward(59,false)
	r.reward(59,false)
	r.reward(59,false)
	check(r.triples==2 and r.quality(59)==2 and not r.has(42) and r.pending[0].left==3,"next merge spends elite Second Look for three choices")

	for n: int in [42,59]:
		r = dock([n],S.GRADUATE)
		check(r.use_strategy([0]),"enroll consumable %d"%n)
		for wave in 3:
			r.leave()
			r.enter()
		check(r.at(0)==n and r.slots[0].elite and not r.triples,"training is separate from merging %d"%n)

func revised_growth() -> void:
	var r := dock()
	for total: int in [2,6,14,18,22,34]:
		r.acquire(145,0,-1)
		check(r.p.layers[P.SHARE]==total,"sample case running total %d, got %d"%[total,r.p.layers[P.SHARE]])
		r.pending.clear()
	r = dock([84])
	r.slots[0].elite = true
	r.rebuild()
	r.frozen = true
	r.leave()
	check(r.p.layers[P.FUEL]==18 and r.p.layers[P.ASH]==18,"elite frozen goods grant six to both, capped at three items")
	r = dock([1,19,62,22,145])
	r.p.layers[P.SHARE] = 150
	r.award(1)
	check(r.p.layers[0]==1,"no first-use bonus")
	r.leave()
	check(r.p.layers[0]==8 and r.p.layers[P.SHARE]==157,"share includes itself and has no gift cap")
	r = dock([36,7,58,143])
	r.p.pieces[P.PAY] = 2
	r.p.pieces[P.LUCK] = 2
	r.p.grant(P.PAY,150)
	check(r.p.funds==130 and r.quoted(85)==1,"dividend has no wave cap, price floor")
	r.p.layers[P.LUCK] = 100
	r.tier = 4
	check(is_equal_approx(r.p.refresh_chance(),0.40),"luck rate")
	for j in 20:
		r.refill(j%2==0)
		check(r.offers.any(func(n: int) -> bool: return n>0 and Run.DATA[n].tier==4),"tier guarantee")
	r = dock([1,19,62])
	r.tier = 4
	r.replace_offer(0,82)
	check(r.direct_buy(0,P.HEAT) and r.rolls==1 and r.offers.all(func(n: int) -> bool: return Run.DATA[n].tier<=4 and P.HEAT in Run.DATA[n].tags),"directed refresh")
	r = dock([1,19,62,34])
	r.acquire(5,0,-1)
	r.acquire(5,0,-1)
	check(r.p.layers[P.ETCH]==2,"only new models count")
	r = dock([3,124])
	r.bans.erase(P.TIME)
	r.blocked.erase(3)
	r.slots[1].elite = true
	r.rebuild()
	r.leave()
	check(r.p.layers[P.TIME]==9,"elite repeats twice")

func revised_strategies() -> void:
	for id: int in [8,14,17]: check(not S.valid(id) and id not in S.candidates([]),"retired strategy")
	for id: int in [9,12,21,102,152]: check(not Run.DATA.has(id),"retired module")
	var r := dock([1],S.TRADE)
	r.replace_offer(0,5)
	check(r.use_strategy([0,0]) and r.at(0)==5 and r.offers[0]==1 and not r.use_strategy([0,0]),"trade once")
	r = dock([1],S.VETERANS)
	check(r.use_strategy([0]) and r.p.funds==99,"medal paid once")
	r.leave()
	check(r.quality(1)==2,"temporary elite")
	r.enter()
	check(r.quality(1)==1,"medal expires")
	r = dock([1,19,62],S.FOCUS)
	for port in range(1,16):
		if port>1: r.enter()
		check(r.wave==port and r.use_strategy([0]),"focus at dock %d"%port)
		r.leave()
		check(r.p.layers[P.HEAT]==5*port,"focus amount %d"%port)
	r = dock([1],S.GRADUATE)
	check(r.use_strategy([0]),"enroll")
	r.leave()
	r.enter()
	r.exchange(0,8)
	check(r.tactics.lessons==0,"removal clears lessons")
	r.exchange(8,0)
	check(r.use_strategy([0]),"enroll again")
	for i in 3:
		r.leave()
		r.enter()
		check(r.slots[0].elite==(i==2),"graduation after three battles")
	r = dock([1],S.BARRIER)
	r.slots[0].elite = true
	r.rebuild()
	check(is_equal_approx(r.p.base,P.CANNON*1.15) and is_equal_approx(r.p.shield,P.SHIELD*1.15) and r.p.trail==P.CANNON,"elite stat bonuses")

func revised_combat() -> void:
	equip([117,125,86])
	flight.log_action("ram")
	check(flight.actions.is_empty() and not run.uses.has(117),"ram is not a trick")
	s.perfect_turn = true
	fx.drift(false)
	check(flight.actions.has("perfect") and flight.actions.has("drift") and run.uses.get(117)==2,"perfect drift earns both distinct actions")
	fx.drift(false)
	check(run.uses.get(117)==2,"repeated tricks do not pay twice")
	equip([106])
	check(fx.guns.distance_bonus(R*400)==1 and fx.guns.distance_bonus(R*600)==1.25 and fx.guns.distance_bonus(R*900)==1.5,"range scaling")
	equip([101])
	fx.heat.anneal()
	var shot: Dictionary = fx.fire(Z,R,false,false,false,10.0)
	check(shot.get("laser")==101 and shot.main==8,"annealed shot")
	fx.laser(shot)
	check(a.hp==2992 and b.hp==2992,"pierce both hulls")
	equip([85])
	fx.guns.pierce_end = 300
	shot = fx.fire(Z,R,false,false,false,10.0)
	check(shot.get("laser")==85 and shot.main==15,"overheat shot")
	fx.laser(shot)
	check(a.hp==2985 and b.hp==2985,"pierce both hulls after heat lock")
	equip([104,166,34])
	for i in 5: d.hit_unit(a,a.p,-R,true,10,P.Source.MAIN)
	check(a.etch.stacks==10,"extra marks on every hit")
	for elapsed in 46:
		if elapsed: jump(1)
		flight.step()
		var stamps := 1+floori(elapsed/15.0)
		check(b.etch.stacks==stamps and b.hp==3000-5*stamps,"single-target stamp at 0, 15, 30 and 45 ticks")
	check(b.etch.stacks==4 and b.hp==2980,"four beams to the only other target")
	flight.spread(a)
	check(flight.volleys.is_empty(),"once per enemy")
	equip([29,1,19,62,34])
	for i in 30: fx.block(Z,i,R,true)
	check(run.uses.get(29,0)==2 and p.layers[P.HEAT]==6,"interceptions accumulate across drifts")
	equip([29,1,19,62,34],true)
	for i in 30: fx.block(Z,i,R,true)
	check(run.uses.get(29,0)==2 and p.layers[P.HEAT]==12,"elite intercepts grant six twice")
	equip([11,5,87])
	s.sustaining = true
	fx.wrap(Z)
	check(p.layers[P.FLAME]==4 and p.layers[P.FUEL]==2,"dash crossing and fuel")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	vouchers()
	consumables()
	revised_growth()
	revised_strategies()
	revised_combat()
	lab.queue_free()
	await get_tree().process_frame
	print("Review checks: ",count," failures: ",failures)
	get_tree().quit(failures)
