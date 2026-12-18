extends RefCounted
# Algebraic reference loads only. No scene tree, fixed seed, flight, AI or combat replay.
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
	return p.BASE_HZ*p.fire_rate(pulse,hot)

# Drift again before the magazine closes. Elite increases the window,
# never the maximum number of blasts in a continuous stream of hits.
static func comet_rate(hz: float) -> float:
	return minf(hz,60.0/Run.DATA[35].cd)

static func cannon(run: Run, pulse: bool, hot: bool) -> float:
	var p := run.p
	var hz := rate(p,pulse,hot)
	var shot := p.shot(pulse,hot)
	# Critical hits only apply to the main round. Parked minor stacks add nothing.
	var direct := 1.0+p.crit+0.4*p.extra+p.sparks(hot)*p.spark_ratio()
	if run.has(85): direct += FX.magnitude(run,85)*0.01*3.5/6.0
	if hot and run.has(96): direct += FX.magnitude(run,96)*0.01*minf(1.0,1.0/(hz*0.65))
	var shield := p.attached*(1.0+FX.Guns.well_bonus(run)*4.0/7.0 if run.has(51) else 1.0)
	return hz*(shot*direct+shield)

static func pulse_window(run: Run) -> float:
	var p := run.p
	var pressure := run.where(88,0) and p.duration>=360
	var seconds := p.duration/60.0-(2 if pressure else 0)
	var shots := floori(rate(p,true,false)*seconds)
	var marked := mini(shots-1,floori(rate(p,true,false)*8))
	var bonus := FX.magnitude(run,88)/100.0 if run.has(88) and not pressure else 0.0
	var beams := FX.magnitude(run,99)*0.03 if run.has(99) else 0.0
	var lances := FX.discharge_count(run,roundi(seconds*60))*4 if run.has(52) else 0
	var salvos := shots+marked*bonus
	var groups := floori(seconds/0.6)+floori(minf(8,seconds)/0.6)*bonus
	var high := floori(rate(p,true,false)*4)*(1.1 if run.quality(88)==2 else 0.8) if pressure else 0.0
	return (p.shot(true,false)*(salvos*(1+p.crit+0.4*p.extra)+groups*beams+lances+high)+p.attached*salvos)/seconds

static func rams(run: Run) -> float:
	var p := run.p
	# One full chain. Each directional return re-enters after 12 steps.
	var count := Style.CHAIN_LIMIT
	var damage := 0.0
	for step in count:
		var factor := minf(Style.MAX_IMPACT,p.rush_mult*1.2*1.2*(1+step*0.2))
		damage += p.ram(p.shield,factor)
	if run.has(91): damage += maxf(p.shield,p.ram_base(p.shield))*FX.magnitude(run,91)/100.0
	var net := Flight.IGNITION*p.cost*count-12-4*(count-1)
	if run.has(114): net -= 16 if run.quality(114)==2 else 10
	var cycle := (count-1)*0.2+0.5+maxf(net,0)/15.0
	return damage/maxf(cycle,Style.CHAIN_GAP/60.0+0.8)

static func marks(run: Run, pulse: bool) -> float:
	var p := run.p
	var hz := rate(p,pulse,false)
	# Six missing stacks after transcription. Rebuild one on each subsequent shot.
	var active := 10.0
	var payout := 0.0
	if run.has(116):
		var cooldown: float = Run.DATA[116].cd/60.0
		active -= 21.0/(hz*cooldown)
		payout += 6*(12 if run.quality(116)==2 else 8)/cooldown
	var quake := FX.Etch.quake_value(run,roundi(active))*360/Run.DATA[90].cd if run.has(90) else 0.0
	return p.tick_damage()*(active*60.0/p.etch_interval+payout)+quake

static func flames(run: Run, pulse: bool) -> float:
	var p := run.p
	var ticks := 60.0/Trail.Rules.HIT_INTERVAL
	var flow := ticks*(Trail.PERFECT_POWER+Trail.Rules.NOVA/4.0)
	if run.has(35): flow += FX.magnitude(run,35)*0.01*comet_rate(rate(p,pulse,false))
	var count := ceili(Run.DATA[97].cd/float(Trail.Rules.HIT_INTERVAL))
	var nova := FX.Exhaust.nova_damage(run)*ticks/count if run.has(97) else 0.0
	return p.trail*flow+nova

static func output(run: Run, route: int, pulse := false) -> float:
	var total := cannon(run,pulse,route==P.HEAT)
	match route:
		P.RAM: total += rams(run)
		P.TIME:
			if pulse: total = pulse_window(run)
		P.ETCH: total += marks(run,pulse)
		P.FLAME: total += flames(run,pulse)
	return total

static func benchmark(run: Run, route: int) -> float:
	return output(run,route,true)
