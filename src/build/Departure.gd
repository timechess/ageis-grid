extends RefCounted

# Read-only plugin evaluation. A quote never consumes triggers, funds or rolls.
const Catalog := preload("Modules.gd")
const D := Catalog.DATA
const P := preload("res://src/factions/FactionStats.gd")
static var ORDER := Catalog.departure_order()

class Quote:
	var grants := {}
	var uses := 1
	var assist := -1
	var payment := 0
	var refreshes := 0

static func sort_low(r: Variant,tags: Array) -> void:
	tags.sort_custom(func(a: int,b: int) -> bool:
		if r.p.layers[a]==r.p.layers[b]: return a<b
		return r.p.layers[a]<r.p.layers[b])

static func recipients(r: Variant,n: int) -> Array:
	match n:
		83:
			var a: Array = r.active_minor(P.MINORS)
			sort_low(r,a)
			return a.slice(0,2) if a.size()>=3 else []
		137:
			var selected: int = r.config.get(137,-1)
			if selected>=0:
				if not r.actions.fits(selected) or r.at(selected)==137: return []
				return r.actions.active_tags(selected).filter(func(t: int) -> bool: return t>=6)
			for i in range(0,8,2):
				if r.actions.fits(i): return [P.VOLLEY]
		157:
			var i := 0 if r.at(0) else 1
			if r.at(i)!=157 and not r.at(i^1): return r.actions.active_tags(i)
	return []

static func quote(r: Variant,n: int,repeat := false,ceiling := 0) -> Quote:
	var result := Quote.new()
	var spec: Dictionary = D[n]
	var rank: int = r.quality(n)-1
	var amount: int = r.stack_value(n)
	var targets: Array = r.stack_targets(n)
	var assist := -1
	var qty := 1
	match n:
		3:
			if r.belongs(r.partner(n),P.TIME): assist = r.partner(n)
		6:
			if not r.owns_slot(4) or not r.owns_slot(5): return result
		22:
			var cargo := {}
			for i in range(8,18):
				if r.at(i): cargo[r.at(i)] = true
			if cargo.size()<3: return result
		37: assist = r.partner(n)
		38:
			qty = 0
			for id: int in r.gains:
				if id!=38 and id>0 and r.gains[id]>0 and P.TIME in D[id].tags: qty += 1
			qty = mini(3,qty)
		45:
			qty = 0
			for i: int in [4,5]:
				if r.owns_slot(i) and r.at(i)==r.tactics.get("shields",{}).get(i,0): qty += 1
		48:
			qty = 0
			for slot: int in r.partners(48):
				qty += mini(3,absi(D[r.at(slot)].tier-D[n].tier))
		53:
			var old: Array = r.tactics.get("previous_fit",[]).duplicate()
			if not r.tactics.has("previous_fit"): return result
			qty = 0
			for i in 8:
				var model: int = r.at(i)
				if not model: continue
				if model in old: old.erase(model)
				else: qty += 1
			qty = mini(2,qty)
		64:
			qty = 0
			for i in range(0,8,2):
				if r.owns_slot(i) and r.owns_slot(i+1) and (P.TIME in r.printed(i) or P.TIME in r.printed(i+1)): qty += 1
		79:
			if r.events.balance<2: return result
			amount = spec.departure_values[rank]
		84: qty = mini(3,r.offers.size()-r.offers.count(0)) if r.frozen else 0
		118: targets = [r.yard_target] if r.yard_target>=0 else []
		137:
			assist = r.config.get(n,-1)
			if assist>=0: amount = 6 if rank else 3
		140:
			if not r.frozen: return result
		141:
			qty = 0
			for i in range(8,18):
				if not r.at(i): qty += 1
			qty = qty/2
		159: qty = r.events.get("free_rolls",0)
		157: assist = 0 if r.at(0) else 1
	var charge: int = spec.get("payment",0)
	var cost: int = spec.get("refresh_cost",0)
	if spec.get("multiple",false):
		qty = 1 if repeat else r.triggers_left(n)
	if charge: qty = mini(qty,floori(float(r.events.balance)/charge))
	if cost: qty = mini(qty,floori(float(r.p.free-r.orders.size())/cost))
	if qty<=0 or targets.is_empty(): return result
	result.assist = assist
	result.uses = qty if spec.get("multiple",false) else 1
	result.payment = charge*qty
	result.refreshes = cost*qty
	for t: int in targets:
		var amount_for := (8 if rank else 4) if n==157 and t>=6 else amount
		result.grants[t] = mini(amount_for*qty,ceiling) if ceiling>0 else amount_for*qty
	return result
