extends RefCounted

# Only plain Variants enter the save file. Never serialize scene objects,
# cached owner maps or scripts. Rebuild all derived stats after restoration.
const Fields := preload("StateFields.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
const Plan := preload("res://src/campaign/Voyage.gd")
const STOPS := ["opening","dock","battle","won","rescue","draft","fitting","overtime"]
const PORT := ["wave","run_id","schedule","fitting","endless","transition","rescues","tier","cost",
	"upgraded","pool","slots","offers","badges","frozen","keep","orders","saved","saved_bonus",
	"spent","rolls","triples","discounts","pending","config","uses","progress","note","opening",
	"receipts","echoes","frequency","changes","rerolls","pin","discovery_rank","shared","gains","income","refunds","paid_rolls"]
const FACTIONS := ["pieces","layers","lock_layers","promoted","extension_ticks","cone_rank",
	"shard_rank","lens_rank","spark_cost","prism","funds","free","pay_this_wave"]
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
	return value

static func restore_pacts(data: Dictionary) -> P:
	var p := P.new()
	Fields.restore(p,data,FACTIONS)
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

static func capture(run: Run, stop: String) -> Dictionary:
	assert(stop in STOPS)
	var result := Fields.capture(run,PORT)
	result.stop = stop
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
	if not complete(d,PORT) or not d.get("stop","") in STOPS: return false
	if not complete(d,["p","fleet","stock","bans","burden","ledger","berth","before","plan"]): return false
	if d.wave<0 or d.wave>15 or d.slots.size()!=18 or d.bans.size()!=7 or d.rescues not in [0,1,2]: return false
	if d.p.layers.size()!=18 or d.tier<1 or d.tier>6: return false
	if not complete(d.p,FACTIONS) or not complete(d.burden,CONTRACT) or not complete(d.ledger,LOGBOOK): return false
	if d.wave and (not complete(d.plan,FORMATION) or d.plan.id!=d.wave or d.plan.groups.is_empty()): return false
	if d.stop=="opening": return d.wave==0 and d.plan.is_empty()
	if d.wave==0 or d.schedule.size()!=4: return false
	if d.stop in ["battle","rescue"] and not d.endless and d.before.is_empty(): return false
	if d.stop=="rescue" and (not d.rescues or d.berth.is_empty()): return false
	if d.stop in ["fitting","overtime"] and d.transition.is_empty(): return false
	if d.stop=="overtime" and (not d.endless or d.burden.choices.size()!=3): return false
	if d.endless and d.stop not in ["battle","overtime"]: return false
	for slot: Dictionary in d.slots:
		if slot.size() and (slot.get("id",0)<=0 or slot.id>=Run.DATA.size()): return false
	return true

static func restore(saved: Dictionary) -> Run:
	if not valid(saved): return null
	var data := saved.duplicate(true)
	var run := Run.new()
	run.set_bans(data.bans)
	Fields.restore(run,data,PORT)
	Fields.restore(run.burden,data.burden,CONTRACT)
	Fields.restore(run.ledger,data.ledger,LOGBOOK)
	run.p = restore_pacts(data.p)
	run.berth = rollback(data.berth)
	run.before = rollback(data.before)
	if data.wave:
		# No calls into either live generator when rebuilding a saved wave.
		run.voyage = Plan.new(1,RandomNumberGenerator.new())
		Fields.restore(run.voyage,data.plan,FORMATION)
	rewind_rng(run.stock_rng,data.stock)
	rewind_rng(run.fleet_rng,data.fleet)
	run.rebuild()
	return run
