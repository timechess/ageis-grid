extends RefCounted

# Sees only current stock and owned cards. All purchases, transfers and
# upgrades pass through the same public methods as the port UI.
const Run := preload("res://src/campaign/DockRun.gd")
const D := Run.DATA
const P := Run.P
var r: Run
var route: int
var cores := 0
var producers := 0

const PLANS := [
	{"start":[1,92,85,128],"grow":[80,62,68,46,19,1],"fight":[96,72,128,107,92,85,101],"assist":[100,106,81,112,76,25],"minor":[6,10,7],"tiers":[2,4,6,8,11]},
	{"start":[2,20,32,14],"grow":[69,53,47,2,32],"fight":[63,20,91,108,114,75],"assist":[105,23,102,112,86,100],"minor":[11,14,8],"tiers":[2,4,6,8,10]},
	{"start":[3,103,88,27],"grow":[38,64,48,33,3],"fight":[99,52,88,103,109,95,27],"assist":[56,23,76,115,119,74],"minor":[7,6,10],"tiers":[2,4,6,8,10]},
	{"start":[104,16,10,28],"grow":[77,65,43,34,16],"fight":[55,116,71,90,104],"assist":[100,106,94,81,112,35],"minor":[6,9,7],"tiers":[2,4,6,8,11]},
	{"start":[5,105,87,11],"grow":[78,60,44,39,5],"fight":[97,35,87,93,129,120,105],"assist":[111,102,23,74,112,41],"minor":[9,11,6],"tiers":[2,4,6,8,10]},
	{"start":[6,106,89,24],"grow":[79,67,61,45,30,6],"fight":[12,51,98,106,89],"assist":[100,81,94,112,76,115],"minor":[6,14,10],"tiers":[2,4,5,8,11]}]
var plan: Dictionary
var boss := false
var swaps := 0
var available_swaps := 0
var purchases := 0
var sales := 0
var transfer_count := 0
var actions := 0
var prices := {}
var before_swap := []
var trace := false
var journal := []
var issued := []
var acquired := {}
var held := {}
const PREFERRED_PAIR := {3:3,8:2,61:2}
var matched := [3,54,57,117,37,70]
var all_spares := []
var lane := []
var held_names := {}

func _init(run: Run, tag: int) -> void:
	r = run
	route = tag
	plan = PLANS[route]

func record(action: String, id := 0) -> void:
	if trace: journal.append([action,id,r.p.funds])
	actions += 1

func rank_of(list: Array,n: int) -> float:
	var index := list.find(n)
	return maxf(0.5,1.0-0.085*index) if index>=0 else 0.0

func minor_score(tags: Array) -> float:
	var value := 0.0
	for t: int in tags:
		var index: int = plan.minor.find(t)
		if index>=0: value += 2.6-0.65*index
		elif t==P.SOLO: value += 1.8
		elif t in [P.WAVE,P.REPAIR]: value += 0.9
		elif t==P.SEAT: value += 1.3
	return value

