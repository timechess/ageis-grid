extends "res://src/rules/ShipStats.gd"

const NAMES := ["赤线重工","破阵舰团","借时者","蚀刻学会","彗尾航社","折盾工坊",
	"精准","连珠","活甲","余烬","冷凝","长燃","幸运签","分红","回澜","荣誉席位","共研","独行"]
const FIRST := [3,3,3,3,3,3,2,2,2,2,2,2,2,2,2,1,2,1]
const SECOND := [6,6,6,6,6,6,3,3,3,3,3,3,0,0,3,0,0,0]
enum { HEAT, RAM, TIME, ETCH, FLAME, FOLD, AIM, VOLLEY, REPAIR, ASH, COOL, FUEL, LUCK, PAY, WAVE, SEAT, SHARE, SOLO }
const COMBAT := [HEAT,RAM,TIME,ETCH,FLAME,FOLD,AIM,VOLLEY,REPAIR,ASH,COOL,FUEL,WAVE]
const MINORS := [AIM,VOLLEY,REPAIR,ASH,COOL,FUEL,LUCK,PAY,WAVE,SHARE]
const CARGO := [LUCK,PAY,SHARE]
const LAYER_CAP := 999
const DIVIDEND_CAP := 40
const SHARE_STEP := 10
const SHARE_MAX := 4
const VOLLEY_STEP := 30
const VOLLEY_MAX := 4
const RAM_SHIELD := 0.25
const FOLD_RATIO := 0.10
const FOLD_COST := 1.0
const FOLD_FREE_BELOW := 0.50
const TIME_PER_HIT := 3
signal layers_gained(faction: int, amount: int)

var promoted := -1
var lock_layers := false
const ETCH_LIMIT := 10
const BASE_INTERVAL := 30
var pieces := PackedInt32Array()
var layers := PackedInt32Array()
var rng := RandomNumberGenerator.new()
const TIME_PULSE := 8*60
const TIME_DRAIN := 10.0
const TIME_MIN := 25.0
const TIME_LIMIT := 3*60
const HEAT_DRAIN := 5.0
const REDLINE_PEAK := 1.30
var funds := 0
var free := 0
var pay_this_wave := 0

func _init() -> void:
	pieces.resize(NAMES.size())
	layers.resize(NAMES.size())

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
	return ETCH_LIMIT

func mark_multiplier(_stacks: int) -> float:
	return 1.0

func compile_stats() -> void:
	for i in NAMES.size():
		pieces[i] = clampi(pieces[i],0,8)
		layers[i] = 0 if i in [SEAT,SOLO] else clampi(layers[i],0,LAYER_CAP)
	armor = ARMOR*(1.08+0.011*layers[REPAIR]) if active(REPAIR) else ARMOR
	armor_regen = 0.3+0.055*layers[REPAIR] if advanced(REPAIR) else 0.0
	shield = SHIELD*(1.08+0.012*layers[WAVE]) if active(WAVE) else SHIELD
	shield_regen = REGEN+1+0.12*layers[WAVE] if active(WAVE) else REGEN
	immune = minf(0.65,0.03+0.0019*layers[WAVE]) if advanced(WAVE) else 0.0
	if advanced(RAM): shield += armor*RAM_SHIELD
	if active(FOLD): shield += 5+0.225*layers[FOLD]
	# The shield already grows with Fold. A flat layer bonus keeps its
	# own contribution linear, even with auxiliary shield or armor bonuses.
	attached = shield*FOLD_RATIO+0.30*layers[FOLD] if active(FOLD) else 0.0
	var old_heat := heat
	heat = HEAT_CAPACITY*(1.08+0.008*layers[COOL]) if active(COOL) else HEAT_CAPACITY
	if old_heat!=heat: heat_resized.emit(old_heat,heat)
	no_heat = minf(0.85,0.05+0.0032*layers[COOL]) if advanced(COOL) else 0.0
	fuel = TANK*(1.08+0.007*layers[FUEL]) if active(FUEL) else TANK
	cost = maxf(0.60,0.95-0.002*layers[FUEL]) if advanced(FUEL) else 1.0
	base = CANNON*1.25 if active(SOLO) else CANNON
	bonus = 0.06+0.009*layers[AIM] if active(AIM) else 0.0
	crit = minf(1.0,0.04+0.0032*layers[AIM]) if advanced(AIM) else 0.0
	rate = 1.06+0.0065*layers[VOLLEY] if active(VOLLEY) else 1.0
	extra = mini(VOLLEY_MAX,layers[VOLLEY]/VOLLEY_STEP) if advanced(VOLLEY) else 0
	duration = TIME_PULSE if active(TIME) else BASE_PULSE
	trail = base*(1.06+0.009*layers[ASH]) if active(ASH) else base
	durability = roundi(65+0.65*layers[ASH]) if active(ASH) else TRAIL_HP
	var extension := trail_extension()
	life = roundi(TRAIL_TICKS*(1+extension))
	# No double conversion. Ash extends lifetime instead of multiplying jet damage twice.
	if active(FLAME):
		trail *= (1.06+1.72*major_scale(FLAME))*(1.05 if advanced(FLAME) else 1.0)

