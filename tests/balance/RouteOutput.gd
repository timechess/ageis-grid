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
	var capacity := floori(p.heat/Ship.SHOT_HEAT)
	var cap := P.heat_threshold(p.fuse_rank)*p.heat/Ship.SHOT_HEAT
	var warmup := mini(capacity,ceili(cap)) if red else capacity
	# Shot power is linear. Average the actual pre-shot heat samples,
	# then estimate phase length from the mean cadence.
	var power := (warmup-1)*0.5/cap if red else 0.0
	var cold_hz := P.BASE_HZ*p.fire_rate(false,power)
	var hot_hz := Budget.rate(p,false,red)
	var ramp := warmup/(1.0-p.no_heat)/cold_hz
	var hot := (capacity-warmup)/(1.0-p.no_heat)/hot_hz
	var down := FX.lock_duration(r)/60.0
	var peak := 1.0
	var condensed := 0.0
	var sustain := 0.0
	if p.advanced(P.HEAT):
		var budget := p.armor-1.0+(0.0 if p.active(P.FOLD) else p.shield)
		sustain = minf(maxf(0,HORIZON-ramp-hot),maxf(0,budget)/P.HEAT_DRAIN)
		hot += sustain
		down = minf(down,maxf(0,HORIZON-ramp-hot))
	elif not red and r.has(101):
		# Deliberately stop at 75%, resume at 45%. A locked cooldown
		# cannot charge this beam and full-heat effects no longer proc.
		ramp = (p.heat*0.30/Ship.SHOT_HEAT)/(1.0-p.no_heat)/cold_hz
		down = Ship.COOL_WAIT/60.0+p.heat*0.30/Ship.COOL_RATE
		peak = 0.0
		condensed = 1.0
	var cycle := ramp+hot+down
	var hot_fraction := hot/(ramp+hot)
	var off_hz := (ramp*cold_hz+hot*hot_hz)/cycle
	var gain := off_hz*(3 if p.active(P.TIME) else Duel.HIT_CHARGE)+Duel.DRIFT_CHARGE/TURN
	if r.has(23): gain += level(r,23,6,9)/cd(23)
	if p.active(P.RAM): gain += 5.0*Style.CHAIN_LIMIT/chain_time(r)
	var charge := 100.0
	if r.has(103) and r.wave not in Run.Voyage.BOSS:
		# One batch-start bonus per reference interval. Additional batches
		# and all sources of energy during a pulse are excluded.
		charge -= level(r,103,28,40)
	var pulse := p.duration/60.0
	if p.advanced(P.TIME):
		var available := p.shield+p.armor-1.0
		available -= sustain*P.HEAT_DRAIN
		pulse += clampf(available/P.TIME_DRAIN,0.0,P.TIME_LIMIT/60.0)
	var period := charge/gain+pulse
	var duty := pulse/period
	return {"power":power,"hot":hot_fraction,"on":duty,"firing":(1.0-duty)*(ramp+hot)/cycle,
		"pulse":pulse,"period":period,"peak":(1.0-duty)*peak/cycle,"vent":(1-duty)*condensed/cycle}

# One target receives each packet once. Secondary-target effects belong
# exclusively to the lane column. The direct bonus does not crit or relay.
static func guns(r: Run, state: Dictionary) -> Array:
	var p := r.p
	var direct := 0.0
	var other := 0.0
	var hits := 0.0
	for rapid: bool in [false,true]:
		for hot: bool in [false,true]:
			var share: float = (state.on if rapid else state.firing)*(state.hot if hot else 1.0-state.hot)
			if share<=0: continue
			var power: float = 1.0 if hot else state.power
			var hz := P.BASE_HZ*p.fire_rate(rapid,power)
			var shot := p.shot(rapid,power)
			var mult := 1.0+p.crit+0.4*p.extra+p.sparks(hot)*p.spark_ratio()
			if r.has(85):
				var duty := 3.5/6.0
				other += share*hz*shot*duty*(level(r,85,1.0,1.5)+p.active_layers(P.AIM)*level(r,85,0.015,0.02))
			if r.alone(41,1): mult += 0.4*(1+r.quality(41))
			if hot and r.has(96): mult += FX.magnitude(r,96)*0.01*minf(1.0,1.0/(hz*0.65))
			if hot and r.has(107): mult += level(r,107,0.45,0.675)
			if r.has(126): direct += share*hz*p.base*FX.lance_ratio(r)/5.0
			if rapid and r.has(99): mult += FX.magnitude(r,99)*0.05/hz
			if r.has(74): mult += level(r,74,0.35,0.5)*24.0/(5.6*hz)
			var shield := p.attached
			if r.has(51) and p.active(P.FOLD): shield *= 1+FX.Guns.well_bonus(r)
			direct += share*hz*(shot*mult+shield)
			if r.has(100): direct += share*minf(hz,1/cd(100))*shot*FX.magnitude(r,100)/100
			if r.has(89): other += share*minf(hz,1/cd(89))*(p.base+p.attached)*FX.magnitude(r,89)/100
			hits += hz*share
	if r.has(52):
		direct += FX.discharge_damage(r)*FX.discharge_count(r,roundi(state.pulse*60.0))/state.period
	if r.has(101): direct += p.shot(false,1.0)*level(r,101,0.8,1.2)*minf(12*state.vent,4.0)
	if r.has(104): other += 2*p.base*level(r,104,2.0,2.8)*minf(1/cd(104),hits/10.0)
	return [direct,other,hits]

static func dots(r: Run, hz: float, wake_hits: float) -> float:
	var p := r.p
	if not p.active(P.ETCH): return FX.Etch.quake_value(r,0)*6/cd(90) if r.has(90) else 0.0
	var stacks := float(p.etch_limit())
	var stamps := 0.0
	if r.has(116): stamps += stacks*level(r,116,4,6)*minf(hz,1/cd(116))
	var quake := FX.Etch.quake_value(r,roundi(stacks))*6/cd(90) if r.has(90) else 0.0
	if r.has(71): stamps += 2*r.quality(71)*stacks*minf(wake_hits,1/cd(71))
	return p.tick_damage()*(stacks*60.0/P.BASE_INTERVAL+stamps)+quake

static func rams(r: Run) -> float:
	var p := r.p
	if not p.active(P.RAM): return 0.0
	var duration := chain_time(r)
	var total := 0.0
	for step in Style.CHAIN_LIMIT:
		var scale := minf(Style.MAX_IMPACT,1.2*1.2*(1+step*0.2))
		total += p.ram(p.shield,scale)
	if r.has(91): total += p.shield*FX.magnitude(r,91)/100.0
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
	if r.has(108): extra += p.shield*level(r,108,2.1,3.0)/maxf(cd(108),chain_time(r))
	if r.has(98): extra += p.shield*level(r,98,2.25,3.5)/cd(98)
	var amp := 1.0
	if r.has(88): amp += FX.magnitude(r,88)/100*minf(8.0,state.pulse+4.0)/state.period
	amp *= p.mark_multiplier(p.etch_limit())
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
