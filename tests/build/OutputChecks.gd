extends Node
# Read the real port, damage and hull rules. This check never advances a flight.
const D := preload("res://tests/balance/DamageBudget.gd")
const V := D.Run.Voyage
const P := D.P
const CASES := [[0,0],[80,0],[150,0],[200,0],[200,20],[200,40],[400,40],[500,40]]
const SWAPS := [[85,1],[63,53],[88,103],[116,65],[35,39],[51,67]]
# [route, damage card, alternate growth card]. Real slot and badges.
const CHOICES := [
	[P.HEAT,85,1],[P.HEAT,72,62],[P.HEAT,96,80],
	[P.RAM,63,53],[P.TIME,88,33],[P.TIME,52,33],[P.TIME,99,33],
	[P.ETCH,116,65],[P.FLAME,35,39],[P.FLAME,97,44],[P.FOLD,51,67]]
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	push_error(label)
	failures += 1

func hull_checks() -> Array:
	var rows := []
	var rng := RandomNumberGenerator.new()
	for stage in range(1,16):
		var v := V.new(stage,rng)
		for k: String in V.Stats.ROWS:
			var base: Array = V.Stats.ROWS[k]
			var life := roundi(base[V.Stats.HP]*V.HULL_CURVE[stage])
			var power: float = base[V.Stats.DAMAGE]*V.HIT_CURVE[stage]
			check(v.hp(k)==life,"template life %d %s"%[stage,k])
			check(is_equal_approx(v.damage(k),power),"template attack %d %s"%[stage,k])
			if stage not in V.BOSS or k not in V.Stats.BOSSES: continue
			var fixture := D.Fixture.loadout(V.Stats.BOSSES.find(k),P.HEAT,V.BOSS.find(stage))
			check(fixture.voyage.total==life and fixture.voyage.boss_key==k and fixture.voyage.enhanced==(stage==15),"fixture %d %s"%[stage,k])
			rows.append([stage,base[V.Stats.NAME],base[V.Stats.HP],life,power])
	return rows

func line(route: int) -> Dictionary:
	var rate := []
	for pair: Array in CASES:
		var r := D.build(route,pair[0],pair[1])
		check(r.p.advanced(route) and r.p.pieces[route]==6,"six pieces "+P.NAMES[route])
		var dps := D.benchmark(r,route)
		check(is_finite(dps) and (rate.is_empty() or dps>rate.back()),"stack conversion "+P.NAMES[route]+str(pair))
		rate.append(dps)
		var copy := r.p.snapshot()
		check(copy.etch_interval==r.p.etch_interval and copy.rush_mult==r.p.rush_mult and copy.shard_rank==r.p.shard_rank and copy.spark_cost==r.p.spark_cost and copy.prism==r.p.prism,"retry retains conversion")
	var reference := D.build(route,D.STANDARD,D.SMALL)
	var minors := []
	for t in range(6,P.NAMES.size()):
		if reference.p.active(t) and reference.p.layers[t]>0: minors.append(P.NAMES[t])
	var swap: Array = SWAPS[route]
	var replacements := []
	for layers: int in [200,300]:
		var alt := D.build(route,layers,D.SMALL,swap[0],swap[1])
		check(alt.p.advanced(route) and alt.has(swap[1]) and not alt.has(swap[0]),"one real inventory swap")
		replacements.append(D.benchmark(alt,route))
	check(replacements.front()<rate[CASES.find([200,40])],"combat module pays off at 200/40")
	return {"name":P.NAMES[route],"swap":swap,"replacements":replacements,"dps":rate,"ordinary":D.output(reference,route),
		"minors":minors,"loadout":D.Fixture.LATE[route]}

