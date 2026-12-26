extends "res://src/rules/DefenseClock.gd"

# All balance decisions that can affect another lane are made once by the room.
# Each port still owns its own stock, rolls and loadout.
const Voyage := preload("res://src/campaign/Voyage.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const Stock := preload("res://src/campaign/ShopStock.gd")
const DATA := Stock.DATA
const Beacon := preload("Beacon.gd")
const PROTOCOL := Beacon.PROTOCOL
const AUTO_PROTOCOL := Beacon.AUTO_PROTOCOL
const CAPACITY := Beacon.CAPACITY
const RESCUE := 30
const Relay := preload("res://src/enemies/RelayWing.gd")
const LIMIT := Relay.LIMIT
const PORT_MS := 90000
const PORT_WARN_MS := 10000
const PORT_LOCK_MS := 1000
const RELAY_MS := 120000
const APPROACH_MS := 4200
const FORMATION_TICKS := 72
const TURN_MS := {"module":10000,"bounty":20000}
const WAVE := [4,8,14,15]
const TIER := {4:3,8:5,14:6}
const SCALE := [0.0,1.0,1.5,2.0,2.5]
const CORE := Voyage.BOSS
const GROUPS := [[],[1,2],[2,2],[2,3],[2],[3,3],[3,3],[3,4],[2],[4,4],[4,4],[4,4],[4,5],[5,5],[3],[4]]
const HULL := [0.0,1.0,1.12,1.29,1.72,2.51,2.7248,3.0456,3.6512,4.2804,5.952,8.432,12.6464,18.15,29.3624,42.616]
const HIT := Voyage.HIT_CURVE
const ELITE := [0.0,0.0,0.0,0.035,0.05,0.07,0.09,0.11,0.13,0.16,0.18,0.21,0.24,0.27,0.32,0.36]

static func shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var deck := items.duplicate()
	for j in range(deck.size()-1,0,-1):
		var k := rng.randi_range(0,j)
		var item: Variant = deck[j]
		deck[j] = deck[k]
		deck[k] = item
	return deck

static func boss_hp(key: String, wave: int, count: int, level := Voyage.HARD) -> int:
	return roundi(Stats.ROWS[key][Stats.HP]*Voyage.HULL_CURVE[wave]*SCALE[count]*Voyage.wave_strength(level,wave))

static func ordinary_hp(key: String, wave: int, level := Voyage.HARD) -> int:
	return roundi(Stats.ROWS[key][Stats.HP]*(HULL[wave]*Voyage.wave_strength(level,wave)))

static func formation(wave: int, count: int, rng: RandomNumberGenerator) -> String:
	var normals := "SCV" if wave==1 else ("SCBTLV" if wave==2 else Stats.NORMAL)
	var elites := Stats.ELITE
	var allowed := 1 if wave<8 else 2
	var result := ""
	for i in count:
		var rare: bool = allowed>0 and rng.randf()<ELITE[wave]
		var pool := elites if rare else normals
		var k := pool[rng.randi_range(0,pool.length()-1)]
		result += k
		if rare:
			allowed -= 1
			elites = elites.replace(k,"")
		else: normals = normals.replace(k,"")
	return result

static func route(wave: int, boss: String, bounty: String, rng: RandomNumberGenerator) -> Array:
	var result := []
	for count: int in GROUPS[wave]:
		var row := formation(wave,count,rng)
		for attempt in 6:
			if not result.has(row): break
			row = formation(wave,count,rng)
		result.append(row)
	if boss!="": result.append(boss)
	elif bounty!="": result[-1] += bounty
	return result

static func modules(rank: int, bans: Array) -> Array:
	var choices := []
	for n: int in DATA:
		if DATA[n].tier!=rank or DATA[n].get("instant",false) or DATA[n].get("stored",false): continue
		if Stock.blocked_by(n,bans).is_empty(): choices.append(n)
	return choices

static func restrictions(rng: RandomNumberGenerator) -> Array:
	# Public rewards must be usable by everyone, including a pilot with an empty hold.
	for attempt in 32:
		var bans := shuffled(range(6),rng).slice(0,Stock.MAJOR_BANS)+shuffled(Stock.DRAWABLE_MINORS,rng).slice(0,Stock.MINOR_BANS)
		var enough := true
		for tier: int in TIER.values():
			if modules(tier,bans).size()<6: enough = false
		if enough: return bans
	# Keep the 3+4 bans even if every draw was short of usable rewards.
	return [0,2,3,9,10,13,14]

static func bounties(rng: RandomNumberGenerator) -> Array:
	var values := [1,2,3]
	for i in 3: values.append(rng.randi_range(1,3))
	# Support-only hulls can prolong a contract. Draw without replacement,
	# including pairs in reversed order, while allowing up to four of a tier.
	var decks := {1:[],2:[],3:[]}
	for key: String in Stats.NORMAL.replace("H",""): decks[1].append(key)
	var elites := Stats.ELITE.replace("r","")
	for i in elites.length():
		decks[2].append(elites[i])
		for j in range(i+1,elites.length()): decks[3].append(elites[i]+elites[j])
	var result := []
	for amount: int in shuffled(values,rng):
		var deck: Array = decks[amount]
		var keys: String = deck.pop_at(rng.randi_range(0,deck.size()-1))
		result.append({"ships":keys,"amount":amount,"taken":0})
	return result
