extends RefCounted


const P := preload("res://src/build/Pacts.gd")
const Loadout := preload("res://src/build/Loadout.gd")
const Catalog := preload("res://src/build/Modules.gd")
const DATA := Catalog.DATA
const PART := ["武器","引擎","护盾","核心","货舱"]
# Only these effects need a specific pair. All fitted modules can occupy any slot.
static var EFFECT_SLOT := Loadout.SOCKETS
const Stock := preload("ShopStock.gd")
const TRANSFER := Stock.TRANSFER
const OWN_ACTIVE := -4
const PARTNER_ACTIVE := -5
const OWN_MINOR := -6
const PARTNER_MINOR := -7
const SHIELD_ACTIVE := -8
const PAIR_ACTIVE := -9
const COST := [0,4,7,9,11,13,0]
const CARGO_PACTS := Loadout.CARGO_PACTS
const DIRECTED := [18,21,59,73,82,137,152]
const Strategy := preload("res://src/build/Strategies.gd")
const Orders := preload("StrategyOrders.gd")
const Port := preload("PortGrowth.gd")
var strategy := Strategy.NONE
var tactics := {} # carried between ports
var events := {} # one port and the following sortie
var actions := Orders.new(self)
var port := Port.new(self)

func choose_strategy(id: int) -> bool:
	if strategy or wave or not Strategy.valid(id) or mode not in [Mode.STANDARD,Mode.AUTO]: return false
	strategy = id
	if uses_defense(): defense = Strategy.limit(id)
	return true

func defense_limit() -> int:
	if not uses_defense() or (not wave and not strategy): return 0
	return Strategy.limit(strategy)

func use_strategy(choice: Array) -> bool:
	return actions.use(choice)

var p := P.new()
var wave := 0
var run_id := ""
var cooperative := false
const Mode := Voyage.Mode
const Survival := preload("Survival.gd")
const BossRush := preload("BossRush.gd")
var mode: int = Mode.STANDARD:
	set(value):
		mode = value
		if value==Mode.AUTO: rescues = 0
var survival: Survival
var rush: BossRush
var difficulty := Voyage.HARD
var lane := {}
var bounty := 0
var waiting: Array[Dictionary] = []
var unpacking := false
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
const Rules := preload("res://src/rules/DefenseClock.gd")
var defense := 0 # Not assigned until strategy confirmation.
var last_loss := -1
var final_reserve := 0
var clock_origin := 0
var timed_out := false
var pilot_ticks := 0
var pilot_since := 0

func start_clock(tick: int, entry: int) -> void:
	clock_origin = tick+entry
	timed_out = false
	final_reserve = defense if wave==15 and not endless else 0

func clock_left(tick: int) -> int:
	var duration := Rules.BOSS_MS if voyage.boss_key!="" else Rules.BATTLE_MS
	var elapsed := maxi(0,tick-clock_origin)
	return maxi(0,duration+final_reserve*1000-floori(elapsed*1000.0/60))

func clock_step(tick: int, field: Variant) -> void:
	# Resolve a last-frame kill before charging the defense line.
	if field.finished and field.armor>0: return
	var left := clock_left(tick)
	if final_reserve: defense = Rules.strength(left,final_reserve)
	if left==0 and not field.finished:
		timed_out = true
		field.armor = 0
		field.finished = true
		field.cues.append("loss")

func uses_defense() -> bool:
	return cooperative or mode==Mode.AUTO

func breach(field: Variant) -> void:
	if cooperative or mode!=Mode.AUTO or last_loss>=0: return
	var cost: int = Rules.LOSS_CAP if field.voyage.boss_key!="" else field.outstanding()
	last_loss = mini(defense,cost)
	defense -= last_loss

func replace_hull() -> void:
	# An endless breach forfeits the wave, including any boss reward.
	# The sealed loadout survives. The lost ship's timers do not.
	transition.clear()
	progress.clear()
	gains.clear()
	uses.clear()
	voyage = Voyage.new(15,fleet_rng,"",burden,voyage.endless+1,ledger.extra_bosses,{},difficulty,mode)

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
var spent := 0
var rolls := 0
var triples := 0
var last_discovery := 0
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

func _init() -> void:
	for i in 18: slots.append({})
	for n: int in DATA: pool[n] = Stock.supply(n)

func roll_bans() -> void:
	var major := range(6)
	var minor := Stock.DRAWABLE_MINORS.duplicate()
	major.shuffle()
	minor.shuffle()
	set_bans(major.slice(0,Stock.MAJOR_BANS)+minor.slice(0,Stock.MINOR_BANS))

