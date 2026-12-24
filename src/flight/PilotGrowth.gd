extends RefCounted

const Goal := preload("res://src/build/Modules.gd").Goal
# Turn the pilot's own reward opportunities into preferences. These can
# choose between playable lines. They never assign a layer or a combat hit.
const Route := preload("PilotRoute.gd")
const Sight := Route.Sight
const Model := Sight.Sector.Model
const COAST_AT := 0.24 # remaining heat capacity
const RESUME_AT := 0.61
var focus := false
var strict := false
var weave := false
var intercept := false
var trail_hit := false
var cross := false
var dash_wrap := false
var hot_exit := false
var lining_up := false
var reserve_fuel := false
var dash := false
var impact := false
var conserve := false
var cool := false
var annealing := false
var fire := false
var safe := false

func read(route: Route) -> void:
	var v := route.view
	var threats := route.nearby
	var committed := v.urgent or v.armor+v.shield<40 or threats>=3 or route.shelter!=null
	for z in v.warnings:
		if Route.clearance(z,route.origin+route.velocity*0.22)<Route.BODY+110:
			committed = true
			break
	var last := v.ships.size()==1 and v.ships[0].hull<=0.2
	safe = not committed and not last and not v.goals.is_empty()
	focus = safe and (v.wants(Goal.FOCUS) or v.wants(Goal.MARK) or v.wants(Goal.FINISH_MARKED))
	strict = safe and (v.wants(Goal.FOCUS) or v.wants(Goal.HOT_COMBO))
	cool = safe and (v.wants(Goal.COOL) or v.wants(Goal.DEEP_COOL) or v.wants(Goal.HOT_COMBO) or v.wants(Goal.DRIFT_COOL))
	if not cool or v.locked or v.rapid or v.cool>=RESUME_AT*v.heat_max: annealing = false
	fire = safe and (v.wants(Goal.FIRE) or (v.wants(Goal.SHIELDED_FIRE) and v.shield>0)
			or (v.wants(Goal.HOT_COMBO) and v.cool<=v.heat_max*0.25))
	conserve = safe and v.recovering
	var spare := safe and v.fuel>=39
	impact = spare and v.shield>=24 and (v.wants(Goal.RAM) or (v.wants(Goal.DRIFT_RAM) and (v.drifted or v.wrapped)))
	dash = spare and v.shield>8 and (v.wants(Goal.SHIELDED_DASH) or (v.wants(Goal.DODGE) and threats>0))
	intercept = spare and threats>0 and (v.wants(Goal.INTERCEPT) or v.new_trick("block"))
	trail_hit = spare and v.trail_reward
	# Budget the initial ignition and one beat of sustained thrust.
	reserve_fuel = safe and v.wants(Goal.FUEL_DRIFT) and v.fuel<=v.fuel_max*0.5+23
	weave = spare and (v.wants(Goal.DRIFT) or (v.wants(Goal.FUEL_DRIFT) and not reserve_fuel) or v.new_trick("drift") or v.new_trick("perfect")
			or (v.wants(Goal.CHAIN_DRIFT) and v.trail) or (v.wants(Goal.RAPID_DRIFT) and v.rapid) or (v.wants(Goal.LOW_SHIELD_DRIFT) and v.shield<v.shield_max*0.5)
			or (v.wants(Goal.WRAP_DRIFT) and v.wrapped) or (v.wants(Goal.HOT_DRIFT) and v.cool<=v.heat_max*0.25) or (v.wants(Goal.DRIFT_COOL) and v.cool<=v.heat_max*0.7) or intercept)
	dash_wrap = spare and not reserve_fuel and not v.mirror and v.wants(Goal.DASH_WRAP)
	hot_exit = safe and not v.mirror and v.wants(Goal.HOT_WRAP) and v.cool<=0.25*v.heat_max
	lining_up = safe and not v.mirror and v.wants(Goal.HOT_WRAP) and v.cool<=0.40*v.heat_max and nearing_edge(route)
	if lining_up:
		# Do not vent below the required heat before we reach the seam.
		cool = false
		annealing = false
		fire = true
	cross = safe and not v.mirror and (v.new_trick("wrap")
			or (v.wants(Goal.WRAP_DRIFT) and not v.wrapped and spare) or hot_exit or dash_wrap)

# During Redline, catch a turn between bursts. Leave heat for a late
# round and finish any full-heat or sustained-fire payout first.
func coast(v: Sight,steady: bool) -> bool:
	if cool and v.heat_cycle and not v.full_heat and v.cool<0.4*v.heat_max: annealing = true
	if cool and not steady and v.cool>=7 and v.cool<=v.heat_max*COAST_AT and not v.wants(Goal.DEEP_COOL) and not v.wants(Goal.HOT_COMBO):
		annealing = true
	return annealing

func preference(v: Sight,c: Sight.Contact) -> float:
	if not safe or not c.main: return 0.0
	var points := 0.0
	if c.key==v.focus and focus: points += 1.1
	if v.wants(Goal.MARK) and c.marks in [4,5,8,9]: points += 1.35
	if v.wants(Goal.FINISH_MARKED) and c.marks>0 and c.hull<0.4: points += 1.8
	return points

func nearing_edge(route: Route) -> bool:
	for axis in 2:
		var travel := route.velocity[axis]*signf(route.origin[axis])
		var remaining := route.view.span[axis]*0.5-absf(route.origin[axis])-Model.Tuning.ENTRY
		if travel>220 and remaining>0 and remaining<travel*0.45: return true
	return false

# Take an exit already on course. Never circle back to farm a boundary.
func shortcut(route: Route,target: Vector2,hand: Vector2) -> Vector2:
	var pos := route.origin
	var speed := route.velocity
	var span := route.view.span
	var impulse := float(route.tune.impulse)
	var period := Model.Tuning.flight_span(span)
	for axis in 2:
		var side := signf(pos[axis])
		var travel := speed[axis]*side
		if travel<220.0: continue
		var distance := span[axis]*0.5-absf(pos[axis])-Model.Tuning.ENTRY
		var powered := travel+hand[axis]*side*impulse
		if dash_wrap:
			if distance<=0: continue
			# If the current aim can carry us across this beat, turn after ignition.
			if distance<=powered*0.1 and powered>220: return hand
			if distance<travel*0.1: continue
			if distance<minf(180,travel*0.22+impulse*0.1): return speed.normalized()
			continue
		if distance>minf(230,travel*0.30): continue
		if distance<=powered*Route.DT and powered>220: return hand
		var jump := Vector2.ZERO
		jump[axis] = period[axis]*side
		if (pos-jump).distance_to(target)>pos.distance_to(target)+140: continue
		return (jump.normalized()+speed.normalized()).normalized()
	return Vector2.ZERO
