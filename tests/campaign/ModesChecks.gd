extends Node

const Archive := preload("res://src/persistence/VoyageArchive.gd")
const Snapshot := Archive.Checkpoint
const Run := Archive.Run
const S := Run.Survival
const V := Run.Voyage
const P := Run.P
var count := 0
var failures := 0

func check(ok: bool,reason: String) -> void:
	count += 1
	if not ok:
		failures += 1
		if failures<12: push_error(reason)

func fresh() -> Run:
	var run := Run.new()
	run.stock_rng.seed = 870
	run.fleet_rng.seed = 721
	run.run_id = "mode-test"
	run.difficulty = V.NORMAL
	S.new().start(run)
	return run

func pool() -> void:
	var run := fresh()
	run.wave = 2
	var activations := S.pool(run).filter(func(c: Dictionary) -> bool: return c.kind==S.OPEN)
	check(activations.size()==13 and activations.all(func(c: Dictionary) -> bool:
		return c.id not in [P.LUCK,P.PAY,P.SEAT,P.SHARE,P.SOLO]),"expedition offers only the thirteen combat factions")
	run.wave = 1
	var unlocked := []
	var gated := []
	for n: int in Run.DATA:
		if S.eligible(n,run.p): unlocked.append(n)
		elif Run.DATA[n].kind=="战力": gated.append(n)
	check(not unlocked.is_empty() and not gated.is_empty(),"both unconditional and conditional rewards exist")
	for n: int in gated:
		check(Run.DATA[n].has("requires") or Run.DATA[n].has("needs_layers"),"gate is declared by the plugin %d"%n)
	check(23 in unlocked and 102 not in Run.DATA and 164 in gated and 166 in gated and 169 in gated,"support equipment needs its actual combat trigger")
	check(91 in unlocked and 108 in unlocked and 114 in gated and 56 in gated,"real prerequisites")
	for t: int in S.FACTIONS:
		run.p.pieces[t] = P.FIRST[t]
	check(not S.eligible(56,run.p),"Bridge needs a positive layer count")
	run.p.layers[P.FUEL] = 30
	var all_combat := unlocked+gated
	check(all_combat.all(func(n: int) -> bool: return S.eligible(n,run.p) and Run.DATA[n].kind=="战力"),"all combat prerequisites met")
	for t: int in S.FACTIONS:
		run.p.layers[t] = S.CAP
		run.p.pieces[t] = P.SECOND[t]
	run.survival.offer(run)
	check(run.survival.choices.size()==3 and run.survival.choices.all(func(c: Dictionary) -> bool: return c.kind==S.FIT)
		and Snapshot.valid(Snapshot.capture(run,"reward")),"three distinct modules after all growth is exhausted")

# Isolate the effects of a specific legal card from its chance to appear.
func deal(r: Run,kind: int,id: int) -> void:
	var deck := S.pool(r)
	var at := deck.find_custom(func(c: Dictionary) -> bool: return c.kind==kind and c.id==id)
	if at<0:
		check(false,"requested card missing from deck")
		return
	var hand := r.survival.choices
	hand.assign([deck[at]])
	for card in deck:
		if card.kind==S.FIT: hand.append(card)
		if hand.size()==3: break
	for card in hand: card.erase("weight")

func growth() -> void:
	var r := fresh()
	var t := P.VOLLEY
	r.p.pieces[t] = P.FIRST[t]
	r.survival._launch(r,4)
	deal(r,S.GROW,t)
	check(not S.can_promote(r.p,t,4),"no empty Volley promotion")
	var data := Snapshot.capture(r,"reward")
	data.rewards[0].amount = 999
	check(not Snapshot.valid(data),"reject altered stack reward")
	data.rewards[0].erase("amount")
	check(Snapshot.restore(data)==null,"a pending grant requires its actual amount")
	check(r.survival.choose(r,0) and not r.p.advanced(t) and r.p.layers[t]==30 and r.p.extra==0,"stacks alone never promote")
	deal(r,S.PROMOTE,t)
	data = Snapshot.capture(r,"reward")
	data.rewards[1] = {"kind":S.GROW,"id":t,"amount":30}
	check(not Snapshot.valid(data),"no mixed growth cards")
	r = restore(r,"reward")
	if not r: return
	check(r.survival.choose(r,0) and r.p.advanced(t) and r.p.layers[t]==30 and r.p.extra==1,"promotion alone unlocks side shot")
	r.p.pieces[P.TIME] = P.FIRST[P.TIME]
	r.p.layers[t] = S.CAP
	r.p.layers[P.TIME] = S.CAP-9
	r.survival._launch(r,8)
	deal(r,S.GROW,P.TIME)
	check(r.survival.choices[0].amount==9 and r.survival.choose(r,0) and r.p.layers[P.TIME]==S.CAP,"trim the final grant")
	check(S.can_promote(r.p,P.TIME,9),"max stacks still allow promotion")
	var milestones := [3,4,8,14,15,19,23,103]
	check(milestones.map(S.stack_size)==[15,30,45,60,60,75,90,90],"wave and endless stack bands")

