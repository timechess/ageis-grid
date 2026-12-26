extends RefCounted

const Trait := preload("res://src/build/Modules.gd").Trait
const Goal := preload("res://src/build/Modules.gd").Goal
# Decisions use a snapshot plus the last few buttons the pilot pressed.
# Only an ace sees instantaneous trajectories. Equipment is frozen at launch.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Model := preload("FlightModel.gd")
const Sight := preload("PilotSight.gd")
const Tactics := preload("PilotTactics.gd")
const Rhythm := preload("PilotRhythm.gd")
const Grade := Rhythm.Grade
const Route := preload("PilotRoute.gd")
const Priority := {"H":4.5,"T":1.2,"L":1.0,"C":0.7,"S":0.55,"V":0.3,
	"orb":4.0,"pod":2.0,"buoy":2.4,"mirror":1.3,"knot":1.1,"mote":-2.8,
	"well":-2.8,"mine":-3.3,"pearl":1.5,"peg":1.0,"bell":1.0,"pendulum":2.1,
	"scale":-2.2,"vise":1.4,"shade":-1.4,"twin":-0.7}
const Z := Vector2.ZERO
var route := Route.new()
var tactics := Tactics.new()
var growth := preload("PilotGrowth.gd").new()
var pact: P
var capabilities := {}
var coast_side: int
var rhythm: Rhythm
var drift_fit := false
var profile_ram := false
var advanced_ram := false
var focus_id := 0
var focus_start := 0
var direction := Vector2.RIGHT
var throttle := false
var trigger := false
var ignite := false
var pulse := false
var venting := false
var last_dash := -999
var last_pulse := -999
var now := 0
var choice := ""
var target: Sight.Contact
var gun_line := Vector2.RIGHT
var hand := Vector2.RIGHT
var range_ := 0.0
var exposed_front := false
var can_ram := false
var can_dash := false
var best := INF
var next_dir := Vector2.RIGHT
var plan := ""
var thrust := false
var burst := false
var course_until := -1
var course_goal := Z
var commit := false

func setup(run: Run,tuning: Dictionary) -> void:
	route.tune = tuning.duplicate()
	pact = run.p.snapshot()
	coast_side = 1
	capabilities = run.capabilities()
	drift_fit = pact.active(P.FLAME) or capabilities.has(Trait.DRIFT)
	profile_ram = pact.active(P.RAM)
	advanced_ram = pact.advanced(P.RAM)

func _select() -> Sight.Contact:
	var at := route.origin
	var picked: Sight.Contact
	var high := -INF
	for c in route.view.ships:
		# Aim through the screen at the leader. Light hulls remain
		# hazards in the route planner and can intercept a shot.
		if c.guarded or c.kind in Sight.Sector.Light.TYPES: continue
		var delta := c.point-at
		var dist := delta.length()
		var value := float(Priority.get(c.kind,0.0))+growth.preference(route.view,c)
		# A novice follows the easy, visible hull and is reluctant to give
		# up a chase. Important interrupts and mandatory cover stay available.
		if rhythm.grade==Grade.ROOKIE and c.main:
			value += 1.0-dist/620.0
			if c.key==focus_id and now-focus_start<150: value += 2.1
		if route.precise:
			value -= maxf(0.0,dist-520)/360.0
			# A viable shot at the plasma ball cancels the entire beam.
			if c.kind=="orb" and c.threat: value += 4.0
			if c.main and c.kind in Sight.Sector.Stats.ELITE and c.threat: value += 1.6
			if c.weak and c.kind in Sight.Sector.BOSSES: value += 3.0
			if c.kind=="scale" and c.weak and not route.view.open_core:
				value += 4.4
			# A second ship on the same ray makes a beam worth lining up.
			if route.view.laser and dist>40:
				var axis := delta/dist
				for other in route.view.ships:
					if other==c or other.guarded: continue
					var q := other.point-at
					if q.dot(axis)>dist and absf(q.cross(axis))<other.radius:
						value += 1.7
						break
		if c.kind in ["mine","well","mote","knot"] and dist>475: continue
		if c.kind in ["mine","well"] and dist<235: value += 4.0
		if c.weak: value += 3.2
		if advanced_ram and route.view.shield>4:
			if c.kind=="scale" and c.weak: value += 4.6
			elif c.kind in Sight.Sector.BOSSES and dist<560: value += 2.5
		if c.main:
			value += 1.2+1.9*(1.0-c.hull)
			if c.hull<=0.2: value += 2.0
		if c.kind=="B" and not c.weak and c.face.dot(-delta.normalized())>0.28: value -= 2.4
		if c.threat==2 and c.hull<0.25: value += 2.6
		if c.key==focus_id:
			value += 1.3 if now-focus_start<96 else 0.85
			if capabilities.has(Trait.PIERCE) or pact.active(P.ETCH): value += 1.6
		value -= dist/530.0+absf(route.heading.angle_to(delta))*0.75
		# Prefer a clear shot over dumping more heat into an intervening hull.
		if c.main:
			for other in route.view.ships:
				if other==c or not other.main: continue
				var along := (other.point-at).dot(delta.normalized())
				if along>0 and along<dist and absf(delta.normalized().cross(other.point-at))<other.radius:
					value -= 1.9
					break
		if value>high:
			picked = c
			high = value
	if picked and picked.key!=focus_id:
		focus_id = picked.key
		focus_start = now
	return picked

