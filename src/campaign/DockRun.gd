extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const P := preload("res://src/build/Pacts.gd")
const DATA := preload("res://src/build/Modules.gd").DATA
const PART := ["武器","引擎","护盾","核心","货舱"]
const Stock := preload("ShopStock.gd")
const TRANSFER := Stock.TRANSFER
const OWN_ACTIVE := -4
const PARTNER_ACTIVE := -5
const OWN_MINOR := -6
const PARTNER_MINOR := -7
const COST := [0,4,7,9,11,13,0]
const CARGO_PACTS := [P.LUCK,P.PAY,P.SHARE]
const DIRECTED := [21,28,59,73,82]
var p := P.new()
var wave := 0
var run_id := ""
var schedule := []
var burden := preload("Ordeals.gd").new()
var fitting := false
var endless := false
var transition := {}
var ledger := preload("FlightLog.gd").new()

func locked_port() -> bool:
	return endless or fitting or not burden.choices.is_empty()

# Shared by restarting from launch and refitting. Intentionally outside both snapshots.
const RESCUES := 2
var rescues := RESCUES
const Voyage := preload("Voyage.gd")
var voyage: Voyage
var fleet_rng := RandomNumberGenerator.new()
var stock_rng := RandomNumberGenerator.new()
var tier := 1
var cost: int = COST[1]
var upgraded := false
var pool := {}
var bans: Array[int] = []
var blocked := {}
var excluded := {}
# Only the first successful layer award for each faction can share a bonus.
var shared := {}
var gains := {}
var income := {}
var refunds := 0
var saved_bonus := 0
var paid_rolls := 0
var slots: Array[Dictionary] = []
var offers: Array[int] = []
# The issued badge belongs to a shelf position, never to the shared catalogue.
var badges := {}
var frozen := false
var keep := []
var orders := []
# Transient receipts only. A fresh shelf never promises what's still in stock.
var receipts := {}
var echoes := {}
var frequency := {}
var yard_target := -1
var yard_layers := 0
var saved := 0
var spent := 0
var rolls := 0
var triples := 0
var discounts := {}
var pending: Array[Dictionary] = []
var config := {}
var owners := {}
var uses := {}
var progress := {}
var note := ""
var opening := PackedInt32Array()
var changes := []
var before := {}
var berth := {}
var rerolls := 0
var pin := -1
var discovery_rank := 0

func _init() -> void:
	for i in 18: slots.append({})
	for n in range(1,DATA.size()): pool[n] = Stock.supply(n)

const MAJOR_BANS := 3
const MINOR_BANS := 4

func roll_bans() -> void:
	var major := range(6)
	var minor := range(6,18)
	major.shuffle()
	minor.shuffle()
	set_bans(major.slice(0,MAJOR_BANS)+minor.slice(0,MINOR_BANS))

func set_bans(ids: Array) -> void:
	assert(wave==0 and bans.is_empty())
	bans.assign(ids)
	bans.sort()
	for t in bans: excluded[t] = []
	for n in range(1,DATA.size()):
		var causes := Stock.blocked_by(n,bans)
		if not causes.is_empty():
			blocked[n] = true
			pool[n] = 0
			for t: int in causes: excluded[t].append(n)

	for t in bans:
		excluded[t].sort_custom(func(a: int,b: int) -> bool:
			if DATA[a].tier==DATA[b].tier: return a<b
			return DATA[a].tier<DATA[b].tier)

func available_tags(n: int) -> Array:
	return [] if not n or n in blocked else DATA[n].tags

func transfer_pool() -> Array:
	var allowed := []
	for t in P.NAMES.size():
		if t not in bans and t not in [P.SEAT,P.SOLO,P.LUCK,P.SHARE,P.PAY]: allowed.append(t)
	return allowed

func label_offer(j: int) -> void:
	badges.erase(j)
	if offers[j]==TRANSFER:
		var allowed := transfer_pool()
		if allowed.size(): badges[j] = allowed[stock_rng.randi_range(0,allowed.size()-1)]

func offer_tags(j: int) -> Array:
	if j<0 or j>=offers.size() or not offers[j]: return []
	if offers[j]==TRANSFER: return [badges[j]] if j in badges else []
	return available_tags(offers[j])

func excluded_major(t: int) -> bool:
	return t<6 and t in bans

func card(n: int, elite := false, price := 0) -> Dictionary:
	return {"id":n,"elite":elite,"paid":price}

func at(i: int) -> int:
	return int(slots[i].get("id",0)) if i>=0 and i<18 else 0

func quality(n: int) -> int:
	return 2 if has(n) and slots[owners[n]].elite else 1

func has(n: int) -> bool:
	return owners.has(n)

func full(part: int) -> bool:
	return at(part*2)>0 and at(part*2+1)>0

