extends RefCounted
# Expected raw damage before target resistance, per owned build. This file
# contains only arithmetic; it never creates a flight scene or grants a stack.
const Budget := preload("DamageBudget.gd")
const Run := Budget.Run
const P := Run.P
const FX := Budget.FX
const Ship := Budget.Flight
const Trail := Budget.Trail
const Style := Budget.Style
const Duel := preload("res://src/combat/Duel.gd")
const TURN := 1.5
const HORIZON := 24.0

static func cd(n: int) -> float:
	return Run.DATA[n].cd/60.0

static func level(r: Run,n: int,normal: float,elite: float) -> float:
	return elite if r.quality(n)==2 else normal

static func chain_time(r: Run) -> float:
	var fuel := Ship.IGNITION*r.p.cost*Style.CHAIN_LIMIT-12-4*(Style.CHAIN_LIMIT-1)
	if r.has(114): fuel -= level(r,114,10,16)
	return maxf(Style.CHAIN_GAP/60.0+0.8,1.3+maxf(0.0,fuel)/15.0)

static func drive(r: Run) -> Dictionary:
	var p := r.p
	var red := p.active(P.HEAT)
	var cold_hz := Budget.rate(p,false,false)
	var hot_hz := Budget.rate(p,false,red)
	var ramp := (15.0 if red else floorf(p.heat/4.0))/(1.0-p.no_heat)/cold_hz
	var hot := ceili(p.heat*0.25/4.0)/(1.0-p.no_heat)/hot_hz if red else 0.0
	var down := Ship.LOCK_STEPS/60.0
	var peak := 1.0
	var condensed := 0.0
	if red:
		# Once the six-piece window opens, the ship may remain hot only
		# for the paid duration, including the opening ramp in the budget.
		var budget := p.armor-1.0+(0.0 if p.active(P.FOLD) else p.shield)
		if p.advanced(P.HEAT):
			var sustain := minf(maxf(0,HORIZON-ramp-hot),budget/P.HEAT_DRAIN)
			hot += sustain
			down = minf(down,maxf(0,HORIZON-ramp-hot))
		else:
			hot += minf(P.HEAT_WINDOW/60.0,budget/P.HEAT_DRAIN)
	elif r.has(101):
		# Deliberately stop at 75%, resume at 45%. A locked cooldown
		# cannot charge this beam and full-heat effects no longer proc.
		ramp = (p.heat*0.30/4.0)/(1.0-p.no_heat)/cold_hz
		down = Ship.COOL_WAIT/60.0+p.heat*0.30/Ship.COOL_RATE
		peak = 0.0
		condensed = 1.0
	elif r.has(92):
		ramp += p.heat*FX.magnitude(r,92)/400.0/(1.0-p.no_heat)/cold_hz
	var cycle := ramp+hot+down
	var hot_fraction := hot/(ramp+hot)
	var off_hz := (ramp*cold_hz+hot*hot_hz)/cycle
	var gain := off_hz*(3 if p.active(P.TIME) else Duel.HIT_CHARGE)+Duel.DRIFT_CHARGE/TURN
	if r.has(23): gain += level(r,23,4,6)*(2 if r.full(1) else 1)/cd(23)
	if p.active(P.RAM): gain += 5.0*Style.CHAIN_LIMIT/chain_time(r)
	var charge := 100.0
	if r.has(103) and r.wave not in Run.Voyage.BOSS:
		# One batch-start bonus per reference interval. Additional batches
		# and all sources of energy during a pulse are excluded.
		charge -= level(r,103,28,40)
	var pulse := p.duration/60.0-(2 if r.where(88,0) else 0)
	if p.advanced(P.TIME):
		var available := p.shield+p.armor-1.0
		if red: available -= minf(HORIZON,hot)*P.HEAT_DRAIN
		pulse += clampf(available/P.TIME_DRAIN,0.0,P.TIME_LIMIT/60.0)
	var period := charge/gain+pulse
	var duty := pulse/period
	return {"hot":hot_fraction,"on":duty,"firing":(1.0-duty)*(ramp+hot)/cycle,
		"pulse":pulse,"period":period,"peak":(1.0-duty)*peak/cycle,"vent":(1-duty)*condensed/cycle}

