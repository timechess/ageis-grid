extends RefCounted

# A whole wave earns one pick. The stock generator never touches the fleet
# sequence, and a full rack isn't touched until the owner chooses a discard.
const Plan := preload("Voyage.gd")
const P := preload("res://src/build/Pacts.gd")
const DATA := preload("res://src/build/Modules.gd").DATA
const FACTIONS := [P.HEAT,P.RAM,P.TIME,P.ETCH,P.FLAME,P.FOLD,P.AIM,P.VOLLEY,P.REPAIR,P.ASH,P.COOL,P.FUEL,P.WAVE]
const REQUIRED := {72:P.HEAT,96:P.HEAT,107:P.HEAT,128:P.HEAT,63:P.RAM,75:P.RAM,114:P.RAM,
	55:P.ETCH,71:P.ETCH,116:P.ETCH,129:P.FLAME,51:P.FOLD}
const CAP := 999
const LEGACY_STACK := 30
const SLOTS := 8
# Tier odds apply to the tier, not to each item in it. Losing a prerequisite
# must not make an unrelated tier more common unless the whole tier runs out.
const TIER_ODDS := [
	[40,35,20,5,0,0],  # 1–3
	[15,25,35,20,5,0], # 4–7
	[5,15,25,30,18,7], # 8–13
	[3,7,15,30,30,15], # 14–18
	[2,5,10,23,35,25]  # 19+
]
const BOSS_FLOOR := [1,3,4,5,5]
# Divide each weight among the actual candidates once, then deal three
# from one deck without replacement. No seats or guaranteed kinds.
#                open  layers  module  promotion
const WEIGHTS := [
	[36,28,36, 0],
	[27,28,35,10],
	[18,29,34,19],
	[14,34,34,18],
	[10,42,33,15]
]
const MINOR_UNLOCK := 4
const MAJOR_UNLOCK := 8
enum { OPEN, GROW, FIT, PROMOTE } # The first three values are in existing saves.
var choices: Array[Dictionary] = []

func start(run: Variant) -> void:
	run.mode = Plan.Mode.SURVIVAL
	run.survival = self
	run.schedule = Plan.draw_bosses(run.fleet_rng)
	run.p.lock_layers = true
	_launch(run,1)

static func wave(run: Variant) -> int:
	return run.wave+run.voyage.endless

func cleared(run: Variant) -> int:
	return wave(run)-int(choices.is_empty())

func bosses(run: Variant) -> int:
	var done := cleared(run)
	var wins := maxi(0,done-15)/Plan.ENDLESS_PERIOD
	for goal: int in Plan.BOSS:
		if done>=goal: wins += 1
	return wins

func _launch(run: Variant,number: int) -> void:
	choices.clear()
	run.wave = mini(number,15)
	var extra: int = number-run.wave
	var boss := str(run.schedule[Plan.BOSS.find(number)]) if number in Plan.BOSS else ""
	run.voyage = Plan.new(run.wave,run.fleet_rng,boss,null,extra,maxi(0,extra-1)/Plan.ENDLESS_PERIOD,{},run.difficulty,Plan.Mode.SURVIVAL)
	run.uses.clear()
	run.progress.clear()
	run.gains.clear()
	run.rebuild()
	run.cache_launch(run.p.layers.duplicate())

static func eligible(n: int,p: P) -> bool:
	if n<=0 or n>=DATA.size() or DATA[n].kind!="战力": return false
	if n==56: return p.active_layers(P.COOL)+p.active_layers(P.FUEL)>0
	return not REQUIRED.has(n) or p.active(REQUIRED[n])

static func can_promote(p: P,t: int,number: int) -> bool:
	if number<(MAJOR_UNLOCK if t<6 else MINOR_UNLOCK): return false
	# Volley has no promotion effect until it fires its first extra shot.
	return p.active(t) and not p.advanced(t) and (t!=P.VOLLEY or p.layers[t]>=30)

static func band(number: int) -> int:
	if number<MINOR_UNLOCK: return 0
	if number<MAJOR_UNLOCK: return 1
	if number<14: return 2
	if number<15+Plan.ENDLESS_PERIOD: return 3
	return 4

static func stack_size(number: int) -> int:
	if number<15: return 15*(1+band(number))
	return 60+15*mini(2,(number-15)/Plan.ENDLESS_PERIOD)

static func amount(card: Dictionary) -> int:
	return card.get("amount",LEGACY_STACK)

