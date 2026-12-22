extends RefCounted

# The UI asks for legal pairs of slot or faction indices. Executing a choice
# rechecks the same list without ever advancing the random stream on hover.
const S := preload("res://src/build/Strategies.gd")
const P := preload("res://src/build/Pacts.gd")
const D := preload("res://src/build/Modules.gd").DATA
const COMBAT := P.COMBAT
const MINOR := P.MINORS
const DOUBLE := [S.REQUISITION,S.RELIEF,S.REMOTE]
const INSTANT := [S.RETEST,S.REQUISITION,S.COPY,S.PRISM]
var _host: WeakRef
var r: Variant:
	get: return _host.get_ref()

func _init(run: Variant) -> void:
	_host = weakref(run)

func preview(id: int = -1) -> Dictionary:
	if id<0: id = r.strategy
	if not S.valid(id): return {}
	return S.CARDS[id]

func faction(id: int) -> int:
	return S.faction(id)

func blocked(id: int) -> bool:
	return S.faction(id) in r.bans

func can_clear() -> bool:
	return r.strategy!=S.GRADUATE and not assignment().is_empty()

func verb() -> String:
	return "花 1 点资金发动" if preview().cost else ("确认复制" if r.strategy==S.COPY else "确认指定")

func remaining_training() -> int:
	return 2-int(r.tactics.get("uses",0))

func battle_hook() -> StringName:
	var id: int = r.strategy
	return S.CARDS[id].hook if S.valid(id) and battle(id) else &""

func status(choices: Array) -> String:
	var id: int = r.strategy
	if r.tactics.get("flipped",false): return "战斗生效" if battle(id) else "等待六件"
	if blocked(id): return "阵营受限"
	if not S.CARDS[id].active: return "被动策略"
	if r.locked_port(): return "整备结束"
	if r.events.get("done",false): return "本港已用"
	if assignment() in choices: return "已指定"
	if choices.size(): return "可发动" if id in INSTANT else "可指定"
	if id==S.GRADUATE and r.tactics.get("graduate",false): return "已结业"
	if id==S.VETERANS and r.tactics.get("uses",0)>=2: return "次数已用完"
	if id==S.REQUISITION and r.tactics.get("used",false): return "已采购"
	if S.CARDS[id].cost>0 and not r.p.funds: return "资金不足"
	return "暂无目标" if available() else "未到时机"

func idle(rows: Array) -> String:
	if r.tactics.get("flipped",false): return S.CARDS[r.strategy].note
	if not S.CARDS[r.strategy].active: return "被动策略会在满足条件时自动生效。"
	if r.locked_port(): return "最终整备期间无法再指定目标。"
	if r.events.get("done",false): return "本港已发动。"
	if not available(): return status(rows)
	match r.strategy:
		S.TRAIN: return "舰上没有可提高战斗叠层上限的插件。"
		S.RELAUNCH: return "请先装配离港时叠层的插件。"
		S.RETEST: return "尚未持有获得时叠层的插件。"
		S.RELIEF: return "找不到同阵营、换上后不掉档的战力插件。"
		S.REMOTE: return "需要依靠搭档叠层的插件，和其他部位的搭档。"
		S.MATCH: return "需要一对同阶搭档，其中至少一件有已激活的小阵营。"
		S.REQUISITION: return "需要可用的货位和战力插件库存。"
		S.PRISM: return "需要护盾位的普通插件和同阶折盾工坊库存。"
		S.COPY: return "需要普通插件、同款库存和空货舱。能三连时不需要空位。"
	return "暂无可选目标"

func forecast(pick: Array) -> Dictionary:
	var i: int = pick[0]
	var n: int = r.at(i)
	match r.strategy:
		S.REQUISITION: return {"stock":shelf_candidates(i).size()}
		S.PRISM: return {"models":prism_candidates(i)}
		S.COPY: return {"line":"复制后将三连" if r.normals(n).size()==2 else "复制品放入货舱"}
		S.GRADUATE: return {"line":"改选将清空已完成的进度" if r.tactics.get("lessons",0)>0 else ""}
		S.VETERANS: return {"line":"两件插件仅在本波战斗中视为精锐"}
	var q: Variant = r.get_script().new()
	r.copy_port_to(q)
	if not q.use_strategy(pick): return {"line":""}
	match r.strategy:
		S.TRAIN: return {"limit":q.trigger_limit(n)}
		S.REMOTE:
			if n==33: return {"line":"下港触发借时者叠层" if q.belongs(pick[1],P.TIME) and q.wave<15 else "当前搭配无法触发"}
			if n==3: return {"line":"搭档加成    借时者 +1" if q.belongs(pick[1],P.TIME) else "没有搭档加成"}
			if n==48:
				var gap := mini(3,absi(D[n].tier-D[q.at(pick[1])].tier))
				return {"time_layers":q.stack_value(n)*gap} if gap else {"line":"同阶搭档无法触发"}
			return {"tags":q.stack_targets(n)}
		S.RELIEF:
			q.settle()
			if not q.events.has("relief"): return {"line":"离港时未能叠层，不会换班"}
			return {"relief":q.gains[n]-int(r.gains.get(n,0))}
		S.RELAUNCH:
			var base: Variant = r.get_script().new()
			r.copy_port_to(base)
			base.actions.reset_assignment()
			base.settle()
			q.settle()
			return {"extra":int(q.gains.get(n,0))-int(base.gains.get(n,0))}
		S.MATCH,S.FOCUS: q.actions.prepare()
	var gains := {}
	for t in P.NAMES.size():
		var gain: int = q.p.layers[t]-r.p.layers[t]
		if gain>0: gains[t] = gain
	return {"gains":gains}

