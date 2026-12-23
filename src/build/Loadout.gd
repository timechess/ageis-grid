extends RefCounted

const Catalog := preload("Modules.gd")
const DATA := Catalog.DATA
const P := preload("Pacts.gd")
const CARGO_PACTS := P.CARGO

static var SOCKETS := Catalog.index_by_field("socket")

static func enabled(n: int, slot: int) -> bool:
	return slot>=0 and (not SOCKETS.has(n) or slot>>1==SOCKETS[n])

static func rank(slots: Array,slot: int,temporary: Array) -> int:
	return 2 if slot>=0 and (slots[slot].elite or slot in temporary) else 1

static func tags(card: Dictionary,bans: Array) -> Array:
	var all: Array = DATA[card.id].tags.duplicate()
	if all.is_empty(): return []
	for t: int in card.get("added",[]):
		if t not in all and not (t<6 and t in bans): all.append(t)
	return all

# No campaign, UI or AI dependencies. Owners and faction stats are the outputs.
static func resolve(p: P, slots: Array, owners: Dictionary, blocked: Dictionary,
		bans: Array, temporary: Array, earned_pieces: bool) -> void:
	owners.clear()
	# In survival, pieces are awarded directly and never come from badges.
	if not earned_pieces: p.pieces.fill(0)
	p.honor_mask = 0x3f
	p.promoted = -1
	for i in slots.size():
		var n: int = slots[i].get("id",0)
		if not DATA.has(n) or DATA[n].get("stored",false) or n in blocked: continue
		if i<8 or DATA[n].cargo:
			if not owners.has(n) or (slots[i].elite and not slots[owners[n]].elite and (i<8 or owners[n]>=8)):
				owners[n] = i
	if not earned_pieces:
		var counted := {}
		for i in slots.size():
			var n: int = slots[i].get("id",0)
			if not DATA.has(n) or DATA[n].get("stored",false) or n in blocked or (i<8 and owners.get(n,-1)!=i): continue
			var actual := tags(slots[i],bans)
			for t: int in actual:
				if i>=8 and t not in CARGO_PACTS: continue
				var key := Vector2i(n,t)
				if counted.has(key): continue
				counted[key] = true
				p.pieces[t] += 1
	for key: String in P.MODIFIERS: p.set(key,0)
	for n: int in owners:
		var spec: Dictionary = DATA[n]
		if not spec.has("modifier") or not enabled(n,owners[n]): continue
		var level := rank(slots,owners[n],temporary)
		p.set(spec.modifier,spec.rank_values[level-1] if spec.has("rank_values") else level)
	p.compile_stats()