static func valid_save(data: Dictionary) -> bool:
	if data.stop not in ["battle","rescue","reward"] or data.endless or data.fitting: return false
	if data.wave<=0 or data.before.is_empty() or not data.p.lock_layers or data.p.pieces.size()!=18: return false
	if data.get("rewards") is not Array or data.rewards.size()!=(3 if data.stop=="reward" else 0): return false
	if data.plan.get("endless") is not int or data.plan.endless<0 or (data.wave<15 and data.plan.endless>0): return false
	var number: int = data.wave+data.plan.endless
	var p := P.new()
	p.layers = data.p.layers
	p.pieces = data.p.pieces
	for t in P.NAMES.size():
		var layers := p.layers[t]
		if layers<0 or layers>CAP: return false
		if not p.pieces[t] and not layers: continue
		if t not in FACTIONS or p.pieces[t] not in [P.FIRST[t],P.SECOND[t]]: return false
	var fitted := []
	for i: int in data.slots.size():
		if data.slots[i].is_empty(): continue
		var n: int = data.slots[i].get("id",0)
		if i>=SLOTS or n in fitted or data.slots[i].get("elite",true) or not eligible(n,p): return false
		fitted.append(n)
	var seen := []
	var growth := -1
	for card: Variant in data.rewards:
		if card is not Dictionary or card.get("id") is not int or card.get("kind") is not int: return false
		var key := Vector2i(card.kind,card.id)
		if key in seen or (card.kind!=GROW and card.has("amount")): return false
		seen.append(key)
		match card.kind:
			FIT:
				if card.id in fitted or not eligible(card.id,p): return false
			OPEN:
				if card.id not in FACTIONS or p.active(card.id): return false
			GROW,PROMOTE:
				if card.id not in FACTIONS or not p.active(card.id): return false
				if growth>=0 and growth!=card.kind: return false
				growth = card.kind
				if card.kind==PROMOTE:
					if not can_promote(p,card.id,number): return false
				elif card.has("amount"):
					var n := mini(stack_size(number),CAP-p.layers[card.id])
					if card.amount is not int or card.amount!=n or n<=0: return false
				elif p.layers[card.id]+LEGACY_STACK>CAP: return false
			_: return false
	return true

static func empty_slot(run: Variant) -> int:
	for i in SLOTS:
		if run.at(i)==0: return i
	return -1

static func pool(run: Variant) -> Array[Dictionary]:
	var number := wave(run)
	var stage := band(number)
	var weights: Array = WEIGHTS[stage]
	var deck: Array[Dictionary] = []
	var counts := [0,0,0,0]
	var promotion_weight := 0.0
	for t: int in FACTIONS:
		if not run.p.active(t):
			if number==1 and t>=6: continue
			counts[OPEN] += 1
			deck.append({"kind":OPEN,"id":t})
			continue
		var layers := mini(stack_size(number),CAP-run.p.layers[t])
		if layers>0:
			counts[GROW] += 1
			deck.append({"kind":GROW,"id":t,"amount":layers})
		if can_promote(run.p,t,number):
			var share := 2.0 if t<6 and number<=MAJOR_UNLOCK+2 else 1.0
			promotion_weight += share
			deck.append({"kind":PROMOTE,"id":t,"weight":share})

	var floor_tier: int = BOSS_FLOOR[stage] if run.voyage.boss_key!="" else 1
	var odds: Array = TIER_ODDS[stage]
	var per_tier := [0,0,0,0,0,0]
	var total := 0
	for n in range(1,DATA.size()):
		var tier: int = DATA[n].tier-1
		if tier+1<floor_tier or odds[tier]==0 or run.has(n) or not eligible(n,run.p): continue
		if per_tier[tier]==0: total += odds[tier]
		per_tier[tier] += 1
		deck.append({"kind":FIT,"id":n})
	for card in deck:
		var w := float(weights[card.kind])
		match card.kind:
			FIT:
				var tier: int = DATA[card.id].tier-1
				card.weight = w*odds[tier]/(total*per_tier[tier])
			PROMOTE: card.weight *= w/promotion_weight
			_: card.weight = w/counts[card.kind]
	return deck

func offer(run: Variant) -> void:
	if not choices.is_empty(): return
	var deck := pool(run)
	var weights := PackedFloat32Array()
	for card in deck: weights.append(card.weight)
	for i in 3:
		var pick: int = run.stock_rng.rand_weighted(weights)
		var card := deck[pick]
		weights[pick] = 0
		card.erase("weight")
		choices.append(card)
		# Several different targets can roll layers, or several can roll
		# promotion. Keep these two effects on separate tables.
		if card.kind in [GROW,PROMOTE]:
			var excluded := GROW if card.kind==PROMOTE else PROMOTE
			for j in deck.size():
				if deck[j].kind==excluded: weights[j] = 0

# Return a preview, without freeing or changing a live slot.
static func placement(run: Variant,n: int,discard: int) -> int:
	var part: int = run.EFFECT_SLOT.get(n,-1)
	if part<0 or discard/2==part: return discard
	# Prefer either free slot in the required pair, then move a flexible piece.
	for i in range(2*part,2*part+2):
		if run.at(i)==0: return i
	for i in range(2*part,2*part+2):
		if not run.EFFECT_SLOT.has(run.at(i)): return i
	return -1

func choose(run: Variant,index: int,discard := -1) -> bool:
	if choices.size()!=3 or index< -1 or index>=choices.size(): return false
	var slot := empty_slot(run)
	if index<0:
		if slot>=0 or discard!=-1: return false
	else:
		var pick := choices[index]
		var n: int = pick.id
		if pick.kind==FIT:
			if run.has(n) or not eligible(n,run.p): return false
			if slot>=0 and discard!=-1: return false
			if slot<0: slot = discard
			if slot<0 or slot>=SLOTS: return false
			var dest := placement(run,n,slot)
			if dest<0: return false
			if slot!=dest: run.slots[slot] = run.slots[dest]
			run.slots[dest] = run.card(n)
		else:
			if n not in FACTIONS or discard!=-1: return false
			if pick.kind==OPEN and not run.p.active(n):
				run.p.pieces[n] = P.FIRST[n]
			elif pick.kind==PROMOTE and can_promote(run.p,n,wave(run)):
				run.p.pieces[n] = P.SECOND[n]
			elif pick.kind==GROW and run.p.active(n) and amount(pick)>0 and amount(pick)<=CAP-run.p.layers[n]:
				run.p.layers[n] += amount(pick)
			else: return false
	_launch(run,wave(run)+1)
	return true