func _intercept() -> Vector2:
	var pos := route.origin
	var v := route.velocity
	var wait := minf(0.33,absf(route.heading.angle_to(target.point-pos))/8.0)
	range_ = pos.distance_to(target.point+target.speed*route.delay)-target.radius
	exposed_front = target.kind=="B" and not target.weak and target.face.dot(target.point.direction_to(pos))>0.28
	if route.precise:
		wait = maxf(minf(0.10,route.view.shot_wait/60.0),maxf(0.0,wait-0.02))
		return lead(route.bounds(pos+v*wait,v),route.delay+wait)
	var shooter := route.bounds(pos+v*(0.046+wait*0.74),v)
	return lead(shooter,route.delay+wait+0.04)

# Shots stop at the edge. Aim at the target's projected position from
# the next reachable muzzle, including forward velocity inheritance.
func lead(shooter: Vector2,time: float) -> Vector2:
	var v := route.velocity
	var pt := target.point
	if route.view.laser:
		return shooter.direction_to(target.at(time))
	var drift := target.speed
	if rhythm.grade==Grade.ROOKIE and rhythm.slip==1 and rhythm.age<96: drift *= 0.32
	var travel := 0.0
	var cap := route.view.span*0.5
	for n in 3:
		var face := shooter.direction_to(pt)
		var muzzle := Model.MUZZLE_SPEED+Model.INHERIT*maxf(0,v.dot(face))
		if route.precise:
			travel = clampf((shooter.distance_to(pt)-32.0)/muzzle,0,0.91)
			pt = target.at(minf(0.96,time+travel)) if not target.path.is_empty() else target.at(minf(0.60,time+travel))
		else:
			travel = clampf((shooter.distance_to(pt)-target.radius-32.0)/muzzle,0,0.76)
			pt = target.point+drift*minf(0.68,time+travel)
		pt = pt.clamp(-cap,cap)
	return shooter.direction_to(pt) if shooter.distance_squared_to(pt)>4 else route.heading

func _try(action: String,dir: Vector2,move: bool,dash: bool,bias: float) -> void:
	if dir.is_zero_approx() or (dash and not can_dash): return
	if (move or dash) and not route.shelter and not route.obstacles.is_empty():
		var lining_up := can_ram and can_dash and action in ["pursue","turn","ram","approach"]
		if route.blocked(dir,target if lining_up else null): return
	var hand_turn := absf(hand.angle_to(dir))
	var lag := 0 if hand_turn<=0.34 else (1 if hand_turn<=1.35 else 2)
	var use_ram := can_ram and (action=="ram" or action=="approach")
	var angle := absf(gun_line.angle_to(dir))
	var weight := 0.56 if route.view.locked or venting or growth.annealing else (1.9 if route.view.rapid else 1.14)
	if route.passage and not target: weight = 0.0
	elif action=="gun":
		if route.precise:
			var clear := not route.passage and not profile_ram and not route.view.wants(Goal.HOT_COMBO) \
					and not route.view.wants(Goal.FUEL_DRIFT) and route.view.warnings.is_empty() and route.nearby<2
			bias -= 2.1 if clear else 1.1
		if route.precise and route.view.laser: bias -= 1.2
		if growth.safe and route.view.first_after_lock and route.view.wants(Goal.RECOVERY_SHOT): bias -= 1.8
		if growth.fire or growth.strict: bias -= 0.72
	var cost := bias+angle*weight+hand_turn*0.31
	if action==choice and direction.dot(dir)>0.82: cost -= 0.78
	if dash and route.view.fuel<39 and not pact.free_ignition(route.view.rapid): cost += 1.75
	if dash and growth.reserve_fuel and not threatened_soon(): cost += 4.5
	if cost>=best and not (use_ram and dash): return
	cost += route.risk(dir,move,dash,lag,use_ram,target,best-cost,action in ["counter","approach_star"])
	if cost>=best: return
	best = cost
	plan = action
	next_dir = dir
	thrust = move
	burst = dash and lag==0
	commit = dash and lag>0

