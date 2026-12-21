extends RefCounted

# Only plain Variants enter the save file. Never serialize scene objects,
# cached owner maps or scripts. Rebuild all derived stats after restoration.
const Fields := preload("StateFields.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
const Plan := preload("res://src/campaign/Voyage.gd")
const STOPS := ["opening","dock","battle","won","rescue","draft","fitting","overtime","reward","breach"]
const PORT := ["wave","run_id","schedule","fitting","endless","transition","rescues","tier","cost",
	"upgraded","pool","slots","offers","badges","frozen","keep","orders","saved","saved_bonus",
	"spent","rolls","triples","discounts","pending","config","uses","progress","note","opening",
	"receipts","echoes","frequency","changes","shared","gains","income","refunds","paid_rolls"]
const FACTIONS := ["pieces","layers","lock_layers","promoted",
	"shard_rank","lens_rank","spark_cost","funds","free","pay_this_wave"]
const CONTRACT := ["choices","history","hull","power","received","score_rate","next_funds"]
const LOGBOOK := ["bosses","dealt","taken","extra_bosses","extra_dealt","extra_taken",
	"extra_wave","awards","score","campaign_score"]
const FORMATION := ["groups","hull_scale","hit_scale","bonus_hull","bonus_damage","received",
	"score_rate","total","id","boss_key","enhanced","endless","cleared","elite_chance"]

static func seed_of(rng: RandomNumberGenerator) -> Array:
	return [rng.seed,rng.state]

static func rewind_rng(rng: RandomNumberGenerator, pair: Array) -> void:
	rng.seed = pair[0]
	rng.state = pair[1]

static func pack_pacts(p: P) -> Dictionary:
	var value := Fields.capture(p,FACTIONS)
	value.random = seed_of(p.rng)
	value.honor_mask = p.honor_mask
	value.bridge_rank = p.bridge_rank
	value.fuse_rank = p.fuse_rank
	value.ember_rank = p.ember_rank
	return value

static func restore_pacts(data: Dictionary) -> P:
	var p := P.new()
	Fields.restore(p,data,FACTIONS)
	p.honor_mask = data.get("honor_mask",0x3f)
	p.bridge_rank = data.get("bridge_rank",0)
	p.fuse_rank = data.get("fuse_rank",0)
	p.ember_rank = data.get("ember_rank",0)
	rewind_rng(p.rng,data.random)
	p.compile_stats()
	return p

static func snapshot(value: Dictionary) -> Dictionary:
	if value.is_empty(): return {}
	var out := value.duplicate(true)
	out.p = pack_pacts(value.p)
	return out

static func rollback(data: Dictionary) -> Dictionary:
	if data.is_empty(): return {}
	var out := data.duplicate(true)
	out.p = restore_pacts(data.p)
	return out

# The opener is saved after the shuffle. Later checkpoints are taken on a
# kill, before the next draw, including the shuffle at a round boundary.
static func _rush_valid(d: Dictionary) -> bool:
	if d.get("stop") not in ["battle","interval"] or d.get("run_id") is not String or d.run_id.is_empty(): return false
	if d.get("cleared") is not int or d.cleared<0 or d.get("order") is not Array: return false
	if (d.stop=="battle")!=(d.cleared==0): return false
	var bosses := Run.BossRush.BOSSES
	if d.order.size()!=bosses.size() or d.get("losses") is not Array: return false
	for key: String in bosses:
		if not d.order.has(key): return false
	if d.losses.size()!=(0 if d.cleared==0 else 1+(d.cleared-1)%bosses.size()): return false
	for loss: Variant in d.losses:
		if loss is not float or not is_finite(loss) or loss<0 or loss>100: return false
	if d.get("fleet") is not Array or d.fleet.size()!=2 or d.fleet[0] is not int or d.fleet[1] is not int: return false
	if d.get("transition") is not Dictionary: return false
	var state: Dictionary = d.transition
	if d.cleared==0: return state.is_empty()
	if state.has("motion") or state.has("effects"): return false
	for flag: String in ["locked","sustaining"]:
		if state.get(flag) is not bool: return false
	for stat: String in ["armor","shield","fuel","energy","charge","fuel_debt"]:
		if state.get(stat) is not float or not is_finite(state[stat]): return false
	for timer: String in ["quiet","base_ticks","bridge_ticks","pulse","duration",
			"borrowed","safe","draw","fire_cd","boost_cd","fuel_delay","protection"]:
		if state.get(timer) is not int: return false
	return state.armor>0 and state.armor<=100 and state.shield>=0 and state.shield<=50

static func capture(run: Run, stop: String) -> Dictionary:
	if run.rush:
		assert(not run.rush.practice and stop==("interval" if run.rush.finished else "battle"))
		return {"mode":run.mode,"run_id":run.run_id,"stop":stop,"fleet":seed_of(run.fleet_rng),
			"cleared":run.rush.cleared,"order":run.rush.order.duplicate(),"losses":run.rush.losses.duplicate(),
			"transition":run.transition.duplicate(true)}
	assert(stop in STOPS)
	var result := Fields.capture(run,PORT)
	result.stop = stop
	if run.mode!=Plan.Mode.STANDARD: result.mode = run.mode
	if run.mode==Plan.Mode.AUTO:
		result.defense = run.defense
		result.pilot_ticks = run.pilot_ticks
		result.pilot_since = run.pilot_since
	if run.survival:
		result.rewards = run.survival.choices.duplicate(true)
	result.difficulty = run.difficulty
	result.waiting = run.waiting.duplicate(true)
	result.p = pack_pacts(run.p)
	result.fleet = seed_of(run.fleet_rng)
	result.stock = seed_of(run.stock_rng)
	result.bans = run.bans.duplicate()
	result.burden = Fields.capture(run.burden,CONTRACT)
	result.ledger = Fields.capture(run.ledger,LOGBOOK)
	result.berth = snapshot(run.berth)
	result.before = snapshot(run.before)
	result.plan = Fields.capture(run.voyage,FORMATION) if run.voyage else {}
	return result

static func complete(data: Dictionary, names: Array) -> bool:
	for field: String in names:
		if not data.has(field): return false
	return true

static func valid(d: Dictionary) -> bool:
	if d.get("mode")==Plan.Mode.RUSH: return _rush_valid(d)
	if not complete(d,PORT) or not d.get("stop","") in STOPS: return false
	if d.get("mode",Plan.Mode.STANDARD) not in [Plan.Mode.STANDARD,Plan.Mode.AUTO,Plan.Mode.SURVIVAL]: return false
	var survival: bool = d.get("mode",Plan.Mode.STANDARD)==Plan.Mode.SURVIVAL
	if not survival and d.stop=="reward": return false
	var auto: bool = d.get("mode")==Plan.Mode.AUTO
	if d.has("pilot_ticks") and (not auto or d.pilot_ticks is not int or d.pilot_ticks<0): return false
	if d.has("pilot_since"):
		if d.pilot_since is not int or d.pilot_since<0 or d.pilot_since>d.get("pilot_ticks",-1): return false
		if d.pilot_ticks-d.pilot_since>600: return false
	if d.has("defense"):
		if not auto or d.defense is not int or d.defense<1 or d.defense>Run.Rules.RESCUE: return false
		if d.stop=="rescue" or d.rescues!=0: return false
	if d.stop=="breach":
		if not auto or not d.has("defense"): return false
		if not d.endless and d.wave==15 and d.get("berth",{}).is_empty(): return false
	if not complete(d,["p","fleet","stock","bans","burden","ledger","berth","before","plan"]): return false
	if d.has("difficulty") and (d.difficulty is not int or d.difficulty<Plan.EASY or d.difficulty>Plan.HARD): return false
	if d.has("waiting"):
		if d.waiting is not Array: return false
		for item: Variant in d.waiting:
			if item is not Dictionary or item.get("stock") is not bool or item.get("id") is not int: return false
			if item.id<1 or item.id>=Run.DATA.size() or Run.DATA[item.id].get("instant",false): return false
	if d.wave<0 or d.wave>15 or d.slots.size()!=18 or d.bans.size()!=(0 if survival else 7) or d.rescues not in [0,1,2]: return false
	if d.p.layers.size()!=18 or d.tier<1 or d.tier>6: return false
	if not complete(d.p,FACTIONS) or not complete(d.burden,CONTRACT) or not complete(d.ledger,LOGBOOK): return false
	if d.wave and (not complete(d.plan,FORMATION) or d.plan.id!=d.wave or d.plan.groups.is_empty()): return false
	if survival and not Run.Survival.valid_save(d): return false
	if d.stop=="opening": return d.wave==0 and d.plan.is_empty()
	if d.wave==0 or d.schedule.size()!=4: return false
	if d.stop in ["battle","rescue"] and not d.endless and d.before.is_empty(): return false
	if d.stop=="rescue" and (not d.rescues or (not survival and d.berth.is_empty())): return false
	if d.stop in ["fitting","overtime"] and d.transition.is_empty(): return false
	if d.stop=="overtime" and (not d.endless or d.burden.choices.size()!=3): return false
	if d.endless and d.stop not in ["battle","breach","overtime"]: return false
	for slot: Dictionary in d.slots:
		if slot.size() and (slot.get("id",0)<=0 or slot.id>=Run.DATA.size()): return false
	return true

# Six models lost a badge that used to keep them in the draw. A campaign
# already in progress keeps its copies, including stock and reserved offers.
# The same evidence survives a second save, without a new file format.
static func restore_stock(run: Run,data: Dictionary) -> void:
	var pools := [data.pool]
	if data.berth.has("pool"): pools.append(data.berth.pool)
	for n: int in [15,17,36,58,84,101]:
		if n not in run.blocked: continue
		if data.pool.get(n,0)<=0 and n not in data.offers and not data.slots.any(
				func(slot: Dictionary) -> bool: return slot.get("id",0)==n):
			continue
		run.blocked.erase(n)
		for ids: Array in run.excluded.values(): ids.erase(n)
	for pool: Dictionary in pools:
		# Anneal used to be excluded by Redline. A zero from that ban
		# is different from a zero left by buying the final copy.
		if not pool.has(122) and P.HEAT in data.bans and 101 not in run.blocked:
			pool.erase(101)
		pool.merge(run.pool)

static func restore(saved: Dictionary) -> Run:
	if not valid(saved): return null
	var data := saved.duplicate(true)
	var run := Run.new()
	run.mode = data.get("mode",Plan.Mode.STANDARD)
	if run.mode==Plan.Mode.RUSH:
		var rush := Run.BossRush.new()
		rush.prepare_ship(run)
		run.run_id = data.run_id
		run.transition = data.transition
		rewind_rng(run.fleet_rng,data.fleet)
		rush.cleared = data.cleared
		rush.order.assign(data.order)
		rush.losses.assign(data.losses)
		rush.next_fight(run)
		return run
	if run.mode==Plan.Mode.SURVIVAL:
		run.survival = Run.Survival.new()
		run.survival.choices.assign(data.rewards)
	else:
		run.set_bans(data.bans)
		restore_stock(run,data)
	Fields.restore(run,data,PORT)
	if run.mode==Plan.Mode.AUTO:
		# Legacy voyages had two rescues. Each spent one maps to a boss loss.
		var spent := 0 if run.endless else Run.RESCUES-run.rescues
		run.pilot_ticks = data.get("pilot_ticks",0)
		run.pilot_since = data.get("pilot_since",run.pilot_ticks)
		run.defense = data.get("defense",Run.Rules.RESCUE-spent*Run.Rules.LOSS_CAP)
		run.rescues = 0
	run.difficulty = clampi(data.get("difficulty",Plan.HARD),Plan.EASY,Plan.HARD)
	run.config.erase(28)
	for task: Dictionary in run.pending:
		if not task.has("left"): task.left = 1
	run.waiting.assign(data.get("waiting",[]))
	Fields.restore(run.burden,data.burden,CONTRACT)
	Fields.restore(run.ledger,data.ledger,LOGBOOK)
	run.p = restore_pacts(data.p)
	run.berth = rollback(data.berth)
	run.before = rollback(data.before)
	if data.wave:
		# No calls into either live generator when rebuilding a saved wave.
		run.voyage = Plan.new(1,RandomNumberGenerator.new())
		Fields.restore(run.voyage,data.plan,FORMATION)
		run.voyage.difficulty = run.difficulty
		run.voyage.mode = run.mode
	rewind_rng(run.stock_rng,data.stock)
	rewind_rng(run.fleet_rng,data.fleet)
	run.rebuild()
	run.refresh_discovery()
	return run
