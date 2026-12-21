extends RefCounted

# Faction indices are shared by loadouts, badge data and versioned saves.
const NAMES := ["赤线重工","破阵舰团","借时者","蚀刻学会","彗尾航社","折盾工坊",
	"精准","连珠","活甲","余烬","冷凝","长燃","幸运签","分红","回澜","荣誉席位","共研","独行"]
const FIRST := [3,3,3,3,3,3,2,2,2,2,2,2,2,2,2,1,2,1]
const SECOND := [6,6,6,6,6,6,3,3,3,3,3,3,0,0,3,0,0,0]
enum { HEAT, RAM, TIME, ETCH, FLAME, FOLD, AIM, VOLLEY, REPAIR, ASH, COOL, FUEL, LUCK, PAY, WAVE, SEAT, SHARE, SOLO }
signal layers_gained(faction: int, amount: int)
signal heat_resized(old_limit: float, new_limit: float)

enum Source { MAIN, SIDE, SHIELD, TRAIL, DOT, IMPACT }
var promoted := -1
var lock_layers := false
var bridge_rank := 0
var shard_rank := 0
var lens_rank := 0
const ETCH_LIMIT := 10
const BASE_INTERVAL := 30
var spark_cost := 0
var fuse_rank := 0
var ember_rank := 0
var pieces := PackedInt32Array()
var layers := PackedInt32Array()
var rng := RandomNumberGenerator.new()
var armor := 100.0
var shield := 50.0
var armor_regen := 0.0
var shield_regen := 10.0
var immune := 0.0
var heat := 100.0
var fuel := 100.0
var cost := 1.0
var no_heat := 0.0
var base := 10.0
var bonus := 0.0
var crit := 0.0
var rate := 1.0
var extra := 0
var attached := 0.0
var trail := 10.0
var durability := 60
var life := 132
const BASE_PULSE := 6*60
const TIME_PULSE := 8*60
const TIME_DRAIN := 10.0
const TIME_MIN := 25.0
const TIME_LIMIT := 3*60
const HEAT_DRAIN := 5.0
const BASE_HZ := 6.0
const PULSE_RATE_BONUS := 4.0/BASE_HZ
const REDLINE_PEAK := 1.30
var duration := BASE_PULSE
var funds := 0
var free := 0
var pay_this_wave := 0

func _init() -> void:
	pieces.resize(18)
	layers.resize(18)

# One fitted Honor adds one component to each major count. Its printed
# badges still count normally. Older records may have a narrower mask.
var honor_mask := 0x3f

func honors(i: int) -> bool:
	return i>=0 and i<6 and pieces[SEAT]>0 and (honor_mask & (1<<i))!=0

func count_for(i: int) -> int:
	if i==SEAT: return mini(1,pieces[i])
	return mini(8,pieces[i]+int(honors(i)))

func required(i: int, promotion := false) -> int:
	return SECOND[i] if promotion else FIRST[i]

func active(i: int) -> bool:
	return pieces[i]==1 if i==SOLO else count_for(i)>=required(i)

func advanced(i: int) -> bool:
	return SECOND[i]>0 and active(i) and (promoted==i or count_for(i)>=required(i,true))

# Use the same marginal gain at every stack. Only discrete mechanics,
# probabilities and resource costs have ceilings, never a shared soft cap.
func major_scale(i: int) -> float:
	return layers[i]*0.004

func active_layers(i: int) -> int:
	return layers[i] if active(i) else 0

func ram_resistance() -> float:
	return minf(0.85,0.30+0.0022*layers[RAM])

func spark_ratio() -> float:
	return 0.12+0.0025*active_layers(COOL)

func etch_limit() -> int:
	return ETCH_LIMIT+(2+2*lens_rank if lens_rank and active(ETCH) else 0)

func mark_multiplier(stacks: int) -> float:
	if not lens_rank or not active(ETCH): return 1.0
	return 1.0+(0.02 if lens_rank==2 else 0.015)*stacks

func snapshot() -> RefCounted:
	var result: RefCounted = get_script().new()
	result.honor_mask = honor_mask
	result.pieces = pieces.duplicate()
	result.promoted = promoted
	result.lock_layers = lock_layers
	result.bridge_rank = bridge_rank
	result.shard_rank = shard_rank
	result.lens_rank = lens_rank
	result.spark_cost = spark_cost
	result.fuse_rank = fuse_rank
	result.ember_rank = ember_rank
	result.layers = layers.duplicate()
	result.rng.seed = rng.seed
	result.rng.state = rng.state
	result.compile_stats()
	return result

