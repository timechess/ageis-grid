extends RefCounted

const DATA := preload("res://src/build/Modules.gd").DATA
const TRANSFER := 121
const P := preload("res://src/build/Pacts.gd")
const MAJOR_BANS := 3
const MINOR_BANS := 4
# Honor and Solo are never drawn. Both still follow the printed-major rule.
const DRAWABLE_MINORS := P.MINORS
const STOCK := [0,8,10,14,14,12,10]
# Printed majors are rarer in the upper tiers. No pity counters or
# inventory-dependent draw weights. The same finite supply funds rewards.
const MAJOR_STOCK := [0,8,8,5,5,4,3]

static func valid_bans(ids: Array) -> bool:
	if ids.size()!=MAJOR_BANS+MINOR_BANS: return false
	var majors := 0
	var seen := {}
	for t: Variant in ids:
		if not t is int or seen.has(t): return false
		seen[t] = true
		if t>=0 and t<6: majors += 1
		elif t not in DRAWABLE_MINORS: return false
	return majors==MAJOR_BANS

static func supply(n: int) -> int:
	if n not in DATA: return 0
	var d: Dictionary = DATA[n]
	return int(MAJOR_STOCK[d.tier] if d.tags.size() and d.tags[0]<6 else STOCK[d.tier])

# Bans control supply only. A minor never disappears from a surviving card.
# Each printed card has at most one major. All-minor cards need one open tag.
static func blocked_by(n: int, restrictions: Array) -> Array:
	if n==TRANSFER: return []
	var printed_tags: Array = DATA[n].tags
	if printed_tags[0]<6:
		return [printed_tags[0]] if printed_tags[0] in restrictions else []
	for t: int in printed_tags:
		if t not in restrictions: return []
	return printed_tags

# Draw by remaining physical copies, without repeating a model.
# This consumes the caller's temporary candidate list. Reservation happens
# only when the shop installs a card or a reward is claimed.
static func draw(candidates: Array, pool: Dictionary, rng: RandomNumberGenerator, count: int) -> Array:
	var result := []
	while candidates.size() and result.size()<count:
		var total := 0
		for n: int in candidates: total += pool[n]
		var roll := rng.randi_range(1,total)
		for n: int in candidates:
			roll -= pool[n]
			if roll<=0:
				result.append(n)
				candidates.erase(n)
				break
	return result
