extends Node

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
var count := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	failures += 1
	push_error(label)

func build(parts: Dictionary, elite := false) -> Run:
	var r := Run.new()
	for i: int in parts: r.slots[i] = r.card(parts[i],elite)
	r.p.rng.seed = 522
	r.fleet_rng.seed = 7761
	r.enter()
	return r

func distribution() -> void:
	var unique := {}
	for n: int in Run.DATA:
		var d: Dictionary = Run.DATA[n]
		var tags: Array = d.tags
		if n==Run.TRANSFER:
			check(tags.is_empty() and d.tier==6 and d.instant,"dynamic credential")
		else:
			check(tags.size() in [1,2] and tags.all(func(t: int) -> bool: return t>=0 and t<P.NAMES.size()),"valid printed badges "+str(n))
		if d.kind=="战力":
			check(d.role in ["生存续航","阵营强化","战力终端"],"combat design role "+str(n))
		check(not d.has("part"),"no module class tied to a socket "+str(n))
		check(not unique.has(d.name),"duplicate name "+str(n))
		unique[d.name] = true
		check(d.normal.ends_with("。") and d.elite.ends_with("。") and (d.normal!=d.elite or d.get("instant",false) or d.get("elite_cd",d.cd)<d.cd),"complete effect and upgrade "+str(n))
		check((d.kind=="叠层")==(d.has("target") or d.has("relay")),"one purpose "+str(n))
		if d.has("target"):
			var limit: int = maxi(1,d.cap)
			check((d.cap==0)==(d.get("when","") in ["obtain","receive"] or n==77),"uncapped acquisitions and new-item sales "+str(n))
			check(limit>0 and d.amount>0 and (d.target<0 or d.target in tags),"valid award "+str(n))
		if n!=Run.TRANSFER and not tags.is_empty():
			if tags[0]<6:
				check((P.REPAIR in tags)==(n in [20,110]) and (P.WAVE in tags)==(n in [2,106,108]),"limited shield bridges only")
			elif P.REPAIR in tags or P.WAVE in tags:
				check((P.AIM in tags or P.VOLLEY in tags or P.ASH in tags)==(n in [157,161]),"dedicated bridges between offensive and defensive small factions")

func subsets(start: int, stop: int, size_: int) -> Array:
	if not size_: return [[]]
	var groups := []
	for first in range(start,stop-size_+1):
		for rest: Array in subsets(first+1,stop,size_-1):
			groups.append([first]+rest)
	return groups

# Exercise the actual stock and badge lists for every possible restriction screen.
# Compute the expected rule from the full list, independently of tag order.
func pools() -> void:
	var combinations := 0
	var minimum := Run.DATA.size()
	var maximum := 0
	var carry := 0
	var largest := 0
	var minors := subsets(6,18,4).filter(func(ids: Array) -> bool: return P.SEAT not in ids and P.SOLO not in ids)
	for major_set: Array in subsets(0,6,3):
		for minor_set: Array in minors:
			var banned := major_set+minor_set
			if not Run.Stock.valid_bans(banned):
				check(false,"rejected legal ban list "+str(banned))
				return
			var r := Run.new()
			r.set_bans(banned)
			for t: int in banned:
				var excluded: int = r.excluded[t].size()
				if t<6 and excluded!=[13,13,12,13,13,14][t]:
					check(false,"wrong exclusion count for "+str(banned))
					return
				if t>=6: largest = maxi(largest,excluded)
			var opened := Run.DATA.size()-r.blocked.size()
			minimum = mini(minimum,opened)
			maximum = maxi(maximum,opened)
			combinations += 1
			for n: int in Run.DATA:
				var card: Dictionary = Run.DATA[n]
				var major := -1
				var open := n==Run.TRANSFER
				var limited := false
				for t: int in card.tags:
					if t<6: major = t
					elif t in banned: limited = true
					else: open = true
				if major>=0: open = major not in banned
				if open and limited: carry += 1
				var stock: int = Run.Stock.supply(n) if open else 0
				if (n in r.blocked)==open or r.pool[n]!=stock or r.available_tags(n)!=(card.tags if open else []):
					check(false,"pool or missing minor %s #%d"%[banned,n])
					return
	check(largest==11 and 360.0/largest>=30,"densest minor exclusion list fits the panel")
	check(combinations==4200 and carry>0,"all choices of three majors and four minors")
	check(minimum==84 and maximum==96,"restricted major supply preserved")
	print("Market pools ",combinations," inventories, ",minimum,"..",maximum," models, ",carry," retained restricted minors")

