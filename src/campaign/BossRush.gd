extends RefCounted

# The fight index owns the shuffle and the attack bonus. No campaign score,
# endless repopulation or port rewards are involved in a circuit.
const Plan := preload("Voyage.gd")
const BOSSES := Plan.Stats.BOSSES
var cleared := 0
var order: Array[String] = []
var practice := false
var finished := false
var hull_at_entry := 100.0
var losses: Array[float] = []

func circuit() -> int:
	return cleared/BOSSES.size()+1

func position() -> int:
	return cleared%BOSSES.size()

func prepare_ship(run: Variant) -> void:
	run.mode = Plan.Mode.RUSH
	run.rush = self
	run.difficulty = Plan.NORMAL
	run.rescues = 0
	run.wave = 4
	run.p.lock_layers = true
	run.rebuild()
	run.cache_launch(run.p.layers.duplicate())

func start(run: Variant,opponent := "",round_number := 1) -> void:
	prepare_ship(run)
	practice = opponent in BOSSES
	if practice:
		cleared = (maxi(1,round_number)-1)*BOSSES.size()
		order.append(opponent)
	next_fight(run)

func next_fight(run: Variant) -> void:
	if position()==0 and not practice and (cleared>0 or order.is_empty()):
		var bag := BOSSES.duplicate()
		order.clear()
		losses.clear()
		while not bag.is_empty():
			order.append(bag.pop_at(run.fleet_rng.randi_range(0,bag.size()-1)))
	hull_at_entry = run.transition.get("armor",run.p.armor)
	run.voyage = Plan.new(4,run.fleet_rng,order[position()],null,0,circuit()-1,{},Plan.NORMAL,Plan.Mode.RUSH)
	finished = false

func finish(run: Variant,ship: Variant,duel: Variant) -> void:
	if finished: return
	finished = true
	losses.append(maxf(0,hull_at_entry-duel.armor))
	if duel.armor<=0 or practice: return
	cleared += 1
	run.capture_resources(ship,duel)
	run.transition.protection = duel.protected_ticks
