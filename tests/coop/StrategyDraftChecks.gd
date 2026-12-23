extends Node

const Room := preload("res://src/coop/Room.gd")
const Party := preload("res://src/coop/Party.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Save := preload("res://src/persistence/Checkpoint.gd")
const S := Run.Strategy
var faults := 0
var checks := 0

func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		if faults<10: push_error(what)

func act(r: Room,id: int,command: String,payload := []) -> bool:
	return r.apply(id,r.s.seq,r.s.pilots[id].ack+1,command,payload)

func begin(seed_number: int,count := 4) -> Room:
	var r := Room.new()
	r.create("draft",1,"Nova",seed_number,seed_number%2==0)
	for id in range(2,count+1): r.add(id,"Vega %d"%id)
	for id: int in r.s.order:
		check(r.s.pilots[id].life==0 and not r.s.pilots[id].strategy,"no defense before choice")
		act(r,id,"ready",[true])
	check(act(r,1,"start"),"captain opens the draft")
	check(r.s.stage=="strategy" and not r.s.wave and r.remaining()==S.DRAFT_MS,"before first dock")
	check(r.s.ships.is_empty() and r.s.lanes.is_empty() and Room.readable(r.s,2),"no early shop or lane")
	return r

func play() -> void:
	var r := begin(33)
	var order: Array = r.s.draft.turns.duplicate()
	var bans: Array = r.s.bans.duplicate()
	var initial: int = r.s.seq
	var seat: int = order[0]
	check(not act(r,order[1],"strategy",[S.PRISM]) and not act(r,order[1],"pass"),"only current pilot acts")
	for data: Variant in [[],[0],[25],["1"],[1.0],[true],[1,2]]:
		check(not act(r,seat,"strategy",data),"invalid choice")
	for id: int in order:
		r.step(r.now+1234)
		check(r.strategy_turn()==id and act(r,id,"pass") and r.s.draft.turns.back()==id,"pass once, join tail")
		check(r.remaining()==S.DRAFT_MS and r.s.order==[1,2,3,4],"no reshuffle of seats")
	check(not r.apply(seat,initial,100,"strategy",[1]),"no stale submit after all pass")
	check(not r.can_pass(seat) and not act(r,seat,"pass"),"no second pass")
	check(act(r,seat,"strategy",[S.BARRIER]) and r.s.pilots[seat].life==32,"actual 32-point cap and start")
	var next := r.strategy_turn()
	check(not act(r,next,"strategy",[S.BARRIER]) and not act(r,seat,"strategy",[S.TRAIN]),"exclusive and immutable")
	var copy := Room.new()
	var packet := Party.Wire.unpack(Party.Wire.pack(["state",r.s,r.remaining(),0,0]))
	check(Room.readable(packet[1],next),"draft round trip")
	copy.restore(packet[1],packet[2],9000)
	r.step(r.due)
	copy.step(copy.due)
	check(copy.s==r.s and copy.remaining()==r.remaining(),"same pick after migration and timeout")
	check(r.strategy_turn()==order[2] and r.s.pilots[next].strategy!=S.BARRIER,"timeout advances without collision")
	check(not act(r,order[2],"ready",[true]),"cannot skip to launch")
	check(act(r,order[2],"strategy",[S.PRISM if not r.strategy_owner(S.PRISM) else S.VETERANS]),"choose low cap")
	check(r.s.pilots[order[2]].life==24 and r.s.pilots[order[2]].damage==0,"low defense is a full line")
	r.step(r.due)
	check(r.s.stage=="dock" and r.s.wave==1 and r.s.bans==bans and r.remaining()==Room.Rules.PORT_MS,"enter together on same pool")
	var broken := r.s.duplicate(true)
	broken.pilots[next].strategy = S.BARRIER
	check(not Room.readable(broken,seat),"duplicate plans rejected")
	broken = r.s.duplicate(true)
	broken.pilots[order[2]].life = 25
	check(not Room.readable(broken,seat),"cap enforced when restoring")

func withdraw() -> void:
	var r := begin(51)
	var leader := r.strategy_turn()
	var queue: Array = r.s.draft.turns.duplicate()
	r.step(r.now+2100)
	r.leave(queue[2])
	check(r.remaining()==S.DRAFT_MS-2100 and r.strategy_turn()==leader,"waiting pilot leaves")
	r.leave(leader)
	check(r.remaining()==S.DRAFT_MS and r.strategy_turn()==queue[1] and Room.readable(r.s,queue[1]),"turn leaves")
	r = begin(83)
	while r.strategy_turn()!=1:
		var actor := r.strategy_turn()
		act(r,actor,"strategy",[actor])
	if r.s.draft.turns.size()>1: act(r,1,"pass")
	r.leave(1)
	check(r.s.host==2 and r.s.term==2 and Room.readable(r.s,2),"captain handoff")
	for j in 4:
		if r.s.stage!="strategy": break
		r.step(r.due)
	check(r.s.stage=="dock" and r.active()==[2,3,4],"no vacant turn")

func randomize_drafts() -> void:
	var orders := {}
	var choices := {}
	for j in 96:
		var r := begin(1255+j)
		orders[str(r.s.draft.turns)] = true
		for k in 4:
			var seat := r.strategy_turn()
			r.step(r.due)
			var card: int = r.s.pilots[seat].strategy
			choices[card] = true
			check(S.valid(card) and S.faction(card) not in r.s.bans,"random draw has a route")
			check(Room.readable(r.s,seat) and r.s.pilots[seat].life==S.limit(card),"full starting line per random choice")
	check(orders.size()>=20 and choices.size()==S.candidates([]).size(),"varied seat and card order")

func solo() -> void:
	var r := Run.new()
	r.mode = Run.Mode.AUTO
	r.roll_bans()
	var blank := Save.capture(r,"opening")
	check(r.defense==0 and r.defense_limit()==0 and not blank.has("defense"),"no balance to deduct from")
	var restored := Save.restore(blank)
	check(restored.defense==0 and not restored.strategy and restored.choose_strategy(S.PRISM),"choose on resume")
	check(restored.defense==24 and restored.defense_limit()==24 and restored.last_loss==-1,"full at start")
	r = Run.new()
	check(r.choose_strategy(S.BARRIER) and not r.rescues and r.defense==S.limit(S.BARRIER) and r.defense_limit()==r.defense,"manual starts at full defense")
	for id: int in S.candidates([]):
		r = Run.new()
		r.mode = Run.Mode.AUTO
		r.roll_bans()
		check(r.choose_strategy(id) and r.defense==S.limit(id) and r.defense_limit()==r.defense,"free choice")
		check(not r.choose_strategy(id) and r.last_loss==-1 and r.p.funds==0,"no repeat or charge")

func _ready() -> void:
	play()
	withdraw()
	randomize_drafts()
	solo()
	print("StrategyDraft checks: %d failures: %d"%[checks,faults])
	get_tree().quit(int(faults>0))