func set_bans(ids: Array) -> void:
	assert(wave==0 and bans.is_empty())
	bans.assign(ids)
	bans.sort()
	for t in bans: excluded[t] = []
	for n: int in DATA:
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
	return [] if not DATA.has(n) or n in blocked else DATA[n].tags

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
	return Loadout.rank(slots,owners.get(n,-1),[] if fitting or endless else events.get("temporary",[]))

func has(n: int) -> bool:
	return owners.has(n)

func magnitude(n: int) -> float:
	return Catalog.magnitude(n,quality(n),p)

func capabilities() -> Dictionary:
	var result := {}
	for n: int in owners:
		if owners[n]>=8 or not effect_enabled(n) or not DATA[n].has("trait_id"): continue
		var key: int = DATA[n].trait_id
		result[key] = maxi(result.get(key,0),quality(n))
	return result

# The owner is the single copy chosen by rebuild. A misplaced component
# can still supply its badges but cannot fire its socket-specific effect.
func owns_slot(i: int) -> bool:
	return owners.get(at(i),-1)==i and i>=0

func effect_enabled(n: int) -> bool:
	return Loadout.enabled(n,owners.get(n,-1))

func full(part: int) -> bool:
	return at(part*2)>0 and at(part*2+1)>0

func where(n: int, part: int) -> bool:
	return has(n) and (int(owners[n])>>1)==part

func alone(n: int, part: int) -> bool:
	return where(n,part) and not at(owners[n]^1)

func printed(i: int) -> Array:
	return available_tags(at(i)) if at(i) else []

func tags(i: int) -> Array:
	if mode==Mode.SURVIVAL: return []
	return Loadout.tags(slots[i],bans) if at(i) and at(i) not in blocked else []

# Honor changes faction totals only. A partner must carry the actual badge.
func belongs(i: int,t: int) -> bool:
	return t in tags(i)

func partner(n: int) -> int:
	return actions.remote(n,local_partner(n))

func local_partner(n: int) -> int:
	if not has(n) or owners[n]>=8: return -1
	var other: int = owners[n]^1
	return other if owns_slot(other) else -1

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
	if DATA[n].get("custom_recipients",false): return Port.Departure.recipients(self,n)
	var rule: int = DATA[n].target
	if rule==-10: return []
	if rule>OWN_ACTIVE:
		var single := _single_target(n)
		if single<0 or excluded_major(single): return []
		# A second printed recipient, unlike a transferred badge, may bank
		# layers before its pact is active. Both use one trigger together.
		var also: int = DATA[n].get("also",-1)
		if also>=0 and also!=single and not excluded_major(also): return [single,also]
		return [single]
	if DATA[n].get("printed_only",false):
		return DATA[n].tags.filter(func(t: int) -> bool: return p.active(t) and not excluded_major(t))
	var candidates: Array
	if rule==SHIELD_ACTIVE:
		candidates = group(2,true)+group(2,false)
	elif rule==PAIR_ACTIVE:
		candidates = tags(owners[n])+tags(partner(n))
	else:
		candidates = tags(partner(n) if rule in [PARTNER_ACTIVE,PARTNER_MINOR] else owners[n])
	var result := []
	for t: int in candidates:
		if t in result: continue
		if t in [P.SEAT,P.SOLO] or not p.active(t) or excluded_major(t): continue
		if rule in [OWN_MINOR,PARTNER_MINOR] and t<6: continue
		result.append(t)
	return result

func stack_target(n: int) -> int:
	var targets := stack_targets(n)
	return targets[0] if targets.size() else -1

func stack_value(n: int,t := -1) -> int:
	var card_data: Dictionary = DATA[n]
	var elite := quality(n)==2
	if n==61 and t>=6: return 7 if elite else 4
	if n==16: return 2+tier*(2 if elite else 1)
	var value := int(card_data.get("elite_amount",card_data.amount+1)) if elite else int(card_data.amount)
	if n==3 and belongs(partner(n),P.TIME): value += 1
	return value

func subset(a: Array, big: bool) -> Array:
	return a.filter(func(t: int) -> bool: return (t<6)==big)

func group(part: int, big := false) -> Array:
	var a := []
	for i in range(part*2,part*2+2):
		if not owns_slot(i): continue
		for t: int in tags(i):
			if (t<6)==big and t not in a: a.append(t)
	return a

func common(a: Array, b: Array) -> Array:
	return a.filter(func(t: int) -> bool: return t in b)

func active_minor(a: Array) -> Array:
	return a.filter(func(t: int) -> bool: return t>=6 and t not in [15,17] and p.active(t))