# Advance all fifteen ports with active major and Share badges. Earn nothing
# without an actual producer, even at full strength and with money left over.
func no_passive_growth() -> void:
	for t in 6:
		var r := Run.new()
		r.fleet_rng.seed = 413+t
		r.stock_rng.seed = 953+t
		var slot := 0
		for n: int in Run.DATA:
			var item: Dictionary = Run.DATA[n]
			if item.kind!="战力" or t not in item.tags: continue
			r.slots[slot] = r.card(n)
			slot += 1
			if slot==6: break
		r.slots[8] = r.card(73)
		r.slots[9] = r.card(82)
		r.p.layers[t] = 200
		r.p.layers[P.SHARE] = 80
		var initial := r.p.layers.duplicate()
		for wave in range(1,16):
			r.enter()
			r.leave()
			check(r.wave==wave and r.p.active(t) and r.p.active(P.SHARE) and r.p.layers==initial and r.gains.is_empty(),"no passive growth %d wave %d"%[t,wave])
	# These three specify no slot conditions. Moving the same cards can
	# neither grant a matching bonus nor alter a ram's damage.
	var parts := [20,63,114]
	var base := build({0:parts[0],1:parts[1],2:parts[2]})
	base.p.layers[P.RAM] = 200
	base.rebuild()
	var amount := base.p.ram(base.p.shield)
	for i in 8:
		for j in 8:
			if j==i: continue
			for k in 8:
				if k==i or k==j: continue
				var other := Run.new()
				other.slots[i] = other.card(parts[0])
				other.slots[j] = other.card(parts[1])
				other.slots[k] = other.card(parts[2])
				other.p.layers[P.RAM] = 200
				other.rebuild()
				if other.p.armor!=base.p.armor or not is_equal_approx(other.p.ram(other.p.shield),amount):
					check(false,"slot bonus on unconditional cards %s"%[[i,j,k]])
					return
	check(amount>0,"unconditional placement permutations")

