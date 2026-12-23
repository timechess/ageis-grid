extends RefCounted

# One source event, one set of recipients. This object holds no gameplay
# state. DockRun owns the event ledger so rescue, replay and save agree.
const D := preload("res://src/build/Modules.gd").DATA
const P := preload("res://src/build/Pacts.gd")
const S := preload("res://src/build/Strategies.gd")
const T := preload("StrategyOrders.gd")
const Departure := preload("res://src/build/Departure.gd")
var _host: WeakRef
var r: Variant:
	get: return _host.get_ref()

func _init(run: Variant) -> void:
	_host = weakref(run)

func rank(n: int,base: int,elite: int) -> int:
	return elite if r.quality(n)==2 else base

func value(n: int) -> int:
	return r.stack_value(n)

func award(n: int,targets: Array,amount: int,assisted := -1) -> void:
	var grants := {}
	for t: int in targets: grants[t] = amount
	r.distribute(n,grants,1,false,assisted)

func others(n: int) -> int:
	var count := 0
	for i in 8:
		if r.owns_slot(i) and n in r.printed(i): count += 1
	return count

func obtain(n: int,elite: bool,times: int,replay: bool,prior: int) -> void:
	if r.p.lock_layers or r.locked_port() or not n or n in r.blocked: return

	if D[n].get("when","")!="obtain": return
	var amount: int = D[n].elite_amount if elite else D[n].amount
	match n:
		16: amount += (2 if elite else 1)*r.tier
		132:
			if (prior if prior>=0 else others(P.TIME))>=2: amount += 4 if elite else 2
		139:
			if r.events.get("sold",false): amount += 4 if elite else 2
		145:
			if prior>0 or replay: amount *= 2
	var payout := {int(D[n].target):amount*times}
	if D[n].has("also"): payout[D[n].also] = amount*times
	r.distribute(n,payout,times,true)

func arrive() -> void:
	var old: Dictionary = r.events
	r.events = {}
	if r.strategy==S.REMOTE:
		for key: String in ["choice","models"]:
			if old.has(key): r.events[key] = old[key]
	if r.frozen:
		var frozen := {}
		for j: int in r.offers.size():
			if r.offers[j]: frozen[j] = r.offers[j]
		r.events.frozen = frozen
		if frozen.size() and r.actions.before_flip(S.FORECAST): r.events.forecast = true

	if r.has(33) and old.get("chronos",false):
		var gifts := {P.TIME:value(33)}
		if r.p.active(P.VOLLEY): gifts[P.VOLLEY] = rank(33,3,6)
		r.distribute(33,gifts)
	r.award(61)
	for slot: int in r.partners(123):
		r._obtain(r.at(slot),r.slots[slot].elite,r.quality(123),true)

func sell(i: int) -> void:
	var n: int = r.at(i)
	var item: Dictionary = r.slots[i]
	r.events.sold = true
	if n!=77 and item.get("born",-1)==r.wave: r.award(77)
	if n!=143 and r.has(143): award(143,[P.PAY],value(143)+(rank(143,2,4) if item.elite else 0))
	if r.wave<2 or item.get("sortie",-1)!=r.wave-1: return
	r.actions.sell_old(n)

	if n!=131 and r.has(131): award(131,[P.RAM],value(131)+(rank(131,2,4) if r.belongs(i,P.RAM) else 0))
	var pos: int = item.get("position",-1)
	var mate := pos^1
	if not r.actions.stayed(mate) or not r.owns_slot(mate): mate = -1
	if n!=18 and r.has(18):
		if r.config.get(18,0)==1:
			award(18,r.actions.active_tags(mate,T.MINOR.filter(func(t: int) -> bool: return t in T.COMBAT)),rank(18,3,6),mate)
		else: r.award(18)