func where(n: int, part: int) -> bool:
	return has(n) and (int(owners[n])>>1)==part

func alone(n: int, part: int) -> bool:
	return where(n,part) and not at(owners[n]^1)

func printed(i: int) -> Array:
	return available_tags(at(i)) if at(i) else []

func tags(i: int) -> Array:
	var all := printed(i).duplicate()
	if all.is_empty(): return []
	for t: int in slots[i].get("added",[]):
		if t not in all and not excluded_major(t): all.append(t)
	return all

func partner(n: int) -> int:
	if not has(n) or owners[n]>=8: return -1
	var other: int = owners[n]^1
	return other if at(other) and owners.get(at(other),-1)==other else -1

func _single_target(n: int) -> int:
	var t: int = DATA[n].get("target",-99)
	if t>=0: return t
	if t==-1:
		for tag: int in tags(partner(n)):
			if tag<6: return tag
	elif t==-2:
		var lowest := -1
		for j in 6:
			if p.active(j) and (lowest<0 or p.layers[j]<p.layers[lowest]): lowest = j
		return lowest
	elif t==-3:
		var pick: int = config.get(n,-1)
		if pick>=6 and pick<P.NAMES.size() and pick not in [P.SEAT,P.SOLO] and p.active(pick):
			return pick
	return -1

func stack_targets(n: int) -> Array:
	if not has(n) or not DATA[n].has("target"): return []
	var rule: int = DATA[n].target
	if rule>OWN_ACTIVE:
		var single := _single_target(n)
		if single<0 or excluded_major(single): return []
		# A second printed recipient, unlike a transferred badge, may bank
		# layers before its pact is active. Both use one trigger together.
		var also: int = DATA[n].get("also",-1)
		if also>=0 and also!=single and not excluded_major(also): return [single,also]
		return [single]
	var slot: int = partner(n) if rule in [PARTNER_ACTIVE,PARTNER_MINOR] else owners[n]
	var result := []
	for t: int in tags(slot):
		if t in [P.SEAT,P.SOLO] or not p.active(t) or excluded_major(t): continue
		if rule in [OWN_MINOR,PARTNER_MINOR] and t<6: continue
		result.append(t)
	return result

func stack_target(n: int) -> int:
	var targets := stack_targets(n)
	return targets[0] if targets.size() else -1

func stack_value(n: int) -> int:
	var card_data: Dictionary = DATA[n]
	return int(card_data.get("elite_amount",card_data.amount+1)) if quality(n)==2 else int(card_data.amount)

func subset(a: Array, big: bool) -> Array:
	return a.filter(func(t: int) -> bool: return (t<6)==big)

func group(part: int, big := false) -> Array:
	var a := []
	for i in range(part*2,part*2+2):
		if owners.get(at(i),-1)!=i: continue
		for t: int in tags(i):
			if (t<6)==big and t not in a: a.append(t)
	return a

func common(a: Array, b: Array) -> Array:
	return a.filter(func(t: int) -> bool: return t in b)

func active_minor(a: Array) -> Array:
	return a.filter(func(t: int) -> bool: return t>=6 and t not in [15,17] and p.active(t))

func rebuild() -> void:
	owners.clear()
	p.pieces.fill(0)
	p.extension_ticks = 0
	p.promoted = -1
	var counted := {}
	for i in 18:
		var n := at(i)
		if not n or n in blocked: continue
		if i<8 or DATA[n].cargo:
			if not has(n) or (slots[i].elite and not slots[owners[n]].elite and (i<8 or owners[n]>=8)):
				owners[n] = i
	for i in 18:
		var n := at(i)
		if not n or n in blocked or (i<8 and owners.get(n,-1)!=i): continue
		for t: int in tags(i):
			if i>=8 and t not in CARGO_PACTS: continue
			var key := 20*n+t
			if counted.has(key): continue
			counted[key] = true
			p.pieces[t] += 1
	if where(56,3) and partner(56)>=0:
		p.extension_ticks = (120 if quality(56)==2 else 90)*mini(3,subset(tags(partner(56)),false).size())
	p.cone_rank = quality(20) if has(20) else 0
	p.shard_rank = quality(63) if has(63) else 0
	p.prism = (2.2 if quality(12)==2 else 1.85) if where(12,0) and p.active(P.FOLD) and P.FOLD in tags(partner(12)) else 1.0
	p.lens_rank = quality(55) if has(55) else 0
	p.spark_cost = (45 if quality(72)==2 else 60) if has(72) else 0
	p.compile_stats()

