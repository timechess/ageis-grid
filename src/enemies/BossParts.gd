extends RefCounted

# A dragon slot is permanent. Other sockets belong to one cast of one
# shell. Two pilots may bait different moves on the same cast, so the
# sockets of e.g. pearls and decoys must never overlap.
const Stats := preload("EnemyStats.gd")
const SOCKETS := {
	"D":["scale","scale","scale","scale","scale","scale","scale","scale","scale","scale"],
	"A":["vise","vise"],"Y":["twin"],"R":["peg","peg","peg","peg"],
	"O":["bell","bell","pendulum"],"J":["pearl","pearl","pearl","pearl","shade","shade","shade"]}
const STRIDE := 16
const HISTORY := 128
const RECOIL := {"scale":0.031,"pearl":0.032,"shade":0.065,"pendulum":0.032,"bell":0.025}

static func socket(boss: String, part: String, cast: int, ordinal: int) -> int:
	return cast*STRIDE+SOCKETS[boss].find(part)+ordinal

static func kind(boss: String, slot: int) -> String:
	if not SOCKETS.has(boss) or slot<0 or slot>=STRIDE*512: return ""
	if (boss=="D")!=(slot<STRIDE): return ""
	var row: Array = SOCKETS[boss]
	return row[slot%STRIDE] if slot%STRIDE<row.size() else ""

static func capacity(basis: int, part: String, slot: int) -> int:
	var share: float = Stats.LIGHT_SHARE.scale if part=="scale" and slot>=8 else Stats.PART_SHARE[part]
	return maxi(12,roundi(basis*share))

# Inputs are [effective damage, strongest-hit transfer, secondary effect].
# Snapshots are [remaining HP, pilot who broke it, secondary effect].
static func valid_hits(boss: String, hits: Dictionary) -> bool:
	if hits.size()>10: return false
	for slot: Variant in hits:
		if not slot is int: return false
		var part := kind(boss,slot)
		var row: Variant = hits[slot]
		if part=="" or not row is Array or row.size()!=3: return false
		if not row[0] is int or row[0]<=0 or row[0]>1000000 or not row[2] is bool: return false
		if not row[1] is int or row[1]<0 or row[1]>row[0] or (part!="scale" and row[1]!=0): return false
	return true

static func readable(core: Dictionary, basis: int) -> bool:
	if not core.get("parts") is Dictionary or core.parts.size()>HISTORY: return false
	for slot: Variant in core.parts:
		if not slot is int: return false
		var part := kind(core.key,slot)
		var row: Variant = core.parts[slot]
		if part=="" or not row is Array or row.size()!=3: return false
		if not row[0] is int or row[0]<0 or row[0]>capacity(basis,part,slot): return false
		if not row[1] is int or not row[2] is bool: return false
		if row[0]>0:
			if row[1]!=0 or row[2]: return false
		elif part=="scale":
			var mate: Variant = core.parts.get(slot^1)
			if not mate is Array or mate.size()!=3 or mate[0]!=0 or (mate[1]==0)==(row[1]==0): return false
		elif not row[1]: return false
		if row[1] and not core.damage.has(row[1]): return false
	return true

# Only the captain prices a break. Closing both sockets here prevents two
# pilots severing opposite halves of the same pair for two recoil awards.
static func commit(core: Dictionary, basis: int, id: int, hits: Dictionary) -> int:
	var parts: Dictionary = core.parts
	var feedback := 0
	for slot: int in hits:
		var part := kind(core.key,slot)
		var row: Array = hits[slot]
		var hp: int = parts[slot][0] if parts.has(slot) else capacity(basis,part,slot)
		if hp<=0: continue
		var used := mini(hp,row[0])
		feedback += roundi(row[1]*float(used)/row[0])
		if hp>used:
			parts[slot] = [hp-used,0,false]
			continue
		parts[slot] = [0,id,row[2]]
		if part=="scale": parts[slot^1] = [0,0,false]
		if RECOIL.has(part): feedback += ceili(basis*RECOIL[part])
	# Old temporary casts can no longer be on screen. Keep reliable room
	# snapshots small even in a very long final battle.
	while parts.size()>HISTORY: parts.erase(parts.keys().min())
	return feedback
