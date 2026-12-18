extends RefCounted

const L := preload("res://src/ui/FlightText.gd")
# A draft is part of a completed boss battle. Cards are not held in the
# warehouse until committed. During a draft no other stock actions are legal.
const TIER := {4:3,8:5,14:6}
const KINDS := ["重铸","狂热","棱甲"]
const SIZE := [[6,10,14],[5,9,13],[6,10,14]]
const SCORE_GAIN := [5,10,15]
const ENDLESS_LAYERS := [5,10,15]
const TERMS := ["耐久","伤害","非暴露时受到的伤害"]
var choices: Array[Dictionary] = []
var history: Array[Dictionary] = []
var hull := 1.0
var power := 1.0
var received := 1.0
var score_rate := 1.0
var next_funds := 0

static func bonus(grade: int) -> int:
	return SCORE_GAIN[grade]

func collect_funds() -> int:
	var value := next_funds
	next_funds = 0
	return value

static func text(choice: Dictionary) -> String:
	var k: int = choice.kind
	if L.english and k==2: return L.t("敌方非暴露时受到的伤害降低 %d%%")%choice.percent
	return L.fmt("敌方%s%s %d%%",[TERMS[k],"降低" if k==2 else "提高",choice.percent])

func summary() -> String:
	if history.is_empty(): return "尚无苦难"
	var effects := PackedStringArray()
	if hull>1: effects.append(L.t("耐久+%.1f%%")%[(hull-1)*100])
	if power>1: effects.append(L.t("伤害+%.1f%%")%[(power-1)*100])
	if received<1: effects.append(L.t("非暴露减伤%.1f%%")%[(1-received)*100])
	return "   ".join(effects)

func required(w: int) -> bool:
	if w not in TIER: return false
	for entry in history:
		if entry.wave==w: return false
	return true

static func pick(items: Array, rng: RandomNumberGenerator) -> Variant:
	return items.pop_at(rng.randi_range(0,items.size()-1))

func offer(run: Variant) -> bool:
	if run.endless or not required(run.wave) or not run.pending.is_empty(): return false
	if not choices.is_empty(): return true
	var rank: int = TIER[run.wave]
	var active := []
	for t: int in run.p.NAMES.size():
		if run.p.active(t): active.append(t)
	var candidates: Array = run.sample_cards(3,rank,-1,active) if not active.is_empty() else []
	if candidates.size()<3:
		candidates.append_array(run.sample_cards(3-candidates.size(),rank,-1,[],candidates))
	var badge := -1
	var rng: RandomNumberGenerator = run.stock_rng
	if rank==6 and run.pool[run.TRANSFER]>0 and rng.randf()<0.32:
		var usable: Array = run.transfer_pool().filter(func(t: int) -> bool: return not run.badge_targets(t).is_empty())
		var preferred: Array = run.common(usable,active)
		if not usable.is_empty():
			badge = pick(preferred if preferred.size() else usable,rng)
			if candidates.size()==3: candidates.pop_back()
			candidates.append(run.TRANSFER)
	if candidates.size()!=3: return false
	var kinds := [0,1,2]
	var grades := [0,1,2]
	for j in 3:
		var n: int = pick(candidates,rng)
		var kind: int = pick(kinds,rng)
		var grade: int = pick(grades,rng)
		choices.append({"id":n,"wave":run.wave,"kind":kind,"grade":grade,"percent":SIZE[kind][grade],
			"tag":badge if n==run.TRANSFER else -1,"funds":grade+1,"score":bonus(grade)})
	return true

func targets(run: Variant, j: int) -> Array:
	if j<0 or j>=choices.size(): return []
	var n: int = choices[j].id
	if n==run.TRANSFER: return run.badge_targets(choices[j].tag)
	# At capacity the player may exchange a reserve, never an installed item.
	if run.space()<8 and run.normals(n).size()<2: return range(8,18)
	return []

func accept(run: Variant, j: int, target := -1) -> bool:
	if j<0 or j>=choices.size() or run.endless or not run.pending.is_empty(): return false
	var choice: Dictionary = choices[j]
	var n: int = choice.id
	if choice.wave!=run.wave or not required(choice.wave) or run.pool[n]<=0: return false
	var allowed := targets(run,j)
	if n==run.TRANSFER:
		if target not in allowed or not run.add_badge(target,choice.tag): return false
	else:
		var dest: int = run.space()
		if not allowed.is_empty():
			if target not in allowed: return false
			run.pool[run.at(target)] += 3 if run.slots[target].elite else 1
			run.unbind(target)
			run.slots[target] = {}
			dest = target
		elif target!=-1: return false
		run.pool[n] -= 1
		run.acquire(n,0,dest)
	var scale: float = choice.percent/100.0
	match int(choice.kind):
		0: hull *= 1+scale
		1: power *= 1+scale
		2: received *= 1-scale
	var entry := choice.duplicate()
	entry.funds = int(choice.grade)+1
	next_funds = entry.funds
	if n==run.TRANSFER:
		entry.recipient = run.at(target)
	_commit(entry)
	return true

func _commit(entry: Dictionary) -> void:
	entry.score = bonus(entry.grade)
	score_rate *= 1.0+entry.score/100.0
	history.append(entry)
	choices.clear()

# This is the only way to gain layers once the final loadout is sealed.
# No shop, layer triggers, research procs or dividend income are involved.
func offer_endless(run: Variant) -> bool:
	if not run.endless or not run.voyage or run.voyage.boss_key=="": return false
	var w: int = run.voyage.endless
	if w<=0 or run.ledger.awards.is_empty() or run.ledger.awards[-1].endless!=w: return false
	if not history.is_empty() and history[-1].get("endless",0)>=w: return false
	if not choices.is_empty(): return choices[0].get("endless",0)==w
	for grade in 3:
		choices.append({"id":0,"tag":-1,"wave":15,"endless":w,"kind":1,"grade":grade,
			"percent":SIZE[1][grade],"score":bonus(grade),"layers":ENDLESS_LAYERS[grade],"funds":0})
	return true

func accept_endless(run: Variant, index: int) -> bool:
	if not run.endless or not run.p.lock_layers or index<0 or index>=choices.size(): return false
	var choice := choices[index]
	if not run.voyage or choice.get("endless",0)!=run.voyage.endless or not offer_endless(run): return false
	var changed := {}
	for t: int in run.p.NAMES.size():
		if t in [run.p.SEAT,run.p.SOLO] or not run.p.active(t): continue
		var added := mini(choice.layers,999-run.p.layers[t])
		run.p.layers[t] += added
		if added>0: changed[t] = added
	run.p.compile_stats()
	power *= 1.0+choice.percent/100.0
	choice.gains = changed
	_commit(choice)
	return true