func rebuild() -> void:
	Loadout.resolve(p,slots,owners,blocked,bans,[] if fitting or endless else events.get("temporary",[]),mode==Mode.SURVIVAL)

# Passives read only the equipped partner. Repeats reuse a successful event,
# never dispatch a second launch or simulate a purchase.
func bonus_triggers(n: int) -> int:
	if not has(n) or not DATA[n].has("target") or DATA[n].has("when") or DATA[n].get("hybrid",false): return 0
	var count := quality(125) if at(local_partner(n))==125 else 0
	if strategy==Strategy.TRAIN and actions.assignment()==[owners[n]]: count += 1
	if n==62:
		var parts := 0
		for i in range(0,8,2):
			if slots[i].get("elite",false) or slots[i+1].get("elite",false): parts += 1
		count += mini(2,int(events.get("elite_parts",parts)))
	return mini(1,count) if n==117 else count

func trigger_limit(n: int) -> int:
	if DATA[n].has("elite_cap") and quality(n)==2: return DATA[n].elite_cap
	return DATA[n].cap+bonus_triggers(n)

func counts_growth(n: int) -> bool:
	return not endless and not fitting and effect_enabled(n) and DATA[n].has("target")

func unlimited(n: int) -> bool:
	return DATA[n].has("target") and not DATA[n].cap

func triggers_left(n: int) -> int:
	return maxi(0,trigger_limit(n)-int(uses.get(n,0)))

func flight_growth(n: int) -> bool:
	if p.lock_layers or not counts_growth(n) or DATA[n].has("when"): return false
	if DATA[n].get("hybrid",false) and events.get("flight",{}).has(n): return false
	return triggers_left(n)>0

func growth_possible(n: int) -> bool:
	if not flight_growth(n) or owners[n]>=8: return false
	return Catalog.prerequisites_met(n,p)

func apply_layers(n: int, grants: Dictionary) -> Dictionary:
	var actual := p.grant_batch(grants,shared,bans)
	if n:
		for gained: int in actual.values(): gains[n] = int(gains.get(n,0))+gained
	return actual

func strategy_layers(targets: Array,amount: int) -> void:
	if locked_port(): return
	var grants := {}
	for t: int in targets:
		if p.active(t): grants[t] = amount
	apply_layers(0,grants)

func distribute(n: int,grants: Dictionary,count := 1,again := false,recipient := -1) -> Dictionary:
	var given := {}
	if p.lock_layers or locked_port() or count<1: return given
	if DATA[n].get("when","")!="obtain" and not effect_enabled(n): return given
	if not again and not unlimited(n) and triggers_left(n)<count: return given
	var actual := apply_layers(n,grants)
	# Secondary effects copy the original reward without duplicating Share.
	for t: int in actual: given[t] = mini(grants[t],actual[t])
	if given.is_empty(): return given
	if not again or unlimited(n): uses[n] = int(uses.get(n,0))+count
	elif launch_growth(n):
		events.get_or_add("repeats",{})[n] = int(events.get("repeats",{}).get(n,0))+1
	if recipient>=0: actions.assist(recipient,given.keys())
	return given

func award(n: int,times := 1,extra := 0) -> void:
	if p.lock_layers or endless or fitting or not has(n) or times<=0 or not DATA[n].has("target"): return
	var count := times if unlimited(n) else mini(times,triggers_left(n))
	if count<=0: return
	var grants := {}
	for t: int in stack_targets(n): grants[t] = (stack_value(n,t)+extra)*count
	var assist := partner(n) if n in [37,54,57,70,117] else -1
	var given := distribute(n,grants,count,false,assist)
	if n==61 and given.size():
		for i: int in [4,5]:
			if owns_slot(i) and common(tags(i),given.keys()).size(): actions.assist(i,given.keys())

func _obtain(n: int,elite: bool,times := 1,replay := false,prior := -1) -> void:
	port.obtain(n,elite,times,replay,prior)

func _arrive() -> void:
	port.arrive()

func tick(n: int, interval: float, amount := 1.0, key := "") -> bool:
	# Combat counters (e.g. interception volleys) still run. Do not allocate
	# per-enemy/per-trail progress during joint defense or endless play.
	if not has(n) or ((p.lock_layers or endless) and DATA[n].has("target")): return false
	var k := str(n)+":"+key
	var v := float(progress.get(k,0))+amount
	progress[k] = fmod(v+0.0000001,interval)
	return v+0.0000001>=interval

# Purchases spend the one-port allowance first.
func temporary_balance() -> int:
	return maxi(0,int(income.get("编队赏金" if cooperative else "苦难奖励",0))-spent)

static func launch_growth(n: int) -> bool:
	return n in Port.Departure.ORDER

