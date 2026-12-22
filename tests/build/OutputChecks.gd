extends Node
# Algebraic comparisons plus a real launch step for each simulated loadout.
const D := preload("res://tests/balance/DamageBudget.gd")
const Run := D.Run
const V := Run.Voyage
const P := D.P
const CASES := [[0,0],[80,0],[150,0],[200,0],[200,20],[200,40],[400,40],[500,40]]
const SWAPS := [[96,1],[63,53],[88,103],[116,65],[35,39],[51,67]]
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

func supply_mix() -> void:
	var pure := 0
	var widths := [0,0,0,0]
	var early := 0
	var gain := [0,0]
	var matrix := PackedInt32Array()
	matrix.resize(36)
	var single_minors := {}
	var finishers := [0,0,0,0,0,0]
	for n: int in Run.DATA:
		var d: Dictionary = Run.DATA[n]
		var tags: Array = d.tags
		var key: int = tags[0] if tags.size() else -1
		widths[tags.size()] += 1
		if key<0: continue
		if tags.size()==1 and key>=6: single_minors[key] = true
		if d.kind=="战力" and key<6: finishers[key] += 1
		if d.has("target"):
			var limit: int = maxi(1,d.cap)
			if d.tier<=2:
				check(d.amount*limit<=(6 if n==5 else (4 if d.tier==1 else 7)),"small opener "+str(n))
				if d.target>=0 and d.target<6: early += 1
			if (d.target>=0 and d.target<6) or (d.target==Run.OWN_ACTIVE and key<6): gain[int(d.tier>=4)] += d.amount*limit
		if key<6: matrix[6*key+d.tier-1] += 1
		else: pure += 1
	check(finishers.min()>=6,"each major can retain six pieces after retiring all growth modules")
	check(single_minors.size()>=6,"single-badge designs span multiple minor pacts")
	check(widths==[1,103,49,0],"one dynamic credential, no model with three printed badges")
	check(pure==74 and early==11 and gain==[95,196],"supply curve")
	var supply := [[2,2,3,2,2,2],[2,2,3,2,2,2],[2,2,2,2,2,2],[2,2,2,3,2,2],[2,3,2,2,2,2],[2,4,2,2,2,2]]
	for i in matrix.size():
		check(matrix[i]==supply[i/6][i%6],"faction distribution includes the tier-four Recast")

func boss_rows() -> Array:
	var rows := []
	var rng := RandomNumberGenerator.new()
	for stage: int in V.BOSS:
		var v := V.new(stage,rng)
		for k: String in V.Stats.BOSSES:
			var base: Array = V.Stats.ROWS[k]
			rows.append([stage,base[V.Stats.NAME],base[V.Stats.HP],v.hp(k),v.damage(k)])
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
		check(copy.etch_limit()==r.p.etch_limit() and copy.attached==r.p.attached and copy.shard_rank==r.p.shard_rank and copy.spark_cost==r.p.spark_cost and copy.honor_mask==r.p.honor_mask,"retry retains conversion")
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
	check(is_equal_approx(D.chain_time(r),7.3),"five 18-fuel ignitions with normal regeneration and no free refund")
	r.slots[0] = r.card(43)
	r.slots[1] = r.card(65)
	r.slots[2] = r.card(2)
	r.slots[3] = r.card(67)
	r.slots[4] = r.card(80)
	r.slots[5] = r.card(83)
	r.slots[6] = r.card(22)
	r.slots[7] = r.card(77)
	r.enter()
	# Remove the third Etch badge. Its sale effect also needs a real sale.
	r.exchange(7,8)
	r.leave()
	Study.ideal(r)
	check(r.gains.is_empty(),"no marks before activation, no sale, no off-position 2, no automatic refresh")
	r.exchange(8,7)
	Study.ideal(r)
	check(r.p.layers[P.ETCH]==20 and r.gains.size()==2 and not r.uses.has(77),"9+10 mark-based awards and one shared layer")
	Study.ideal(r)
	check(r.p.layers[P.ETCH]==20,"reapplying ideal cannot exceed per-wave caps")
	r = D.Run.new()
	r.enter()
	var neutral := Model.evaluate(r)
	r.slots[0] = r.card(85)
	r.rebuild()
	var line_ := Model.evaluate(r)
	check(is_equal_approx(line_[2],neutral[2]) and is_equal_approx(line_[1]-line_[0],neutral[2]*3.5/6.0),"85 pierces without raising first-target damage")
	for t in 6:
		r = D.build(t,200,40)
		var live := r.p
		var layers := r.p.layers.duplicate()
		var result := Model.evaluate(r)
		var without := Model.no_minor(r)
		check(r.p==live and r.p.layers==layers and without>0,"sensitivity snapshot cannot bleed into a shop")
		check(is_equal_approx(result[0],result[2]+result[3]+result[4]+result[5]) and result[1]>=result[0],"DPS components and extra hulls "+str(t))
		if t==P.ETCH:
			var marks := r.p.etch_limit()
			var expected := (r.p.tick_damage()*marks*(2.0+4.0/2.0)+D.FX.Etch.quake_value(r,marks))*r.p.mark_multiplier(marks)
			check(is_equal_approx(result[4],expected),"natural tick and hit-triggered marks counted exactly once")

const Specialist := preload("res://tests/balance/RouteBuyer.gd")

# A bridge test, not a survival trial: open every real dock, use the
# specialist's purchases, launch the real sector and execute a flight step.
# Then credit the ideal trigger budget and move to the next rest without
# playing the whole encounter or writing a win to the game.
func port_to_sector() -> void:
	var lab := preload("res://src/app/Game.gd").new()
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	lab.flow.title()
	for t in 6:
		var r := Run.new()
		var banned := range(6)
		banned.erase(t)
		r.set_bans(banned.slice(0,3)+[7,8,12,16])
		var buyer := Specialist.new(r,t)
		lab.campaign = r
		for w in range(1,16):
			var start := r.p.layers[t]
			lab.flow.rest()
			var dock := lab.flow.dock
			dock.arrival.finish()
			buyer.shop()
			check(dock.r==r and Study.inspect(r)=="" and buyer.route==t and r.wave==w,"legal port "+str(t)+"/"+str(w))
			if w not in Run.Voyage.BOSS: check(not buyer.swaps,"no early boss swap")
			var ids := r.slots.duplicate(true)
			dock.execute("launch")
			check(lab.stage_id==w and lab.ship.pacts==r.p and lab.sector.pacts==r.p and lab.fx.r==r,"real sector uses exactly one live pact set")
			for i in 8:
				if ids[i].is_empty(): continue
				ids[i].sortie = w
				ids[i].position = i
			check(r.slots==ids and r.p.layers==r.before.p.layers and r.uses==r.before.uses,"only departure metadata changes on launch")
			lab.waiting = false
			lab.advance(Vector2.ZERO,Vector2.RIGHT,false,Vector2.ZERO)
			Study.ideal(r)
			check(r.p.layers[t]>=start and r.p.funds>=0 and Study.inspect(r)=="","legal wave awards "+str(w))
			if w in r.burden.TIER: check(buyer.reward() and Study.inspect(r)=="","real draft after boss "+str(w))
		lab.flow.title()

func _ready() -> void:
	supply_mix()
	port_to_sector()
	progression()
	var bosses := boss_rows()
	var rows := []
	for route in 6: rows.append(line(route))
	var choices := []
	for spec: Array in CHOICES: choices.append(comparison(spec))
	print("BUDGET,",JSON.stringify({"choices":choices,"hulls":bosses,"loads":rows,"cases":CASES}))
	print("Output checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