# Printed single-faction awards can bank layers. Multi-faction awards
# snapshot the currently active recipients, including permanent transfers.
func award(n: int, times := 1) -> void:
	if endless or fitting or not has(n) or times<=0 or not DATA[n].has("target"): return
	var count := mini(times,DATA[n].cap-int(uses.get(n,0)))
	if count<=0: return
	var targets := stack_targets(n)
	if targets.is_empty(): return
	var gift := p.gift_layers() if p.active(P.SHARE) else 0
	uses[n] = int(uses.get(n,0))+count
	for t: int in targets:
		var prior := p.layers[t]
		var extra := gift if not shared.has(t) else 0
		p.grant(t,stack_value(n)*count+extra,true)
		if p.layers[t]>prior:
			shared[t] = true
			gains[n] = int(gains.get(n,0))+p.layers[t]-prior
	p.compile_stats()

func tick(n: int, interval: float, amount := 1.0, key := "") -> bool:
	# Combat counters (e.g. interception volleys) still run. Do not allocate
	# per-enemy/per-trail progress for locked layer producers in endless.
	if not has(n) or (endless and DATA[n].has("target")): return false
	var k := str(n)+":"+key
	var v := float(progress.get(k,0))+amount
	progress[k] = fmod(v+0.0000001,interval)
	return v+0.0000001>=interval

# Purchases spend the one-port allowance first.
func temporary_balance() -> int:
	return maxi(0,int(income.get("苦难奖励",0))-spent)

func deposit_balance() -> int:
	return p.funds-temporary_balance()

func can_deposit() -> bool:
	return wave<15 and has(13) and deposit_balance()>=2

static func shipyard_count(leftover: int) -> int:
	return mini(DATA[118].cap,leftover>>1)

func settle() -> void:
	var start_layers := p.layers.duplicate()
	var balance := p.funds
	var deposit := can_deposit()
	var minors := 0
	for t in range(6,18):
		if p.active(t): minors += 1
	award(83,minors>>1)
	if has(3) and P.TIME in tags(partner(3)): award(3)
	if where(16,0) and P.AIM in tags(partner(16)): award(16)
	var cargo := {}
	for i in range(8,18):
		if at(i): cargo[at(i)] = true
	if cargo.size()>=2: award(22)
	award(61,active_minor(group(0)).size())
	for part in 4:
		var majors := group(part,true)
		if majors.size()>=2: award(37)
		if slots[part*2].get("elite",false) or slots[part*2+1].get("elite",false): award(62)
	if deposit:
		saved = 2
		saved_bonus = quality(13)
	# Snapshot the recipient after the other launch awards. Both payments
	# must go to this one pact even if the first changes which one is lowest.
	yard_target = stack_target(118)
	var previous := int(gains.get(118,0))
	award(118,shipyard_count(balance-saved))
	yard_layers = int(gains.get(118,0))-previous
	# Dividends earned during settlement belong to the next port.
	p.funds -= balance
	before = {"shared":shared.duplicate(),"start_layers":start_layers,"p":p.snapshot(),"uses":uses.duplicate(),"gains":gains.duplicate(),"funds":p.funds,"pay":p.pay_this_wave}

func reset_battle() -> void:
	shared = before.shared.duplicate()
	p = before.p.snapshot()
	p.funds = before.funds
	p.pay_this_wave = before.pay
	uses = before.uses.duplicate()
	gains = before.gains.duplicate()
	progress.clear()

# Include future ranks, and cards already on the shelf which a reroll can
# return. A minor ban never removes a badge from a surviving chassis.
func faction_stock(t: int) -> Array:
	var by_tier := [[],[],[],[],[],[]]
	for n in range(1,DATA.size()):
		if pool[n]<=0 and n not in offers: continue
		if t in available_tags(n) or (n==TRANSFER and t in transfer_pool()):
			by_tier[DATA[n].tier-1].append(n)
	return by_tier

func sample_cards(count: int, rank := 0, part := -1, include: Array = [], exclude: Array = [], shelf := false) -> Array:
	return Stock.draw(eligible_cards(rank,part,include,exclude,shelf),pool,stock_rng,count)

# Inspections may enumerate stock, but never advance the shop's random stream.
func eligible_cards(rank := 0, part := -1, include: Array = [], exclude: Array = [], shelf := false) -> Array:
	var candidates := []
	for n in range(1,DATA.size()):
		var d: Dictionary = DATA[n]
		if n in blocked or pool[n]<=0 or n in exclude: continue
		if d.get("instant",false) and not shelf: continue
		if (rank and d.tier!=rank) or (not rank and d.tier>tier): continue
		if part>=0 and d.part!=part: continue
		if include.size() and common(available_tags(n),include).is_empty(): continue
		candidates.append(n)
	return candidates