func economy(elite: bool) -> void:
	var q := 2 if elite else 1
	var r := build({6:7},elite)
	r.p.funds = 10
	for j in 2:
		for k in 3-q: r.refresh()
		check(r.p.free==1 and r.paid_rolls==(j+1)*(3-q),"7 paid only")
		var balance := r.p.funds
		r.refresh()
		check(r.p.free==0 and r.p.funds==balance and r.refunds==j+1,"7 free refresh")
	for k in 3-q: r.refresh()
	check(not r.p.free and r.uses[7]==2,"7 wave cap")
	r = build({4:8,5:14,8:26},elite)
	check(r.p.funds==4+q and r.earnings()==q,"8 full bay")
	check(r.sale_bonus(4)==1,"14 does not pay for a non-Vanguard model")
	r.exchange(5,9)
	r.slots[10] = r.card(2,elite)
	r.slots[11] = r.card(114)
	r.slots[12] = r.card(75)
	r.rebuild()
	var gain := (3 if elite else 1)+3
	check(r.sell_value(10)==gain,"14 and 26 stack from cargo at fixed prices")
	r.sell(10)
	check(r.p.funds==4+q+gain and r.earnings()==q+3,"sale base is not income")
	check(r.uses.get(14)==1 and r.sale_bonus(11)==(3 if elite else 0),"only elite 14 and 26 pay twice")
	r.sell(11)
	check(not r.sale_bonus(12) and r.uses.get(26)==q and r.uses.get(14)==q,"third sale returns to base value")
	r = build({8:8,4:14,5:102},elite)
	check(not r.earnings(),"8 cargo inactive")
	r.exchange(8,5)
	check(not r.earnings() and not r.sale_bonus(5),"8 cannot pay after arrival and is not Vanguard")
	check(not Run.DATA.has(13),"retired ID stays vacant")
	r = build({8:40},elite)
	r.p.funds = 12
	check(not r.pay(13) and not r.progress.has("ledger"),"40 failed spend excluded")
	r.pay(5)
	check(not r.uses.has(40),"no accidental fifth-credit rebate")
	r.refresh()
	check(r.p.funds==6+q and r.uses[40]==1,"40 partial and roll")
	r.upgrade()
	check(r.p.funds==2+q and r.uses[40]==1 and r.spent==10,"40 counts upgrade in the next block")
	r.pay(2)
	check(r.p.funds==q*2 and r.uses[40]==2 and r.spent==12,"40 pays on two full blocks")
	r.p.funds = 20
	r.pay(15)
	check(r.p.funds==5,"40 capped")
	r = build({8:50},elite)
	r.tier = 6
	r.offers.assign([78,78,72,85])
	check(r.price(0)==4-q,"50 active in cargo")
	r.exchange(8,6)
	check(r.price(0)==4-q and r.price(2)==4-q,"50 works from any fitted slot")
	r.p.funds = 0
	r.buy(2)
	check(r.price(2)==4-q and not r.uses.has(50),"failed purchase preserves the pass")
	r.p.funds = 10
	r.buy(2)
	check(r.price(0)==4-q and r.refunds==q and r.progress.get("50:saved")==q and r.p.funds==6+q,"one discount remains")
	r.buy(0)
	r.exchange(6,0)
	check(r.price(1)==4 and r.uses[50]==2,"moving the pass cannot renew it")
	r.leave()
	r.enter()
	check(r.quoted(72)==4-q,"50 resets next port")
	r = build({4:50},elite)
	r.offers.assign([72,78])
	r.discounts[0] = 1
	check(r.price(0)==3-q,"50 after stock discount")
	r.buy(0)
	check(r.progress.get("50:saved")==q and r.refunds==q+1 and r.price(1)==4-q,"50 receipt excludes the shelf discount")
	r = build({0:50},elite)
	r.offers.assign([4,78])
	r.buy(0)
	check(r.pending.size()==1 and not r.uses.has(50) and r.price(1)==4-q,"50 instant purchase at the floor preserves the pass")

func star_chart() -> void:
	var r := build({6:50})
	r.tier = 2
	r.offers.assign([4,0,0])
	for n: int in r.pool: r.pool[n] = 0
	r.pool[12] = 5
	r.pool[1] = 8
	r.blocked[1] = true
	var balance := r.p.funds
	r.buy(0)
	check(r.pending.is_empty() and r.offers[0]==4 and r.p.funds==balance and not r.uses.has(50),"4 no over-tier or blocked options, no charge")
	r.pool[5] = 1
	r.pool[9] = 3
	r.buy(0)
	check(r.pending.size()==1,"4 lower tiers and instant stock remain available")
	if r.pending.is_empty(): return
	var choices: Array = r.pending[0].choices
	check(choices.size()==2 and 5 in choices and 9 in choices and r.pool[5]==1 and r.pool[9]==3,"4 unique shop models, no reservation before picking")
	r.choose(choices.find(9))
	check(r.offers[0]==9 and r.price(0)==1 and r.receipts[0]==4 and r.pool[9]==2 and r.pool[5]==1,"4 instant stocked in original berth")
	r.buy(0)
	check(r.pending.size()==1 and r.pending[0].choices==[5],"9 reservation still excludes instant stock")
	r = build({0:1})
	r.tier = 6
	r.offers.assign([4,0,0])
	for n: int in r.pool: r.pool[n] = 0
	r.pool[Run.TRANSFER] = 2
	r.buy(0)
	check(r.pending.size()==1 and r.pending[0].choices==[Run.TRANSFER],"4 can list a single available model")
	r.choose(0)
	check(r.offers[0]==Run.TRANSFER and r.offer_tags(0).size()==1 and r.price(0)==3,"4 stocks a discounted transfer with a valid faction")

