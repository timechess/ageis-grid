extends "res://src/app/Game.gd"

const Field := preload("PilotField.gd")
var trial_seed := 0
var window := 0
var fired := 0
var laser_hits := 0
var triggers := {}
var initial_gains := {}
var initial_uses := {}
var loadout_goals := {}
var goals := {}
var active_ticks := 0
var locked_ticks := 0
var burst_ticks := 0
var burn_time := 0

func _new_sector() -> Sector:
	var field := Field.new()
	field.schedule.seed = trial_seed
	field.deadline = window
	return field

# A test run must never commit a profile even on an unexpected defeat.
func _finish_combat() -> void:
	pass

func begin_auto_flight() -> void:
	super.begin_auto_flight()
	fired = 0
	laser_hits = 0
	active_ticks = 0
	locked_ticks = 0
	burst_ticks = 0
	burn_time = 0
	triggers = {}
	initial_gains = campaign.gains.duplicate()
	initial_uses = campaign.uses.duplicate()
	goals.clear()
	loadout_goals.clear()
	for n: int in campaign.owners:
		if Run.DATA[n].has("goal"): loadout_goals[n] = Run.DATA[n].goal

func _fire_salvo(pre: Vector2,shielded: bool,hot: bool) -> void:
	fired += ship.salvo.size()
	super._fire_salvo(pre,shielded,hot)
	if ship.overloaded() and ship.heat<ship.pacts.heat*0.75: triggers[128] = true
	if fx.drift_rounds()>0: triggers[41] = true
	if fx.heat.last_sparks==tick: triggers[72] = true
	if duel.pulse>0: triggers[56] = true

func sample_effects() -> void:
	if pilot.decided==tick-1 and pilot.active:
		for n: int in loadout_goals:
			if pilot.brain.route.view.wants(loadout_goals[n]): goals[n] = int(goals.get(n,0))+1
	if hits>0 or laser_hits>0: triggers[166] = true
	if (sector as Field).far>0: triggers[106] = true
	if ship.sustaining: burst_ticks += 1
	if fx.live_fire: burn_time += 1
	if duel.pulse>0: active_ticks += 1
	if ship.locked:
		locked_ticks += 1
		triggers[92] = true
	if fx.wheel_at==tick: triggers[23] = true
	if fx.flight.opening_hits>0: triggers[103] = true
	if fx.flight.deferred>0: triggers[76] = true
	if fx.flight.cooldown.has(119): triggers[119] = true
	if fx.flight.bubble_until>tick: triggers[109] = true
	if fx.guns.wing_start==tick: triggers[74] = true
	if not fx.dials.is_empty(): triggers[88] = true
	if fx.cooldown.has(86): triggers[86] = true
	for unit in sector.units:
		if unit.etch.stacks>10: triggers[55] = true
	for segment in trail.segments:
		if segment.residual>0 and segment.durability==0: triggers[129] = true
	# Count each cannon launch at most once, including piercing replacements.
	# Extra beams, reflected damage, side guns and damage ticks do not enter accuracy.
	for ray: Dictionary in fx.rays:
		if ray.end-ray.life!=tick: continue
		if ray.kind==101 and ray.has("contacts"):
			triggers[85 if tick<fx.guns.pierce_end else 101] = true
			if not ray.contacts.is_empty(): laser_hits += 1
		elif ray.kind>0:
			if ray.kind==93 and not fx.cooldown.has(93): continue
			triggers[ray.kind] = true

func observed(ids: Array) -> Dictionary:
	var effects := {}
	for id: int in ids:
		var layers: int = campaign.gains.get(id,0)-initial_gains.get(id,0)
		var calls: int = campaign.uses.get(id,0)-initial_uses.get(id,0)
		var seen := triggers.has(id)
		if Run.DATA[id].kind=="叠层":
			seen = layers>0
			if id==125:
				var partner := campaign.at(campaign.local_partner(id))
				seen = campaign.uses.get(partner,0)>Run.DATA[partner].cap
		if id==169: seen = fx.terminal.shots.has(id)
		effects[id] = {"seen":seen,"layers":layers,"uses":calls,"decisions":goals.get(id,0)}
	return effects