func active_tags(i: int, allowed := COMBAT) -> Array:
	var result := []
	if i<0 or not r.owns_slot(i): return result
	for t: int in r.tags(i):
		if t in allowed and r.p.active(t) and not r.excluded_major(t): result.append(t)
	return result

func can_offer(n: int) -> bool:
	return r.pool.get(n,0)>0 and n not in r.blocked and not D[n].get("instant",false)

func reset_assignment() -> void:
	r.events.erase("choice")
	r.events.erase("models")

func assignment() -> Array:
	var a: Array = r.events.get("choice",[])
	if a.is_empty(): return []
	var ids: Array = r.events.get("models",[])
	if ids.size()!=a.size(): return []
	for j in a.size():
		if r.at(a[j])!=ids[j]: return []
	return a

func remote(n: int, local: int) -> int:
	if r.strategy!=S.REMOTE or r.endless or r.fitting: return local
	var a := assignment()
	if a.size()==2 and r.at(a[0])==n and r.owns_slot(a[0]) and r.owns_slot(a[1]):
		return a[1]
	return local

func available() -> bool:
	var id: int = r.strategy
	if not S.valid(id) or not S.CARDS[id].active or r.locked_port() or r.wave<1: return false
	if r.tactics.get("flipped",false) or r.events.get("done",false) or r.pending.size(): return false
	match id:
		S.RELAUNCH: return r.wave>=3 and r.wave%2==1
		S.RETEST: return r.wave%2==0 and r.p.funds>=S.CARDS[id].cost
		S.VETERANS: return remaining_training()>0
		S.FOCUS: return r.wave%3==0
		S.REQUISITION: return r.wave>=14 and r.p.funds>=S.CARDS[id].cost and not r.tactics.get("used",false)
		S.RELIEF: return r.wave in [4,8,14,15]
		S.GRADUATE: return not r.tactics.get("graduate",false) and not r.tactics.get("pending",false)
		S.COPY: return r.wave in [5,10]
		S.PRISM: return r.p.funds>=S.CARDS[id].cost
	return true

func shelf_candidates(tag: int) -> Array:
	var result := []
	for n: int in r.eligible_cards(0,[tag]):
		if D[n].kind=="战力" and n not in r.offers and not r.has(n): result.append(n)
	return result

func prism_candidates(i: int) -> Array:
	var n: int = r.at(i)
	if not n or r.slots[i].elite: return []
	return r.eligible_cards(D[n].tier,[P.FOLD],[n])

func fits(a: int) -> bool:
	return a>=0 and a<8 and r.owns_slot(a) and r.owns_slot(a^1) and D[r.at(a)].tier==D[r.at(a^1)].tier

func stayed(i: int) -> bool:
	return r.at(i)>0 and r.slots[i].get("sortie",-2)==r.wave-1 and r.slots[i].get("position",-1)==i

# Compare the full set of active combat tiers, not only the shared badge.
# Neither this preview nor the later switch may fire a second launch.
func relief_ok(i: int,j: int) -> bool:
	if i>=8 or j<8 or not r.at(j) or r.has(r.at(j)) and r.owners[r.at(j)]<8: return false
	if D[r.at(j)].kind!="战力" or not r.owns_slot(i): return false
	if r.EFFECT_SLOT.has(r.at(j)) and r.EFFECT_SLOT[r.at(j)]!=i/2: return false
	var share: Array = r.common(r.printed(i),r.printed(j))
	if r.common(share,COMBAT).is_empty(): return false
	var old: PackedInt32Array = r.p.pieces.duplicate()
	var tiers := []
	for t: int in COMBAT: tiers.append(int(r.p.active(t))+int(r.p.advanced(t)))
	for t: int in r.tags(i): r.p.pieces[t] -= 1
	for t: int in r.tags(j):
		if t not in r.CARGO_PACTS: r.p.pieces[t] += 1
	var ok := true
	for k in COMBAT.size():
		var t: int = COMBAT[k]
		if int(r.p.active(t))+int(r.p.advanced(t))<tiers[k]: ok = false
	r.p.pieces = old
	return ok