func comparison(spec: Array) -> Dictionary:
	var route: int = spec[0]
	var original: int = spec[1]
	var growth: int = spec[2]
	var cap: int = D.Run.DATA[growth].amount*D.Run.DATA[growth].cap
	var gaps := []
	var gains := []
	for small: int in [0,D.SMALL]:
		var source := D.build(route,D.STANDARD,small)
		var r := D.build(route,D.STANDARD,small,original,growth)
		check(source.has(original) and not source.has(growth) and r.has(growth) and not r.has(original),"distinct candidate models")
		check(r.p.advanced(route) and r.quality(growth)==1 and r.stack_target(growth)==route and cap>0,"real ordinary growth alternative")
		var target := D.benchmark(source,route)
		var base := D.benchmark(r,route)
		gains.append(target/base-1.0)
		# Discrete breakpoints (sparks, extra shots) require integer layers.
		var low := D.STANDARD
		var high := 999
		while low<high:
			var mid := (low+high)>>1
			r.p.layers[route] = mid
			r.p.compile_stats()
			if D.benchmark(r,route)<target: low = mid+1
			else: high = mid
		r.p.layers[route] = low
		r.p.compile_stats()
		check(D.benchmark(r,route)>=target,"growth has a reachable numerical threshold")
		if low>D.STANDARD:
			r.p.layers[route] = low-1
			r.p.compile_stats()
			check(D.benchmark(r,route)<target,"exact first layer that matches the slot")
		gaps.append(low-D.STANDARD)
	if original==72:
		check(gaps[1]>gaps[0] and gains[1]>gains[0],"72 gains more from active Coolant than from an unstacked pact")
	return {"pair":[original,growth],"gaps":gaps,"gains":gains,"cap":cap}

const Study := preload("res://tests/balance/CurveStudy.gd")
const Model := preload("res://tests/balance/RouteOutput.gd")

func progression() -> void:
	var r := D.Run.new()
	r.slots[0] = r.card(43)
	r.slots[1] = r.card(65)
	r.slots[2] = r.card(2)
	r.slots[3] = r.card(67)
	r.slots[4] = r.card(80)
	r.slots[5] = r.card(47)
	r.slots[6] = r.card(73)
	r.slots[7] = r.card(77)
	r.enter()
	# Disable Etch; the displaced 77 is in storage and cannot fire.
	r.exchange(7,8)
	r.leave()
	Study.ideal(r)
	check(r.gains.is_empty(),"no marks before activation, no unshielded collision chain, no off-position 2, no automatic refresh")
	r.exchange(8,7)
	Study.ideal(r)
	check(r.p.layers[P.ETCH]==38 and r.gains.size()==3,"9+10+18 mark-based awards and one shared layer")
	Study.ideal(r)
	check(r.p.layers[P.ETCH]==38,"reapplying ideal cannot exceed per-wave caps")
	r = D.Run.new()
	r.enter()
	var neutral := Model.evaluate(r)
	r.slots[0] = r.card(85)
	r.rebuild()
	var line_ := Model.evaluate(r)
	check(is_equal_approx(line_[2],neutral[2]*(1.0+0.3*3.5/6.0)) and is_equal_approx(line_[1]-line_[0],neutral[2]*0.7*3.5/6.0),"85 separates first-hit and through-shot damage during the active window")
	for t in 6:
		r = D.build(t,200,40)
		var live := r.p
		var layers := r.p.layers.duplicate()
		var result := Model.evaluate(r)
		var without := Model.no_minor(r)
		check(r.p==live and r.p.layers==layers and without>0,"sensitivity snapshot cannot bleed into a shop")
		check(is_equal_approx(result[0],result[2]+result[3]+result[4]+result[5]) and result[1]>=result[0],"DPS components and extra hulls "+str(t))
		if t==P.ETCH:
			var hz: float = Model.guns(r,Model.drive(r))[2]
			var expected := r.p.tick_damage()*((10.0-21.0/(hz*5))*60.0/r.p.etch_interval+48.0/5.0)+D.FX.Etch.quake_value(r,roundi(10.0-21.0/(hz*5)))
			check(is_equal_approx(result[4],expected),"natural tick and hit-triggered marks counted exactly once")

func _ready() -> void:
	progression()
	check(V.HULL_CURVE.size()==16 and V.HIT_CURVE.size()==16 and V.HULL_CURVE!=V.HIT_CURVE,"independent tuning tables")
	var bosses := hull_checks()
	var rows := []
	for route in 6: rows.append(line(route))
	var choices := []
	for spec: Array in CHOICES: choices.append(comparison(spec))
	print("BUDGET,",JSON.stringify({"choices":choices,"hulls":bosses,"loads":rows,"cases":CASES}))
	print("Output checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