# One target receives each packet once. Secondary-target effects belong
# exclusively to the lane column. The direct bonus does not crit or relay.
static func guns(r: Run, state: Dictionary) -> Array:
	var p := r.p
	var direct := 0.0
	var other := 0.0
	var hits := 0.0
	# With no incoming fire an advanced Fold holds just under half a shield.
	# A paid furnace can still drain that reserve. Keep the old fallback
	# for an unpromoted hull without an external shield source.
	var live_well := not p.active(P.HEAT) and (p.advanced(P.FOLD) or r.has(100) or r.has(81) or r.has(106))
	for rapid: bool in [false,true]:
		for hot: bool in [false,true]:
			var share: float = (state.on if rapid else state.firing)*(state.hot if hot else 1.0-state.hot)
			if share<=0: continue
			var hz := Budget.rate(p,rapid,hot)
			var shot := p.shot(rapid,hot)
			var mult := 1.0+p.crit+0.4*p.extra+p.sparks(hot)*p.spark_ratio()
			if r.has(85):
				var duty := 3.5/6.0
				mult += FX.magnitude(r,85)*0.01*duty
				other += share*hz*shot*duty*(level(r,85,0.7,1.05)+p.minor(P.AIM)*level(r,85,0.015,0.02))
			if r.alone(41,1): mult += 0.4*(1+r.quality(41))
			if hot and r.has(96): mult += FX.magnitude(r,96)*0.01*minf(1.0,1.0/(hz*0.65))
			if rapid and r.where(88,0): mult += level(r,88,0.8,1.1)*4.0/state.pulse
			if rapid and r.has(99): mult += FX.magnitude(r,99)*0.05/hz
			if r.has(74): mult += level(r,74,0.35,0.5)*24.0/(5.6*hz)
			var shield := p.attached
			if r.has(51) and p.active(P.FOLD) and (live_well or rapid): shield *= 1+FX.Guns.well_bonus(r)*4.0/7.0
			direct += share*hz*(shot*mult+shield)
			if r.has(100): direct += share*minf(hz,1/cd(100))*shot*FX.magnitude(r,100)/100
			if r.has(89): other += share*minf(hz,1/cd(89))*(p.base+p.attached)*FX.magnitude(r,89)/100
			hits += hz*share
	if r.has(52):
		direct += p.shot(true,false)*4*FX.discharge_count(r,roundi(state.pulse*60.0))/state.period
	if r.has(107): direct += p.shot(false,true)*level(r,107,1.30,1.95)*minf(9*state.peak,2.5)
	if r.has(101): direct += p.shot(false,true)*level(r,101,0.8,1.2)*minf(12*state.vent,4.0)
	if not p.active(P.HEAT) and r.has(96):
		direct += p.shot(false,false)*level(r,96,1,1.5)*minf(4*state.peak,1/0.75)
	if r.has(104):
		var mark := 10*p.tick_damage() if p.active(P.ETCH) else 0.0
		other += 2*(p.base*level(r,104,2.0,2.8)+2*mark)*minf(1/cd(104),hits/10.0)
	return [direct,other,hits]

static func dots(r: Run, hz: float, wake_hits: float) -> float:
	var p := r.p
	if not p.active(P.ETCH): return FX.Etch.quake_value(r,0)*6/cd(90) if r.has(90) else 0.0
	var stacks := float(P.ETCH_LIMIT)
	var stamps := 0.0
	if r.has(116):
		var interval := maxf(cd(116),6.0/hz)
		stacks -= 21.0/(hz*interval)
		stamps += 6*level(r,116,8,12)/interval
	var quake := FX.Etch.quake_value(r,roundi(stacks))*6/cd(90) if r.has(90) else 0.0
	if r.has(71): stamps += 2*r.quality(71)*stacks*minf(wake_hits,1/cd(71))
	var full := not p.active(P.HEAT) and not p.active(P.FOLD) and not p.advanced(P.TIME)
	var interval := p.etch_interval if full else P.BASE_INTERVAL
	return p.tick_damage()*(stacks*60.0/interval+stamps)+quake

static func rams(r: Run) -> float:
	var p := r.p
	if not p.active(P.RAM): return 0.0
	var duration := chain_time(r)
	var total := 0.0
	for step in Style.CHAIN_LIMIT:
		var scale := minf(Style.MAX_IMPACT,p.rush_mult*1.2*1.2*(1+step*0.2))
		total += p.ram(p.shield,scale)
	if r.has(91): total += maxf(p.shield,p.ram_base(p.shield))*FX.magnitude(r,91)/100.0
	if r.has(75): total += maxf(3*p.base,p.ram_base(p.shield))*level(r,75,1.0,1.45)*4.0*duration/maxf(duration,cd(75))
	return total/duration

static func evaluate(r: Run) -> Array:
	var p := r.p
	var state := drive(r)
	var main := guns(r,state)
	var hz: float = main[2]
	var jet := p.active(P.FLAME)
	var ticks := 60.0/Trail.Rules.HIT_INTERVAL
	# One trail segment, no double-counting overlapping clouds. A normal
	# drift contacts the target once, a perfect jet keeps contact to its cap.
	var wake_hits := ticks if jet else 1.0/TURN
	var stream := p.trail*wake_hits*(Trail.PERFECT_POWER+Trail.Rules.NOVA/4.0 if jet else 1.0)
	if r.has(35): stream += p.trail*FX.magnitude(r,35)*0.01*Budget.comet_rate(hz)
	if r.has(87): stream += p.trail*FX.magnitude(r,87)/cd(87)
	if r.has(93): stream += p.trail*FX.magnitude(r,93)/100.0/TURN
	if r.has(97):
		stream += FX.Exhaust.nova_damage(r)*wake_hits/ceili(cd(97)*wake_hits)
	var dot := dots(r,hz,wake_hits)
	var contacts := rams(r)
	var solo: float = main[0]+stream+dot+contacts
	var extra: float = main[1]
	if r.has(108): extra += maxf(p.shield,p.ram_base(p.shield))*level(r,108,2.1,3.0)/maxf(cd(108),chain_time(r))
	if r.has(98): extra += p.shield*level(r,98,3.5,5.5)/cd(98)
	var amp := 1.0
	if r.has(88) and not r.where(88,0): amp += FX.magnitude(r,88)/100*minf(8.0,state.pulse+4.0)/state.period
	return [solo*amp,(solo+extra)*amp,main[0]*amp,stream*amp,dot*amp,contacts*amp]

# Sensitivity only. Keep the active pieces, promotions, modules and
# major-layer counts. Never feed this snapshot into the next shop.
static func no_minor(r: Run) -> float:
	var live := r.p
	r.p = live.snapshot()
	for t in range(6,18): r.p.layers[t] = 0
	r.p.compile_stats()
	var dps: float = evaluate(r)[0]
	r.p = live
	return dps