func options() -> Array:
	var out := []
	if not available(): return out
	var id: int = r.strategy
	if id==S.REQUISITION:
		for t: int in COMBAT:
			if not r.p.active(t) or shelf_candidates(t).is_empty(): continue
			for j: int in r.offers.size():
				if j not in r.keep: out.append([t,j])
		return out
	for i in (18 if S.CARDS[id].targets==&"owned" else 8):
		var n: int = r.at(i)
		if not n: continue
		var d: Dictionary = D[n]
		if S.CARDS[id].targets not in [&"owned",&"shield"] and not r.owns_slot(i): continue
		match id:
			S.TRAIN:
				if n==117 and r.at(r.local_partner(n))==125: continue
				if d.has("target") and not d.has("when") and not d.get("hybrid",false) and r.effect_enabled(n): out.append([i])
			S.RELAUNCH:
				if r.repeatable_launch(n): out.append([i])
			S.RETEST:
				if d.get("when","")=="obtain": out.append([i])
			S.VETERANS:
				if i%2==0 and stayed(i) and stayed(i+1) and r.owns_slot(i+1) and not (r.slots[i].elite and r.slots[i+1].elite): out.append([i,i+1])
			S.MATCH:
				if i%2==0 and fits(i) and (active_tags(i,MINOR).size() or active_tags(i+1,MINOR).size()): out.append([i,i+1])
			S.FOCUS:
				if active_tags(i).size(): out.append([i])
			S.RELIEF:
				if r.launch_growth(n):
					for j in range(8,18):
						if relief_ok(i,j): out.append([i,j])
			S.REMOTE:
				if n in [3,33,37,48,54,57,70,117]:
					for j in 8:
						if i/2!=j/2 and r.owns_slot(j): out.append([i,j])
			S.GRADUATE:
				if d.kind=="战力" and not r.slots[i].elite and not r.slots[i].get("pupil",false): out.append([i])
			S.COPY:
				if not r.slots[i].elite and can_offer(n) and (r.space()>=8 or r.normals(n).size()>=2): out.append([i])
			S.PRISM:
				if i in [4,5] and prism_candidates(i).size(): out.append([i])
	return out

func use(a: Array) -> bool:
	if a not in options(): return false
	var i: int = a[0]
	var n: int = r.at(i)
	match r.strategy:
		S.RETEST:
			if not r.pay(S.CARDS[r.strategy].cost): return false
			r._obtain(n,r.slots[i].elite,1,true)
		S.REQUISITION:
			var pick: Array = r.Stock.draw(shelf_candidates(i),r.pool,r.stock_rng,1)
			if pick.is_empty() or not r.pay(S.CARDS[r.strategy].cost): return false
			r.replace_offer(a[1],pick[0])
			r.tactics.used = true
			r._check_frequency()
		S.COPY:
			r.pool[n] -= 1
			r.acquire(n,0,-1)
		S.PRISM:
			var pick: Array = r.Stock.draw(prism_candidates(i),r.pool,r.stock_rng,1)
			if pick.is_empty() or not r.pay(S.CARDS[r.strategy].cost): return false
			r.pool[n] += r.stock_count(i)
			r.unbind(i)
			r.slots[i] = {}
			r.pool[pick[0]] -= 1
			r.rebuild()
			r.acquire(pick[0],0,i)
		S.GRADUATE:
			for item: Dictionary in r.slots: item.erase("pupil")
			r.slots[i].pupil = true
			r.tactics.lessons = 0
			r.tactics.erase("lesson_wave")
		_:
			r.events.choice = a.duplicate()
			r.events.models = a.map(func(k: int) -> int: return r.at(k))
			r.note = "已指定策略目标"
			return true
	r.events.done = true
	r.note = "策略已发动"
	return true

func eligible() -> Array:
	var a := assignment()
	return a if not a.is_empty() and a in options() else []

func prepare() -> void:
	# Resolve before port growth. Revalidate the physical equipment that
	# was selected. S12 alone changes a slot, after the launch awards.
	if r.strategy not in [S.MATCH,S.FOCUS,S.RELAUNCH,S.RELIEF,S.TRAIN,S.VETERANS,S.REMOTE]: return
	var a := eligible()
	if a.is_empty():
		reset_assignment()
		return
	r.events.action = a.duplicate()
	match r.strategy:
		S.MATCH:
			for i: int in a:
				var tags := active_tags(i,MINOR)
				if tags.size(): r.strategy_layers([tags[0]],2)
		S.FOCUS:
			r.strategy_layers(active_tags(a[0]),3)