static func repeatable_launch(n: int) -> bool:
	return launch_growth(n) and DATA[n].get("repeatable",true)

func settle() -> void:
	port.settle()

func cache_launch(start_layers: PackedInt32Array) -> void:
	before = {"events":events.duplicate(true),"tactics":tactics.duplicate(true),"shared":shared.duplicate(),"start_layers":start_layers,"p":p.snapshot(),"uses":uses.duplicate(),"gains":gains.duplicate(),"funds":p.funds,"pay":p.pay_this_wave}

func reset_battle() -> void:
	events = before.get("events",{}).duplicate(true)
	tactics = before.get("tactics",{}).duplicate(true)
	shared = before.shared.duplicate()
	p = before.p.snapshot()
	p.funds = before.funds
	p.pay_this_wave = before.pay
	uses = before.uses.duplicate()
	gains = before.gains.duplicate()
	progress.clear()
	# A checkpoint can predate a change to printed badges or passives.
	rebuild()

# Include future ranks, and cards already on the shelf which a reroll can
# return. A minor ban never removes a badge from a surviving chassis.
func faction_stock(t: int) -> Array:
	var by_tier := [[],[],[],[],[],[]]
	for n: int in DATA:
		if pool[n]<=0 and n not in offers: continue
		if t in available_tags(n) or (n==TRANSFER and t in transfer_pool()):
			by_tier[DATA[n].tier-1].append(n)
	return by_tier

func sample_cards(count: int, rank := 0, include: Array = [], exclude: Array = []) -> Array:
	return Stock.draw(eligible_cards(rank,include,exclude),pool,stock_rng,count)

# The Star Chart offers stock for sale, including instant modules.
func shop_draw(count: int) -> Array:
	return Stock.draw(eligible_cards(0,[],[],true),pool,stock_rng,count)

# Inspections may enumerate stock, but never advance the shop's random stream.
func eligible_cards(rank := 0, include: Array = [], exclude: Array = [], shelf := false) -> Array:
	var candidates := []
	for n: int in DATA:
		var d: Dictionary = DATA[n]
		if n in blocked or pool[n]<=0 or n in exclude: continue
		if d.get("instant",false) and not shelf: continue
		if (rank and d.tier!=rank) or (not rank and d.tier>tier): continue
		if include.size() and common(available_tags(n),include).is_empty(): continue
		candidates.append(n)
	return candidates

func refill(manual: bool, paid := false) -> void:
	if locked_port(): return
	receipts.clear()
	echoes.clear()
	frequency.clear()
	_return_stock(manual)
	var queue := stock_queue() if manual else []
	var priority := _reserve_priority(paid,queue)
	var orders_first := port.priority(queue,paid,priority) if manual else []
	var fresh := []
	for j in offers.size():
		if offers[j]: continue
		var chosen: int = priority.pop_front() if priority.size() else 0
		if chosen: receipts[j] = 82
		if not chosen and queue.size():
			chosen = queue.pop_front()
			receipts[j] = 9
			orders.erase(chosen)
		if not chosen and orders_first.size():
			chosen = orders_first.pop_front()
		if not chosen:
			var options := shop_draw(1)
			if options.is_empty(): continue
			chosen = options[0]
		pool[chosen] -= 1
		offers[j] = chosen
		label_offer(j)
		fresh.append(chosen)
	frozen = false
	if manual: rolls += 1
	if fresh.size(): _reward_refresh(fresh,manual)

func _return_stock(manual: bool) -> void:
	# A berth mark pins the offer itself, including its badge and discount.
	# Auto-resupply leaves it alone. The pilot's next roll redeems it.
	if not eligible_economy(21): keep.clear()
	keep = keep.filter(func(j: int) -> bool: return j>=0 and j<offers.size() and offers[j]>0)
	if keep.size()>quality(21): keep.resize(quality(21))
	for j in offers.size():
		if (manual or not frozen) and j not in keep and offers[j]:
			events.get("frozen",{}).erase(j)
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

# Legacy Recast orders and active dispatch items share the same port menu.
func can_assign(n: int) -> bool:
	# Joint Order can be redirected for the next visit even after its last use.
	return not locked_port() and (has(n) if n==73 and wave<15 else eligible_economy(n))

func dispatch_targets(n: int) -> Array:
	var result := []
	if not can_assign(n): return result
	match n:
		18: return [0,1]
		137:
			for i in 8:
				if at(i)==n or not actions.fits(i): continue
				if actions.active_tags(i).any(func(t: int) -> bool: return t>=6): result.append(i)
		152:
			for t: int in Orders.MINOR:
				if t in Orders.COMBAT and p.active(t): result.append(t)
		21:
			for j in offers.size():
				if offers[j]: result.append(j)
		59:
			for i in range(8,18):
				if not trade_candidates(i).is_empty(): result.append(i)
		73: return active_minor(range(6,P.NAMES.size()))
		82:
			for t in P.NAMES.size():
				if p.active(t): result.append(t)
	return result