func trail_extension() -> float:
	return 0.12+0.004*layers[ASH] if advanced(ASH) else 0.0

func refresh_chance() -> float:
	return minf(0.65,0.1+0.004*layers[LUCK])

func gift_layers() -> int:
	return mini(SHARE_MAX,1+layers[SHARE]/SHARE_STEP)

static func heat_power(fraction: float,cap: float) -> float:
	if cap<=0.0: return 0.0
	return 1.0 if fraction+0.000001>=cap else maxf(0.0,fraction/cap)

func time_rate_bonus(pact := TIME) -> float:
	return 0.12+0.0013*layers[pact]

func _time_damage_bonus(pact: int) -> float:
	return 0.32+1.82*major_scale(pact)

func fire_rate(rapid: bool, power := 0.0) -> float:
	var value := super.fire_rate(rapid,power)
	if rapid and active(TIME): value += time_rate_bonus()
	# Peak fire matches an equal-stack Chronos burst, including its base +4 Hz.
	if power>0 and active(HEAT): value += power*(PULSE_RATE_BONUS+time_rate_bonus(HEAT))
	return value

func shot(rapid: bool, power := 0.0) -> float:
	var value := super.shot(rapid,power)
	if rapid and active(TIME): value += base*_time_damage_bonus(TIME)
	# Scale only the neutral cannon and the matching faction bonus. Other
	# sources (including an actual overdrive) continue to add independently.
	if power>0 and active(HEAT):
		value += base*power*((1+_time_damage_bonus(HEAT))*REDLINE_PEAK-1)
	return value

const RAM_REPAIR := 0.03
const PRECISE_REPAIR := 0.05

func ram_base(value: float) -> float:
	if not active(RAM) or value<=0: return 0.0
	return (shield*0.4+value*0.6)*(0.68+2.05*major_scale(RAM))

# The shard pays once per direct contact, after momentum and chain bonuses.
func roll(p: float) -> bool:
	return p>0 and rng.randf()<p

# Dock and training share economy events.
func refresh() -> void:
	free = maxi(0,free-1)
	if active(LUCK) and roll(refresh_chance()): free += 1

func space_for(i: int) -> int:
	if lock_layers or i in [SEAT,SOLO]: return 0
	var left := LAYER_CAP-layers[i]
	return mini(left,DIVIDEND_CAP-pay_this_wave) if i==PAY else left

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

# A simultaneous award sees the same Share tier for every recipient.
# The caller owns first-use history so rollback and forecasts stay independent.
func grant_batch(grants: Dictionary, shared: Dictionary, bans: Array) -> Dictionary:
	var actual := {}
	if lock_layers: return actual
	var gift := gift_layers() if active(SHARE) else 0
	for t: int in grants:
		if grants[t]<=0 or t<0 or t>=NAMES.size() or t in [SEAT,SOLO]: continue
		if t<6 and t in bans: continue
		var prior := layers[t]
		grant(t,grants[t]+(0 if shared.has(t) else gift),true)
		if layers[t]>prior:
			shared[t] = true
			actual[t] = layers[t]-prior
	if not actual.is_empty(): compile_stats()
	return actual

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
