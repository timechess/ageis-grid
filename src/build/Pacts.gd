extends RefCounted

# Faction indices are shared by loadouts, badge data and versioned saves.
const NAMES := ["赤线重工","破阵舰团","借时者","蚀刻学会","彗尾航社","折盾工坊",
	"精准","连珠","活甲","余烬","冷凝","长燃","幸运签","分红","回澜","荣誉席位","共研","独行"]
const FIRST := [3,3,3,3,3,3,2,2,2,2,2,2,2,2,2,2,2,1]
const SECOND := [6,6,6,6,6,6,3,3,3,3,3,3,0,0,3,0,0,0]
enum { HEAT, RAM, TIME, ETCH, FLAME, FOLD, AIM, VOLLEY, REPAIR, ASH, COOL, FUEL, LUCK, PAY, WAVE, SEAT, SHARE, SOLO }
signal layers_gained(faction: int, amount: int)
signal heat_resized(old_limit: float, new_limit: float)

enum Source { MAIN, SIDE, SHIELD, TRAIL, DOT, IMPACT }
var promoted := -1
var lock_layers := false
var extension_ticks := 0
var cone_rank := 0
var rush_mult := 1.0
var shard_rank := 0
var lens_rank := 0
const ETCH_LIMIT := 10
const BASE_INTERVAL := 30
var etch_interval := BASE_INTERVAL
var spark_cost := 0
var prism := 1.0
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
const HEAT_WINDOW := 5*60
const HEAT_RELEASE := 3*60
const HEAT_IDLE_DRAIN := HEAT_DRAIN*0.5
const BASE_HZ := 6.0
const PULSE_RATE_BONUS := 4.0/BASE_HZ
var duration := BASE_PULSE
var funds := 0
var free := 0
var pay_this_wave := 0

func _init() -> void:
	pieces.resize(18)
	layers.resize(18)

# Honor changes the requirement. It creates no phantom card, partner or badge.
func required(i: int, promotion := false) -> int:
	var threshold: int = SECOND[i] if promotion else FIRST[i]
	return threshold-int(i<6 and pieces[SEAT]>=FIRST[SEAT])

func active(i: int) -> bool:
	return pieces[i]==1 if i==SOLO else pieces[i]>=required(i)

func advanced(i: int) -> bool:
	return SECOND[i]>0 and active(i) and (promoted==i or pieces[i]>=required(i,true))

func q(i: int) -> float:
	return 2.0*layers[i]/(layers[i]+(190.0 if i<6 else 85.0))

# Normalise offensive conversion around 200 stacks. The last stretch is
# deliberately more valuable. Defensive scaling keeps its own softer curve.
func power_curve(i: int) -> float:
	var x := layers[i]/200.0
	return x*(0.8+0.2*x)

# A stored minor only changes a module when its pact is actually online.
func minor(i: int) -> int:
	return mini(60,layers[i]) if active(i) else 0

func spark_ratio() -> float:
	return 0.12+0.004*minor(COOL)

# Soft caps on stats which multiply another offensive or defensive stat.
func converted(i: int, knee: float, tail: float) -> float:
	var stack := float(layers[i])
	var beyond := maxf(0.0,stack-knee)
	return minf(stack,knee)+tail*beyond/(tail+beyond)

func snapshot() -> RefCounted:
	var result: RefCounted = get_script().new()
	result.pieces = pieces.duplicate()
	result.promoted = promoted
	result.lock_layers = lock_layers
	result.extension_ticks = extension_ticks
	result.cone_rank = cone_rank
	result.shard_rank = shard_rank
	result.lens_rank = lens_rank
	result.spark_cost = spark_cost
	result.prism = prism
	result.layers = layers.duplicate()
	result.rng.seed = rng.seed
	result.rng.state = rng.state
	result.compile_stats()
	return result

func compile_stats() -> void:
	for i in 18:
		pieces[i] = clampi(pieces[i],0,8)
		layers[i] = 0 if i in [SEAT,SOLO] else clampi(layers[i],0,999)
	rush_mult = 1.0
	if cone_rank and active(RAM): rush_mult += (0.18+0.01*minor(FUEL)) if cone_rank==2 else (0.12+0.007*minor(FUEL))
	etch_interval = BASE_INTERVAL
	if lens_rank and active(ETCH): etch_interval = roundi(60.0/(2+lens_rank+floori(minor(AIM)/30.0)))
	armor = 100*(1.08+0.015*converted(REPAIR,90,95)) if active(REPAIR) else 100.0
	armor_regen = 0.3+4.5*q(REPAIR) if advanced(REPAIR) else 0.0
	shield = 50*(1.08+0.016*converted(WAVE,90,90)) if active(WAVE) else 50.0
	shield_regen = 11+11*q(WAVE) if active(WAVE) else 10.0
	immune = 0.03+0.17*q(WAVE) if advanced(WAVE) else 0.0
	if advanced(RAM): shield += armor*0.25
	if active(FOLD): shield += 5+48*q(FOLD)
	attached = shield*prism*(0.055+0.445*power_curve(FOLD)) if active(FOLD) else 0.0
	var old_heat := heat
	heat = 100*(1.08+0.011*converted(COOL,100,100)) if active(COOL) else 100.0
	if old_heat!=heat: heat_resized.emit(old_heat,heat)
	no_heat = 0.05+0.31*q(COOL) if advanced(COOL) else 0.0
	fuel = 100*(1.08+0.009*converted(FUEL,100,120)) if active(FUEL) else 100.0
	cost = maxf(0.60,0.95-0.20*q(FUEL)) if advanced(FUEL) else 1.0
	base = 12.5 if active(SOLO) else 10.0
	bonus = 0.06+0.012*converted(AIM,90,80) if active(AIM) else 0.0
	crit = 0.04+0.32*q(AIM) if advanced(AIM) else 0.0
	rate = 1.06+0.009*converted(VOLLEY,90,80) if active(VOLLEY) else 1.0
	extra = mini(4,floori(layers[VOLLEY]/30.0)) if advanced(VOLLEY) else 0
	duration = (TIME_PULSE if active(TIME) else BASE_PULSE)+extension_ticks
	trail = base*(1.06+0.012*converted(ASH,90,70)) if active(ASH) else base
	durability = roundi(65+58*q(ASH)) if active(ASH) else 60
	var extension := trail_extension()
	life = roundi(132*(1+extension))
	# No double conversion. Ash extends lifetime instead of multiplying jet damage twice.
	if active(FLAME):
		trail *= (1.06+1.72*power_curve(FLAME))*(1.05 if advanced(FLAME) else 1.0)

