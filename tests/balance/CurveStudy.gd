extends SceneTree
# godot --headless --path ageis-grid --script res://tests/balance/CurveStudy.gd -- runs=100 first=0 seed=... out=... 
const Checkpoint := preload("res://src/persistence/Checkpoint.gd")
const Buyer := preload("RouteBuyer.gd")
const Run := Buyer.Run
const P := Run.P
const DATA := Run.DATA
const Output := preload("RouteOutput.gd")
# Only flight triggers. Leave all shopping, sales, shared bonuses and departure
# tests to DockRun. Failing structural prerequisites cannot be solved by skill.
class MeteredRun extends Run:
	var focus := -1
	var source := {}

	func apply_layers(n: int, grants: Dictionary) -> Dictionary:
		var actual := super.apply_layers(n,grants)
		if actual.has(focus): source[n] = int(source.get(n,0))+actual[focus]
		return actual

var output: FileAccess
var logbook: FileAccess
var example := {}
var count := 0
var first := 0
var study_seed := 0
var sample_rng := RandomNumberGenerator.new()
var failure := ""
var totals := [0,0,0,0,0,0]
var samples := {}

# Quantiles are descriptive. Relative faction strength is a design decision.
func report() -> void:
	for route in 6:
		for wave: int in Run.Voyage.BOSS:
			var values: Array = samples.get(Vector2i(route,wave),[])
			if values.is_empty(): continue
			values.sort()
			var last := values.size()-1
			print("CURVE %s W%02d n=%d single DPS P10/P50/P90 %.1f / %.1f / %.1f"%[
				P.NAMES[route],wave,values.size(),values[roundi(last*0.1)],values[roundi(last*0.5)],values[roundi(last*0.9)]])

var tick0 := 0
var audit := true
var only := -1

static func ideal(r: Run) -> void:
	var p := r.p
	var targets := 0
	for group in r.voyage.groups: targets += group.length()
	# Resolve independently of a frame script. A battle award never
	# recursively counts as a new shot, hit, drift or refresh.
	for n: int in r.owners:
		if not r.growth_possible(n): continue
		var cap := 1 if DATA[n].get("hybrid",false) else r.triggers_left(n)
		if DATA[n].get("per_enemy",false): cap = mini(cap,targets)
		# Resolve caps per event so cross-faction effects use the correct budget.
		for event in cap:
			r.award(n)

static func inspect(r: Run) -> String:
	if r.pending.size() or r.p.funds<0 or r.p.free<0: return "unsettled choice or debt"
	var held := PackedInt32Array()
	held.resize(DATA.keys().max()+1)
	for item in r.waiting:
		if item.stock: held[item.id] += 1
	for j in r.offers.size():
		var n := r.offers[j]
		if n: held[n] += 1
		if (n==Run.TRANSFER)!=(j in r.badges): return "orphaned credential"
		if n==Run.TRANSFER and r.badges[j] not in r.transfer_pool(): return "illegal credential"
	for i in 18:
		var n := r.at(i)
		if not n: continue
		if DATA[n].get("instant",false): return "consumed card in inventory"
		if i<8 and r.owners.get(n,-1)!=i: return "duplicate equipment"
		held[n] += r.stock_count(i)
		for t: int in r.slots[i].get("added",[]):
			if t not in r.transfer_pool() or t in DATA[n].tags: return "invalid transfer on model %d"%n
	for n: int in DATA:
		var stock: int = 0 if n in r.blocked else Run.Stock.supply(n)
		if r.pool[n]<0 or held[n]+r.pool[n]!=stock: return "inventory drift on model %d"%n
	for n: int in r.uses:
		if DATA[n].has("target") and not r.unlimited(n):
			if r.uses[n]>r.trigger_limit(n): return "award cap exceeded %d"%n
	for t in 6:
		if t in r.bans and (r.p.pieces[t] or r.p.layers[t]): return "banned major"
	return ""