func docking() -> void:
	var r := build({})
	for t in range(1,16):
		check(r.p.funds==mini(10,3+t) and r.cost==maxi(0,5-t),"allowance and upgrade decay")
		r.leave()
		if t<15: r.enter()
	r = build({0:1,1:85,2:85,3:1})
	check(r.p.pieces[P.HEAT]==2 and r.owners.size()==2 and r.p.armor==100,"one model once, no placement power")
	r.award(1,9)
	check(r.p.layers[P.HEAT]==3 and r.gains[1]==3,"no partner multiplier")
	r = build({0:1,1:85,2:5,3:105,4:86,5:18,6:19,7:92})
	var stats := [r.p.armor,r.p.shield,r.p.trail,r.p.shot(false),r.p.duration]
	for a in 8:
		r.exchange(a,a^2)
		check(stats==[r.p.armor,r.p.shield,r.p.trail,r.p.shot(false),r.p.duration],"neutral positions "+str(a))
	for elite: bool in [false,true]:
		var q := 2 if elite else 1
		r = build({6:70,7:85,8:7,9:55},elite)
		r.sell(8)
		check(not r.p.layers[P.HEAT],"70 no sale of low-tier fodder")
		r.sell(9)
		check(r.p.layers[P.HEAT]==(10 if elite else 7),"70 eligible sale to actual partner")
		r = build({0:1,1:85,6:83,7:27},elite)
		r.leave()
		check(not r.p.layers[P.SHARE],"83 one active minor insufficient")
		r = build({0:1,1:85,2:27,3:5,6:83},elite)
		r.leave()
		check(not r.uses.has(83),"83 requires three active stackable minor factions")
		r = build({0:24,1:85,2:136,8:73},elite)
		r.p.funds = 14
		r.dispatch(73,P.AIM)
		r.p.free = 1
		r.refresh()
		check(r.p.layers[P.AIM]==0 and r.p.active(P.SOLO),"free refresh is not an order")
		for j in 4: r.refresh()
		var per_roll := 5 if elite else 3
		check(r.p.layers[P.AIM]==2*per_roll and r.uses[73]==2,"paid order respects its cap")
		r.dispatch(73,P.AIM)
		check(not r.config.has(73),"cancel the standing instruction after the last use")
		r.dispatch(73,P.AIM)
		r.refresh()
		check(r.p.layers[P.AIM]==2*per_roll and r.uses[73]==2,"reassigning does not buy a third proc")
		r.leave()
		r.enter()
		r.refresh()
		check(r.p.layers[P.AIM]==3*per_roll and r.uses[73]==1,"new dock keeps Joint Order and resets its allowance")
		r.exchange(1,9)
		r.refresh()
		check(r.config.get(73)==P.AIM and r.uses[73]==1,"an inactive target pauses without spending a use")
		r.exchange(1,9)
		r.refresh()
		check(r.p.layers[P.AIM]==4*per_roll and r.uses[73]==2,"reactivated order resumes automatically")
		r.exchange(1,9)
		r.dispatch(73,P.AIM)
		check(not r.config.has(73),"even a suspended order can be cancelled")
		r = build({0:1,1:85,2:19,3:92,4:46,5:73,7:75},elite)
		r.config[73] = P.HEAT
		r.refresh()
		check(r.p.advanced(P.HEAT) and not r.p.layers[P.HEAT],"one honor seat, no directed major")
		r.exchange(5,6)
		r.config[73] = P.HEAT
		r.refresh()
		check(not r.p.layers[P.HEAT],"major not selectable in the core either")
		r.slots[5] = r.card(21)
		r.rebuild()
		check(r.p.advanced(P.HEAT),"a five-piece major gains one honorary seat")
		r.exchange(4,9)
		check(not r.p.advanced(P.HEAT),"two seats cannot promote a four-piece major")
	for elite: bool in [false,true]:
		r = build({8:22,9:22})
		r.settle()
		check(r.p.layers[P.SHARE]==0 and r.p.layers[P.PAY]==0,"22 requires different cargo models")
		r = build({8:22,9:7,10:143})
		r.slots[8].elite = elite
		r.rebuild()
		r.settle()
		var layers := 6 if elite else 4
		check(r.p.layers[P.SHARE]==layers and r.p.layers[P.PAY]==0 and r.gains[22]==layers,"three distinct cargo models bank Research")
		check(r.p.pieces[P.SHARE]==1 and r.p.pieces[P.PAY]==1 and not r.p.active(P.SHARE),"22 cargo counts once for research")
		r.award(22)
		check(r.p.layers[P.SHARE]==layers and r.uses[22]==1,"22 triggers once")
	r = build({0:1,1:46,2:160,3:22,4:85})
	r.award(1)
	r.award(46)
	check(r.gains[1]==2 and r.gains[46]==4,"one research bonus per receiving faction, no other gain")
	r = build({8:40,6:7,0:1,1:85})
	r.p.funds = 12
	r.pay(6)
	r.award(1)
	r.leave()
	var next := r.p.rng.randf()
	r.award(1)
	r.reset_battle()
	check(is_equal_approx(r.p.rng.randf(),next) and r.gains[1]==1,"rng and awards rollback")
	check(r.refit() and r.uses[40]==1 and r.p.funds==7 and r.gains[1]==1,"refit preserves bills")