func _shelter() -> void:
	var delta := route.goal-route.origin
	var dist := delta.length()
	var speed := route.velocity
	var aim := (delta-speed*0.42).normalized()
	var brake := -speed.normalized()
	var margin := Route.clearance(route.shelter,route.origin)-Route.BODY
	# Start turning to counter drift even if thrust would overshoot.
	_try("align",aim,false,false,-1.65)
	if margin>18 and speed.length()<65:
		_try("wait",gun_line,false,false,-5.0)
		return
	_try("cover",aim,true,false,-1.6)
	_try("cut",delta.normalized(),true,false,-0.9)
	if speed.length()>135: _try("brake",brake,true,false,-1.0)
	if dist>460 and margin<0: _try("escape",aim,false,true,-1.5)
	if speed.length()>540 and dist<speed.length()*0.40: _try("stop",brake,false,true,-0.7)

func threatened_soon() -> bool:
	return route.nearby>0 or not route.view.warnings.is_empty()

func _evade() -> void:
	# Give a crossing shot or a telegraphed beam its own escape vectors
	# regardless of the direction of the selected target.
	var axis := Z
	if route.shots.size():
		axis = (route.shots[0].speed-route.velocity).normalized()
	for z in route.view.warnings:
		if z.end<=route.delay or z.shape!=Route.Shape.RAIL or Route.clearance(z,route.origin)>165: continue
		axis = z.a.direction_to(z.b)
		break
	if axis==Z: return
	var across := axis.orthogonal()
	for side: int in [1,-1]:
		var slip := (across*side-route.velocity/1220.0).normalized()
		_try("dodge",slip,true,false,0.42)
		_try("dodge",slip,false,true,0.84)
	if route.velocity.length()>340:
		_try("reverse",-route.velocity.normalized(),false,true,1.36)

# Only widen the search when the intended shot or escape is hazardous.
# A narrow opening may require a small correction along the current aim.
func _find_gap() -> void:
	for i in 12:
		var steer := hand.rotated(TAU*i/12.0)
		_try("gap",steer,true,false,0.35)
		_try("gap",steer,false,true,0.95)
		if best<1.0: break

func _break_away() -> void:
	var hazard := route.collision
	if not hazard: return
	var out := (route.origin-hazard.point-hazard.speed*route.delay).normalized()
	var drift := route.velocity-hazard.speed
	if drift.dot(out)>=0 and route.origin.distance_to(hazard.point)>hazard.radius+Route.BODY+38: return
	_try("brake",out,true,false,-1.3)
	_try("retreat",out,false,true,-0.35)
	for side: int in [-1,1]:
		var slip := (out*0.44+out.orthogonal()*side-drift/1600.0).normalized()
		_try("peel",slip,true,false,-0.75)
		_try("peel",slip,false,true,0.0)

# The plume travels in the opposite direction to thrust. A burst below
# drift speed only produces one when Comet's jets have been upgraded.
func _exhaust(speed: float) -> void:
	var view := route.view
	var flame := pact.active(P.FLAME)
	var jet := pact.advanced(P.FLAME)
	if not can_dash or (not jet and speed<=340): return
	var free := flame and view.fuel>=39 and now-last_dash>=42
	if (free and route.nearby>0) or growth.intercept:
		for shot in route.shots:
			if not shot.blockable: continue
			var rel := shot.point+shot.speed*route.delay-route.origin
			var approach := shot.speed-route.velocity
			if rel.dot(approach)>=0 or Route.nearest(rel,approach*0.56)>pow(94.0+shot.radius,2): continue
			var intercept := rel.length()/(Sight.Sector.TrailRules.JET_SPEED+maxf(0,-shot.speed.dot(rel.normalized())))
			var out := -(rel+shot.speed*intercept).normalized()
			if jet or absf(out.angle_to(route.velocity))>0.65:
				_try("screen",out,false,true,-6.5)
				break
	if (free and not view.rapid and range_<540) or (growth.trail_hit and range_<360):
		var lead_time := clampf((range_+target.radius)/Sight.Sector.TrailRules.JET_SPEED,0.08,0.65)
		var away := (target.point+target.speed*(route.delay+lead_time)).direction_to(route.origin)
		if jet or absf(away.angle_to(route.velocity))>0.65:
			_try("trail",away,false,true,-6.0 if view.locked or venting else -5.1)