# Fixed values express the strategic choice of what to buy, never a combat
# modifier. Rotation is optional when changing gear would break a major tier.
func utility(n: int, fight: bool) -> float:
	if not n: return -500
	var key := n+int(fight)*256
	if prices.has(key): return prices[key]
	var d: Dictionary = D[n]
	var own: bool = route in d.tags
	var val := d.tier*0.48+minor_score(d.tags) as float
	if own: val += 6.8
	if d.has("relay"):
		val += 5 if not fight else -3
	elif d.has("target"):
		var gain := d.amount*maxi(1,d.cap) as float
		if n==62 and not r.slots.any(func(v: Dictionary) -> bool: return v.get("elite",false)): gain = 0
		if n in [43,65,77] and r.p.pieces[P.ETCH]<2: gain *= 0.2
		if n==61 and not r.p.active(route): gain *= 0.7
		if n in [46,47,67,80] and r.p.count_for(route)<2: gain *= 0.4
		if n in [54,117] and r.p.count_for(route)>=3: val += 8 if not fight else 0
		var broad: bool = d.get("target",0) in [Run.OWN_MINOR,Run.PARTNER_MINOR]
		var major: bool = d.target==route or (d.target==Run.OWN_ACTIVE and own) or n==61
		if not fight:
			val += rank_of(plan.grow,n)*4.5
			if major: val += 1.7+gain*0.44
			elif n in [54,70,117,118]: val += 1.8+gain*0.27
			elif broad or d.target in plan.minor or n==73: val += 1.3+gain*0.35
			elif d.target<6: val -= 1
			if n==70: val += 7 if r.wave>=8 and all_spares.size()>=3 else -4
			if n==118: val += 6 if r.p.active(route) else -4
			if n in [36,58] and r.wave<=11: val += 3
		else: val -= 6.0 if r.wave>=14 else 3.9
	elif d.kind=="战力":
		val += (6.4 if fight else 1.8)+(8.0 if fight else 3.5)*rank_of(plan.fight,n)
		val += (5.5 if fight else 3.7)*rank_of(plan.assist,n)
		if n==126: val += minf(14,(r.p.active_layers(P.AIM)+r.p.active_layers(P.VOLLEY))*0.3)
		if n in [74,85,87,107,104]: val += 1.8
		if n in [12,20,51,52,55,63,71,72,77,90,97,116] and not own: val -= 5
		if n in [52,63,97] and r.p.layers[route]<12: val -= 2
		if n==41 and r.wave>6: val -= 3
		if n==56 and route!=P.TIME: val -= 2
		if n in [89,104] and fight: val -= 3
	else:
		val += (4.5 if r.wave<10 else 1) if not fight else -4.5
		if n==7 and r.wave<=10: val += 2
	if n in [18,29,66,113] and not fight and r.wave<=12:
		# Shield-dependent ships collect one defensive pair when offered.
		if route in [P.FOLD,P.RAM] or (route==P.HEAT and n in [18,113]):
			val += 5.3 if r.wave<=8 else 3.0
			if n==66 and r.p.pieces[P.REPAIR]+r.p.pieces[P.WAVE]>=1: val += 3.2
	if r.wave<=4: val += 3.3*rank_of(plan.start,n)
	prices[key] = val
	return val

func remember() -> void:
	# Track copies in cargo as well as installed cards. No duplicate body
	# can be used to fake a two-piece synergy or a second active effect.
	held.clear()
	held_names.clear()
	all_spares.clear()
	for i in 18:
		var n := r.at(i)
		if not n: continue
		held_names[n] = true
		if not r.slots[i].elite: held[n] = int(held.get(n,0))+1
		if i>=8: all_spares.append(i)

func one_short() -> bool:
	var count := r.p.count_for(route)
	return count==r.p.required(route)-1 or count==r.p.required(route,true)-1

