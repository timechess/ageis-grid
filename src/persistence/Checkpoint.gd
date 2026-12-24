extends RefCounted

# Only plain Variants enter the save file. Never serialize scene objects,
# cached owner maps or scripts. Rebuild all derived stats after restoration.
const Fields := preload("StateFields.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
const Plan := preload("res://src/campaign/Voyage.gd")
# Save archives keep their versioned histories. Only in-progress voyages
# created under the current module and strategy rules can be continued.
const RULESET := 3
const STOPS := ["opening","dock","battle","won","rescue","draft","fitting","overtime","reward","breach"]
const PORT := Run.PORT_STATE
const FACTIONS := ["pieces","layers","lock_layers","promoted","honor_mask","funds","free","pay_this_wave"] + P.MODIFIERS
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
	value.cannon_bonus = p.cannon_bonus
	value.hull_bonus = p.hull_bonus
	value.random = seed_of(p.rng)
	return value

static func restore_pacts(data: Dictionary) -> P:
	var p := P.new()
	Fields.restore(p,data,FACTIONS)
	p.cannon_bonus = data.get("cannon_bonus",0.0)
	p.hull_bonus = data.get("hull_bonus",0.0)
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
	return state.armor>0 and state.armor<=P.ARMOR and state.shield>=0 and state.shield<=P.SHIELD

static func capture(run: Run, stop: String) -> Dictionary:
	if run.rush:
		assert(not run.rush.practice and stop==("interval" if run.rush.finished else "battle"))
		return {"ruleset":RULESET,"mode":run.mode,"run_id":run.run_id,"stop":stop,"fleet":seed_of(run.fleet_rng),
			"cleared":run.rush.cleared,"order":run.rush.order.duplicate(),"losses":run.rush.losses.duplicate(),
			"transition":run.transition.duplicate(true)}
	assert(stop in STOPS)
	var result := Fields.capture(run,PORT)
	result.stop = stop
	result.ruleset = RULESET
	result.strategy = run.strategy
	result.tactics = run.tactics.duplicate(true)
	result.events = run.events.duplicate(true)
	if run.mode!=Plan.Mode.STANDARD: result.mode = run.mode
	if run.uses_defense() and (run.strategy or run.wave): result.defense = run.defense
	if run.mode==Plan.Mode.AUTO:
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
	if d.get("ruleset")!=RULESET: return false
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
	var id: Variant = d.get("strategy",0)
	if id is not int or (id!=0 and (survival or not Run.Strategy.valid(id))): return false
	if d.get("tactics",{}) is not Dictionary or d.get("events",{}) is not Dictionary: return false
	if d.has("defense"):
		if survival or d.defense is not int or d.defense<1 or d.defense>Run.Strategy.limit(id): return false
		if d.stop=="rescue" or d.rescues!=0: return false
	if d.stop=="breach":
		if survival or not d.has("defense"): return false
		if not d.endless and d.wave==15 and d.get("berth",{}).is_empty(): return false
	if not complete(d,["p","fleet","stock","bans","burden","ledger","berth","before","plan"]): return false
	if d.get("difficulty") is not int or d.difficulty<Plan.EASY or d.difficulty>Plan.max_level(d.get("mode",Plan.Mode.STANDARD)): return false
	if d.get("waiting") is not Array: return false
	for item: Variant in d.waiting:
		if item is not Dictionary or item.get("stock") is not bool or item.get("id") is not int: return false
		if not Run.DATA.has(item.id) or Run.DATA[item.id].get("instant",false): return false
	if d.wave<0 or d.wave>15 or d.slots.size()!=18 or d.rescues not in [0,1,2]: return false
	if d.bans is not Array: return false
	if survival and not d.bans.is_empty(): return false
	if not survival and not Run.Stock.valid_bans(d.bans): return false
	if d.p.layers.size()!=P.NAMES.size() or d.tier<1 or d.tier>6: return false
	if not complete(d.p,FACTIONS) or not complete(d.burden,CONTRACT) or not complete(d.ledger,LOGBOOK): return false
	if d.wave and (not complete(d.plan,FORMATION) or d.plan.id!=d.wave or d.plan.groups.is_empty()): return false
	if survival and not Run.Survival.valid_save(d): return false
	for n: int in d.offers:
		if n and not Run.DATA.has(n): return false
	for task: Dictionary in d.pending:
		if task.get("type") not in [0,4,9,59] or task.get("choices") is not Array: return false
		if task.get("left") is not int or task.left<1 or task.left>task.choices.size(): return false
		for n: int in task.choices:
			if not Run.DATA.has(n): return false
		if task.type==59:
			var slot: int = task.get("slot",-1)
			if slot<8 or slot>=d.slots.size() or not d.slots[slot].has("id"): return false
	if d.stop=="opening": return d.wave==0 and d.plan.is_empty()
	if d.wave==0 or d.schedule.size()!=4: return false
	if d.stop in ["battle","rescue"] and not d.endless and d.before.is_empty(): return false
	if d.stop=="rescue" and (not d.rescues or (not survival and d.berth.is_empty())): return false
	if d.stop in ["fitting","overtime"] and d.transition.is_empty(): return false
	if d.stop=="overtime" and (not d.endless or d.burden.choices.size()!=3): return false
	if d.endless and d.stop not in ["battle","breach","overtime"]: return false
	for slot: Dictionary in d.slots:
		if slot.size() and not Run.DATA.has(slot.get("id",0)): return false
	return true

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
	Fields.restore(run,data,PORT)
	run.strategy = data.get("strategy",0)
	run.tactics = data.get("tactics",{})
	run.events = data.get("events",{})
	if run.mode==Plan.Mode.AUTO:
		run.pilot_ticks = data.get("pilot_ticks",0)
		run.pilot_since = data.get("pilot_since",run.pilot_ticks)
	if run.uses_defense():
		if run.wave or run.strategy:
			run.defense = data.get("defense",Run.Strategy.limit(run.strategy))
		run.rescues = 0
	run.difficulty = data.difficulty
	run.waiting.assign(data.waiting)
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
		# Earlier manual checkpoints stored the final difficulty multiplier on every wave.
		if run.difficulty>Plan.HARD and run.wave<15 and not data.has("defense"):
			var scale := Plan.wave_strength(run.difficulty,run.wave)
			run.voyage.hull_scale = Plan.HULL_CURVE[run.wave]*scale
			run.voyage.total = 0
			for group in run.voyage.groups: run.voyage.total += run.voyage.strength(group)
		# Reapply the damage curve without rerolling formations or stacking the reduction.
		if run.difficulty>Plan.HARD:
			run.voyage.hit_scale = run.voyage.campaign_damage()
	rewind_rng(run.stock_rng,data.stock)
	rewind_rng(run.fleet_rng,data.fleet)
	run.rebuild()
	run.refresh_discovery()
	return run