func refill(manual: bool, paid := false) -> void:
	if locked_port(): return
	receipts.clear()
	echoes.clear()
	frequency.clear()
	_return_stock(manual)
	var copy_order := recast_stock() if manual else 0
	var queue := stock_queue(copy_order) if manual else []
	var priority := _reserve_priority(paid,queue)
	var fresh := []
	for j in offers.size():
		if offers[j]: continue
		var chosen: int = priority.pop_front() if priority.size() else 0
		if chosen: receipts[j] = 82
		if not chosen and queue.size():
			chosen = queue.pop_front()
			if chosen==copy_order:
				receipts[j] = 28
				consume(28)
				copy_order = 0
			else:
				receipts[j] = 9
				orders.erase(chosen)
		if not chosen:
			var options := sample_cards(1,0,-1,[],[],true)
			if options.is_empty(): continue
			chosen = options[0]
		pool[chosen] -= 1
		offers[j] = chosen
		label_offer(j)
		fresh.append(chosen)
	frozen = false
	if manual:
		rolls += 1
		_reward_refresh(fresh)

func _return_stock(manual: bool) -> void:
	# A berth mark pins the offer itself, including its badge and discount.
	# Auto-resupply leaves it alone. The pilot's next roll redeems it.
	if not eligible_economy(21): keep.clear()
	keep = keep.filter(func(j: int) -> bool: return j>=0 and j<offers.size() and offers[j]>0)
	if keep.size()>quality(21): keep.resize(quality(21))
	for j in offers.size():
		if (manual or not frozen) and j not in keep and offers[j]:
			pool[offers[j]] += 1
			offers[j] = 0
			badges.erase(j)
			discounts.erase(j)
		elif manual and j in keep:
			receipts[j] = 21
			discounts[j] = int(discounts.get(j,0))+1
	offers.resize(4+int(tier>=3)+int(tier>=5))
	if manual and keep.size(): consume(21)

func toggle_mark(j: int) -> void:
	if j not in dispatch_targets(21): return
	if j in keep: keep.erase(j)
	else:
		if keep.size()>=quality(21): keep.pop_front()
		keep.append(j)
	note = ""

# Dispatch is a port action. The weapon-slot restriction belongs to the
# item being copied, never to the order itself. All choices are opt-in.
func can_assign(n: int) -> bool:
	# Joint Order can be redirected for the next visit even after its last use.
	return not locked_port() and (has(n) if n==73 and wave<15 else eligible_economy(n))

func dispatch_targets(n: int) -> Array:
	var result := []
	if not can_assign(n): return result
	match n:
		21:
			for j in offers.size():
				if offers[j]: result.append(j)
		28:
			for i in (8 if quality(28)==2 else 2):
				var id := at(i)
				if id and id!=28 and id not in blocked and not slots[i].elite and DATA[id].tier<=tier:
					result.append(i)
		59:
			for i in range(8,18):
				if not trade_candidates(i).is_empty(): result.append(i)
		73: return active_minor(range(6,P.NAMES.size()))
		82:
			for t in 6:
				if p.active(t): result.append(t)
	return result

func dispatch(n: int, target: int) -> void:
	if n not in [28,73,82] or not can_assign(n): return
	if config.get(n)==target: config.erase(n)
	elif target in dispatch_targets(n): config[n] = target
	else: return
	note = ""

func recast_stock() -> int:
	var src: int = config.get(28,-1)
	if src<0 or src not in dispatch_targets(28): return 0
	var id := at(src)
	return id if pool[id]>0 else 0

# Work out the exact reservations that fit before rolling for Relic Hunt.
# Missing stock or an overfull shelf delays a Manifest instead of erasing it.
func stock_queue(copy_order: int) -> Array:
	var room := offers.count(0)
	var queue := [copy_order] if copy_order and room else []
	for n: int in orders:
		if queue.size()>=room: break
		if n not in blocked and pool.get(n,0)>queue.count(n): queue.append(n)
	return queue

func priority_room(queue: Array) -> int:
	return mini(quality(82),maxi(0,offers.count(0)-queue.size()))

func _reserve_priority(paid: bool,queue: Array) -> Array:
	var priority := []
	if paid and eligible_economy(82) and config.has(82):
		var tag: int = config[82]
		if tag in dispatch_targets(82):
			priority = sample_cards(priority_room(queue),tier,-1,[tag],queue)
			if not priority.is_empty(): consume(82)
	return priority

func _reward_refresh(fresh: Array) -> void:
	var held := {}
	for i in 18:
		if at(i): held[at(i)] = true
	var incoming := {}
	for n: int in fresh:
		if held.has(n): echoes[n] = true
		var rank: int = DATA[n].tier
		incoming[rank] = int(incoming.get(rank,0))+1
	var total := {}
	for n: int in offers:
		if not n: continue
		var rank: int = DATA[n].tier
		total[rank] = int(total.get(rank,0))+1
		if total[rank]>=3 and incoming.get(rank,0)>=2: frequency[rank] = true
	if not echoes.is_empty(): award(36)
	if not frequency.is_empty(): award(58)