func run_path(iteration: int) -> void:
	# Every sample has independent ban, offer, formation and pact rolls.
	# Deriving each stream from the global sample index makes sharding exact.
	sample_rng.seed = study_seed+iteration*104729
	seed(sample_rng.randi())
	var r := MeteredRun.new()
	r.stock_rng.seed = sample_rng.randi()
	r.fleet_rng.seed = sample_rng.randi()
	r.p.rng.seed = sample_rng.randi()
	r.roll_bans()
	var routes := range(6).filter(func(t: int) -> bool: return t not in r.bans)
	var route: int = routes[sample_rng.randi_range(0,routes.size()-1)]
	r.focus = route
	var bot := Buyer.new(r,route)
	totals[route] += 1
	bot.trace = logbook!=null and (iteration==only or (only<0 and not example.has(route)))
	if bot.trace: example[route] = true
	for wave in range(1,16):
		r.source.clear()
		var opening := r.p.layers[route]
		r.enter()
		var balance := r.p.funds
		var start := r.offers.duplicate() if bot.trace else []
		bot.shop()
		if r.pending.size() or r.p.funds<0 or r.wave!=wave:
			failure = "incomplete shop"
			return
		var before := r.p.funds
		var profit := r.earnings()
		var promos := int(r.p.advanced(route))
		var equipment := PackedStringArray()
		var carried := 0
		var power := 0
		var active := 0
		var fitted := 0
		var combat := 0
		for i in 8:
			var n := r.at(i)
			equipment.append(str(n)+("*" if r.slots[i].get("elite",false) else ""))
			if not n: continue
			fitted += 1
			combat += int(DATA[n].kind=="战力")
		r.leave()
		var depart := r.p.layers[route]
		var before_dps := Output.evaluate(r)
		var minor_zero := Output.no_minor(r)
		ideal(r)
		var after := Output.evaluate(r)
		var single: float = (before_dps[0]+after[0])*0.5
		if not is_finite(single) or single<=0:
			failure = "invalid single-target output at wave %d"%wave
			return
		if wave in Run.Voyage.BOSS: samples.get_or_add(Vector2i(route,wave),[]).append(single)
		minor_zero = 0.5*(minor_zero+Output.no_minor(r))
		var credited := 0
		var origins := PackedStringArray()
		for n: int in r.source:
			credited += r.source[n]
			origins.append("%d:%d"%[n,r.source[n]])
		if credited!=r.p.layers[route]-opening:
			failure = "unattributed layers"
			return
		if audit:
			failure = inspect(r)
			if failure!="":
				failure += " wave %d route %d"%[wave,route]
				return
		var layer_values := []
		for t in 18:
			layer_values.append(r.p.layers[t])
			if t>=6:
				carried += r.p.layers[t]
				if r.p.active(t):
					power += r.p.layers[t]
					active += 1
		var plan_minors := 0
		for t: int in bot.plan.minor:
			if r.p.active(t): plan_minors += r.p.layers[t]
		var row := [iteration,route,wave,r.tier,r.p.count_for(route),int(r.p.active(route)),promos,opening,depart,r.p.layers[route],
			carried,power,active,plan_minors,bot.producers,combat,bot.cores,bot.swaps,bot.available_swaps,fitted,bot.purchases,bot.sales,r.rolls,
			r.triples,bot.issued.size(),int(r.frozen),balance,r.spent,before,r.p.funds,profit,r.refunds,bot.actions,
			before_dps[0],after[0],single,0.5*(before_dps[1]+after[1]),0.5*(before_dps[2]+after[2]),
			0.5*(before_dps[3]+after[3]),0.5*(before_dps[4]+after[4]),0.5*(before_dps[5]+after[5]),minor_zero,
			"/".join(origins),"/".join(equipment)]
		row.append_array(layer_values)
		for t in 18: row.append(int(r.p.active(t)))
		row.append_array([r.voyage.bonus_hull,r.voyage.bonus_damage,r.voyage.received])
		var bodies := 0
		var elites := 0
		for pack in r.voyage.groups:
			for kind in pack:
				if kind in r.voyage.Stats.BOSSES: continue
				bodies += 1
				if kind in r.voyage.Stats.ELITE: elites += 1
		row.append_array([r.p.armor,r.p.shield,r.p.shield_regen,bodies,elites])
		# Track actual activations, including cargo-only effects which
		# cannot be inferred from the eight equipped slots.
		for n: int in [18,22,49,66,83,113]: row.append(r.uses.get(n,0))
		var offered := 0
		var matched := 0
		var badge_shown := 0
		var departing: Array = r.slots.duplicate(true) if bot.trace else []
		var reward := {}
		if wave in r.burden.TIER:
			if not r.burden.offer(r):
				failure = "missing reward %d/%d"%[iteration,wave]
				return
			for entry in r.burden.choices:
				var attributed: Array = [entry.tag] if entry.id==Run.TRANSFER else r.available_tags(entry.id)
				for t: int in attributed:
					if r.p.active(t):
						matched += 1
						break
				offered += 1
				badge_shown += int(entry.id==Run.TRANSFER)
			if not bot.reward() or inspect(r)!="":
				failure = "reward draft did not settle at %d/%d"%( [iteration,wave] )
				return
			reward = r.burden.history.back()
		row.append_array([offered,matched,badge_shown,reward.get("kind",-1),reward.get("grade",-1),reward.get("percent",0)])
		row.append_array([reward.get("id",0),int(reward.get("id",0)==Run.TRANSFER),r.voyage.Stats.BOSSES.find(r.voyage.boss_key)])
		var mask := 0
		for banned: int in r.bans: mask |= 1<<banned
		var points := r.ledger.award(r.voyage)
		row.append_array([mask,r.income.get("苦难奖励",0),r.voyage.score_rate,points,r.ledger.score])
		output.store_csv_line(PackedStringArray(row))
		if bot.trace:
			logbook.store_line(JSON.stringify({"seed":study_seed,"id":iteration,"route":route,"bans":r.bans,"wave":wave,"funds":balance,"shelf":start,"actions":bot.journal,"transfer":bot.issued,"head":r.voyage.boss_key,"reward":reward,"gear":equipment,"slots":departing,"stacks":layer_values,"gains":r.gains,"stats":after}))