func dispatch(n: int, target: int) -> void:
	if n not in [18,73,82,137,152] or not can_assign(n): return
	if (n==18 and target==0) or (n==137 and target==-1) or config.get(n)==target: config.erase(n)
	elif target in dispatch_targets(n): config[n] = target
	else: return
	note = ""

# Recast is paid for only after selecting an original.
func recast_targets() -> Array:
	var result := []
	if locked_port() or not pending.is_empty(): return result
	for i in slots.size():
		var n := at(i)
		if n and not slots[i].elite and n not in blocked and not DATA[n].get("instant",false):
			result.append(i)
	return result

func recast(j: int,i: int) -> bool:
	if i not in recast_targets(): return false
	var n := at(i)
	if j<0 or j>=offers.size() or offers[j]!=28: return false
	if space()<8 and normals(n).size()<2:
		note = "货舱已满。装配或出售插件后可继续购买。"
		return false
	var paid := price(j)
	if not pay(paid): return false
	take_offer(j,paid)
	# A copy does not require a matching module in the stockpile.
	var from_stock: bool = pool[n]>0
	if from_stock: pool[n] -= 1
	acquire(n,0,-1,from_stock)
	return true

# Work out the exact reservations that fit before rolling for Relic Hunt.
# Missing stock or an overfull shelf delays a Manifest instead of erasing it.
func stock_queue() -> Array:
	var room := offers.count(0)
	var queue := []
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
			for rank in range(tier,0,-1):
				priority = sample_cards(priority_room(queue),rank,[tag],queue)
				if not priority.is_empty(): break
			if not priority.is_empty(): consume(82)
	return priority

func _reward_refresh(fresh: Array,manual := true) -> void:
	var held := {}
	for i in 18:
		if at(i): held[at(i)] = true
	for n: int in fresh:
		if manual and held.has(n): echoes[n] = true
	if not echoes.is_empty(): award(36)
	_check_frequency()

func _check_frequency() -> void:
	frequency.clear()
	var seen := {}
	for n: int in offers:
		if not n: continue
		var models: Dictionary = seen.get_or_add(DATA[n].tier,{})
		models[n] = true
		if models.size()>=3: frequency[DATA[n].tier] = true
	if not frequency.is_empty(): award(58)

func credit(reason: String, amount: int) -> void:
	if amount<=0: return
	p.funds += amount
	income[reason] = int(income.get(reason,0))+amount

func earnings() -> int:
	var total := p.funds+spent
	for key: String in ["拨款","出售","苦难奖励","编队赏金"]: total -= int(income.get(key,0))
	return maxi(0,total)

func base_pay() -> int:
	if cooperative and wave==0: return 0
	return mini(10,3+wave)

func eligible_economy(n: int) -> bool:
	return has(n) and (n==42 or triggers_left(n)>0)

func cash(n: int, amount: int) -> void:
	uses[n] = int(uses.get(n,0))+1
	credit(DATA[n].name,amount)

func enter() -> void:
	if locked_port() or wave>=15 or pending.size(): return
	actions.return_crew()
	actions.graduate()
	# Manifest grants one free roll per reservation. A retry restores
	# combat stats from a separate snapshot, so use the launch balance.
	p.free = mini(int(berth.get("free",p.free)),orders.size())
	berth.clear()
	before.clear()
	changes.clear()
	for t in opening.size():
		var diff := p.layers[t]-opening[t]
		if diff>0: changes.append(Vector2i(t,diff))
	opening = p.layers.duplicate()
	wave += 1
	last_discovery = 0
	if schedule.is_empty(): schedule = Voyage.draw_bosses(fleet_rng)
	var head := str(schedule[Voyage.BOSS.find(wave)]) if wave in Voyage.BOSS else ""
	if cooperative: difficulty = Voyage.HARD
	voyage = Voyage.new(wave,fleet_rng,head,burden,0,0,lane,difficulty,mode)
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
	if cooperative: credit("编队赏金",bounty)
	else: credit("苦难奖励",burden.collect_funds())
	refunds = 0
	paid_rolls = 0
	spent = 0
	rolls = 0
	triples = 0
	upgraded = false
	if wave>1: cost = maxi(0,cost-1)
	rebuild()
	_arrive()
	rebuild()
	refill(false)
	if full(2) and has(8): cash(8,quality(8))
	note = ""