func market_value(n: int) -> float:
	var copies: int = held.get(n,0)
	if n==Run.TRANSFER: return -99
	if copies>=2: return 21.0+maxf(0.0,utility(n,boss)*0.48)
	if n in held_names:
		if copies!=1 or r.wave>=14 or D[n].get("consume",false): return -99
		if n in plan.fight or n in plan.grow or n in [7,40]:
			return 8.6+1.0*int(n in plan.grow) if r.wave<=10 else 2.8
		return -99
	var own: bool = route in D[n].tags
	match n:
		4: return 10.2 if r.p.funds>=4 and route in [P.HEAT,P.FOLD,P.ETCH,P.TIME] else -99
		9: return 10.3 if r.p.funds>=4 and r.orders.is_empty() and r.rolls<4 else -99
		7: return 12.4 if r.wave<10 else -99
		8: return 9.8 if r.wave<=6 else -99
		13: return 8.1 if r.wave<=6 else -99
		14: return 8.8 if own or r.wave<=6 else -99
		21: return 7.4 if not r.uses.has(21) and r.p.funds>=4 and r.wave<=4 else -99
		22:
			# One spare makes the cargo trigger real. Price the eventual dividend
			# or research bonus only when at least one relevant badge is present.
			if all_spares.is_empty() or r.wave>9: return -99
			if not r.p.pieces[P.PAY] and not r.p.pieces[P.SHARE]: return -99
			if boss and one_short(): return -99
			var incentive := 1.4*int(r.p.pieces[P.SHARE]>0)+0.8*int(r.p.pieces[P.PAY]==1)
			return (8.4 if r.wave<=7 else 7.9)+incentive
		26: return 11 if r.wave<11 else -99
		28: return 13.0 if held.values().has(2) else (9.2 if not held.is_empty() else -99)
		40: return 20.5 if r.wave<12 else -99
		42: return 9.6 if held.values().has(2) and r.wave<12 else -99
		50: return 7.6 if r.wave<10 and route in [P.RAM,P.FLAME,P.TIME] else -99
		59: return 13.4 if r.wave<14 and not r.uses.has(59) and trade_slot()>=0 else -99
		82: return 17.2 if r.wave<15 and r.p.active(route) and r.p.funds>=7 and not r.uses.has(82) else -99
	var val := utility(n,boss)
	if not boss and D[n].kind=="战力": val = maxf(val,utility(n,true)*0.72)
	if n in [54,117,70,118] and r.p.active(route) and r.wave<14: val += 4
	if n==62 and r.wave<13 and not r.slots.any(func(v: Dictionary) -> bool: return v.get("elite",false)): val -= 6
	if n in plan.fight and r.wave>=8: val += 2
	if r.wave<=5 and n in [74,87,107,104,85,86,102]: val += 2.8
	if boss and r.wave<14 and n in plan.grow: val = maxf(val,utility(n,false)*0.62)
	if own and not r.p.advanced(route):
		val += 3.5
		if one_short(): val += 4
	if r.p.count_for(route) in [2,5] and P.SEAT in D[n].tags and not r.p.active(P.SEAT): val += 6
	for t: int in plan.minor:
		if t in D[n].tags and r.p.pieces[t]==1: val += 1.5
	if D[n].kind=="叠层" and r.wave>=14 and not own: return -99
	return val

func reserve_value(i: int) -> float:
	var n := r.at(i)
	if not n: return -90
	if n in [40,26,59] and r.wave<=11: return 20.0
	if n in [13,22,42] and r.wave<=8: return 11.0
	if r.has(n) and r.owners[n]!=i:
		return 5.0 if r.wave<13 and held.get(n,0)==2 else -2.0
	var val := utility(n,true)
	if r.wave<=12: val = maxf(val*0.78,utility(n,false))
	return val+float(r.slots[i].elite)*3+r.slots[i].get("added",[]).size()*4

func sellable() -> int:
	var pick := -1
	var worst := INF
	for i: int in all_spares:
		var v := reserve_value(i)
		if v<worst:
			worst = v
			pick = i
	return pick

func trade_slot() -> int:
	var pick := -1
	var best := -INF
	for i: int in all_spares:
		var n := r.at(i)
		if r.slots[i].elite or n==59 or r.slots[i].has("added"): continue
		if route not in D[n].tags or held.get(n,0)>=2: continue
		var value := float(D[n].tier)*2-reserve_value(i)*0.28
		if value>best:
			best = value
			pick = i
	return pick

