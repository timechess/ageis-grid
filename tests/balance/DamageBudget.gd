extends RefCounted
# Algebraic reference loads only. No scene tree, fixed seed, flight, AI or combat replay.
const Mod := preload("res://src/build/ModuleRules.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const FX := preload("res://src/build/ModuleFX.gd")
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const Flight := preload("res://src/flight/FlightModel.gd")
const Style := preload("res://src/flight/FlightStyle.gd")
const Trail := preload("res://src/combat/DriftTrail.gd")
const SMALL := 40
const STANDARD := 200

static func build(route: int, major: int, small: int, swap_out := 0, swap_in := 0) -> Run:
	var run := Run.new()
	var cards: Array = Fixture.LATE[route]
	for slot in cards.size():
		var n: int = cards[slot]
		if n==swap_out: n = swap_in
		if n: run.slots[slot] = run.card(n,slot in [0,4])
	run.rebuild()
	run.p.layers[route] = major
	for i in range(6,P.NAMES.size()):
		if i not in [P.SOLO,P.SEAT] and run.p.active(i): run.p.layers[i] = small
	run.p.compile_stats()
	return run

static func rate(p: P, pulse: bool, hot: bool) -> float:
	return p.BASE_HZ*p.fire_rate(pulse,float(hot))

# Drift again before the magazine closes. Elite increases the window,
# never the maximum number of blasts in a continuous stream of hits.
static func comet_rate(hz: float) -> float:
	return minf(hz,60.0/Run.DATA[35].cd)

static func cannon(run: Run, pulse: bool, hot: bool) -> float:
	var p := run.p
	var hz := rate(p,pulse,hot)
	var shot := p.shot(pulse,float(hot))
	# Critical hits only apply to the main round. Parked minor stacks add nothing.
	var direct := 1.0+p.crit+p.SIDE_RATIO*p.extra+p.sparks(hot)*p.spark_ratio()
	if hot and p.active(P.HEAT) and run.has(107): direct += Mod.piston_ratio(run.quality(107))/Mod.PISTON_INTERVAL
	var lance := shot*Mod.lance(run.p,run.quality(126))*(1.0/Mod.LANCE_INTERVAL) if run.has(126) else 0.0
	if hot and run.has(96): direct += run.magnitude(96)*0.01*minf(1.0,1.0/(hz*0.65))
	var shield := p.attached*(1.0+Mod.well_bonus(run.p,run.quality(51)) if run.has(51) else 1.0)
	return hz*(shot*direct+shield+lance)

static func pulse_window(run: Run) -> float:
	var p := run.p
	var seconds := p.duration/60.0
	var shots := floori(rate(p,true,false)*seconds)
	var marked := mini(shots-1,floori(rate(p,true,false)*8))
	var bonus := run.magnitude(88)/100.0 if run.has(88) else 0.0
	var beams := run.magnitude(99)*0.03 if run.has(99) else 0.0
	var lances := FX.discharge_count(run,roundi(seconds*60))*(run.p.shot(true)*run.magnitude(52))
	var salvos := shots+marked*bonus
	var groups := floori(seconds/0.6)+floori(minf(8,seconds)/0.6)*bonus
	return (p.shot(true)*(salvos*(1+p.crit+p.SIDE_RATIO*p.extra)+groups*beams)+lances+p.attached*salvos)/seconds

# One contact every 12 steps, with one ring proc during the chain.
static func chain_time(run: Run) -> float:
	var cost := Flight.IGNITION*run.p.cost*Style.CHAIN_LIMIT
	if run.has(114): cost -= Mod.ram_fuel(run.quality(114))
	var cycle := (Style.CHAIN_LIMIT-1)*0.2+Flight.REFUEL_WAIT*Flight.DT+maxf(cost,0)/Flight.REFUEL_RATE
	return maxf(cycle,Style.CHAIN_GAP*Flight.DT+0.8)

static func rams(run: Run) -> float:
	var p := run.p
	# One full chain. Each directional return re-enters after 12 steps.
	var count := Style.CHAIN_LIMIT
	var damage := 0.0
	for step in count:
		var factor := Style.impact_scale(1000,true,step+1,false)
		damage += p.ram(p.shield,factor)
	if run.has(91): damage += p.shield*run.magnitude(91)/100.0
	return damage/chain_time(run)

static func marks(run: Run, _pulse: bool) -> float:
	var p := run.p
	var active := p.etch_limit()
	var payout := 0.0
	if run.has(116):
		var cooldown: float = Run.DATA[116].cd/60.0
		payout = active*Mod.etch_repeats(run.quality(116))/cooldown
	var quake := FX.Etch.quake_value(run,active)*360/Run.DATA[90].cd if run.has(90) else 0.0
	return p.tick_damage()*(active*60.0/P.BASE_INTERVAL+payout)+quake

static func flames(run: Run, pulse: bool) -> float:
	var p := run.p
	var ticks := 60.0/Trail.Rules.HIT_INTERVAL
	var flow := ticks*(Trail.PERFECT_POWER+Trail.Rules.NOVA/4.0)
	if run.has(35): flow += run.magnitude(35)*0.01*comet_rate(rate(p,pulse,false))
	var count := ceili(Run.DATA[97].cd/float(Trail.Rules.HIT_INTERVAL))
	var nova := FX.Exhaust.nova_damage(run)*ticks/count if run.has(97) else 0.0
	return p.trail*flow+nova

static func output(run: Run, route: int, pulse := false) -> float:
	var total := cannon(run,pulse,route==P.HEAT)
	match route:
		P.RAM: total += rams(run)
		P.TIME:
			if pulse: total = pulse_window(run)
		P.ETCH: total = (total+marks(run,pulse))*run.p.mark_multiplier(run.p.etch_limit())
		P.FLAME: total += flames(run,pulse)
	return total

static func benchmark(run: Run, route: int) -> float:
	return output(run,route,true)