# Keep chosen rewards separate from the hold until they fit. A full hold
# never replaces equipment or fires a pickup effect for an unclaimed card.
func can_receive(n: int) -> bool:
	return space()>=8 or normals(n).size()>=2

func reward(n: int,from_stock := true) -> void:
	if from_stock: pool[n] -= 1
	waiting.append({"id":n,"stock":from_stock})
	unpack()

func unpack() -> void:
	if unpacking or waiting.is_empty(): return
	unpacking = true
	var i := 0
	while i<waiting.size():
		var n: int = waiting[i].id
		if can_receive(n):
			var item: Dictionary = waiting.pop_at(i)
			acquire(n,0,space(),item.stock)
			# A triple can make room for an earlier reward.
			i = 0
		else: i += 1
	unpacking = false

func expire_rewards() -> void:
	for item in waiting:
		if item.stock: pool[item.id] += 1
	waiting.clear()

func finish_orders() -> void:
	if not cooperative: return
	while not pending.is_empty():
		if not back_from_trade(): choose(0)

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
	port.refresh(paid)
	refill(true,paid)
	unpack()
	# Receipts and order badges are drawn on the actual goods and modules.
	note = ""

func upgrade() -> void:
	if locked_port(): return
	if tier==6 or upgraded or not pay(cost): return
	tier += 1
	cost = COST[tier]
	upgraded = true
	var prior := offers.size()
	while offers.size()<4+int(tier>=3)+int(tier>=5):
		var a := shop_draw(1)
		if a.is_empty(): break
		offers.append(a[0])
		label_offer(offers.size()-1)
		pool[a[0]] -= 1
	port.upgraded()
	if offers.size()>prior or actions.before_flip(Strategy.DELIVERY): _check_frequency()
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
	if eligible_economy(50):
		cost_ = maxi(1,cost_-quality(50))
	return maxi(1,cost_-actions.discount(n))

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
	if locked_port() and n!=42: return
	if not has(n) or not DATA[n].get("consume",false): return
	var i: int = owners[n]
	pool[n] += stock_count(i)
	unbind(i,false,true)
	slots[i] = {}
	uses[n] = int(uses.get(n,0))+1
	rebuild()

func take_offer(j: int, paid: int) -> void:
	var n := offers[j]
	var saving := mini(quality(50),shelf_price(j)-1) if eligible_economy(50) else 0
	if saving>0:
		uses[50] = int(uses.get(50,0))+1
		progress["50:saved"] = int(progress.get("50:saved",0))+saving
	refunds += base_price(n)-paid
	discounts.erase(j)
	receipts.erase(j)
	offers[j] = 0
	badges.erase(j)
	keep.erase(j)
	if DATA[n].get("instant",false):
		pool[n] += 1
		uses[n] = int(uses.get(n,0))+1
	port.buy(n,j)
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
	note = ""
	return true

func buy(j: int) -> void:
	if locked_port(): return
	if j<0 or j>=offers.size(): return
	var n := offers[j]
	if not n or n in blocked or pending.size(): return
	if n==28:
		note = "请选择要复制的普通插件"
		return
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
		options = shop_draw(2) if n==4 else sample_cards(3)
		if options.is_empty():
			note = "没有符合条件的候选"
			return
	if not pay(paid): return
	take_offer(j,paid)
	if instant:
		if n==9: p.free += 1
		pending.append({"type":n,"slot":j,"choices":options,"left":1})
	else: acquire(n,paid,dest)

# Shared gifts and copies made without available stock never replenish a
# personal shop. Merged elites remember how many originals came from it.
func stock_count(i: int) -> int:
	return slots[i].get("stock",3 if slots[i].elite else 1)

func acquire(n: int, paid: int, dest: int, from_stock := true) -> void:
	if not DATA.has(n) or n in blocked or DATA[n].get("instant",false): return
	var prior := port.others(P.TIME) if n==132 else -1
	var a := normals(n)
	var merge := a.size()>=2
	var target := dest if dest>=0 and not at(dest) else space()
	var added := []
	var copies := int(from_stock)
	if merge:
		target = a[0]
		for k: int in [a[0],a[1]]:
			copies += stock_count(k)
			for t: int in slots[k].get("added",[]):
				if t not in added: added.append(t)
		unbind(a[1],true)
		slots[a[1]] = {}
	if target<0: return
	unbind(target,merge)
	slots[target] = card(n,merge,paid)
	slots[target].born = wave
	if copies<(3 if merge else 1): slots[target].stock = copies
	if added.size(): slots[target].added = added
	rebuild()
	_obtain(n,merge,1,false,prior)
	if merge:
		if n!=160: award(160)
		triples += 1
		note = ""
		discover(n!=42)
	unpack()