func credit(reason: String, amount: int) -> void:
	if amount<=0: return
	p.funds += amount
	income[reason] = int(income.get(reason,0))+amount

func earnings() -> int:
	var total := p.funds+spent
	for key: String in ["拨款","本金","出售","苦难奖励"]: total -= int(income.get(key,0))
	return maxi(0,total)

func base_pay() -> int:
	return mini(10,3+wave)

func eligible_economy(n: int) -> bool:
	return has(n) and int(uses.get(n,0))<DATA[n].cap

func cash(n: int, amount: int) -> void:
	uses[n] = int(uses.get(n,0))+1
	credit(DATA[n].name,amount)

func stage_name(id: int) -> String:
	var slot := Voyage.BOSS.find(id)
	if slot<0 or slot>=schedule.size(): return Voyage.NAMES[id]
	return (L.t("终焉 · ") if id==15 else "")+L.t(Voyage.Stats.ROWS[schedule[slot]][Voyage.Stats.NAME])

func enter() -> void:
	if locked_port() or wave>=15 or pending.size(): return
	# Manifest grants one free roll per reservation. A retry restores
	# combat stats from a separate snapshot, so use the launch balance.
	p.free = mini(int(berth.get("free",p.free)),orders.size())
	berth.clear()
	before.clear()
	changes.clear()
	for t in opening.size():
		var diff := p.layers[t]-opening[t]
		if diff>0: changes.append(L.fmt("%s +%d",[P.NAMES[t],diff]))
	opening = p.layers.duplicate()
	wave += 1
	if schedule.is_empty(): schedule = Voyage.draw_bosses(fleet_rng)
	var head := str(schedule[Voyage.BOSS.find(wave)]) if wave in Voyage.BOSS else ""
	voyage = Voyage.new(wave,fleet_rng,head,burden)
	uses.clear()
	shared.clear()
	progress.clear()
	# Port allowances reset. Standing targets survive until cancelled, spent
	# or unbound. A temporarily inactive faction just suspends its order.
	gains.clear()
	income.clear()
	pending.clear()
	p.pay_this_wave = 0
	if p.funds>0: income["分红"] = p.funds
	credit("拨款",base_pay())
	credit("苦难奖励",burden.collect_funds())
	credit("本金",saved)
	credit("利息",saved_bonus)
	saved = 0
	saved_bonus = 0
	refunds = 0
	paid_rolls = 0
	spent = 0
	rolls = 0
	triples = 0
	upgraded = false
	if wave>1: cost = maxi(0,cost-1)
	rebuild()
	refill(false)
	if full(2) and has(8): cash(8,quality(8))
	note = ""

func pay(price: int) -> bool:
	if locked_port(): return false
	if p.funds<price:
		note = "资金不足"
		return false
	p.funds -= price
	spent += price
	if price>0 and eligible_economy(40):
		var paid := int(progress.get("ledger",0))+price
		while paid>=6 and eligible_economy(40):
			cash(40,quality(40))
			paid -= 6
		progress["ledger"] = paid
	return true

func refresh() -> void:
	if locked_port(): return
	var paid := p.free==0
	if paid and not pay(1): return
	if not paid: refunds += 1
	p.refresh()
	if paid:
		paid_rolls += 1
		award(73)
		if eligible_economy(7) and tick(7,3-quality(7)):
			uses[7] = int(uses.get(7,0))+1
			p.free += 1
	refill(true,paid)
	# Receipts and order badges are drawn on the actual goods and modules.
	note = ""

func upgrade() -> void:
	if locked_port(): return
	if tier==6 or upgraded or not pay(cost): return
	tier += 1
	cost = COST[tier]
	upgraded = true
	while offers.size()<4+int(tier>=3)+int(tier>=5):
		var a := sample_cards(1,0,-1,[],[],true)
		if a.is_empty(): break
		offers.append(a[0])
		label_offer(offers.size()-1)
		pool[a[0]] -= 1
	note = ""

func base_price(n: int) -> int:
	if DATA[n].get("consume",false) and n!=TRANSFER: return 1 if DATA[n].tier<=2 else 2
	var rank: int = DATA[n].tier
	return 2 if rank==1 else (4 if rank>=5 else 3)

func shelf_price(j: int) -> int:
	return maxi(1,base_price(offers[j])-int(discounts.get(j,0))) if offers[j] else 0

func price(j: int) -> int:
	var n := offers[j]
	if not n: return 0
	return quoted(n,int(discounts.get(j,0)))

func quoted(n: int, discount := 0) -> int:
	var cost_ := maxi(1,base_price(n)-discount)
	if DATA[n].part==1 and where(50,1) and eligible_economy(50):
		cost_ = maxi(1,cost_-1-quality(50))
	return cost_