# Close for one decision at a time. Wait for a high-speed flyby to
# finish. A paid return cancels lateral motion and the rebound.
func _attack_run(closing: float, distance: float) -> void:
	var returning := route.return_left>0
	if not returning and route.view.shield<16: return
	if target.speed.length()>float(route.tune.boost_speed): return
	if range_>Route.BODY:
		var t := clampf((range_-Route.BODY)/maxf(470.0,closing),0.1,0.54)
		var toward := route.origin.direction_to(target.at(route.delay+t)-route.velocity*(0.45*t))
		_try("approach",toward,true,false,-6.7)
	if range_<=12 or range_>=(420.0 if returning else distance): return
	var travel := clampf(range_/maxf(540.0,closing+420),0.05,0.22)
	var drift := Z if returning else route.velocity*travel
	var intercept := route.origin.direction_to(target.at(route.delay+travel)-drift)
	_try("ram",intercept,false,true,-8.0 if returning else -2.0)

func _routes() -> void:
	var view := route.view
	var speed := route.velocity.length()
	var line := gun_line
	var close := range_<360
	var plume := growth.weave or (growth.trail_hit and close)
	var drifting := speed>335 and (drift_fit or plume) and now-last_dash>66
	if route.precise and threatened_soon() and speed>410 and view.fuel>46 and now-last_dash>60: drifting = true
	var chase := range_>860 and speed<610
	var drifting_in := route.velocity.dot(line)
	var threatened := threatened_soon()
	var lateral := absf(route.velocity.cross(line))
	var boss := target and target.kind in Sight.Sector.BOSSES
	best = INF
	plan = ""
	# Once the current drift clears the attack, use it to line up a
	# return shot. A long windup alone needn't interrupt a burst.
	var aim := -0.65 if speed>210 or close else 0.35
	if boss and speed>255 and route.nearby<3 and not view.warnings.is_empty() and not view.locked and not venting:
		aim -= 1.35
	_try("gun",line,false,false,aim)
	if route.shelter:
		_shelter()
		return
	if route.passage:
		if route.fold:
			var wing := route.fold
			var offset := route.origin-wing.pivot
			var along := wing.crease*signf(offset.dot(wing.crease))
			var edge := along.orthogonal()*cos(wing.opening)
			var back := -along*sin(wing.opening)
			for side: int in [-1,1]:
				var cut := back+edge*side
				_try("fold",cut,true,false,0.18)
				_try("fold",cut,true,true,0.48)
		if can_dash and now<=course_until: _try("turn",course_goal,false,true,-3.5)
		_evade()
		if speed>115: _try("brake",-route.velocity.normalized(),true,false,0.24)
		return
	if can_dash and not view.stars.is_empty():
		var counter := route.counter(hand)
		if counter!=Z:
			if route.capture:
				_try("counter",counter,false,true,-14.0)
			else:
				_try("approach_star",counter,true,false,-9.0)
	_break_away()
	if view.intro or not target: return
	if rhythm.grade==Grade.ROOKIE:
		# Long straight chases and late, decisive breaks. Do not ask this
		# pilot to pursue a boost combo at the same time as evading.
		if range_>420 and speed<660 and not threatened:
			_try("chase",line,true,false,-3.1)
		if route.nearby>=2 and speed>200 and not close:
			_try("veer",line.orthogonal()*coast_side,true,false,-2.6)
		if not close and not threatened and not can_ram: return
	elif rhythm.grade==Grade.REGULAR and not can_ram and not drifting:
		# Set up a firing pass from medium range. Brake on approach and
		# keep a lateral escape vector instead of staying on the bow.
		if not threatened and range_>830 and drifting_in<320:
			_try("close_in",line,true,false,-2.4)
		elif threatened and view.warnings.is_empty() and lateral<210 and speed<510:
			_try("sidestep",line.orthogonal()*coast_side,true,false,-2.9)
			_try("sidestep",-line.orthogonal()*coast_side,true,false,-2.9)
	if threatened and (route.precise or not view.warnings.is_empty()): _evade()
	if rhythm.grade!=Grade.ROOKIE and (pact.active(P.FLAME) or growth.intercept or growth.trail_hit): _exhaust(speed)
	if rhythm.grade!=Grade.ROOKIE and growth.cross:
		var exit := growth.shortcut(route,target.point,hand)
		if exit!=Z:
			if growth.dash_wrap and can_dash:
				_try("cross",exit,false,true,-6.3)
			else:
				_try("cross",exit,true,false,-4.0 if growth.hot_exit else -2.4)
	if growth.dash and can_dash:
		var sweep := line.rotated(coast_side*(1.02 if close else 0.52))
		_try("ignition",sweep,false,true,-3.6)
	if now<=course_until and can_dash and course_goal!=Z:
		_try("turn",course_goal,false,true,-4.7)
	var closing := drifting_in-target.speed.dot(line)
	var ram_dist := clampf(134.0+0.14*closing,105.0,282.0)
	if can_ram and route.return_left>0: ram_dist = 355.0
	var prepare := can_ram and range_<670 and range_>ram_dist and drifting_in<680
	_try("pursue",line,true,false,-2.7 if prepare else (-1.5 if chase else 1.1))
	if can_ram and can_dash and advanced_ram and rhythm.grade!=Grade.ROOKIE and (boss or not target.main):
		_attack_run(closing,ram_dist)
	elif can_ram and can_dash and range_<=ram_dist and range_>22:
		var slide := Z if route.return_left>0 else route.velocity*0.09
		var hit := route.origin.direction_to(target.point+target.speed*(route.delay+0.12)-slide)
		_try("ram",hit,false,true,-4.6 if growth.impact or route.return_left>0 else -3.2)
	if view.gate.is_finite() and route.origin.distance_to(view.gate)<740:
		var gate := (view.gate-route.origin-route.velocity*0.24).normalized()
		_try("gate",gate,true,false,-2.7)
	var lead := 0.52 if exposed_front or range_>1000 else (-0.82 if close else -0.14)
	var prefer := 0.35
	if speed<255 or (boss and speed<390): prefer -= 3.15
	if lateral<195 and (threatened or boss): prefer -= 1.6
	if exposed_front: prefer -= 2.4
	if drifting: prefer -= 1.1
	if drift_fit and speed<425: prefer -= 1.15
	# A powered turn across the current velocity can lay a trail. Start
	# the mouse sweep before spending fuel, then re-check the exit.
	if drifting and can_dash:
		var sweep := route.velocity.normalized().orthogonal()
		if sweep.dot(line)<0: sweep = -sweep
		var bonus := 1.6 if plume else 0.0
		if growth.weave and view.wants(Goal.FUEL_DRIFT) and speed>=Model.PERFECT_DRIFT_SPEED and not growth.reserve_fuel:
			bonus += 1.4
		_try("curve",sweep,false,true,-4.2-bonus)
		_try("curve",-sweep,false,true,-3.9-bonus)
	for side: int in [coast_side,-coast_side]:
		var tangent := (line*lead+line.orthogonal()*side).normalized()
		var bias := prefer+(0.0 if side==coast_side else 0.26)
		_try("flank",tangent,true,false,bias)
		if can_dash and (threatened or drifting or close or exposed_front):
			var burn := -1.7 if drifting else (0.15 if boss or threatened else 1.6)
			if capabilities.has(Trait.DASH_COOL) and view.cool<pact.heat*0.4: burn -= 1.2
			if pact.advanced(P.FLAME) and close: burn -= 2.7
			_try("drift",tangent,false,true,bias+burn)
	if close or threatened:
		var away := (-line-route.velocity/1200.0).normalized()
		_try("break",away,true,false,-1.35 if close else 1.25)
		if close and drift_fit: _try("flame",away,false,true,-3.2)
	if speed>480 and threatened: _try("brake",-route.velocity.normalized(),true,false,1.45)

