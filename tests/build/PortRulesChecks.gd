extends Node
const Run := preload("res://src/campaign/DockRun.gd")
const Save := preload("res://src/persistence/Checkpoint.gd")
const S := Run.Strategy
const P := Run.P
var checks := 0
var faults := 0

func check(ok: bool,msg: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		print("Fail: ",msg)

func sample(ids: Array,strategy := 0,wave := 3) -> Run:
	var r := Run.new()
	if strategy: check(r.choose_strategy(strategy),"can choose once")
	r.stock_rng.seed = 127
	r.p.rng.seed = 941 # Keep Windfall rolls reproducible as well as stock.
	r.fleet_rng.seed = 463
	r.wave = wave
	r.tier = 6
	r.p.funds = 40
	r.offers.resize(6)
	for i in ids.size():
		var n: int = ids[i]
		if n:
			r.slots[i] = r.card(n)
			r.pool[n] -= 1
	r.rebuild()
	return r

func obtain() -> void:
	var r := sample([34,77])
	for j in 6:
		r.replace_offer(1,10)
		r.buy(1)
		r.sell(8)
		check(r.p.layers[P.ETCH]==8*(j+1) and r.p.layers[P.ASH]==2*(j+1),"repeat purchase %d"%j)
	check(r.uses.get(34)==6 and r.uses.get(77)==6 and r.uses.get(10)==6,"no model or port cap")
	r = sample([34])
	for j in 3: r.reward(10)
	check(r.at(8)==10 and r.slots[8].elite and r.uses[34]==3 and r.p.layers[P.ETCH]==14 and r.p.layers[P.ASH]==8,"third copy resolves once at elite rank")
	if r.pending.size():
		r.choose(0)
		check(r.uses[34]==4,"discovery is a separate acquisition")
	r = sample([34,122,123,10],S.RETEST,2)
	check(r.use_strategy([3]) and not r.use_strategy([3]),"retest once in even port")
	check(r.p.layers[P.ETCH]==2 and not r.uses.has(34) and r.p.funds==39,"retest never creates a purchase")
	r.leave()
	r.enter()
	check(r.p.layers[P.ETCH]==4 and not r.uses.has(34),"echo on arrival is not acquisition")
	r = sample([10,16],S.COPY,5)
	r.upgraded = true
	check(r.use_strategy([0]) and r.p.layers[P.ETCH]==2 and r.at(8)==10,"copied module enters inventory")
	r.reward(16)
	check(r.p.layers[P.ETCH]==10,"tier scales pickup")

func layout() -> void:
	var r := sample([3,33,48,103,64,52,38,99],S.RELAUNCH,2)
	r.leave()
	r.enter()
	var prior := r.p.layers[P.TIME]
	check(r.use_strategy([6]),"mark clock for replay")
	r.leave()
	check(r.p.layers[P.TIME]==prior+46 and r.gains.get(33)==9,"five clocks and replay")
	check(r.gains.get(38)==24 and r.gains.get(48)==9 and r.gains.get(64)==9,"clock model and bay caps")
	var saved := r.p.layers.duplicate()
	r.reset_battle()
	check(r.p.layers==saved,"battle retry does not repeat launch")
	check(r.refit(),"return to port")
	r.exchange(3,4)
	r.leave()
	check(r.p.layers[P.TIME]==saved[P.TIME]-6,"same cards, different pair")
	r = sample([37,124,90,149,76,150,154,126],S.REMOTE)
	check(r.use_strategy([0,2]),"remote order")
	r.leave()
	check(r.p.layers[P.VOLLEY]==10 and r.p.layers[P.ASH]==10 and r.at(1)==124,"remote reads badges, physical partner replays")
	r = sample([37,105,92,35,97],S.LISTENER)
	r.leave()
	check(r.p.layers[P.FUEL]==5 and r.p.layers[P.FLAME]==3,"missing badge supplied")
	r = sample([37,90,149,126],S.GRADUATE)
	check(r.use_strategy([1]),"mark pupil")
	for i in 3:
		r.leave()
		if i<2: r.enter()
	check(r.slots[1].elite and r.stock_count(1)==1 and r.triples==0,"one real pupil, no phantom stock")
	r = sample([6,45,79,61,12,106],S.PRISM)
	r.leave()
	check(r.tactics.get("flipped",false) and r.actions.battle(S.PRISM),"prism changes face on first six")
	r.enter()
	r.exchange(0,8)
	check(not r.actions.available() and not r.actions.battle(S.PRISM),"dropping a tier cannot farm both faces")
	r.exchange(0,8)
	r.leave()
	check(r.gains.get(45)==8 and r.gains.get(6)==4,"held shield slots and full bays")
	r = sample([6,0,0,0,1,2],S.PRISM)
	check(r.use_strategy([4]) and r.belongs(4,P.FOLD) and r.p.funds==39 and not r.events.has("sold"),"swap with stock, no sale")
	r = sample([37,90,149,126,0,0,0,0,147],S.RELIEF,4)
	check(r.use_strategy([0,8]),"launch relief pair matches")
	r.leave()
	check(r.at(0)==147 and r.at(8)==37 and r.p.layers[P.VOLLEY]==5,"slot changes after growth")
	check(r.refit() and r.at(0)==37 and r.at(8)==147 and r.p.layers[P.VOLLEY]==0,"pre-launch refit restores relief")
	r.leave()
	check(r.at(0)==147 and r.at(8)==37,"refit keeps the committed relief order on another launch")
	r.enter()
	check(r.at(0)==37 and r.at(8)==147 and r.p.layers[P.VOLLEY]==5,"the growth module returns to its slot at next dock")
	r = sample([117,125,86],S.TRAIN)
	check(not r.use_strategy([0]),"no wasted drill on an already capped fifth trick")

func shops() -> void:
	var r := sample([11,29,134,39,142,144],S.SUPPLY)
	r.replace_offer(0,103)
	r.frozen = true
	r.leave()
	r.enter()
	check(r.p.layers[P.WAVE]==3,"only one frozen offer")
	r.buy(0)
	check(r.p.layers[P.FLAME]==5,"buy frozen module")
	r.refresh()
	check(r.p.free==2 and r.p.layers[P.LUCK]==3,"both gifts wait for an actual free roll")
	r.refresh()
	check(r.p.layers[P.FLAME]==12 and r.p.free==1,"free roll resolves both hooks")
	r.refresh()
	check(r.p.layers[P.FLAME]==16 and r.triggers_left(39)==0,"one gift, shared cap")
	r = sample([53,131,18,1],S.TRADE)
	r.leave()
	r.enter()
	r.exchange(3,8)
	r.sell(8)
	r.replace_offer(0,16)
	check(r.price(0)==1 and r.p.layers[P.RAM]==4 and r.p.layers[P.REPAIR]==5,"retire an actual prior sortie card")
	r.buy(0)
	check(r.p.layers[P.RAM]==11 and not r.events.has("discount"),"trade closes on other model")
	r = sample([1,90],S.FURNACE)
	r.replace_offer(0,19)
	check(r.price(0)==2,"first red discount")
	r.buy(0)
	r.replace_offer(1,19)
	check(r.price(1)==3,"discount spent once")
	r = sample([144],S.DELIVERY)
	r.tier = 2
	r.upgrade()
	check(r.p.layers[P.WAVE]==7 and r.offers.any(func(n: int) -> bool: return n>0 and P.TIME in r.available_tags(n)),"tier delivery")
	r = sample([],S.ANALYSIS)
	r.replace_offer(0,10)
	r.buy(0)
	check(r.offers[0]>0 and r.offers[0]!=10 and r.DATA[r.offers[0]].tier==1 and r.price(0)==1,"same tier refill")

func saved_orders() -> void:
	for id in range(1,S.CARDS.size()):
		var r := Run.new()
		r.mode = Run.Mode.AUTO
		r.set_bans([1,2,3,7,8,10,16])
		check(r.choose_strategy(id) and not r.choose_strategy(id),"strategy is permanent")
		r.enter()
		r.events["receipt"] = true
		var d := Save.capture(r,"dock")
		var copy := Save.restore(d)
		check(copy!=null and copy.strategy==id and copy.defense==S.limit(id) and copy.events.has("receipt"),"saved order %d"%id)
		d.defense = S.limit(id)+1
		check(not Save.valid(d),"reject defense overflow")

func layers_and_costs() -> void:
	const Forecast := preload("res://src/ui/DockForecast.gd")
	for threshold: int in [10,20,30]:
		for swapped: bool in [false,true]:
			var r := sample([54,118 if swapped else 61,160,22,6,30,45])
			if swapped: check(r.add_badge(1,P.FOLD),"attach fold after share")
			r.p.layers[P.SHARE] = threshold-1
			r.award(54)
			var expected := 3+int(threshold)/10
			check(r.p.layers[P.FOLD]==expected and r.p.layers[P.SHARE]==threshold-1+expected,"one Share tier per activation")
			r.award(54)
			check(r.p.layers[P.FOLD]==expected+3,"first-use bonus is consumed exactly once")
	for rolls in 5:
		for reserved in 2:
			for repeat: bool in [false,true]:
				var r := sample([159,124 if repeat else 0,134,7])
				r.p.free = rolls+reserved
				if reserved: r.orders.append(1)
				var predicted := Forecast.departure(r)
				check(r.p.free==rolls+reserved and r.gains.is_empty(),"forecast is isolated")
				r.leave()
				var spent := mini(rolls,2)
				check(r.p.free==rolls+reserved-spent and r.p.layers[P.LUCK]==spent*4,"ticket budget includes repeats and protects orders")
				check(predicted.p.free==r.p.free and predicted.gains==r.gains,"forecast and launch agree")
	var ticket := sample([159,124,134],S.RELAUNCH)
	check(not ticket.use_strategy([0]) and ticket.launch_growth(159),"single-use settlement cannot waste the replay order")
	check(not ticket.repeatable_launch(159) and ticket.repeatable_launch(118),"cost policy belongs to the module")
	var blocked := sample([135])
	blocked.p.layers[P.FOLD] = 999
	blocked.settle()
	check(blocked.events.balance==40 and blocked.events.payments.is_empty(),"failed reward has no cost")

func layers_of_rules() -> void:
	const Ship := preload("res://src/rules/ShipStats.gd")
	const Factions := preload("res://src/factions/FactionStats.gd")
	var base := Ship.new()
	var factions := Factions.new()
	factions.compile_stats()
	check(base.shot(false)==factions.shot(false) and base.fire_rate(true)==factions.fire_rate(true),"empty build preserves ship defaults")
	var modifiers := {}
	for n: int in Run.DATA:
		var spec: Dictionary = Run.DATA[n]
		if spec.has("modifier"):
			check(spec.modifier in P.MODIFIERS and not modifiers.has(spec.modifier),"unique loadout modifier %d"%n)
			modifiers[spec.modifier] = n
		if spec.has("goal"): check(spec.has("target") and not spec.has("when"),"flight reward has a trigger %d"%n)
		if Run.launch_growth(n): check(spec.has("target"),"launch reward has a target %d"%n)
	check(modifiers.size()==P.MODIFIERS.size(),"every persisted modifier has a supplier")
	var r := sample([56,31,19,35,78])
	r.p.layers[P.COOL] = 40
	r.p.layers[P.FUEL] = 40
	r.rebuild()
	var prior := r.p.shot(true)
	r.slots[0] = {}
	r.rebuild()
	check(r.p.bridge_rank==0 and r.p.shot(true)<prior,"removing a module drops its modifier")

func strategy_orders() -> void:
	var samples := {
		S.TRAIN:[2,[24,12,30]],S.RELAUNCH:[3,[3,33]],S.RETEST:[2,[16]],
		S.VETERANS:[2,[24,12]],S.MATCH:[2,[3,103,82]],S.FOCUS:[3,[24,12,30]],
		S.REQUISITION:[14,[24,12,30]],S.RELIEF:[4,[37,90,149,51,0,0,0,0,147]],
		S.REMOTE:[2,[37,3,90,149,15]],S.GRADUATE:[3,[90,149]],
		S.COPY:[5,[16,3,33,103,24,12,30,6,149,90,51]],S.PRISM:[3,[0,0,0,0,3]]}
	for id in range(1,S.CARDS.size()):
		var fixture: Array = samples.get(id,[3,[]])
		var r := sample(fixture[1],id,fixture[0])
		for i: int in fixture[1].size():
			if r.at(i):
				r.slots[i].sortie = r.wave-1
				r.slots[i].position = i
		var card := r.actions.preview()
		var choices := r.actions.options()
		check(card.id==id and card.active==samples.has(id),"spec %d"%id)
		check(card.active==(not choices.is_empty()),"options %d"%id)
		if choices.is_empty():
			check(not r.use_strategy([]),"refuse empty order %d"%id)
		else:
			var stock := r.stock_rng.state
			var funds := r.p.funds
			var info := r.actions.forecast(choices[0])
			check(not info.is_empty() and r.stock_rng.state==stock and r.p.funds==funds,"preview %d"%id)
			check(r.use_strategy(choices[0]) and funds-r.p.funds==card.cost,"order %d"%id)
		r.settle()
		check(r.strategy==id and r.defense_limit()==0,"standard settlement %d"%id)

func _ready() -> void:
	strategy_orders()
	layers_of_rules()
	layers_and_costs()
	obtain()
	layout()
	shops()
	saved_orders()
	print("PortRules checks: %d failures: %d"%[checks,faults])
	get_tree().quit(int(faults>0))