func _initialize() -> void:
	tick0 = Time.get_ticks_msec()
	var out := "user://curve.csv"
	var log_path := ""
	count = 60
	study_seed = int(Time.get_unix_time_from_system()) & 0xffffffff
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=",1)
		match arg.get_slice("=",0):
			"runs": count = value.to_int()
			"first": first = value.to_int()
			"seed": study_seed = value.to_int()
			"out": out = value
			"log": log_path = value
			"only": only = value.to_int()
			"audit": audit = value!="0"
	for n: int in DATA:
		if (DATA[n].kind=="叠层")!=(DATA[n].has("target") or DATA[n].has("relay")):
			printerr("Unclassified growth module ",n)
			quit(2)
			return
	output = FileAccess.open(out,FileAccess.WRITE)
	if log_path!="": logbook = FileAccess.open(log_path,FileAccess.WRITE)
	if output==null or (log_path!="" and logbook==null):
		printerr("Cannot create output")
		quit(2)
		return
	var header := "sample,route,wave,tier,pieces,active,advanced,opening,depart,layers,minor_total,minor_online,minor_count,focus_minor,producers,combat,cores,swaps,available,fitted,buys,sells,rolls,triples,transfers,frozen,balance,spend,unspent,dividend,profit,refunds,actions,initial,final,single,lane,primary,stream,dot,ram,zero_minor,origins,equipment"
	for t in 18: header += ",t%d"%t
	for t in 18: header += ",active%d"%t
	header += ",burden_hp,burden_dmg,burden_recv,armor,shield,regen,bodies,elites,use18,use22,use49,use66,use83,use113,offered,matched,badge_shown,prize_kind,prize_grade,prize_pct,prize,prize_badge,boss,bans,stipend,score_rate,points,score"
	output.store_line(header)
	print("CURVE begin ",first," runs ",count," seed ",study_seed)
	for iteration in range(first,first+count):
		run_path(iteration)
		if failure!="":
			printerr("Audit failed ",iteration,": ",failure)
			quit(3)
			return
		if (iteration-first+1)%200==0:
			output.flush()
			print("CURVE progress ",iteration-first+1," at ",Time.get_ticks_msec()-tick0," ms")
	output.close()
	if logbook: logbook.close()
	report()
	var assumption := {"version":ProjectSettings.get_setting("application/config/version"),
		"seed":study_seed,"ruleset":Checkpoint.RULESET,"approximation":1}
	print("CURVE complete ",totals," in ",Time.get_ticks_msec()-tick0," ms assumption=",JSON.stringify(assumption))
	quit()