# Only a shielded ram ship can protect itself by burning on contact.
# Keep the key down for one more beat if the first burn ends too early.
func _contact_burn(v: Sight) -> bool:
	var c := route.collision
	if not profile_ram or not c or v.shield<=4 or (v.fuel<=0 and not pact.free_ignition(v.rapid)) or v.intro: return false
	if not can_dash and now-last_dash!=Rhythm.STEP: return false
	var delta := c.point+c.speed*route.delay-route.origin
	var step := (c.speed-route.velocity)*Route.DT
	return delta.dot(step)<0 and Route.nearest(delta,step)<pow(c.radius+Sight.Sector.RAM_RADIUS,2)

# Count liabilities before spending a shield twice. Cover the delay
# until the next input plus the cost of getting hit once.
func _can_spend(v: Sight) -> bool:
	var guard := minf(14.0,v.shield_max*0.28)
	if growth.conserve or route.shelter: return false
	var per_second := P.TIME_DRAIN if v.rapid else 0.0
	if not v.rapid and pact.advanced(P.HEAT): per_second += P.HEAT_DRAIN
	return v.shield-v.reserved > guard+per_second*(now-v.frame+Rhythm.STEP)/60.0

func _allow_fire(v: Sight,steady: bool,spare: bool) -> bool:
	if v.full_heat: return spare and steady and not exposed_front
	if v.rapid or pulse: return true
	var red := pact.active(P.HEAT)
	# Use fast restart to earn a recovery shot. Keep the gun hot through
	# an imminent crossing, without locking it just before the boundary.
	var restart := v.wants(Goal.RECOVERY_SHOT) and capabilities.has(Trait.FAST_RESTART) and not pact.advanced(P.HEAT)
	if growth.safe and (restart or growth.lining_up):
		venting = false
		return v.cool>=Model.SHOT_HEAT or (restart and steady)
	if growth.cool and v.heat_cycle and v.cool<0.4*v.heat_max: venting = true
	var resume := 0.42 if red and not growth.cool else growth.RESUME_AT
	if venting and v.cool>=v.heat_max*resume: venting = false
	if red:
		# Coast before the next burst would force a lock. With a safe shot
		# we may instead cash in a peak trigger or fire through the limit.
		var shots := ceili(v.peak_rate*(now-v.frame+Rhythm.STEP)/60.0)
		var through := pact.advanced(P.HEAT)
		var peak := (v.wants(Goal.DEEP_COOL) and not v.heat_cycle) or v.wants(Goal.RECOVERY_SHOT) or capabilities.has(Trait.FAST_RESTART)
		var can_peak := peak and (not through or v.shield-v.reserved>6.0)
		var finish := steady and (can_peak or (through and spare))
		if not finish and v.cool<Model.SHOT_HEAT*(shots+1): venting = true
		if growth.coast(v,steady): return false
	else:
		if not capabilities.has(Trait.FAST_RESTART) and v.cool<=15.0 and v.charge<96: venting = true
		if growth.cool and v.cool<=v.heat_max*growth.COAST_AT: venting = true
	return not venting