func normals(n: int) -> Array:
	var a := []
	for i in 18:
		if at(i)==n and not slots[i].elite: a.append(i)
	return a

func space() -> int:
	for k in 18:
		var i := (k+8)%18
		if not at(i): return i
	return -1

# A consumed item releases its stock but is never a sale. In particular
# it must not pay a resale bonus or trigger any sale-driven layer awards.
func consume(n: int) -> void:
	if locked_port(): return
	if not has(n) or not DATA[n].get("consume",false): return
	var i: int = owners[n]
	pool[n] += 3 if slots[i].elite else 1
	unbind(i,false,true)
	slots[i] = {}
	uses[n] = int(uses.get(n,0))+1
	rebuild()

func take_offer(j: int, paid: int) -> void:
	var n := offers[j]
	if paid<shelf_price(j):
		uses[50] = 1
		progress["50:saved"] = shelf_price(j)-paid
	refunds += base_price(n)-paid
	discounts.erase(j)
	receipts.erase(j)
	offers[j] = 0
	badges.erase(j)
	keep.erase(j)
	if DATA[n].get("instant",false):
		pool[n] += 1
		uses[n] = int(uses.get(n,0))+1
	note = ""

func transfer_targets(j: int) -> Array:
	if locked_port() or not pending.is_empty() or j<0 or j>=offers.size() or offers[j]!=TRANSFER: return []
	return badge_targets(badges.get(j,-1))

func badge_targets(t: int) -> Array:
	var choices := []
	if t not in transfer_pool(): return choices
	for i in 8:
		if at(i) and t not in tags(i): choices.append(i)
	return choices

func add_badge(i: int,t: int) -> bool:
	if fitting or endless or i not in badge_targets(t): return false
	if not slots[i].has("added"): slots[i].added = []
	slots[i].added.append(t)
	rebuild()
	return true

func transfer(j: int, i: int) -> bool:
	if i not in transfer_targets(j):
		note = "请指定尚无该阵营的已装配插件"
		return false
	var paid := price(j)
	if not pay(paid): return false
	var t: int = badges[j]
	if not add_badge(i,t): return false
	take_offer(j,paid)
	note = L.fmt("%s 已追加 %s",[DATA[at(i)].name,P.NAMES[t]])
	return true

func buy(j: int) -> void:
	if locked_port(): return
	if j<0 or j>=offers.size(): return
	var n := offers[j]
	if not n or n in blocked or pending.size(): return
	if n==TRANSFER:
		note = "请先选择转职目标"
		return
	var dest := space()
	var instant: bool = DATA[n].get("instant",false)
	if not instant and dest<8 and normals(n).size()<2:
		note = "货舱已满。装配或出售插件后可继续购买。"
		return
	var paid := price(j)
	if p.funds<paid:
		note = "资金不足"
		return
	var options := []
	if instant:
		if n==4:
			options = sample_cards(2,tier,0)
			if options.is_empty(): options = sample_cards(2,0,0)
		else: options = sample_cards(3)
		if options.is_empty():
			note = "没有符合条件的候选"
			return
	if not pay(paid): return
	take_offer(j,paid)
	if instant:
		if n==9: p.free += 1
		pending.append({"type":n,"slot":j,"choices":options,"left":1})
	else: acquire(n,paid,dest)

func acquire(n: int, paid: int, dest: int, _trigger := false) -> void:
	if n in blocked or DATA[n].get("instant",false): return
	var a := normals(n)
	var merge := a.size()>=2
	var target := dest if dest>=0 and not at(dest) else space()
	var added := []
	if merge:
		target = a[0]
		for k: int in [a[0],a[1]]:
			for t: int in slots[k].get("added",[]):
				if t not in added: added.append(t)
		unbind(a[1],true)
		slots[a[1]] = {}
	if target<0: return
	unbind(target,merge)
	slots[target] = card(n,merge,paid)
	if added.size(): slots[target].added = added
	rebuild()
	if merge:
		triples += 1
		note = ""
		discovery_rank = quality(42) if eligible_economy(42) else 0
		rerolls = discovery_rank
		pin = -1
		discover()

func discover() -> void:
	var rank := mini(6,tier+1)
	var a := [pin] if pin>0 else []
	a.append_array(sample_cards(3-a.size(),rank,-1,[],a))
	if a.size(): pending.append({"type":0,"choices":a,"left":1})

func reroll_discovery() -> void:
	if pending.is_empty() or pending[0].type!=0 or rerolls<=0: return
	if rerolls==discovery_rank:
		if not eligible_economy(42): return
		consume(42)
	var at_index: int = pending[0].choices.find(pin)
	pending.pop_front()
	rerolls -= 1
	discover()
	if at_index>0 and not pending.is_empty() and pending[0].choices.size()>at_index:
		pending[0].choices.remove_at(0)
		pending[0].choices.insert(at_index,pin)