func discover(can_expand := true) -> void:
	var choices := sample_cards(3,mini(6,tier+1))
	if choices.is_empty(): return
	var picks := 1
	if can_expand and has(42) and choices.size()>1:
		picks += quality(42)
		consume(42)
	pending.append({"type":0,"choices":choices,"left":mini(picks,choices.size())})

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
	return eligible_cards(mini(6,DATA[n].tier+1),tags_needed,[n])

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
	if quality(59)==1: choose(0)

func back_from_trade() -> bool:
	if pending.is_empty() or pending.front().type!=59: return false
	pending.pop_front()
	return true

# A multi-pick discovery can take the last copy after the next one was drawn.
# Keep valid offers in order. Draw only if the remaining picks cannot be paid.
func refresh_discovery() -> void:
	while not pending.is_empty() and pending[0].type==0:
		var task: Dictionary = pending.front()
		task.choices = task.choices.filter(func(n: int) -> bool: return pool.get(n,0)>0)
		if task.choices.size()<task.left:
			var count: int = 3 if task.choices.is_empty() else task.left-task.choices.size()
			task.choices.append_array(sample_cards(count,mini(6,tier+1),[],task.choices))
		if not task.choices.is_empty():
			task.left = mini(task.left,task.choices.size())
			return
		pending.pop_front()

func choose(j: int) -> void:
	if pending.is_empty() or j<0 or j>=pending[0].choices.size(): return
	var task: Dictionary = pending.front()
	var n: int = task.choices[j]
	if task.type==0 and pool.get(n,0)<=0:
		refresh_discovery()
		return
	task.choices.remove_at(j)
	task.left -= 1
	if not task.left or task.choices.is_empty(): pending.pop_front()
	match int(task.type):
		0:
			last_discovery = n
			reward(n)
		4:
			var index: int = task.get("slot",-1)
			if index<0: index = offers.find(0)
			if index>=0 and not offers[index]:
				replace_offer(index,n)
				discounts[index] = 1
				receipts[index] = 4
				_check_frequency()
			else: note = "无可替换商品"
		9: orders.append(n)
		59:
			var k: int = task.slot
			stock_rng.state = task.get("after_trade",stock_rng.state)
			consume(59)
			unbind(k)
			pool[at(k)] += stock_count(k)
			pool[n] -= 1
			slots[k] = {}
			acquire(n,0,k)
	refresh_discovery()

func replace_offer(j: int, n: int) -> void:
	if n in blocked or pool[n]<=0: return
	if offers[j]: pool[offers[j]] += 1
	receipts.erase(j)
	events.get("frozen",{}).erase(j)
	keep.erase(j)
	discounts.erase(j)
	offers[j] = n
	label_offer(j)
	pool[n] -= 1

# Preserve dispatch orders when unrelated equipment moves.
func unbind(i: int, merging := false, spent_order := false) -> void:
	if config.get(137,-1)==i: config.erase(137)
	var n := at(i)
	if merging or n not in DIRECTED or owners.get(n,-1)!=i: return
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
	if config.get(137,-1)==i: config[137] = j
	elif config.get(137,-1)==j: config[137] = i
	var temp := slots[i]
	slots[i] = slots[j]
	slots[j] = temp
	rebuild()
	unpack()
	note = ""

func sale_sources(i: int) -> Dictionary:
	var items := {}
	if at(i)!=14 and eligible_economy(14) and belongs(i,P.RAM): items[14] = 2
	if at(i)!=26 and eligible_economy(26): items[26] = 1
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
	port.sell(i)
	credit("出售",resale(i))
	pool[n] += stock_count(i)
	unbind(i)
	slots[i] = {}
	rebuild()
	unpack()
	note = ""

func leave() -> void:
	expire_rewards()
	if locked_port(): return
	# Only these values may be mutated by settlement or combat. Keep the
	# same stocked goods, bans, upgrade state, pending orders and formation.
	berth = {"slots":slots.duplicate(true),"tactics":tactics.duplicate(true),"events":events.duplicate(true),
		"shared":shared.duplicate(),"p":p.snapshot(),"funds":p.funds,"free":p.free,"pay":p.pay_this_wave,
		"uses":uses.duplicate(),"gains":gains.duplicate(),"progress":progress.duplicate(),"pool":pool.duplicate()}
	settle()

func redeem() -> bool:
	if uses_defense() or locked_port(): return false
	if rescues<=0 or before.is_empty(): return false
	rescues -= 1
	return true