func _fire(gauges: Sight = null) -> void:
	_aimed_fire(gauges)
	var v := route.view
	if not target or v.intro or v.locked: return
	if v.full_heat:
		# Advanced Redline locks on release even with charge in reserve.
		if route.precise and not v.urgent and not v.recovered and v.wants(Goal.RECOVERY_SHOT) and capabilities.has(Trait.FAST_RESTART):
			trigger = false
		return
	if v.first_after_lock and v.wants(Goal.RECOVERY_SHOT): return
	if v.rapid:
		if route.precise and not v.first_after_lock:
			if v.follow_up or (v.pulse_barrage and absf(route.gun.angle_to(gun_line))<0.6):
				trigger = true
		return
	match tactics.phase:
		Tactics.Phase.REDLINE:
			if pulse: return
			if v.heat_cycle and not growth.lining_up:
				trigger = false
			elif v.cool>Model.SHOT_HEAT*2 and absf(route.gun.angle_to(gun_line))<0.4:
				trigger = true
		Tactics.Phase.STREAK:
			if not route.shelter and not pulse:
				if v.cool>v.heat_max*0.25:
					trigger = true
				elif v.cool>Model.SHOT_HEAT*2:
					var limit := atan2(target.radius+6.0,maxf(range_+target.radius,100.0))+0.04
					trigger = absf(route.gun.angle_to(gun_line))<limit and not exposed_front
		Tactics.Phase.VOLLEY:
			if v.cool>v.heat_max*0.4 and not venting and not v.first_after_lock:
				trigger = true
		Tactics.Phase.ANNEAL:
			if growth.lining_up and v.cool>Model.SHOT_HEAT*2 and route.precise: return
			trigger = false
			pulse = false
		Tactics.Phase.BEAM:
			if route.precise and v.follow_up and v.cool>v.heat_max*0.4 and not v.first_after_lock:
				trigger = true
			# A pulse would cancel the primed beam before the first shot.
			if v.anneal: pulse = false
		Tactics.Phase.BUILD_HEAT,Tactics.Phase.RESTART:
			if pulse and (v.cool>v.heat_max*0.60 or v.recovered): return
			pulse = false
			if not route.shelter and not exposed_front and not growth.conserve:
				trigger = tactics.keep_firing(now,trigger,v)