# A cradle cannot take an elite or itself. Eligibility and preview use
# the same unweighted pool, without advancing the shop generator.
func trade_input(i: int) -> bool:
	return i>=8 and at(i)!=0 and at(i)!=59 and not slots[i].elite

func trade_candidates(i: int) -> Array:
	if not trade_input(i): return []
	var source := printed(i)
	if source.is_empty(): return []
	var tags_needed := [source[0]] if source[0]<6 else source
	var n := at(i)
	return eligible_cards(mini(6,DATA[n].tier+1),-1,tags_needed,[n])

func trade(i: int) -> void:
	if locked_port() or not pending.is_empty() or not eligible_economy(59): return
	var candidates := trade_candidates(i)
	if candidates.is_empty(): return
	# Browsing a trade must neither spend the original nor reroll the shop.
	var sample := RandomNumberGenerator.new()
	sample.seed = stock_rng.seed
	sample.state = stock_rng.state
	var choices := Stock.draw(candidates,pool,sample,quality(59))
	pending.append({"type":59,"slot":i,"choices":choices,"left":1,"after_trade":sample.state})

func back_from_trade() -> bool:
	if pending.is_empty() or pending.front().type!=59: return false
	pending.pop_front()
	return true

func choose(j: int) -> void:
	var task: Dictionary = pending.front()
	var n: int = task.choices[j]
	task.choices.remove_at(j)
	task.left -= 1
	if not task.left or task.choices.is_empty(): pending.pop_front()
	match int(task.type):
		0:
			if pool[n]<=0: return
			pool[n] -= 1
			acquire(n,0,-1,false)
		4:
			var index: int = task.get("slot",-1)
			if index<0: index = offers.find(0)
			if index>=0 and not offers[index]:
				replace_offer(index,n)
				discounts[index] = 1
				receipts[index] = 4
			else: note = "无可替换商品"
		9: orders.append(n)
		59:
			var k: int = task.slot
			stock_rng.state = task.get("after_trade",stock_rng.state)
			consume(59)
			unbind(k)
			pool[at(k)] += 1
			pool[n] -= 1
			slots[k] = {}
			acquire(n,0,k,false)

func replace_offer(j: int, n: int) -> void:
	if n in blocked or pool[n]<=0: return
	if offers[j]: pool[offers[j]] += 1
	keep.erase(j)
	discounts.erase(j)
	offers[j] = n
	label_offer(j)
	pool[n] -= 1

# Preserve dispatch orders when unrelated equipment moves.
func unbind(i: int, merging := false, spent_order := false) -> void:
	# A promoted order keeps its target. A promoted original is no longer
	# a standard module and can never be copied by Recast.
	if i==config.get(28,-1): config.erase(28)
	var n := at(i)
	if merging or n not in [21,28,73,82] or owners.get(n,-1)!=i: return
	if not spent_order:
		for other in slots.size():
			if other==i or at(other)!=n: continue
			if n==21 and not slots[other].elite and keep.size()>1: keep.resize(1)
			return
	config.erase(n)
	if n==21: keep.clear()

func exchange(i: int, j: int) -> void:
	if endless or not burden.choices.is_empty(): return
	if i==j: return
	var copy: int = config.get(28,-1)
	var temp := slots[i]
	slots[i] = slots[j]
	slots[j] = temp
	rebuild()
	note = ""
	# Follow the actual original through temporary refits, even in cargo.
	if copy in [i,j]: config[28] = i if copy==j else j

func sale_sources(i: int) -> Dictionary:
	var items := {}
	if eligible_economy(14) and where(14,2) and i==(owners[14]^1) and at(i)!=14:
		items[14] = quality(14)+1
	if at(i)!=26 and eligible_economy(26): items[26] = quality(26)
	return items

func sale_bonus(i: int) -> int:
	var bonus := 0
	for add: int in sale_sources(i).values(): bonus += add
	return bonus

func resale(i: int) -> int:
	return 3 if slots[i].elite else 1

func sell_value(i: int) -> int:
	return resale(i)+sale_bonus(i)

func sell(i: int) -> void:
	if locked_port(): return
	if not at(i): return
	var n := at(i)
	var sources := sale_sources(i)
	for item: int in sources: cash(item,sources[item])
	if n!=70 and DATA[n].tier>=3: award(70)
	credit("出售",resale(i))
	pool[n] += 3 if slots[i].elite else 1
	unbind(i)
	slots[i] = {}
	rebuild()
	note = ""