func fit(fight: bool) -> void:
	prices.clear()
	var choice := {}
	var power := {}
	var flagged := []
	var index := {}
	for i in 18:
		var n := r.at(i)
		if not n or D[n].cargo: continue
		var tags := r.tags(i)
		var val := utility(n,fight)+float(r.slots[i].elite)*3
		if route in tags and route not in D[n].tags: val += 7.4
		if r.slots[i].has("added"): val += 1.7
		if n in choice and power[n]>=val: continue
		choice[n] = i
		power[n] = val
		index[n] = tags
	if choice.is_empty(): return
	var sorted := choice.keys()
	sorted.sort_custom(func(a: int,b: int) -> bool: return power[a]>power[b])
	var seats := []
	for n: int in sorted:
		if route in index[n]: flagged.append(n)
		if P.SEAT in index[n]: seats.append(n)
	var need := 6 if flagged.size()>=6 else (3 if flagged.size()>=3 else 0)
	var chosen := flagged.slice(0,need)
	if flagged.size() in [2,5] and seats.size()>=2:
		chosen = flagged.duplicate()
		for seat: int in seats.slice(0,2):
			if seat not in chosen: chosen.append(seat)
	for n: int in sorted:
		if chosen.size()==8: break
		if n not in chosen: chosen.append(n)
	var remaining := chosen.duplicate()
	lane = [0,0,0,0,0,0,0,0]
	# Priority sockets with a real condition, followed by a compatible mate.
	for n: int in [12,3,56,117,54,57,70,37,123,124,125,2,61,14,8,41]:
		if n not in remaining: continue
		var part: int = Run.EFFECT_SLOT.get(n,PREFERRED_PAIR.get(n,-1))
		var start := 2*part
		if part<0:
			for k: int in [6,2,4,0]:
				if not lane[k] and not lane[k+1]:
					start = k
					break
		if start<0 or (lane[start] and lane[start+1]): continue
		if lane[start]: start += 1
		lane[start] = n
		remaining.erase(n)
		if lane[start^1] or n not in [3,56,54,117,57,70,37,123,124,125,61]: continue
		var best := -INF
		var mate := -1
		for k: int in remaining:
			var tags: Array = index[k]
			var benefit := 0.0
			if n==61 and route in tags: benefit += 17
			if n==3 and (P.TIME in tags or P.SEAT in tags): benefit += 21
			if n==123 and D[k].get("when","")=="obtain": benefit += 20
			if n==124 and D[k].get("when","")=="launch": benefit += 20
			if n==125 and D[k].has("target") and not D[k].has("when"): benefit += 12+D[k].amount
			if n==56: benefit += 6*r.subset(tags,false).size()
			if n in [54,117,70] and route in tags: benefit += 17
			if n in [54,117,57,37]:
				benefit += minor_score(tags)+r.active_minor(tags).size()*3
			if k in Run.EFFECT_SLOT or k in matched: benefit -= 4
			if benefit>best:
				best = benefit
				mate = k
		if mate>0:
			lane[start^1] = mate
			remaining.erase(mate)
	for i: int in [0,1,4,5,6,7,2,3]:
		if not lane[i] and remaining.size(): lane[i] = remaining.pop_front()
	# Every move is a swap of owned instances. Empty slots are filled last,
	# so no card can be lost or duplicated by a three-way rotation.
	for i in 8:
		var n: int = lane[i]
		if not n: continue
		var src: int = choice[n]
		if src==i: continue
		var occupant := r.at(i)
		if choice.get(occupant,-1)==i: choice[occupant] = src
		r.exchange(src,i)
		choice[n] = i
	for i in 8:
		if not lane[i] and r.at(i):
			for j in range(8,18):
				if not r.at(j):
					r.exchange(i,j)
					break
	remember()
	prices.clear()

func best_target(j: int) -> int:
	return badge_slot(r.transfer_targets(j))

func badge_slot(targets: Array) -> int:
	var pick := -1
	var best := -INF
	for i: int in targets:
		var n := r.at(i)
		if D[n].get("consume",false) or r.owners.get(n,-1)!=i: continue
		var value := utility(n,true)
		if D[n].get("target",0)==Run.OWN_ACTIVE: value += 5
		if r.slots[i].elite: value += 2.5
		if value>best:
			pick = i
			best = value
	return pick

func recast_slot() -> int:
	var best := -INF
	var target := -1
	for i: int in r.recast_targets():
		var n := r.at(i)
		var triple := int(held.get(n,0))>=2
		if r.space()<8 and not triple: continue
		var score := market_value(n)+(24 if triple else 0)
		if score>best:
			best = score
			target = i
	return target