func gates() -> void:
	var r := fresh()
	for t: int in [P.TIME,P.HEAT,P.FOLD,P.COOL,P.AIM,P.REPAIR]:
		r.p.pieces[t] = P.FIRST[t]
		r.p.layers[t] = 9
	for step: int in [3,4,7,8]:
		r.survival._launch(r,step)
		check(S.can_promote(r.p,P.AIM,step)==(step>=4) and S.can_promote(r.p,P.FOLD,step)==(step>=8),"promotion windows")
		if step==3:
			r.survival.offer(r)
			var data := Snapshot.capture(r,"reward")
			data.rewards[1] = {"kind":S.PROMOTE,"id":P.AIM}
			r.survival.choices[1] = data.rewards[1]
			check(not Snapshot.valid(data) and not r.survival.choose(r,1),"reject an early promotion")
	# All four kinds can fill all three positions from one mixed deck.
	var kinds := {}
	for rng_seed: int in [8,45,6,265]:
		r.survival.choices.clear()
		r.stock_rng.seed = rng_seed
		r.survival.offer(r)
		var hand := r.survival.choices
		if hand.all(func(c: Dictionary) -> bool: return c.kind==hand[0].kind) and Snapshot.valid(Snapshot.capture(r,"reward")):
			kinds[hand[0].kind] = true
	check(kinds.size()==4,"each kind can fill a whole hand with distinct targets and reload")
	r.p.pieces[P.FOLD] = P.SECOND[P.FOLD]
	r.p.layers[P.FOLD] = 30
	r.survival._launch(r,3)
	var legacy := restore(r,"battle")
	check(legacy!=null and legacy.p.advanced(P.FOLD) and legacy.p.layers[P.FOLD]==30,"keep an earned promotion from an older build")

func restore(run: Run,stop: String) -> Run:
	var data: Dictionary = bytes_to_var(var_to_bytes(Snapshot.capture(run,stop)))
	var other := Snapshot.restore(data)
	check(other!=null,"reload "+stop)
	return other

