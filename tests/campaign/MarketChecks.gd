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
	var pure := 0
	var widths := [0,0,0,0]
	var early := 0
	var gain := [0,0]
	var matrix := PackedInt32Array()
	matrix.resize(36)
	var unique := {}
	for n in range(1,Run.DATA.size()):
		var d: Dictionary = Run.DATA[n]
		var tags: Array = d.tags
		var key: int = tags[0] if tags.size() else -1
		widths[tags.size()] += 1
		check(not (P.TIME in tags and P.AIM in tags and P.VOLLEY in tags),"no triple amplifier "+str(n))
		if tags.size()==1: check(key>=6,"single minor "+str(n))
		check(not d.has("part"),"no module class tied to a socket "+str(n))
		check(not unique.has(d.name),"duplicate name "+str(n))
		unique[d.name] = true
		check(d.normal.ends_with("。") and d.elite.ends_with("。") and (d.normal!=d.elite or d.get("instant",false) or d.get("elite_cd",d.cd)<d.cd),"complete effect and upgrade "+str(n))
		check((d.kind=="叠层")==(d.has("target") or d.has("relay")),"one purpose "+str(n))
		if d.has("target"):
			var limit: int = 1 if d.get("when","")=="obtain" else d.cap
			check(limit>0 and d.amount>0 and (d.target<0 or d.target in tags),"valid award "+str(n))
			if d.tier<=2:
				check(d.amount*limit<=(6 if n==5 else (4 if d.tier==1 else 5)),"small opener "+str(n))
				if d.target>=0 and d.target<6: early += 1
			if (d.target>=0 and d.target<6) or (d.target==Run.OWN_ACTIVE and key<6): gain[int(d.tier>=4)] += d.amount*limit
		if key<0:
			check(n==Run.TRANSFER and d.tier==6 and d.instant,"only the credential has a dynamic faction")
		elif key<6:
			matrix[6*key+d.tier-1] += 1
			check(P.REPAIR not in tags and (P.WAVE in tags)==(n in [2,6,108]),"limited shield bridges only")
		else:
			pure += 1
			if P.REPAIR in tags or P.WAVE in tags:
				check(not tags.any(func(t: int)->bool: return t in [P.AIM,P.VOLLEY,P.ASH,P.SOLO]),"distinct small factions")
	check(widths==[1,12,104,12],"one dynamic credential, balanced single and triple minorities")
	check(pure==57 and early==6 and gain==[71,275],"supply curve")
	for i in matrix.size():
		var expected := [2,1,1,3,2,2] if floori(i/6.0)==P.ETCH else [2,2,2,2,2,2]
		check(matrix[i]==expected[i%6],"faction distribution includes the tier-four Recast")

# Exercise the actual stock and badge lists for every possible restriction screen.
# Compute the expected rule from the full list, independently of tag order.
func pools() -> void:
	var combinations := 0
	var minimum := Run.DATA.size()
	var maximum := 0
	var carry := 0
	for a in 5:
		for b in range(a+1,6):
			for g in range(b+1,6):
				for c in range(6,15):
					for d in range(c+1,16):
						for e in range(d+1,17):
							for f in range(e+1,18):
								var banned := [a,b,g,c,d,e,f]
								var r := Run.new()
								r.set_bans(banned)
								var opened := Run.DATA.size()-1-r.blocked.size()
								minimum = mini(minimum,opened)
								maximum = maxi(maximum,opened)
								combinations += 1
								for n in range(1,Run.DATA.size()):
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
									if r.pool[n]!=stock or r.available_tags(n)!=(card.tags if open else []):
										check(false,"pool or missing minor %s #%d"%[banned,n])
										return
	check(combinations==9900 and carry>0,"all choices of three majors and four minors")
	check(minimum==72 and maximum==92,"restricted major supply preserved")
	print("Market pools ",combinations," inventories, ",minimum,"..",maximum," models, ",carry," retained restricted minors")