func shelf_value(j: int) -> float:
	var n := r.offers[j]
	if n==28 and recast_slot()<0: return -99
	if n!=Run.TRANSFER: return market_value(n)
	var t: int = r.badges[j]
	if best_target(j)<0: return -99
	if t==route and r.p.count_for(route)<=6: return 30.0
	if t in plan.minor and r.p.pieces[t] in [1,2]: return 15.1
	return -99

func resolve() -> void:
	while r.pending.size():
		var task: Dictionary = r.pending.front()
		var options: Array = task.choices
		var pick := 0
		var best := -INF
		for j in options.size():
			var n: int = options[j]
			var v := market_value(n)
			if task.type==0 and route in D[n].tags: v += 2
			if v>best:
				best = v
				pick = j
		var id: int = options[pick]
		r.choose(pick)
		record("choice",id)
		remember()
		prices.clear()

func configure_orders() -> void:
	if r.eligible_economy(73):
		for t: int in plan.minor:
			if t in r.dispatch_targets(73):
				r.config[73] = t
				break
	if route in r.dispatch_targets(82): r.config[82] = route
	if r.eligible_economy(21):
		for j in r.offers.size():
			if r.offers[j] and r.keep.size()<r.quality(21) and shelf_value(j)>8: r.keep.append(j)

func liquidate(i: int) -> void:
	var n := r.at(i)
	if r.where(14,2) and r.eligible_economy(14) and n!=14:
		# Sell through the opposite shield socket. Put its occupant back
		# immediately, so the next decision sees the real fitted bonuses.
		var mate: int = r.owners[14]^1
		r.exchange(mate,i)
		r.sell(mate)
		r.exchange(mate,i)
	else: r.sell(i)
	sales += 1
	record("sell",n)
	remember()
	prices.clear()

func restock() -> void:
	configure_orders()
	r.refresh()
	record("refresh")
	remember()
	prices.clear()

func handle_trade() -> void:
	if not r.has(59) or r.uses.has(59): return
	var slot := trade_slot()
	if slot<0: return
	var old := r.at(slot)
	r.trade(slot)
	if r.pending.size() or r.at(slot)!=old:
		record("trade",old)
		resolve()
		fit(false)