func sequence() -> void:
	var r := fresh()
	var base := fresh()
	for step in range(1,25):
		r.reset_battle()
		var v := r.voyage
		check(S.wave(r)==step and r.survival.cleared(r)==step-1,"wave identity "+str(step))
		check(r.bans.is_empty() and r.offers.is_empty() and r.burden.choices.is_empty(),"no market")
		if step<=15:
			check(is_equal_approx(v.hull_scale,V.EXPEDITION_HULL[step]*0.9) and is_equal_approx(v.hit_scale,V.EXPEDITION_HIT[step]*0.9),"expedition scaling")
			check(v.enhanced==(step==15) and v.groups.size()==2,"two groups including boss")
		else:
			check(v.endless==step-15 and (v.boss_key!="")==((step-15)%4==0),"continued waves")
			if step<20: check(is_equal_approx(v.hull_scale,V.EXPEDITION_HULL[15]*0.9),"no campaign multiplier after 15")
		check(v.groups==base.voyage.groups,"reward choices do not reroll fleets")
		var previous := r.fleet_rng.state
		r.survival.offer(r)
		var cards := r.survival.choices.duplicate(true)
		var stock := r.stock_rng.state
		r.survival.offer(r)
		check(cards==r.survival.choices and stock==r.stock_rng.state and previous==r.fleet_rng.state,"one table per wave")
		if v.boss_key!="":
			var floor_tier := 3 if step==4 else (4 if step==8 else 5)
			check(cards.all(func(c: Dictionary) -> bool: return c.kind!=S.FIT or Run.DATA[c.id].tier>=floor_tier),"boss module tier")
		var old_slots := r.slots.duplicate(true)
		if step in [1,4,15,19,23]:
			r = restore(r,"reward")
			if not r: return
			check(r.survival.choices==cards and r.slots==old_slots and stock==r.stock_rng.state,"pending reward survives a reload")
		check(r.survival.cleared(r)==step,"credit full wave")
		var card: Dictionary = cards[0]
		var before := r.p.layers[card.id] if card.kind!=S.FIT else 0
		var advanced: bool = card.kind!=S.FIT and r.p.advanced(card.id)
		var discard := 0 if card.kind==S.FIT and S.empty_slot(r)<0 else -1
		check(r.survival.choose(r,0,discard) and not r.survival.choose(r,0),"commit once")
		match card.kind:
			S.OPEN: check(r.p.active(card.id) and not r.p.advanced(card.id) and not r.p.layers[card.id],"first tier")
			S.PROMOTE: check(not advanced and r.p.advanced(card.id) and r.p.layers[card.id]==before,"promotion only")
			S.GROW: check(r.p.advanced(card.id)==advanced and r.p.layers[card.id]==mini(S.CAP,before+S.stack_size(step)),"layers only")
			S.FIT: check(r.has(card.id),"fitted")
		base.survival._launch(base,step+1)
		if step in [3,14,18,24]:
			r = restore(r,"battle")
			if not r: return
	check(r.survival.bosses(r)==6,"four main bosses and two later bosses")
	var last := r.voyage.groups.duplicate()
	for i in 2:
		r = restore(r,"rescue")
		if not r: return
		check(r.redeem() and r.voyage.groups==last and not r.refit(),"rescue without port")
	check(not r.redeem(),"two rescues per run")

func rack() -> void:
	var r := fresh()
	for n: int in [74,85,89,90,100,104,106,126]:
		r.survival.choices.assign([{"kind":S.FIT,"id":n},{"kind":S.OPEN,"id":0},{"kind":S.OPEN,"id":3}])
		check(r.survival.choose(r,0),"fill empty slot")
	check(r.p.pieces.count(0)==18,"module badges never activate factions")
	r.survival.choices.assign([{"kind":S.FIT,"id":101},{"kind":S.OPEN,"id":0},{"kind":S.FIT,"id":41}])
	var copy := r.slots.duplicate(true)
	check(not r.survival.choose(r,0) and not r.survival.choose(r,0,8) and r.slots==copy,"discard is atomic")
	r = restore(r,"reward")
	if not r: return
	var retained := restore(r,"reward")
	check(r.survival.choose(r,0,7) and r.at(7)==101 and r.has(74) and not r.has(1016),"make room for a flexible item")
	check(retained.survival.choose(retained,2,6) and retained.where(41,1) and retained.has(89) and not retained.has(106),"make room for an engine")
	r.survival.offer(r)
	var current := r.slots.duplicate(true)
	check(r.survival.choose(r,-1) and r.slots==current,"skip when full")

func circuit() -> void:
	var r := Run.new()
	r.fleet_rng.seed = 98
	Run.BossRush.new().start(r)
	for lap in 3:
		var seen := []
		for i in 7:
			var plan := r.voyage
			var boss := plan.boss_key
			check(boss in V.Stats.BOSSES and boss not in seen and plan.groups.size()==1,"one of each boss")
			seen.append(boss)
			check(plan.id==4 and plan.difficulty==V.NORMAL and not plan.enhanced and not plan.endless,"base arena")
			var hp := roundi(V.Stats.ROWS[boss][V.Stats.HP]*(1.0+0.30*lap))
			check(plan.hp(boss)==hp and plan.total==hp,"hull grows after seven wins")
			var damage: float = V.Stats.ROWS[boss][V.Stats.DAMAGE]*(1.0+0.10*(7*lap+i))
			check(is_equal_approx(plan.damage(boss),damage),"damage grows after every win")
			var retry := Run.new()
			Run.BossRush.new().start(retry,boss,r.rush.cleared)
			check(retry.voyage.hp(boss)==hp and is_equal_approx(retry.voyage.damage(boss),damage),"practice matches the fight")
			r.rush.cleared += 1
			r.rush.next_fight(r)

func _ready() -> void:
	pool()
	growth()
	gates()
	sequence()
	rack()
	circuit()
	print("Modes checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