func _aimed_fire(gauges: Sight = null) -> void:
	var red := pact.active(P.HEAT)
	var v := gauges if red and gauges else route.view
	trigger = false
	pulse = false
	if v.rapid or v.locked: venting = false
	var time := pact.advanced(P.TIME)
	var expiring := time and v.rapid and v.pulse_left<=now-v.frame+Rhythm.STEP+1
	if not target or v.intro or v.locked:
		if time and v.rapid and now-last_pulse>=30:
			pulse = expiring or not capabilities.has(Trait.DEFER_DAMAGE)
		return
	var margin := atan2(target.radius+12.0,maxf(range_,110.0))+0.044
	var angle := absf(gun_line.angle_to(route.gun if route.precise else route.heading))
	var steady := angle<margin+0.10 and absf(gun_line.angle_to(direction))<0.34
	if route.precise or growth.strict:
		margin = atan2(target.radius+6.0,maxf(range_+target.radius,100.0))+0.026
		steady = angle<margin+0.03 and absf(gun_line.angle_to(direction))<0.18
	var rush := route.nearby>=4 and capabilities.has(Trait.PULSE_CLEAR)
	var ready := v.charge>=100 or (time and v.charge>=P.TIME_MIN and (v.cool<28 or v.charge>=52 or rush))
	var spare := _can_spend(v)
	if now-last_pulse>=30:
		if not v.rapid and not v.full_heat and ready and (steady or rush):
			# Freeze the gold band. An early burst would pin the reactor cold.
			pulse = not red or v.hot
		elif expiring:
			pulse = not steady or not spare or exposed_front
		elif time and v.rapid and route.shelter and not capabilities.has(Trait.DEFER_DAMAGE):
			pulse = true
	var meter := gauges if gauges else v
	var recovery := meter.first_after_lock and route.view.wants(Goal.RECOVERY_SHOT) and not meter.urgent
	if recovery and (not steady or angle>margin or absf(meter.gun.angle_to(gun_line))>margin): return
	# Paid Fold rounds reset shield regeneration. Advanced Fold is free below half.
	if growth.conserve and v.shield>=v.shield_max*0.35 and not pulse and not v.rapid \
			and pact.active(P.FOLD) and not pact.advanced(P.FOLD):
		return
	if not _allow_fire(v,steady,spare): return
	if not v.rapid and not pulse and pact.active(P.FOLD) and not pact.advanced(P.FOLD) and can_ram and v.shield<=5 and range_<250: return
	trigger = steady or (angle<margin and not exposed_front)
	if not route.precise: return
	var turn := absf(direction.angle_to(gun_line))
	var leaving := turn>0.45 and range_>300
	if leaving: trigger = false
	# Preserve the approach for rams and the accuracy required by streaks.
	if not profile_ram and not recovery and not exposed_front and not v.full_heat and not growth.strict and not v.wants(Goal.HOT_COMBO):
		# Aim for the next available round, not the heading at the start of this beat.
		var wait := minf(v.shot_wait,Rhythm.STEP-1)/60.0
		var gap := route.gun.angle_to(gun_line)
		var closing := clampf(v.yaw*wait*signf(gap),0.0,angle)
		if turn<0.18 and angle-closing<margin+0.075:
			trigger = true
		elif leaving:
			trigger = v.shot_wait<=1 and angle<margin
		if not trigger and tactics.phase==Tactics.Phase.AIM and turn>0.3:
			trigger = _crossfire(v)