func bridges() -> void:
	var r := build({})
	check(r.cost==4 and r.p.funds==4,"first upgrade costs the entire first budget")
	r.leave()
	r.enter()
	check(r.cost==3 and r.p.funds==5,"second port offers upgrade with change")
	r.upgrade()
	check(r.tier==2 and r.p.funds==2 and r.price(0)<=2,"upgrade and still afford a first-rank item")
	r.buy(0)
	check(r.space()!=8 or not r.offers[0],"second port purchase after upgrading")
	r = build({0:1,1:85,2:19,3:46,4:92,5:73,6:75,7:114})
	check(r.p.active(P.SEAT) and r.p.advanced(P.HEAT) and r.p.active(P.RAM) and not r.p.active(P.FOLD),"honor enables a five plus two build, never one")
	check(r.p.pieces[P.RAM]==2 and r.p.count_for(P.RAM)==3 and r.p.required(P.RAM)==3 and r.p.required(P.HEAT,true)==6,"real badges unaffected")
	r.exchange(5,8)
	check(r.p.active(P.SEAT) and r.p.active(P.RAM) and r.p.advanced(P.HEAT),"honor always adds one to every major, even its own")
	r.exchange(6,9)
	check(not r.p.active(P.SEAT) and not r.p.advanced(P.HEAT) and not r.p.active(P.RAM) and r.p.required(P.RAM)==3,"stored honor cannot reduce thresholds")
	r = build({0:1,8:160,9:22,10:22,11:45,12:83,13:143})
	check(r.p.pieces[P.SHARE]==3 and r.p.active(P.SHARE) and r.p.active(P.PAY),"each distinct research cargo badge counts once")
	check(not r.has(83) and not r.has(45) and r.has(22) and not r.p.active(P.VOLLEY),"cargo faction count does not run an installed-only trigger")
	r.award(1)
	r.award(1)
	check(r.p.layers[P.HEAT]==3 and not r.p.layers[P.SHARE],"no automatic layers and one shared bonus per receiver")
	r.settle()
	check(r.p.layers[P.SHARE]==5 and r.p.layers[P.PAY]==0 and not r.uses.has(83),"Research bonus once and no free Dividend")
	r = build({0:2,1:108})
	check(r.p.active(P.WAVE) and not r.p.active(P.RAM),"two hulls bridge into tide independently")
	r = build({0:106,1:106,8:108})
	check(r.p.pieces[P.WAVE]==1,"duplicate and stored combat cards never grant extra bridges")

func _ready() -> void:
	bridges()
	star_chart()
	distribution()
	pools()
	no_passive_growth()
	for elite: bool in [false,true]: economy(elite)
	docking()
	print("Market checks: ",count," failures: ",failures)
	get_tree().quit(failures)
