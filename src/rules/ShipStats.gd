extends RefCounted

# A bare ship can be evaluated without a loadout, a mode or a scene.
const ARMOR := 100.0
const SHIELD := 50.0
const REGEN := 10.0
const HEAT_CAPACITY := 100.0
const TANK := 100.0
const CANNON := 10.0
const TRAIL_TICKS := 132
const TRAIL_HP := 60
const SIDE_RATIO := 0.4
const BASE_PULSE := 6*60
const BASE_HZ := 6.0
const PULSE_RATE_BONUS := 4.0/BASE_HZ
enum Source { MAIN, SIDE, SHIELD, TRAIL, DOT, IMPACT }
signal heat_resized(old_limit: float, new_limit: float)

var armor := ARMOR
var shield := SHIELD
var armor_regen := 0.0
var shield_regen := REGEN
var immune := 0.0
var heat := HEAT_CAPACITY
var fuel := TANK
var cost := 1.0
var no_heat := 0.0
var base := CANNON
var bonus := 0.0
var crit := 0.0
var rate := 1.0
var extra := 0
var attached := 0.0
var trail := CANNON
var durability := TRAIL_HP
var life := TRAIL_TICKS
var duration := BASE_PULSE

func fire_rate(rapid: bool, _power := 0.0) -> float:
	return rate + (PULSE_RATE_BONUS if rapid else 0.0)

func shot(_rapid: bool, _power := 0.0) -> float:
	return base*(1.0+bonus)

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