# Keep the original target and exit heading. A second enemy crossing the
# muzzle can be hit during a turn without spending a beat retargeting.
func _crossfire(v: Sight) -> bool:
	if v.shot_wait>1 or v.ships.size()<2 or route.shelter or v.first_after_lock: return false
	if not v.rapid and (pact.active(P.FOLD) or v.cool<v.heat_max*0.5): return false
	var dt := (1+v.shot_wait)/60.0
	var ray := v.gun.rotated(v.yaw*dt)
	var origin := route.origin+route.velocity*dt
	var speed := Model.MUZZLE_SPEED+Model.INHERIT*maxf(0,route.velocity.dot(ray))
	for c in v.ships:
		if c==target or c.guarded or not c.main: continue
		var length := (c.point-origin).dot(ray)
		if length<60 or length>900: continue
		var hit := c.at(dt if v.laser else dt+(length-32.0)/speed)-origin
		if hit.dot(ray)>0 and absf(ray.cross(hit))<c.radius*0.80: return true
	return false

# Keep the same navigation and collision checks. A missed burst, late
# lead or early ignition gets one short window before the pilot corrects.
func _mistake(v: Sight) -> void:
	if not target or route.shelter or rhythm.age>=96: return
	if v.wants(Goal.RECOVERY_SHOT) and (v.locked or v.first_after_lock): return
	if rhythm.slip==0 and not v.locked and not v.full_heat and absf(gun_line.angle_to(route.heading))<0.35:
		trigger = true
	elif rhythm.slip==2 and not can_dash and throttle and now-last_dash>42 and v.fuel<13:
		ignite = true

func decide(v: Sight,frame: int,history: Array[Dictionary],mouse: Vector2,segment: Rhythm,gauges: Sight) -> void:
	rhythm = segment
	route.precise = rhythm.grade==Grade.ACE
	now = frame
	if tactics.begin(rhythm.grade,now):
		# A new pilot inherits the ship, never a stale dash or trigger commitment.
		course_until = -1
		venting = false
		growth.annealing = false
	route.project(v,frame,history)
	route.threats()
	growth.read(route)
	hand = mouse.normalized() if mouse.length_squared()>1.0 else route.heading
	target = _select()
	gun_line = _intercept() if target else route.heading
	var closeout := target!=null and v.ships.size()==1 and target.hull<=0.20
	tactics.plan(v,pact,capabilities,not route.shelter and not route.passage and route.nearby<3,closeout)
	var reserve := 0.0 if pact.free_ignition(gauges.rapid) else Model.IGNITION*pact.cost+3
	can_dash = now-last_dash>=(12 if route.precise else 18) and v.fuel>=reserve
	# A hesitant pilot delays a burn, but still brakes for nearby hulls.
	if rhythm.grade==Grade.ROOKIE and rhythm.slip==2 and rhythm.age<60 and route.nearby and not route.shelter and not route.collision:
		can_dash = false
	can_ram = not v.intro and profile_ram and v.shield>4 and not growth.conserve and target!=null
	if can_ram and not target.main:
		can_ram = advanced_ram and target.kind=="scale" and target.weak
	# The current cockpit can veto an unaffordable run. The target still
	# comes from the delayed observation.
	if can_ram and advanced_ram:
		can_ram = gauges.shield>4
		can_dash = can_dash and gauges.fuel>=reserve
	ignite = false
	pulse = false
	trigger = false
	throttle = false
	# The next formation enters while the ship still carries the previous
	# wave's momentum. Steer clear before the collision window opens.
	if v.intro:
		course_until = -1
		if not route.collision:
			direction = gun_line
			choice = "line_up"
			_fire(gauges)
			if pulse: last_pulse = now
			return
	gun_line = gun_line.rotated(rhythm.bias)
	_routes()
	if best>5.0 and not route.shelter and (route.precise or not v.warnings.is_empty()): _find_gap()
	direction = next_dir
	choice = plan
	# Re-aim at the next sighting before spending fuel on a moving hull.
	if commit and plan=="ram" and advanced_ram:
		course_until = -1
	elif commit and plan!="turn":
		course_goal = next_dir
		course_until = now+18
	elif burst or route.shelter or route.passage:
		course_until = -1
	throttle = thrust and absf(route.heading.angle_to(direction))<1.20
	if throttle and not can_dash and route.blocked(route.heading,null): throttle = false
	ignite = burst
	_fire(gauges)
	if rhythm.grade==Grade.ROOKIE and not v.intro: _mistake(v)
	if pulse: last_pulse = now
	if not ignite and _contact_burn(v): ignite = true
	if ignite and now-last_dash!=Rhythm.STEP: last_dash = now