func compile_stats() -> void:
	for i in 18:
		pieces[i] = clampi(pieces[i],0,8)
		layers[i] = 0 if i in [SEAT,SOLO] else clampi(layers[i],0,999)
	armor = 100*(1.08+0.011*layers[REPAIR]) if active(REPAIR) else 100.0
	armor_regen = 0.3+0.055*layers[REPAIR] if advanced(REPAIR) else 0.0
	shield = 50*(1.08+0.012*layers[WAVE]) if active(WAVE) else 50.0
	shield_regen = 11+0.12*layers[WAVE] if active(WAVE) else 10.0
	immune = minf(0.65,0.03+0.0019*layers[WAVE]) if advanced(WAVE) else 0.0
	if advanced(RAM): shield += armor*0.25
	if active(FOLD): shield += 5+0.225*layers[FOLD]
	# The shield already grows with Fold. A flat layer bonus keeps its
	# own contribution linear, even with auxiliary shield or armor bonuses.
	attached = shield*0.10+0.30*layers[FOLD] if active(FOLD) else 0.0
	var old_heat := heat
	heat = 100*(1.08+0.008*layers[COOL]) if active(COOL) else 100.0
	if old_heat!=heat: heat_resized.emit(old_heat,heat)
	no_heat = minf(0.85,0.05+0.0032*layers[COOL]) if advanced(COOL) else 0.0
	fuel = 100*(1.08+0.007*layers[FUEL]) if active(FUEL) else 100.0
	cost = maxf(0.60,0.95-0.002*layers[FUEL]) if advanced(FUEL) else 1.0
	base = 12.5 if active(SOLO) else 10.0
	bonus = 0.06+0.009*layers[AIM] if active(AIM) else 0.0
	crit = minf(1.0,0.04+0.0032*layers[AIM]) if advanced(AIM) else 0.0
	rate = 1.06+0.0065*layers[VOLLEY] if active(VOLLEY) else 1.0
	extra = mini(4,floori(layers[VOLLEY]/30.0)) if advanced(VOLLEY) else 0
	duration = TIME_PULSE if active(TIME) else BASE_PULSE
	trail = base*(1.06+0.009*layers[ASH]) if active(ASH) else base
	durability = roundi(65+0.65*layers[ASH]) if active(ASH) else 60
	var extension := trail_extension()
	life = roundi(132*(1+extension))
	# No double conversion. Ash extends lifetime instead of multiplying jet damage twice.
	if active(FLAME):
		trail *= (1.06+1.72*major_scale(FLAME))*(1.05 if advanced(FLAME) else 1.0)

func trail_extension() -> float:
	return 0.12+0.004*layers[ASH] if advanced(ASH) else 0.0

func refresh_chance() -> float:
	return minf(0.65,0.1+0.004*layers[LUCK])

func gift_layers() -> int:
	return 1+mini(3,floori(layers[SHARE]/10.0))

# Overload means the Redline bonuses have reached their ceiling. The
# heat meter itself always runs to 100%, regardless of the fuse.
static func heat_threshold(rank: int) -> float:
	return 0.30 if rank==2 else (0.50 if rank==1 else 0.75)

static func heat_power(fraction: float,cap: float) -> float:
	if cap<=0.0: return 0.0
	return 1.0 if fraction+0.000001>=cap else maxf(0.0,fraction/cap)

func redline(fraction: float) -> float:
	return heat_power(fraction,heat_threshold(fuse_rank)) if active(HEAT) else 0.0

func bridge_stacks() -> int:
	return active_layers(COOL)+active_layers(FUEL) if bridge_rank else 0

func bridge_power() -> float:
	return bridge_stacks()*(0.012 if bridge_rank==2 else 0.008)

func bridge_rate() -> float:
	return bridge_stacks()*(0.008 if bridge_rank==2 else 0.005)

func time_rate_bonus(pact := TIME) -> float:
	return 0.12+0.0013*layers[pact]

func _time_damage_bonus(pact: int) -> float:
	return 0.32+1.82*major_scale(pact)

func fire_rate(rapid: bool, power := 0.0) -> float:
	var value := rate
	if rapid:
		value += PULSE_RATE_BONUS+bridge_rate()
		if active(TIME): value += time_rate_bonus()
	# Peak fire matches an equal-stack Chronos burst, including its base +4 Hz.
	if power>0 and active(HEAT): value += power*(PULSE_RATE_BONUS+time_rate_bonus(HEAT))
	return value