func leave() -> void:
	if locked_port(): return
	# Only these values may be mutated by settlement or combat. Keep the
	# same stocked goods, bans, upgrade state, pending orders and formation.
	berth = {"shared":shared.duplicate(),"p":p.snapshot(),"funds":p.funds,"free":p.free,"pay":p.pay_this_wave,
		"saved":saved,"interest":saved_bonus,"uses":uses.duplicate(),"gains":gains.duplicate(),"progress":progress.duplicate(),"pool":pool.duplicate()}
	settle()

func redeem() -> bool:
	if locked_port(): return false
	if rescues<=0 or before.is_empty(): return false
	rescues -= 1
	return true

func refit() -> bool:
	if berth.is_empty() or not redeem(): return false
	p = berth.p
	p.funds = berth.funds
	p.free = berth.free
	p.pay_this_wave = berth.pay
	saved = berth.saved
	saved_bonus = berth.interest
	gains = berth.gains
	shared = berth.shared
	uses = berth.uses
	progress = berth.progress
	pool = berth.pool
	berth.clear()
	before.clear()
	rebuild()
	note = "返港调整    本波资金、货架与敌舰编队不变，已撤回战斗收益"
	return true

# Called exactly once from the fifteenth victory screen. Refit is a holding
# state with no arrival, funding, draft, extra wave awards or vendor actions.
func final_fit(ship: Variant, duel: Variant) -> bool:
	if wave!=15 or locked_port() or not duel.finished or duel.armor<=0: return false
	fitting = true
	berth.clear()
	before.clear()
	capture_resources(ship,duel)
	note = ""
	return true

# No enemy references, projectiles or input events cross a checkpoint.
# Within endless, the loadout stays sealed, so its shot counters and the
# simulation clock can cross together without rebasing each expiry timer.
const Fields := preload("res://src/persistence/StateFields.gd")
const MOTION := ["pos","vel","aim","gun","heading","yaw","turn_sign","reversing","boost_dir",
	"sustaining","rebound","rebound_left","drift_left","turns","powered_entries","interval_error"]
const STYLE := ["now","points","rank","peak","best","last","recent","counts","notice","streak",
	"ignition","redirect","waiting_dir","redirect_press","return_until","peak_chain","last_ram","last_repair",
	"last_block","last_graze","grazes","last_attack","last_drift","dash_echo","chain","bank","guards"]
const EFFECTS := ["now","cooldown","pulse_age","pulse_ignitions",
	"after_impact","outer","until","at_limit",
	"low","depleted","below_half","was_hot","hot_peak","cooling","last_drift","wrapped",
	"first_block","dial_mode","streak","block_dir"]
const TRIGGERS := ["actions","owed","due","receipts",
	"cooldown","reserve","pressure_at","pressure_end","pulse_id","rebound_until"]

func capture_resources(ship: Variant, duel: Variant) -> void:
	transition = {"armor":duel.armor,"shield":duel.shield,"fuel":ship.fuel,
		"energy":ship.energy/ship.pacts.heat,"locked":ship.locked,"quiet":ship.quiet,
		"heat_elapsed":ship.heat_elapsed,"heat_idle":ship.heat_idle,"charge":duel.charge,
		"base_ticks":duel.base_ticks,"bridge_ticks":duel.bridge_ticks,
		"pulse":duel.pulse,"duration":duel.pulse_duration,"borrowed":duel.borrowed_ticks,
		"sustaining":duel.sustaining_time,"safe":duel.safe_ticks,"draw":duel.draw_ticks,
		"fire_cd":ship.fire_cd,"boost_cd":ship.boost_cd,"fuel_delay":ship.fuel_delay,"fuel_debt":ship.fuel_debt}
	if endless:
		transition.motion = Fields.capture(ship,MOTION)
		transition.style = Fields.capture(duel.style,STYLE)
		transition.protection = duel.protected_ticks
		if duel.mods:
			transition.mods = Fields.capture(duel.mods,EFFECTS)
			transition.guns = Fields.capture(duel.mods.guns,duel.mods.guns.SAVE)
			transition.heat = Fields.capture(duel.mods.heat,duel.mods.heat.SAVE)
			transition.hull = Fields.capture(duel.mods.hull,duel.mods.hull.SAVE)
			transition.flight = Fields.capture(duel.mods.flight,TRIGGERS)
	elif duel.mods:
		transition.effects = duel.mods.carry_over()

func seal() -> bool:
	if not fitting or endless or transition.is_empty(): return false
	fitting = false
	endless = true
	rebuild()
	p.lock_layers = true
	rescues = 0
	progress.clear()
	gains.clear()
	uses.clear()
	voyage = Voyage.new(15,fleet_rng,"",burden,1,0)
	return true

func next_challenge(index: int) -> bool:
	if not endless or transition.is_empty() or not burden.accept_endless(self,index): return false
	voyage = Voyage.new(15,fleet_rng,"",burden,voyage.endless+1,ledger.extra_bosses)
	return true