func buy(n: int,j: int) -> void:
	# Read equipment before replacing a pair with its third copy.
	r.events.get("frozen",{}).erase(j)
	if D[n].get("instant",false):
		r.award(34)
		return
	if r.actions.discount(n): r.events.furnace = true
	if r.has(136) and r.normals(n).size():
		award(136,[P.AIM],value(136)+(rank(136,2,4) if r.triple_parts(n).size()>=2 else 0))
	if r.has(138):
		var tags: Array = r.partner_tags(138).filter(func(t: int) -> bool: return t>=6 and t in T.COMBAT and r.p.active(t))
		award(138,tags,value(138))
	if r.actions.before_flip(S.ANALYSIS) and P.ETCH in D[n].tags and not r.events.get("sampled",false):
		r.events.sampled = true
		if r.actions.stock(j,-1,D[n].tier,n,1): r._check_frequency()

func refresh(paid: bool) -> void:
	if paid:
		r.award(142)
		if r.has(134) and not r.events.get("tailwind",false):
			r.events.tailwind = true
			r.p.free += r.quality(134)
		if r.strategy==S.SUPPLY and r.paid_rolls==1:
			r.events.supply_roll = true
			r.p.free += 1
	else:
		r.events.free_rolls = int(r.events.get("free_rolls",0))+1
		r.award(39)
		r.award(134)

func priority(queue: Array,_paid: bool,other: Array) -> Array:
	var count: int = r.offers.count(0)-queue.size()-other.size()
	if count<=0: return []
	var results := []
	for entry: Array in [["salvage_roll",P.RAM],["forecast",P.FLAME]]:
		if not r.events.get(entry[0],false): continue
		if not count: break
		var draw: Array = r.sample_cards(1,0,[entry[1]],queue+other+results)
		r.events.erase(entry[0])
		count -= draw.size()
		results.append_array(draw)
	return results

func upgraded() -> void:
	r.award(144)
	if r.actions.before_flip(S.DELIVERY): r.actions.stock(-1,P.TIME)

# Payment and activation occur only after the complete quote is accepted.
func apply_quote(n: int, repeat := false, ceiling := 0) -> Dictionary:
	var quote := Departure.quote(r,n,repeat,ceiling)
	if quote.grants.is_empty(): return {}
	var given: Dictionary = r.distribute(n,quote.grants,quote.uses,repeat,quote.assist)
	if given.is_empty(): return {}
	if quote.payment:
		r.events.balance -= quote.payment
		r.events.payments[n] = int(r.events.payments.get(n,0))+quote.payment
	r.p.free -= quote.refreshes
	return given

func launch(n: int) -> void:
	if not r.has(n) or r.p.lock_layers or r.locked_port(): return
	var given := apply_quote(n)
	if given.is_empty(): return
	r.events.launch[n] = given
	if not r.repeatable_launch(n): return
	for slot: int in r.partners(n):
		if r.at(slot)==124:
			for k: int in r.quality(124): apply_quote(n,true)
	if r.strategy==S.RELAUNCH and r.events.get("action",[])==[r.owners[n]]:
		apply_quote(n,true)

func settle() -> void:
	var start_layers: PackedInt32Array = r.p.layers.duplicate()
	var balance: int = r.p.funds
	r.events.balance = balance
	r.events.payments = {}
	r.events.launch = {}
	r.actions.prepare()
	if r.p.active(P.SHARE): r.strategy_layers(range(P.NAMES.size()),r.p.gift_layers())
	var prior := int(r.gains.get(118,0))
	for n: int in Departure.ORDER:
		if n==118: r.yard_target = r.stack_target(118)
		launch(n)
	r.yard_layers = int(r.gains.get(118,0))-prior
	# Receipts issued during settlement belong to the following visit.
	r.p.funds -= balance
	r.tactics.previous_fit = range(8).map(func(i: int) -> int: return r.at(i))
	r.actions.after_settle()
	r.events.chronos = r.has(33) and r.partner_has(33,P.TIME)
	r.tactics.shields = {4:r.at(4),5:r.at(5)}
	r.events.elite_parts = 0
	for i in range(0,8,2):
		if r.slots[i].get("elite",false) or r.slots[i+1].get("elite",false): r.events.elite_parts += 1
	for i in 8:
		if r.at(i):
			r.slots[i].sortie = r.wave
			r.slots[i].position = i
	r.cache_launch(start_layers)