func shot(rapid: bool, power := 0.0) -> float:
	var value := 1+bonus
	if rapid:
		value += bridge_power()
		if active(TIME): value += _time_damage_bonus(TIME)
	# Scale only the neutral cannon and the matching faction bonus. Other
	# sources (including an actual overdrive) continue to add independently.
	if power>0 and active(HEAT):
		value += power*((1+_time_damage_bonus(HEAT))*REDLINE_PEAK-1)
	return base*value

const RAM_REPAIR := 0.03
const PRECISE_REPAIR := 0.05

func ram_base(value: float) -> float:
	if not active(RAM) or value<=0: return 0.0
	return (shield*0.4+value*0.6)*(0.68+2.05*major_scale(RAM))

# The shard pays once per direct contact, after momentum and chain bonuses.
func ram(value: float, strike_scale := 1.0) -> float:
	var raw := ram_base(value)
	if raw<=0: return 0.0
	var extra_hit := 0.0
	if shard_rank:
		extra_hit = shield*(0.35 if shard_rank==2 else 0.25)+layers[RAM]*(1.4 if shard_rank==2 else 1.0)
	return raw*strike_scale+extra_hit

func sparks(hot: bool) -> int:
	if not hot or not spark_cost or not active(HEAT): return 0
	return mini(6,1+floori(float(layers[HEAT])/spark_cost))

func roll(p: float) -> bool:
	return p>0 and rng.randf()<p

# Dock and training share economy events.
func refresh() -> void:
	free = maxi(0,free-1)
	if active(LUCK) and roll(refresh_chance()): free += 1

func space_for(i: int) -> int:
	if lock_layers or i in [SEAT,SOLO]: return 0
	var left := 999-layers[i]
	return mini(left,40-pay_this_wave) if i==PAY else left

func grant(i: int, count: int, allow_inactive := false) -> void:
	if count<=0 or (not allow_inactive and not active(i)): return
	var before := layers[i]
	layers[i] += maxi(0,mini(count,space_for(i)))
	var gained := layers[i]-before
	if gained<=0: return
	if i==PAY:
		pay_this_wave += gained
		if active(PAY): funds += 2*(floori(layers[i]/10.0)-floori(before/10.0))
	layers_gained.emit(i,gained)

func tick_damage() -> float:
	return base*(0.07+0.005*layers[ETCH])*(1.30 if advanced(ETCH) else 1.0)

class Etching:
	var stacks := 0
	var remaining := 0
	var next := 0
	# A mark belongs to this shell, never to a global target or a parent ship.
	var axis := Vector2.RIGHT
	var fresh := 0
	var pulse := 0
	var last_stacks := 0
	var vaulted := false

	func apply(side := Vector2.RIGHT, limit := ETCH_LIMIT) -> void:
		if remaining==0:
			next = BASE_INTERVAL
			axis = side.normalized() if not side.is_zero_approx() else Vector2.RIGHT
		fresh = 6
		stacks = mini(limit,stacks+1)
		remaining = 600
	func contact(count: int, delayed := false) -> void:
		last_stacks = count
		vaulted = delayed
		pulse = 6

	func advance(p: RefCounted) -> float:
		if fresh: fresh -= 1
		if pulse: pulse -= 1
		if remaining==0: return 0
		remaining -= 1
		next -= 1
		var amount := 0.0
		if next==0:
			next = BASE_INTERVAL
			amount = stacks*p.tick_damage()*p.mark_multiplier(stacks)
		if remaining==0: stacks = 0
		return amount

class Meter:
	var total := 0.0
	var elapsed := 0
	var window := 0.0
	var samples := PackedFloat64Array()
	var sources := PackedFloat64Array()
	var events := 0
	func _init() -> void:
		samples.resize(180)
		sources.resize(6)
	func step() -> void:
		if events==0: return
		elapsed += 1
		window -= samples[elapsed%180]
		samples[elapsed%180] = 0
	func record(amount: float, source: int) -> void:
		if amount<=0: return
		if events==0: elapsed = 1
		events += 1
		total += amount
		window += amount
		samples[elapsed%180] += amount
		sources[source] += amount
	func average() -> float:
		return total*60/maxi(1,elapsed)
	func recent() -> float:
		return maxf(0,window)*60/mini(180,maxi(1,elapsed))