func refit() -> bool:
	if berth.is_empty() or not redeem(): return false
	_restore_berth()
	note = "返港调整    本波资金、货架与敌舰编队不变，已撤回战斗收益"
	return true

func regroup() -> bool:
	if cooperative or mode!=Mode.AUTO or defense<=0 or wave!=15 or endless or berth.is_empty(): return false
	_restore_berth()
	note = ""
	return true

func _restore_berth() -> void:
	p = berth.p
	p.funds = berth.funds
	p.free = berth.free
	p.pay_this_wave = berth.pay
	gains = berth.gains
	shared = berth.shared
	uses = berth.uses
	progress = berth.progress
	pool = berth.pool
	if berth.has("slots"): slots.assign(berth.slots)
	tactics = berth.get("tactics",{})
	events = berth.get("events",{})
	berth.clear()
	before.clear()
	rebuild()

# Called exactly once from the fifteenth victory screen. Refit is a holding
# state with no arrival, funding, draft, extra wave awards or vendor actions.
func final_fit(ship: Variant, duel: Variant) -> bool:
	if wave!=15 or locked_port() or not duel.finished or duel.armor<=0: return false
	actions.return_crew()
	actions.graduate()
	fitting = true
	rebuild()
	berth.clear()
	before.clear()
	capture_resources(ship,duel)
	note = ""
	return true

# No enemy references, projectiles or input events cross a checkpoint.
# Within endless, the loadout stays sealed, so its shot counters and the
# simulation clock can cross together without rebasing each expiry timer.
const Fields := preload("res://src/persistence/StateFields.gd")
# Checkpoints and dock simulations share all persistent transaction fields.
const PORT_STATE := ["wave","run_id","schedule","fitting","endless","transition","rescues","tier","cost",
	"upgraded","pool","slots","offers","badges","frozen","keep","orders",
	"spent","rolls","triples","discounts","pending","config","uses","progress","note","opening",
	"receipts","echoes","frequency","changes","shared","gains","income","refunds","paid_rolls"]
const FORECAST_STATE := PORT_STATE + ["mode","cooperative","strategy","events","tactics","bounty","waiting","bans","blocked"]

func copy_port_to(target: RefCounted) -> void:
	Fields.restore(target,Fields.capture(self,FORECAST_STATE),FORECAST_STATE)
	target.p = p.snapshot()
	target.p.funds = p.funds
	target.p.free = p.free
	target.p.pay_this_wave = p.pay_this_wave
	target.burden.choices = burden.choices.duplicate(true)
	target.stock_rng.state = stock_rng.state
	target.rebuild()

const MOTION := ["pos","vel","aim","gun","heading","yaw","turn_sign","reversing","boost_dir",
	"sustaining","rebound","rebound_left","drift_left","turns","powered_entries","interval_error"]
const STYLE := ["now","points","rank","peak","best","last","recent","counts","notice","streak",
	"ignition","redirect","waiting_dir","redirect_press","return_until","peak_chain","last_ram","last_repair",
	"last_block","last_graze","grazes","last_attack","last_drift","dash_echo","chain","bank","guards"]
const EFFECTS := ["now","cooldown","pulse_age",
	"after_impact","outer","until","at_limit",
	"low","depleted","hot_peak","cooling","last_drift","wrapped",
	"first_block","dial_mode","streak","block_dir"]
const TRIGGERS := ["actions","owed","due","receipts",
	"cooldown","deferred"]

func capture_resources(ship: Variant, duel: Variant) -> void:
	transition = {"armor":duel.armor,"shield":duel.shield,"fuel":ship.fuel,
		"energy":ship.energy/ship.pacts.heat,"locked":ship.locked,"quiet":ship.quiet,
		"charge":duel.charge,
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
			transition.terminal = Fields.capture(duel.mods.terminal,duel.mods.terminal.SAVE)
			transition.guns = Fields.capture(duel.mods.guns,duel.mods.guns.SAVE)
			transition.heat = Fields.capture(duel.mods.heat,duel.mods.heat.SAVE)
			transition.hull = Fields.capture(duel.mods.hull,duel.mods.hull.SAVE)
			transition.flight = Fields.capture(duel.mods.flight,TRIGGERS)
	elif duel.mods and not rush:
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
	voyage = Voyage.new(15,fleet_rng,"",burden,1,0,{},difficulty,mode)
	return true

func next_challenge(index: int) -> bool:
	if not endless or transition.is_empty() or not burden.accept_endless(self,index): return false
	voyage = Voyage.new(15,fleet_rng,"",burden,voyage.endless+1,ledger.extra_bosses,{},difficulty,mode)
	return true