func trail_extension() -> float:
	return 0.12+0.40*q(ASH) if advanced(ASH) else 0.0

func refresh_chance() -> float:
	return minf(0.65,0.1+0.004*layers[LUCK])

func gift_layers() -> int:
	return 1+mini(3,floori(layers[SHARE]/10.0))

func fire_rate(rapid: bool, hot: bool) -> float:
	# All rate bonuses use the same six shots per second baseline.
	var value := rate
	if rapid:
		value += PULSE_RATE_BONUS
		if active(TIME): value += time_rate_bonus()
	if hot and active(HEAT): value += 0.12+0.0013*converted(HEAT,280,160)
	return value

func time_rate_bonus() -> float:
	return 0.12+0.0014*converted(TIME,280,160)

func shot(rapid: bool, hot: bool) -> float:
	var value := 1+bonus
	# Temporary firing windows must pay off even without Volley in the pool.
	# Keep the two states additive. The early bonus tapers as stacks rise.
	if rapid and active(TIME): value += 0.32+1.82*power_curve(TIME)
	if hot and active(HEAT): value += 0.35+2.05*power_curve(HEAT)
	return base*value

const RAM_REPAIR := 0.03
const PRECISE_REPAIR := 0.05

func ram_base(value: float) -> float:
	if not active(RAM) or value<=0: return 0.0
	return (shield*0.4+value*0.6)*(0.68+2.05*power_curve(RAM))

# The shard pays once per direct contact, after momentum and chain bonuses.
func ram(value: float, strike_scale := 1.0) -> float:
	var raw := ram_base(value)
	if raw<=0: return 0.0
	var bonus := 0.0
	if shard_rank: bonus = (1.4+0.04*minor(FUEL)) if shard_rank==2 else (1.0+0.025*minor(FUEL))
	var floor_value := shield*(0.35 if shard_rank==2 else 0.25) if shard_rank else 0.0
	return raw*strike_scale+maxf(floor_value,bonus*layers[RAM])

func sparks(hot: bool) -> int:
	if not hot or not spark_cost or not active(HEAT): return 0
	return mini(6,1+floori(float(layers[HEAT])/spark_cost))

func roll(p: float) -> bool:
	return p>0 and rng.randf()<p

# Dock and training share economy events.
func refresh() -> void:
	free = maxi(0,free-1)
	if active(LUCK) and roll(refresh_chance()): free += 1

func grant(i: int, count: int, allow_inactive := false) -> void:
	if lock_layers or i in [SEAT,SOLO] or count<=0 or (not allow_inactive and not active(i)): return
	var before := layers[i]
	if i==PAY: count = mini(count,40-pay_this_wave)
	layers[i] = mini(999,before+count)
	var gained := layers[i]-before
	if gained<=0: return
	if i==PAY:
		pay_this_wave += gained
		if active(PAY): funds += 2*(floori(layers[i]/10.0)-floori(before/10.0))
	layers_gained.emit(i,gained)

func tick_damage() -> float:
	return base*(0.07+0.18*q(ETCH)+1.40*power_curve(ETCH))*(1.30 if advanced(ETCH) else 1.0)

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

	func apply(side := Vector2.RIGHT) -> void:
		if remaining==0:
			next = BASE_INTERVAL
			axis = side.normalized() if not side.is_zero_approx() else Vector2.RIGHT
		fresh = 6
		stacks = mini(ETCH_LIMIT,stacks+1)
		remaining = 600
	func contact(count: int, delayed := false) -> void:
		last_stacks = count
		vaulted = delayed
		pulse = 6

	func advance(p: RefCounted, current_shield: float) -> float:
		if fresh: fresh -= 1
		if pulse: pulse -= 1
		if remaining==0: return 0
		remaining -= 1
		# A broken lens slows the next ticks without deleting any marks.
		var interval: int = p.etch_interval if current_shield>=p.shield else BASE_INTERVAL
		next = mini(next,interval)-1
		var amount := 0.0
		if next==0:
			next = interval
			amount = stacks*p.tick_damage()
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