func after_settle() -> void:
	var a: Array = r.events.get("action",[])
	if a.size()==2:
		match r.strategy:
			S.RELIEF:
				if r.events.get("launch",{}).has(r.at(a[0])) and relief_ok(a[0],a[1]):
					var temp: Dictionary = r.slots[a[0]]
					r.slots[a[0]] = r.slots[a[1]]
					r.slots[a[1]] = temp
					r.events.relief = a.duplicate()
			S.VETERANS:
				r.events.temporary = a.duplicate()
				r.tactics.uses = int(r.tactics.get("uses",0))+1
	r.rebuild()
	if r.strategy>=S.FURNACE and r.p.advanced(S.faction(r.strategy)):
		r.tactics.flipped = true

func return_crew() -> void:
	# A retry reuses the sortie. Refit restores the pre-launch snapshot.
	# Only a completed battle brings the original pair back automatically.
	r.events.erase("temporary")
	var a: Array = r.events.get("relief",[])
	r.events.erase("relief")
	if a.size()!=2 or a[0]<0 or a[0]>=8 or a[1]<8 or a[1]>=18: return
	var ids: Array = r.events.get("models",[])
	if ids!=[r.at(a[1]),r.at(a[0])]: return
	var reserve: Dictionary = r.slots[a[1]]
	r.slots[a[1]] = r.slots[a[0]]
	r.slots[a[0]] = reserve
	r.rebuild()

func battle(id: int) -> bool:
	if id!=r.strategy: return false
	if id<S.FURNACE: return true
	return r.tactics.get("flipped",false) and r.p.advanced(S.faction(id))

func before_flip(id: int) -> bool:
	return r.strategy==id and not r.tactics.get("flipped",false)

func cross_charge() -> int:
	if r.strategy!=S.CROSS: return 0
	var result := 0
	for i in range(0,8,2):
		if not r.owns_slot(i) or not r.owns_slot(i+1): continue
		var a: Array = r.printed(i)
		var b: Array = r.printed(i+1)
		if a.is_empty() or b.is_empty() or a[0]>=6 or b[0]>=6 or a[0]==b[0]: continue
		if r.p.active(a[0]) and r.p.active(b[0]): result += 10
	return result

func direct_bonus() -> float:
	if r.strategy!=S.FIREPOWER: return 0.0
	var count := 0
	for t: int in COMBAT:
		if r.p.active(t): count += 1
	return 0.06*clampi(count-2,0,3)

func assist(i: int,received: Array) -> void:
	if i<0 or received.is_empty() or not r.owns_slot(i) or r.p.lock_layers or r.endless or r.fitting: return
	if r.strategy==S.LISTENER and not r.events.get("listened",false):
		var rest := active_tags(i).filter(func(t: int) -> bool: return t not in received)
		if rest.size():
			r.events.listened = true
			r.strategy_layers(rest,3)
	if r.strategy==S.GRADUATE and not r.tactics.get("graduate",false) and r.slots[i].get("pupil",false):
		if int(r.tactics.get("lesson_wave",-1))==r.wave or r.slots[i].elite: return
		r.tactics.lesson_wave = r.wave
		r.tactics.lessons = int(r.tactics.get("lessons",0))+1
		if r.tactics.lessons>=3: r.tactics.pending = true

func graduate() -> void:
	# Only change permanent quality at a settlement boundary, never inside
	# a hit callback or mid-way through a multi-target grant.
	if not r.tactics.get("pending",false): return
	for item: Dictionary in r.slots:
		if not item.get("pupil",false): continue
		if not item.elite:
			item.stock = int(item.get("stock",1))
			item.elite = true
			r.tactics.graduate = true
		item.erase("pupil")
	r.tactics.erase("pending")
	r.rebuild()

func discount(n: int) -> int:
	if not n or D[n].get("instant",false): return 0
	if r.strategy==S.TRADE and r.events.has("discount") and r.events.discount!=n: return 2
	if before_flip(S.FURNACE) and P.HEAT in D[n].tags and not r.events.get("furnace",false): return 1
	return 0

func sell_old(n: int) -> void:
	if r.strategy==S.TRADE and not r.events.get("traded",false):
		r.events.traded = true
		r.events.discount = n
	if before_flip(S.SALVAGE) and not r.events.get("salvage",false):
		r.events.salvage = true
		r.events.salvage_roll = true
		r.p.free += 1

func stock(j: int,tag: int,rank := 0,exclude := 0,price_cut := 0) -> bool:
	if j<0:
		j = r.offers.find(0)
		if j<0:
			for k in range(r.offers.size()-1,-1,-1):
				if k not in r.keep and k not in r.receipts:
					j = k
					break
	if j<0: return false
	var current: Array = r.offers.duplicate()
	current.append(exclude)
	var sample: Array = r.sample_cards(1,rank,[tag] if tag>=0 else [],current)
	if sample.is_empty(): return false
	r.replace_offer(j,sample[0])
	if price_cut: r.discounts[j] = price_cut
	return true