# Advance all fifteen ports with active major and Share badges. Earn nothing
# without an actual producer, even at full strength and with money left over.
func no_passive_growth() -> void:
	for t in 6:
		var r := Run.new()
		r.fleet_rng.seed = 413+t
		r.stock_rng.seed = 953+t
		var slot := 0
		for n in range(1,Run.DATA.size()):
			var item: Dictionary = Run.DATA[n]
			if item.kind!="战力" or t not in item.tags: continue
			r.slots[slot] = r.card(n)
			slot += 1
			if slot==6: break
		r.slots[6] = r.card(112)
		r.slots[7] = r.card(115)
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
	r = build({8:13},elite)
	r.leave()
	check(not r.p.funds and r.saved==2 and r.saved_bonus==q,"13 capital")
	r.reset_battle()
	check(r.refit() and r.p.funds==4 and not r.saved and not r.saved_bonus,"rollback savings")
	r.leave()
	r.enter()
	check(r.p.funds==7+q and r.earnings()==q,"13 principal and interest")
	r.p.funds = 1
	r.leave()
	check(not r.saved and not r.p.funds,"13 no overdraft")
	r.wave = 15
	r.p.funds = 10
	r.leave()
	check(not r.saved and not r.p.funds,"13 no terminal deposit")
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
	check(r.p.layers[P.HEAT]==4 and r.gains[1]==4,"no partner multiplier")
	r = build({0:1,1:85,2:5,3:105,4:86,5:18,6:19,7:92})
	var stats := [r.p.armor,r.p.shield,r.p.trail,r.p.shot(false,false),r.p.duration]
	for a in 8:
		r.exchange(a,a^2)
		check(stats==[r.p.armor,r.p.shield,r.p.trail,r.p.shot(false,false),r.p.duration],"neutral positions "+str(a))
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
		check(not r.uses.has(83),"83 requires one of its own minor factions to be active")
		r = build({0:24,1:85,8:73},elite)
		r.p.funds = 14
		r.dispatch(73,P.AIM)
		r.p.free = 1
		r.refresh()
		check(r.p.layers[P.AIM]==0 and r.p.active(P.SOLO),"free refresh is not an order")
		for j in 4: r.refresh()
		var per_roll := 6 if elite else 4
		check(r.p.layers[P.AIM]==3*per_roll and r.uses[73]==3,"paid order respects its cap")
		r.dispatch(73,P.AIM)
		check(not r.config.has(73),"cancel the standing instruction after the last use")
		r.dispatch(73,P.AIM)
		r.refresh()
		check(r.p.layers[P.AIM]==3*per_roll and r.uses[73]==3,"reassigning does not buy a fourth proc")
		r.leave()
		r.enter()
		r.refresh()
		check(r.p.layers[P.AIM]==4*per_roll and r.uses[73]==1,"new dock keeps Joint Order and resets its allowance")
		r.exchange(1,9)
		r.refresh()
		check(r.config.get(73)==P.AIM and r.uses[73]==1,"an inactive target pauses without spending a use")
		r.exchange(1,9)
		r.refresh()
		check(r.p.layers[P.AIM]==5*per_roll and r.uses[73]==2,"reactivated order resumes automatically")
		r.exchange(1,9)
		r.dispatch(73,P.AIM)
		check(not r.config.has(73),"even a suspended order can be cancelled")
		r = build({0:1,1:85,2:19,3:92,4:46,5:73},elite)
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
		r = build({8:22,9:7})
		r.slots[8].elite = elite
		r.rebuild()
		r.settle()
		var layers := 3 if elite else 2
		check(r.p.layers[P.SHARE]==layers and r.p.layers[P.PAY]==layers and r.gains[22]==2*layers,"22 banks two specified pacts")
		check(r.p.pieces[P.SHARE]==1 and r.p.pieces[P.PAY]==1 and not r.p.active(P.SHARE),"22 cargo counts once for dividends and research")
		r.award(22)
		check(r.p.layers[P.SHARE]==layers and r.uses[22]==1,"22 one cap for both recipients")
	r = build({0:1,1:46,2:13,3:22,4:85})
	r.award(1)
	r.award(46)
	check(r.gains[1]==2 and r.gains[46]==3,"one research bonus per receiving faction, no other gain")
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
	r = build({0:1,8:13,9:22,10:22,11:45,12:83})
	check(r.p.pieces[P.SHARE]==3 and r.p.active(P.SHARE) and r.p.active(P.PAY),"each distinct research cargo badge counts once")
	check(not r.has(83) and not r.has(45) and r.has(22) and not r.p.active(P.VOLLEY),"cargo faction count does not run an installed-only trigger")
	r.award(1)
	r.award(1)
	check(r.p.layers[P.HEAT]==3 and not r.p.layers[P.SHARE],"no automatic layers and one shared bonus per receiver")
	r.settle()
	check(r.p.layers[P.SHARE]==3 and r.p.layers[P.PAY]==3 and not r.uses.has(83),"both banked currencies share once")
	r = build({0:2,1:108})
	check(r.p.active(P.WAVE) and not r.p.active(P.RAM),"two hulls bridge into tide independently")
	r = build({0:6,1:6,8:108})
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
