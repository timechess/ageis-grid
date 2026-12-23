extends RefCounted

const Run := preload("DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
const DATA := preload("res://src/build/Modules.gd").DATA

static func _single_target(r: Run,n: int) -> int:
	var t: int = DATA[n].get("target",-99)
	if t>=0: return t
	if t==-1:
		for tag: int in r.partner_tags(n):
			if tag<6: return tag
	elif t==-2:
		var lowest := -1
		for j in 6:
			if r.p.active(j) and (lowest<0 or r.p.layers[j]<r.p.layers[lowest]): lowest = j
		return lowest
	elif t==-3:
		var pick: int = r.config.get(n,-1)
		if pick>=6 and pick<P.NAMES.size() and pick not in [P.SEAT,P.SOLO] and r.p.active(pick):
			return pick
	return -1

static func stack_targets(r: Run,n: int) -> Array:
	if not r.has(n) or not DATA[n].has("target"): return []
	if DATA[n].get("custom_recipients",false): return Run.Port.Departure.recipients(r,n)
	var rule: int = DATA[n].target
	if rule==-10: return []
	if n==70:
		var majors := []
		for slot: int in r.partners(n):
			for tag: int in r.tags(slot):
				if tag<6 and not r.excluded_major(tag):
					if tag not in majors: majors.append(tag)
					break
		return majors
	if rule>Run.OWN_ACTIVE:
		var single := _single_target(r,n)
		if single<0 or r.excluded_major(single): return []
		# A second printed recipient, unlike a transferred badge, may bank
		# layers before its pact is active. Both use one trigger together.
		var also: int = DATA[n].get("also",-1)
		if also>=0 and also!=single and not r.excluded_major(also): return [single,also]
		return [single]
	if DATA[n].get("printed_only",false):
		return DATA[n].tags.filter(func(t: int) -> bool: return r.p.active(t) and not r.excluded_major(t))
	var candidates: Array
	if rule==Run.SHIELD_ACTIVE:
		candidates = r.group(2,true)+r.group(2,false)
	elif rule==Run.PAIR_ACTIVE or n==37:
		candidates = r.tags(r.owners[n])+r.partner_tags(n)
	elif rule in [Run.PARTNER_ACTIVE,Run.PARTNER_MINOR]:
		candidates = r.partner_tags(n)
	else:
		candidates = r.tags(r.owners[n])
	var result := []
	for t: int in candidates:
		if t in result: continue
		if t in [P.SEAT,P.SOLO] or not r.p.active(t) or r.excluded_major(t): continue
		if rule in [Run.OWN_MINOR,Run.PARTNER_MINOR] and t<6: continue
		result.append(t)
	return result

static func stack_value(r: Run,n: int,t := -1) -> int:
	var card_data: Dictionary = DATA[n]
	var elite := r.quality(n)==2
	if n==61 and t>=6: return 8 if elite else 4
	if n==16: return (2+r.tier)*(2 if elite else 1)
	var value := int(card_data.get("elite_amount",card_data.amount+1)) if elite else int(card_data.amount)
	if n==3 and r.partner_has(n,P.TIME): value += r.quality(n)
	return value

static func bonus_triggers(r: Run,n: int) -> int:
	if not r.has(n) or not DATA[n].has("target") or DATA[n].has("when") or DATA[n].get("hybrid",false): return 0
	var count := 0
	for i: int in r.partners(n):
		if r.at(i)==125: count += r.quality(125)
	if r.strategy==Run.Strategy.TRAIN and r.actions.assignment()==[r.owners[n]]: count += 1
	if n==62:
		var parts := 0
		for i in range(0,8,2):
			if r.slots[i].get("elite",false) or r.slots[i+1].get("elite",false): parts += 1
		count += mini(2,int(r.events.get("elite_parts",parts)))
	return mini(2,count) if n==117 else count

static func trigger_limit(r: Run,n: int) -> int:
	if DATA[n].has("elite_cap") and r.quality(n)==2: return DATA[n].elite_cap
	return DATA[n].cap+bonus_triggers(r,n)
