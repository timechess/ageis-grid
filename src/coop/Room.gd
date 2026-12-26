extends RefCounted

# The captain is the only writer. All input (including the captain's own)
# passes through apply(). No Node, file, clock or transport lives in a snapshot.
const Rules := preload("Routes.gd")
const Stats := Rules.Stats
const Parts := preload("res://src/enemies/BossParts.gd")
const Plans := preload("res://src/build/Strategies.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const BATTLES := ["battle","boss","relay"]
const PICKS := ["module","bounty"]
const STAGES := ["lobby","strategy","dock","battle","boss","relay_intro","relay","report","module","bounty","end"]
const START_MS := Rules.FORMATION_TICKS*1000/60
const LONGEST_MS := START_MS+Rules.BOSS_MS+1000*Rules.CAPACITY*Plans.MAX_DEFENSE
const INTRO_MS := 2100 # Leave a late defender time to see their own clear.
const REPORT_MS := 4400 # Clear crest, then the per-pilot stack breakdown.
const BREAK_MS := 1950 # Collapse and crest before the five-second standings.
const RANK_MS := 5000
const DAMAGE_MS := 250
const SEND_LEAD_MS := 55
const REVEAL_MS := 1250
var rng := RandomNumberGenerator.new()
var s := {}
var now := 0
var due := 0

func create(id: String, captain: int, callsign: String, seed_value: int,automatic := false) -> void:
	rng.seed = seed_value
	s = {"id":id,"host":captain,"term":1,"rev":0,"seq":0,"stage":"lobby","wave":0,"auto":automatic,"difficulty":Voyage.HARD,
		"pilots":{},"order":[],"bans":[],"bosses":[],"lanes":{},"ships":{},"core":{},
		"queue":[],"pilot":0,"field":[],"wounds":{},"draft":{},"gifts":{},"contracts":{},
		"report":{},"paid":[],"win":false,"crew":0,"rng":rng.state}
	add(captain,callsign)

func add(id: int, callsign: String) -> bool:
	if s.stage!="lobby" or s.pilots.has(id) or s.pilots.size()>=Rules.CAPACITY: return false
	# A new seat changes the set of direct channels required for handoff.
	for member: int in s.order: s.pilots[member].ready = false
	s.order.append(id)
	s.pilots[id] = {"name":callsign,"strategy":0,"frame":0,"ribbons":0,"life":0,"ready":false,"status":"port",
		"fallen":false,"earned":0,"pay":0,"damage":0,"ack":0}
	_commit()
	return true

func active() -> Array:
	if s.stage in ["lobby","strategy"]: return s.order.duplicate()
	var result := []
	for id: int in s.order:
		if s.pilots[id].life>0: result.append(id)
	return result

func ready() -> bool:
	for id: int in active():
		if not s.pilots[id].ready: return false
	return true

func remaining() -> int:
	return maxi(0,due-now)

func port_locked() -> bool:
	return s.get("stage","")=="dock" and remaining()<=Rules.PORT_LOCK_MS

func approach_left() -> int:
	if s.stage!="dock" or s.wave!=15: return 0
	return maxi(0,remaining()-Rules.PORT_MS)

func reserve() -> int:
	var total := 0
	for n: int in s.core.get("reserve",{}).values(): total += n
	return total

# Check the shape and roster before replacing the last good state. In
# particular a partial lobby or a stale captain cannot take over a voyage.
static func readable(state: Dictionary, me: int) -> bool:
	if state.get("auto") is not bool or state.get("difficulty") is not int: return false
	if state.difficulty<Voyage.HARD or state.difficulty>(Voyage.HARD if state.auto else Voyage.ACE): return false
	if not state.get("id") is String or state.get("stage") not in STAGES or not state.get("win") is bool: return false
	for key: String in ["host","term","rev","seq","wave","pilot","crew","rng"]:
		if not state.get(key) is int: return false
	for key: String in ["pilots","lanes","ships","core","wounds","draft","gifts","contracts","report"]:
		if not state.get(key) is Dictionary: return false
	for key: String in ["order","bans","bosses","queue","field","paid"]:
		if not state.get(key) is Array: return false
	if state.wave<0 or state.wave>15 or state.order.size()>Rules.CAPACITY or state.order.size()!=state.pilots.size(): return false
	if me not in state.order or state.host not in state.order: return false
	var claimed := []
	var waiting := []
	for id: Variant in state.order:
		if not id is int or id<1 or id>Rules.CAPACITY or state.order.count(id)!=1: return false
		var p: Variant = state.pilots.get(id)
		if not p is Dictionary or not p.get("name") is String or not p.get("ready") is bool or not p.get("status") is String: return false
		if not p.get("fallen",false) is bool: return false
		for key: String in ["life","strategy","frame","ribbons","earned","pay","damage","ack"]:
			if not p.get(key) is int: return false
		if p.frame<0 or p.frame>3 or not Plans.valid_ribbons(p.ribbons): return false
		if p.strategy==0:
			if state.stage not in ["lobby","strategy"] or p.life!=0 or p.frame!=0: return false
			waiting.append(id)
		else:
			if state.stage=="lobby" or p.ribbons or not Plans.valid(p.strategy) or p.strategy in claimed: return false
			if p.life<0 or p.life>Plans.limit(p.strategy): return false
			if state.stage=="strategy" and p.life!=Plans.limit(p.strategy): return false
			claimed.append(p.strategy)
	if state.stage=="lobby": return state.wave==0 and state.bans.is_empty()
	if not Rules.Stock.valid_bans(state.bans): return false
	if state.bosses.size()!=Rules.WAVE.size(): return false
	if state.stage=="strategy":
		var turn: Dictionary = state.draft
		if state.wave!=0 or waiting.is_empty() or not turn.get("turns") is Array or not turn.get("passed") is Array: return false
		if turn.turns.size()!=waiting.size(): return false
		for seat: int in waiting:
			if turn.turns.count(seat)!=1: return false
		for seat: Variant in turn.passed:
			if not seat is int or seat not in state.order or turn.passed.count(seat)!=1: return false
		return true
	if state.wave==0: return false
	if state.wave==15 and state.stage not in ["dock","boss","end"]: return false
	if state.stage in ["relay_intro","relay"] and state.pilot not in state.order: return false
	if state.stage in PICKS:
		if not state.draft.get("cards") is Array or state.draft.cards.size()!=6: return false
		if not state.draft.get("turns") is Array or state.draft.turns.is_empty() or not state.draft.get("cursor") is int: return false
	if state.stage=="boss" or not state.core.is_empty():
		if not state.core.has_all(["key","cap","hp","phase","damage","names"]) or state.core.key not in Stats.BOSSES: return false
		if not state.core.cap is int or state.core.cap<=0 or not state.core.hp is int or not state.core.damage is Dictionary: return false
		var core: Dictionary = state.core
		if not Rules.CORE.has(state.wave) or not Parts.readable(core,Rules.boss_hp(core.key,state.wave,1,state.difficulty)): return false
		var final := int(state.wave)==15
		if final and (not core.get("reserve") is Dictionary or core.reserve.size()!=state.crew): return false
		if not final and core.has("reserve"): return false
		if not core.get("plans") is Dictionary or core.plans.size()!=state.crew: return false
		if not core.get("frames") is Dictionary or core.frames.size()!=state.crew: return false
		if not core.names is Dictionary or core.names.size()!=state.crew or core.damage.size()!=state.crew: return false
		if core.hp<0 or core.hp>core.cap or not core.phase is int or core.phase<1 or core.phase>Stats.PHASES[core.key].size()+1: return false
		var total: int = core.hp
		for id: Variant in core.damage:
			if not id is int or id<1 or id>Rules.CAPACITY or not core.names.get(id) is String: return false
			if not core.plans.get(id) is int or not Plans.valid(core.plans[id]): return false
			if not core.frames.get(id) is int or core.frames[id]<0 or core.frames[id]>3: return false
			if state.pilots.has(id) and (core.plans[id]!=state.pilots[id].strategy or core.frames[id]!=state.pilots[id].frame): return false
			if not core.damage[id] is int or core.damage[id]<0 or core.damage[id]>core.cap: return false
			if final:
				var cap := Plans.limit(core.plans[id])
				if not core.reserve.get(id) is int or core.reserve[id]<=0 or core.reserve[id]>cap: return false
			total += core.damage[id]
		if total!=core.cap: return false
	return true

func restore(state: Dictionary, left: int, at: int) -> void:
	s = state
	now = at
	due = at+maxi(1,left) if s.stage not in ["lobby","end"] else 0
	rng.state = s.rng

func _commit() -> void:
	s.rev += 1
	s.rng = rng.state

func _stage(key: String, ms := 0) -> void:
	s.stage = key
	s.seq += 1
	due = now+ms if ms>0 else 0

func count(id: int, bounty_only := false) -> int:
	var n := 0
	for u: Dictionary in s.ships.values():
		if u.owner==id and (not bounty_only or u.prize>0): n += 1
	return n

func playing(id: int) -> bool:
	if not s.pilots.has(id) or s.pilots[id].life<=0: return false
	if s.stage=="relay": return s.pilot==id
	return s.stage in ["battle","boss"] and s.pilots[id].status in ["fly","core"]

func current_pick() -> int:
	if not s.stage in PICKS or s.draft.cursor>=s.draft.turns.size(): return 0
	return s.draft.turns[s.draft.cursor]

func head() -> String:
	return s.bosses[Rules.WAVE.find(s.wave)] if s.wave in Rules.WAVE else ""

# Allocate the last displayed digit by remainder, including the confirmed
# hits of pilots who have left. An escaped boss keeps its missing share.
func shares(scale: int) -> Dictionary:
	if s.core.is_empty(): return {}
	var shown: int = scale if s.core.hp==0 else mini(scale-1,roundi(scale*(1.0-s.core.hp/float(s.core.cap))))
	return _split(s.core.damage,s.core.cap,scale,shown)

static func _split(weights: Dictionary, total: int, scale: int, missing: int) -> Dictionary:
	var result := {}
	var remainder := {}
	for id: int in weights:
		var amount: int = weights[id]*scale
		result[id] = floori(amount/float(total))
		remainder[id] = amount%total
		missing -= result[id]
	while missing>0 and not remainder.is_empty():
		var best: int = remainder.keys()[0]
		for id: int in remainder:
			if remainder[id]>remainder[best]: best = id
		result[best] += 1
		remainder.erase(best)
		missing -= 1
	return result

# Keep the launch roster in the result even if a pilot has since left.
# Sort by accepted hull damage, never by the rounded percentage.
func ranking() -> Array:
	var rows := []
	if s.core.is_empty(): return rows
	var credit := shares(1000)
	for id: int in s.core.damage:
		rows.append({"seat":id,"name":s.core.names[id],"amount":s.core.damage[id],"share":credit[id]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.amount>b.amount if a.amount!=b.amount else a.seat<b.seat)
	for j in rows.size():
		rows[j].rank = rows[j-1].rank if j>0 and rows[j-1].amount==rows[j].amount else j+1
	return rows

func shell_left() -> int:
	if s.core.is_empty(): return 0
	var phases: Array = Stats.PHASES[s.core.key]
	var floor_hp := floori(s.core.cap*phases[s.core.phase-1]) if s.core.phase<=phases.size() else 0
	return s.core.hp-floor_hp

func apply(id: int, seq: int, serial: int, kind: String, data: Array = []) -> bool:
	if not s.pilots.has(id) or s.stage=="end": return false
	# A network packet can arrive in the frame that advances the clock.
	# Never reopen an expired turn, battle or ready vote before step().
	if due>0 and now>=due: return false
	var p: Dictionary = s.pilots[id]
	if seq!=s.seq or serial<=p.ack or (p.life<=0 and s.stage not in ["lobby","strategy"]): return false
	match kind:
		"difficulty":
			if id!=s.host or s.stage!="lobby" or s.auto or data.size()!=1 or data[0] is not int: return false
			if data[0]<Voyage.HARD or data[0]>Voyage.ACE or data[0]==s.difficulty: return false
			s.difficulty = data[0]
			for member: int in s.order: s.pilots[member].ready = false
		"ready":
			if s.stage not in ["lobby","dock"] or data.is_empty() or not data[0] is bool: return false
			if approach_left()>0 or port_locked(): return false
			if data.size()==2 and s.stage=="lobby":
				if not data[1] is int or not Plans.valid_ribbons(data[1]): return false
				p.ribbons = data[1]
			elif data.size()!=1: return false
			p.ready = data[0]
			if s.stage=="dock" and ready(): _launch()
		"start":
			if id!=s.host or s.stage!="lobby" or active().size()<2 or not ready(): return false
			s.bosses = Voyage.draw_bosses(rng)
			s.bans = Rules.restrictions(rng)
			s.draft = {"turns":Rules.shuffled(active(),rng),"passed":[]}
			for member: int in s.order: s.pilots[member].ready = false
			_stage("strategy",Plans.DRAFT_MS)
		"strategy":
			if id!=strategy_turn() or data.size()!=1 or not data[0] is int or not Plans.valid(data[0]): return false
			if strategy_owner(data[0]): return false
			_confirm_strategy(data[0])
		"pass":
			if not data.is_empty() or not can_pass(id): return false
			s.draft.passed.append(id)
			s.draft.turns.push_back(s.draft.turns.pop_front())
			_stage("strategy",Plans.DRAFT_MS)
		"pick":
			if id!=current_pick() or data.size()!=1 or not data[0] is int: return false
			var j: int = data[0]
			if j<0 or j>=6 or s.draft.cards[j].taken: return false
			_pick(j)
		"combat":
			if not playing(id) or not _combat(id,data): return false
		_: return false
	p.ack = serial
	_commit()
	return true

func strategy_turn() -> int:
	return s.draft.turns.front() if s.stage=="strategy" and not s.draft.turns.is_empty() else 0

func strategy_owner(plan: int) -> int:
	for id: int in s.order:
		if s.pilots[id].strategy==plan: return id
	return 0

func can_pass(id: int) -> bool:
	return id>0 and id==strategy_turn() and id not in s.draft.passed

func _confirm_strategy(plan: int) -> void:
	var pilot: Dictionary = s.pilots[s.draft.turns.pop_front()]
	pilot.strategy = plan
	pilot.frame = Plans.ribbon(pilot.ribbons,plan)
	pilot.ribbons = 0
	pilot.life = Plans.limit(plan)
	if s.draft.turns.is_empty(): _port()
	else: _stage("strategy",Plans.DRAFT_MS)

func _random_strategy() -> void:
	# A manual choice stays unrestricted. Never assign a six-piece route
	# that cannot appear in this room's pool to an absent player.
	var choices := []
	for plan: int in Plans.candidates([]):
		if not strategy_owner(plan) and Plans.faction(plan) not in s.bans: choices.append(plan)
	_confirm_strategy(choices[rng.randi_range(0,choices.size()-1)])

func _port() -> void:
	s.wave += 1
	s.report.clear()
	s.ships.clear()
	s.core.clear()
	s.lanes.clear()
	s.queue.clear()
	s.field.clear()
	s.wounds.clear()
	s.draft.clear()
	s.paid.clear()
	s.pilot = 0
	for id: int in active():
		var p: Dictionary = s.pilots[id]
		p.ready = false
		p.status = "port"
		p.fallen = false
		p.pay = p.earned
		p.earned = 0
		p.damage = 0
		var task: Dictionary = s.contracts.get(id,{})
		var extra: String = task.get("ships","")
		var groups: Array = Rules.route(s.wave,head(),extra,rng)
		var scale: float = Voyage.wave_strength(s.difficulty,s.wave)
		s.lanes[id] = {"seat":id,"groups":groups,"difficulty":s.difficulty,
			"hull":Rules.HULL[s.wave]*scale,"hit":Rules.HIT[s.wave]*Voyage.wave_damage(s.difficulty,s.wave),
			"basis":0,"cap":0,"bounty":task.get("amount",0),"extra":extra.length()}
		for batch: int in Rules.GROUPS[s.wave].size():
			var row: String = groups[batch]
			for j in row.length():
				var uid := number(id,batch,j)
				var prize: int = task.amount if batch==1 and j>=row.length()-extra.length() else 0
				s.ships[uid] = {"owner":id,"k":row[j],"batch":batch,"prize":prize}
	var approach := Rules.APPROACH_MS if s.wave==15 else 0
	_stage("dock",Rules.PORT_MS+approach)

static func number(id: int, batch: int, index: int) -> int:
	return id*100+batch*10+index

func _launch() -> void:
	var crew := active()
	s.crew = crew.size()
	s.gifts.clear()
	s.contracts.clear()
	for id: int in crew:
		s.pilots[id].status = "fly"
		s.pilots[id].ready = false
	if head()=="":
		_stage("battle",Rules.BATTLE_MS+START_MS)
		return
	var hp := Rules.boss_hp(head(),s.wave,s.crew,s.difficulty)
	s.core = {"key":head(),"cap":hp,"hp":hp,"phase":1,"parts":{},"damage":{},"names":{},"plans":{},"frames":{}}
	if s.wave==15: s.core["reserve"] = {}
	for id: int in crew:
		if s.wave==15: s.core.reserve[id] = s.pilots[id].life
		s.core.names[id] = s.pilots[id].name
		s.core.plans[id] = s.pilots[id].strategy
		s.core.frames[id] = s.pilots[id].frame
		s.core.damage[id] = 0
		s.lanes[id].cap = hp
		s.lanes[id].basis = Rules.boss_hp(head(),s.wave,1,s.difficulty)
	_stage("boss",Rules.BOSS_MS+START_MS+reserve()*1000)

# The same atomic report can include the last kills, a shell hit and the
# pilot's death. Never let the loss beat a killing hit in that report.
# [destroyed IDs, local loss, shell number, effective damage, relay hulls or boss socket hits]
func _combat(id: int, data: Array) -> bool:
	if data.size()!=5 or not data[0] is Array or not data[1] is bool or not data[2] is int or not data[3] is int or not data[4] is Dictionary: return false
	var kills: Array = data[0]
	var lost: bool = data[1]
	var hit: int = data[3]
	var wounds: Dictionary = data[4]
	var p: Dictionary = s.pilots[id]
	if kills.size()>16 or hit<0 or hit>1000000: return false
	if s.stage=="boss":
		if not Parts.valid_hits(s.core.key,wounds): return false
	elif hit!=0 or wounds.size()>Rules.LIMIT: return false
	for uid: Variant in kills:
		if not uid is int: return false
		# A pilot may leave while the defender's last packet is in flight.
		# Retire that pilot's hulls without losing the other kills or the death.
		if s.stage=="relay" and uid>=100 and uid<500 and not s.pilots.has(int(uid/100.0)): continue
		if not s.ships.has(uid): return false
		if s.stage=="relay":
			if uid not in s.field.slice(0,Rules.LIMIT): return false
		elif s.ships[uid].owner!=id: return false
		elif s.ships[uid].batch>0:
			for key: int in s.ships:
				if s.ships[key].owner==id and s.ships[key].batch<s.ships[uid].batch and key not in kills: return false
	for uid: int in kills:
		if s.ships.has(uid): _kill(id,uid)
	if lost: p.fallen = true
	match s.stage:
		"battle":
			if count(id)==0:
				p.status = "clear" if not lost else "down"
				if not lost: s.queue.append(id)
			elif lost: p.status = "down"
			_check_battle()
		"relay":
			_save_field(wounds)
			if s.ships.is_empty(): _resolve("perfect")
			elif lost: _next_pilot()
		"boss":
			if count(id)==0: p.status = "core"
			if p.status=="core" and data[2]==s.core.phase:
				if not wounds.is_empty(): hit += Parts.commit(s.core,s.lanes[id].basis,id,wounds)
				if hit>0: _damage(id,hit)
				if s.core.hp==0:
					_resolve("boss_won")
					return true
			if lost:
				_withdraw(id)
				p.status = "down"
				_check_boss()
	return true

func _kill(id: int, uid: int) -> void:
	var unit: Dictionary = s.ships[uid]
	s.ships.erase(uid)
	s.field.erase(uid)
	s.wounds.erase(uid)
	if unit.prize>0 and count(unit.owner,true)==0:
		s.pilots[id].earned += unit.prize
		s.paid.append({"by":s.pilots[id].name,"for":s.pilots[unit.owner].name,"value":unit.prize})

func _damage(id: int, amount: int) -> void:
	var core: Dictionary = s.core
	var available := shell_left()
	var actual := mini(amount,available)
	core.hp -= actual
	core.damage[id] += actual
	s.pilots[id].damage += actual
	if actual==available and core.hp>0:
		core.phase += 1
		if core.key!="D": core.parts.clear()

func _check_boss() -> void:
	for id: int in active():
		if playing(id): return
	_resolve("boss_lost")

func _check_battle() -> void:
	for id: int in active():
		if playing(id): return
	if s.ships.is_empty(): _resolve("clear")
	elif s.queue.is_empty(): _resolve("breach")
	else:
		# First rotate through the current groups of all owners, then all
		# unopened groups. The first LIMIT IDs include inbound ships.
		var current := {}
		var reserve := {}
		for id: int in active():
			current[id] = []
			reserve[id] = []
		for uid: int in s.ships:
			var u: Dictionary = s.ships[uid]
			if u.batch==0 or (current[u.owner].is_empty() or s.ships[current[u.owner][0]].batch==u.batch):
				current[u.owner].append(uid)
			else: reserve[u.owner].append(uid)
		for groups: Dictionary in [current,reserve]:
			for j in 10:
				for id: int in active():
					if j<groups[id].size(): s.field.append(groups[id][j])
		s.pilot = s.queue.pop_front()
		_stage("relay_intro",INTRO_MS)

func _save_field(wounds: Dictionary) -> void:
	for uid: Variant in wounds:
		if not uid is int or uid not in s.field.slice(0,Rules.LIMIT): continue
		var a: Variant = wounds[uid]
		# A shorter record describes an undamaged approach. A later
		# handoff must never turn a wounded ship back into a fresh one.
		if Rules.Relay.valid(a):
			if not s.wounds.has(uid) or Rules.Relay.valid(s.wounds[uid]):
				s.wounds[uid] = a.duplicate()
			continue
		if not a is Array or a.size()!=7: continue
		var valid := true
		for n: Variant in a:
			if not n is int or n < -100000 or n>100000: valid = false
		if not valid or a[0]<1 or a[0]>Rules.ordinary_hp(s.ships[uid].k,s.wave,s.difficulty): continue
		s.wounds[uid] = a.duplicate()

func _next_pilot() -> void:
	if s.pilots.has(s.pilot): s.pilots[s.pilot].status = "spent"
	if s.queue.is_empty():
		_resolve("breach")
		return
	s.pilot = s.queue.pop_front()
	s.seq += 1 # invalidate late packets but do not touch the deadline
	if s.stage=="relay": s.pilots[s.pilot].status = "relay"

func _resolve(result: String) -> void:
	var report := {"wave":s.wave,"result":result,"loss":{},"remaining":{},"earned":{}}
	s.report = report
	# Keep every ship eligible until the fight ends. Only then split the
	# seconds spent by launch contribution, including a departed pilot's share.
	var spent := {}
	var pool := reserve()
	if pool>0:
		var cost := pool-Rules.strength(remaining(),pool)
		spent = _split(s.core.reserve,pool,cost,cost)
		report["strength"] = pool-cost
	for id: int in active():
		var p: Dictionary = s.pilots[id]
		var left := count(id) if result=="breach" else 0
		var loss := mini(Rules.LOSS_CAP,left)
		if result=="boss_lost" and s.wave<15: loss = Rules.LOSS_CAP
		loss += int(spent.get(id,0))
		report.loss[id] = mini(p.life,loss)
		report.remaining[id] = left
		report.earned[id] = p.earned
		p.life = maxi(0,p.life-loss)
		if p.life==0: p.status = "out"
	# Both crew modes spend the final reserve on overtime only. A wipe is final.
	if s.wave==15 or active().is_empty():
		s.win = result=="boss_won"
		_stage("end")
	elif result in ["boss_won","boss_lost"]: _stage("report",RANK_MS+(BREAK_MS if result=="boss_won" else 0))
	else: _stage("report",REPORT_MS)

func _draft(kind: String) -> void:
	var cards := []
	if kind=="module":
		for n: int in Rules.shuffled(Rules.modules(Rules.TIER[s.wave],s.bans),rng).slice(0,6):
			cards.append({"module":n,"taken":0})
	else:
		cards = Rules.bounties(rng)
	s.draft = {"turns":Rules.shuffled(active(),rng),"cursor":0,"cards":cards}
	_advance_pick(kind)

func _advance_pick(kind: String) -> void:
	var picking: bool = s.draft.cursor<s.draft.turns.size()
	_stage(kind,Rules.TURN_MS[kind] if picking else REVEAL_MS)

func _pick(j: int) -> void:
	var id := current_pick()
	var card: Dictionary = s.draft.cards[j]
	card.taken = id
	if s.stage=="module": s.gifts[id] = card.module
	else: s.contracts[id] = card.duplicate()
	s.draft.cursor += 1
	_advance_pick(s.stage)

func _auto_pick() -> void:
	var best := -1
	for j in 6:
		var card: Dictionary = s.draft.cards[j]
		if card.taken: continue
		if best<0 or (s.stage=="bounty" and card.amount<s.draft.cards[best].amount): best = j
	if best>=0: _pick(best)

func _withdraw(id: int) -> void:
	for uid: int in s.ships.keys():
		if s.ships[uid].owner==id:
			s.ships.erase(uid)
			s.wounds.erase(uid)
			s.field.erase(uid)

func leave(id: int) -> void:
	if not s.pilots.has(id): return
	_withdraw(id)
	s.order.erase(id)
	s.pilots.erase(id)
	s.lanes.erase(id)
	s.gifts.erase(id)
	s.contracts.erase(id)
	s.queue.erase(id)
	var crew := active()
	if id==s.host:
		s.host = crew[0] if not crew.is_empty() else (s.order[0] if not s.order.is_empty() else 0)
		s.term += 1
	if crew.is_empty() and s.stage!="end":
		# Spectators may still be here, even during the previous boss's
		# reward draft. A withdrawal is never another boss kill.
		s.report = {"wave":s.wave,"result":"withdrawn","loss":{},"remaining":{},"earned":{}}
		s.win = false
		_stage("end")
	else:
		match s.stage:
			"strategy":
				var was_turn := id==strategy_turn()
				s.draft.turns.erase(id)
				s.draft.passed.erase(id)
				if s.draft.turns.is_empty(): _port()
				elif was_turn: _stage("strategy",Plans.DRAFT_MS)
			"dock":
				if ready(): _launch()
			"battle": _check_battle()
			"boss": _check_boss()
			"relay_intro","relay":
				if s.ships.is_empty(): _resolve("clear")
				elif s.pilot==id: _next_pilot()
			"module","bounty":
				var position: int = s.draft.turns.find(id)
				if position>=s.draft.cursor:
					s.draft.turns.erase(id)
					if position==s.draft.cursor:
						_advance_pick(s.stage)
	_commit()

func step(at: int) -> void:
	now = at
	if due==0 or now<due: return
	match s.stage:
		"strategy": _random_strategy()
		"dock": _launch()
		"battle":
			for id: int in active():
				if playing(id): s.pilots[id].status = "down"
			_check_battle()
		"relay_intro":
			_stage("relay",Rules.RELAY_MS)
			s.pilots[s.pilot].status = "relay"
		"relay": _resolve("breach")
		"boss": _resolve("boss_lost")
		"report":
			if s.report.result=="boss_won": _draft("module")
			else: _port()
		"module","bounty":
			if current_pick(): _auto_pick()
			elif s.stage=="module" and s.wave<14: _draft("bounty")
			else: _port()
		_: return
	_commit()