func shop() -> void:
	assert(not r.excluded_major(route))
	boss = r.wave in Run.Voyage.BOSS
	purchases = 0
	sales = 0
	swaps = 0
	available_swaps = 0
	actions = 0
	issued.clear()
	acquired.clear()
	journal.clear()
	prices.clear()
	remember()
	fit(false)
	if r.tier<6 and r.wave>=plan.tiers[r.tier-1] and r.p.funds>=r.cost:
		# Avoid spending the entire boss budget if one more chassis can
		# unlock a major. The real shop permits only one upgrade per port.
		var hold := boss and one_short() and r.p.funds-r.cost<3
		if r.wave==2 and r.slots.slice(0,8).count({})==8: hold = true
		for j in r.offers.size():
			var n := r.offers[j]
			if n and n not in held_names and route in D[n].tags and r.p.funds-r.cost<r.price(j) and r.tier<4:
				hold = true
		if not hold:
			r.upgrade()
			record("tier",r.tier)
	for round_ in 48:
		if not r.p.free and r.p.funds<1 and all_spares.is_empty(): break
		if r.orders.size() and (r.p.free or r.p.funds>0):
			restock()
			continue
		var score_floor := 6.8 if r.wave<=3 else (8.1 if r.wave<=7 else 10.0)
		if r.wave>=12: score_floor = 12.2
		if boss and r.wave<=8 and r.slots.slice(0,8).count({})>=2: score_floor = 6.5
		if r.wave==1 and r.slots.slice(0,8).count({})==8 and r.p.funds<=2: score_floor = 0.1
		var best := -1
		var top := -INF
		var lock := false
		var sacrifice := -1
		var discard := -2
		for j in r.offers.size():
			var n := r.offers[j]
			if not n: continue
			var value := shelf_value(j)
			if n in acquired and not (n in held and held[n]==2): continue
			if value<score_floor: continue
			var full: bool = all_spares.size()>=10 and not D[n].get("instant",false) and held.get(n,0)<2
			var missing := r.price(j)-r.p.funds
			var use_slot := -1
			if missing>0 or full:
				if discard==-2: discard = sellable()
				var recovery := r.sell_value(discard) if discard>=0 else 0
				if discard<0 or (missing>0 and recovery<missing) or reserve_value(discard)>value-2.5:
					if value>=13 and r.wave<15: lock = true
					continue
				if r.at(discard)==n and not full: continue
				use_slot = discard
			var priority := value-0.48*r.price(j)-0.5*int(use_slot>=0)
			if priority>top:
				top = priority
				best = j
				sacrifice = use_slot
		if best<0:
			if lock and not r.p.free:
				r.frozen = true
				record("freeze")
				break
			var save := 3 if r.has(13) and r.wave<15 else (1 if r.wave<=2 else 2)
			if r.has(118) and r.p.active(route) and r.wave<14: save = 4
			if not r.p.free and r.p.funds<=save: break
			restock()
			continue
		if sacrifice>=0: liquidate(sacrifice)
		var id := r.offers[best]
		if id==Run.TRANSFER:
			var target := best_target(best)
			var tag: int = r.badges[best]
			if not r.transfer(best,target): break
			issued.append([r.at(target),tag])
			transfer_count += 1
			record("transfer",tag)
		else:
			if id==28:
				if not r.recast(best,recast_slot()): break
			else: r.buy(best)
			if r.offers[best]: break
			record("buy",id)
			remember()
			resolve()
		acquired[id] = true
		purchases += 1
		fit(false)
		handle_trade()
		if id==82 and r.eligible_economy(82) and r.p.funds>=1: restock()
	fit(false)
	before_swap.clear()
	for i in 8:
		if r.at(i): before_swap.append(r.at(i))
	if boss:
		var supply := 0
		for i: int in all_spares:
			var n := r.at(i)
			if n not in before_swap and D[n].kind=="战力": supply += 1
		var growth := 0
		for n: int in before_swap:
			if D[n].kind=="叠层": growth += 1
		available_swaps = mini(growth,supply)
		fit(true)
		var took := 0
		for i in 8:
			var n := r.at(i)
			if n in before_swap: before_swap.erase(n)
			elif n and D[n].kind=="战力": took += 1
		var removed := 0
		for n: int in before_swap:
			if D[n].kind=="叠层": removed += 1
		swaps = mini(removed,took)
	cores = 0
	producers = 0
	for n: int in r.owners:
		if r.owners[n]>=8: continue
		if n in plan.fight:
			cores += 1
		if route in r.stack_targets(n):
			producers += 1

# No purchase or reroll here. Score the visible award and its permanent cost
# together. Accept the weakest affliction if the offered chassis are fungible.
func reward() -> bool:
	if not r.burden.offer(r): return false
	prices.clear()
	remember()
	var best := -INF
	var selected := -1
	var target := -1
	for j in r.burden.choices.size():
		var item: Dictionary = r.burden.choices[j]
		var n: int = item.id
		var options: Array = r.burden.targets(r,j)
		var dest := -1
		var value := 0.0
		if n==Run.TRANSFER:
			dest = badge_slot(options)
			if dest<0 and options.size(): dest = options[0]
			if dest<0: continue
			value = 26 if item.tag==route else (20 if item.tag in plan.minor else 8)
		else:
			value = maxf(utility(n,true),utility(n,false) if r.wave<14 else 0)
			if held_names.has(n): value = (28.0 if held.get(n,0)>=2 else 1.0)
			if options.size():
				dest = options[0]
				for i: int in options:
					if reserve_value(i)<reserve_value(dest): dest = i
				value -= maxf(0,reserve_value(dest))
		value -= 2.1*item.grade
		if item.kind==2: value -= 0.7
		if value>best:
			selected = j
			target = dest
			best = value
	if not r.burden.accept(r,selected,target): return false
	remember()
	resolve()
	return true
