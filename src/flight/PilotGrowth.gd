extends RefCounted

# Turn the pilot's own reward opportunities into preferences. These can
# choose between playable lines. They never assign a layer or a combat hit.
const Route := preload("PilotRoute.gd")
const Sight := Route.Sight
const Model := Sight.Sector.Model
const COAST_AT := 0.24 # remaining heat capacity
const RESUME_AT := 0.61
var focus := false
var strict := false
var sustain := 0
var weave := false
var intercept := false
var trail_hit := false
var cross := false
var dash := false
var impact := false
var conserve := false
var cool := false
var annealing := false
var fire := false
var diversify := false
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
	focus = safe and (v.wants(24) or v.wants(43) or v.wants(65))
	strict = safe and (v.wants(24) or v.wants(49))
	diversify = safe and v.rapid and v.wants(48)
	sustain = 240 if safe and v.wants(33) else (180 if safe and v.wants(64) else 0)
	cool = safe and v.wants(31)
	if not cool or v.locked or v.rapid or v.cool>=RESUME_AT*v.heat_max: annealing = false
	fire = safe and (v.wants(1) or v.wants(15) or (v.wants(30) and v.shield>0)
			or (v.wants(38) and v.rapid) or (v.wants(46) and v.hot) or v.wants(67))
	conserve = safe and v.recovering
	var spare := safe and v.fuel>=39
	impact = spare and v.shield>=24 and (v.wants(47) or (v.wants(69) and v.drifted) or v.new_trick("ram"))
	dash = spare and v.shield>8 and (v.wants(2) or (v.wants(32) and threats>0))
	intercept = spare and threats>0 and (v.wants(17) or v.wants(29) or v.wants(39) or v.wants(66) or v.new_trick("block"))
	trail_hit = spare and (v.wants(10) or v.wants(34))
	weave = spare and (v.wants(5) or (v.wants(78) and v.fuel>v.fuel_max*0.5+23) or v.new_trick("drift")
			or (v.wants(44) and v.trail) or (v.wants(54) and v.rapid) or (v.wants(57) and v.shield<v.shield_max*0.5)
			or (v.wants(60) and v.wrapped) or (v.wants(80) and v.hot) or intercept)
	cross = safe and not v.mirror and (v.new_trick("wrap") or (v.wants(11) and spare) or (v.wants(53) and v.rammed)
			or (v.wants(60) and not v.wrapped and spare) or (v.wants(84) and v.trail) or (v.wants(113) and v.cool<=0.25*v.heat_max))

# During Redline, catch a turn between bursts. Leave heat for a late
# round and finish any full-heat or sustained-fire payout first.
func coast(v: Sight,steady: bool) -> bool:
	if cool and not steady and v.cool>=7 and v.cool<=v.heat_max*COAST_AT and not v.wants(19) and not v.wants(46):
		annealing = true
	return annealing

func preference(v: Sight,c: Sight.Contact) -> float:
	if not safe or not c.main: return 0.0
	var points := 0.0
	if c.key==v.focus and focus: points += 1.1
	if v.wants(43) and c.marks in [4,5,8,9]: points += 1.35
	if v.wants(65) and c.marks>0 and c.hull<0.4: points += 1.8
	if diversify and not c.timed: points += 1.7
	if v.wants(77) and c.marks>=2 and c.key!=v.focus:
		for other in v.ships:
			if other.key==v.focus and other.marks>=2:
				points += 2.0
				break
	return points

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
		if distance>minf(230,travel*0.30): continue
		# A crossing already within a single press doesn't need a U-turn.
		var powered := travel+hand[axis]*side*impulse
		if distance<=powered*Route.DT and powered>220: return hand
		var jump := Vector2.ZERO
		jump[axis] = period[axis]*side
		if (pos-jump).distance_to(target)>pos.distance_to(target)+140: continue
		return (jump.normalized()+speed.normalized()).normalized()
	return Vector2.ZERO
