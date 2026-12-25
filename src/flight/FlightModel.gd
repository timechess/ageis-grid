extends RefCounted

const Tuning := preload("FlightTuning.gd")
const DT := 1.0/60.0
const SECTOR := 8192.0
const IGNITION := 18.0
const REFUEL_WAIT := 30
const REFUEL_RATE := 15.0
const RESERVE := 5.0
const MUZZLE_SPEED := 1480.0
const INHERIT := 0.4
const HOLD_DRAIN := 38.0
const DRIFT_SPEED := 300.0
const PERFECT_DRIFT_SPEED := 400.0
const TURN_WINDOW := 12
const DRIFT_WINDUP := 6
const DRIFT_FLASH := 9
const DRIFT_STEPS := 36
const COOL_RATE := 45.0
const COOL_WAIT := 12
const LOCK_STEPS := 186
const SHOT_HEAT := 4.0
const REBOUND_STEPS := 21
const BUFFER := 6
const COOLDOWN := 8
const Pacts := preload("res://src/build/Pacts.gd")
var pacts := Pacts.new()
var bridge_active := false

func fuel_cost() -> float:
	return pacts.cost
var budget := 0.0
var spent := 0.0
# Per-step receipts. Forced venting, refunds and borrowed fuel do not
# advance natural cooling or fuel-spend modules.
var cooled := 0.0
var fuel_spent := 0.0
var heat_waivers := 0
var high_salvo: Array[bool] = []
var lock_steps := LOCK_STEPS
var fire_interval_scale := 1.0
var interval_error := 0.0
var salvo: Array[float] = []
var hot_start := -1
var full_start := -1 # First round fired after reaching the cap, for the tracer.

func equip(build: Pacts) -> void:
	if pacts.heat_resized.is_connected(_rescale_heat): pacts.heat_resized.disconnect(_rescale_heat)
	pacts = build
	bridge_active = false
	pacts.heat_resized.connect(_rescale_heat)
	energy = build.heat
	lock_steps = LOCK_STEPS
	spent = 0
	locked = false
	quiet = 0
	fuel = build.fuel

func _rescale_heat(old_limit: float, new_limit: float) -> void:
	# A coolant stack must not create heat, re-arm a threshold or end overdrive.
	energy = clampf(energy/old_limit,0.0,1.0)*new_limit

var tune := Tuning.profile(0)
var gun := Vector2.RIGHT
var buffered := Vector2.ZERO
var buffer_left := 0
var turn_sign := 1.0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var rebound := Vector2.ZERO
var rebound_left := 0
var aim := Vector2.RIGHT
var heading := Vector2.RIGHT
var yaw := 0.0
var thrust := Vector2.ZERO
var exhaust_dir := Vector2.LEFT
var reversing := false
var boost_dir := Vector2.ZERO
var sustaining := false
var paid_thrust := false
var boost_cd := 0
var fuel_delay := 0
var fuel := Pacts.TANK
var fuel_debt := 0.0
var shot_velocity := Vector2.ZERO
var energy := Pacts.HEAT_CAPACITY
var heat: float:
	get: return pacts.heat-energy
var perfect_turn := false
var drift_ready := false
var drift_windup := 0
var drift_left := 0
var drift_count := 0
var turns: Array[float] = []
var powered_entries: Array[Vector2] = []
var locked_ticks := 0
var dry_ticks := 0
var fire_cd := 0
var quiet := 0
var locked := false
var shot := false
var boosted := false
var burst := 0.0

func _gap() -> float:
	var gap := heading.angle_to(aim)
	if absf(gap)>PI-0.015:
		return absf(gap)*turn_sign
	return gap

func _turn(look: Vector2) -> void:
	if look.length_squared()>0.0001: aim = look.normalized()
	var gap := _gap()
	var a := deg_to_rad(tune.angular)
	var increment := a*DT
	var safe := sqrt(0.25*increment*increment+2*a*absf(gap))-0.5*increment
	var target := signf(gap)*minf(deg_to_rad(tune.turn),safe)
	yaw = move_toward(yaw,target,increment)
	if absf(yaw)>0.001: turn_sign = signf(yaw)
	if absf(yaw)<=increment and (absf(gap)<0.0001 or (yaw*gap>0 and absf(yaw)*DT>=absf(gap))):
		heading = aim
		yaw = 0
	else:
		heading = heading.rotated(yaw*DT).normalized()
	var servo := deg_to_rad(5.0) if tune.gimbal else 0.0
	gun = heading.rotated(clampf(_gap(),-servo,servo))

func _clear_turn() -> void:
	drift_windup = 0
	turns.clear()
	powered_entries.clear()

func cancel_input() -> void:
	_clear_turn()
	buffered = Vector2.ZERO
	buffer_left = 0
	sustaining = false
	burst = 0

# The contact impulse is part of the observed velocity (aim prediction,
# projectile inheritance and sweeps), but must not become a long reverse glide.
func rebound_from_hull(inward: Vector2) -> void:
	var closing := maxf(0.0,vel.dot(inward))
	var incidence := closing/maxf(vel.length(),1.0)
	var speed := minf(1060.0,580.0+0.32*closing)*smoothstep(0.0,0.72,incidence)
	rebound = -inward*speed
	rebound_left = REBOUND_STEPS
	vel = vel.slide(inward)+rebound
	cancel_input()
	drift_left = 0
	drift_ready = false

func _drive_axis(drive: Vector2) -> Vector2:
	# Use one orthogonal frame when combining the bow and lateral jets.
	reversing = drive.y>0
	var axis := aim
	if drive.y<0:
		axis = heading.rotated(_gap()*0.5) if drive.x!=0 else heading
	var side := Vector2(-axis.y,axis.x)
	return (axis*maxf(0,-drive.y)+(side*drive.x-axis*maxf(0,drive.y))*float(tune.aux)).limit_length(1.0)

func ignition_funded(rapid: bool) -> bool:
	return pacts.free_ignition(rapid) or (fuel_debt==0 and fuel>=IGNITION*fuel_cost()-RESERVE)

func can_ignite(rapid := false) -> bool:
	return boost_cd==0 and ignition_funded(rapid)

func _ignition(impulse: Vector2, held: bool, rapid: bool) -> void:
	boost_cd = maxi(0,boost_cd-1)
	if not held: sustaining = false
	if impulse!=Vector2.ZERO and not sustaining:
		buffer_left = BUFFER
		buffered = impulse.normalized()
	if buffer_left>0:
		if can_ignite(rapid):
			# Waive only the pulse. Neither erase earlier debt nor book phantom spend.
			if not pacts.free_ignition(rapid):
				var price := IGNITION*fuel_cost()
				fuel_debt = maxf(0,price-fuel)
				fuel_spent += minf(fuel,price)
				fuel = maxf(0,fuel-price)
			boosted = true
			boost_dir = buffered
			vel += boost_dir*float(tune.impulse)
			boost_cd = COOLDOWN
			buffer_left = 0
			sustaining = held and fuel>0
		else:
			buffer_left -= 1
	paid_thrust = false
	burst = 1.0 if boosted else 0.0
	if sustaining:
		if not boosted: boost_dir = aim
		var cost := minf(fuel,HOLD_DRAIN*fuel_cost()*DT)
		fuel_spent += cost
		fuel -= cost
		paid_thrust = cost>0
		burst = cost/(HOLD_DRAIN*fuel_cost()*DT)
	if sustaining or boosted: fuel_delay = REFUEL_WAIT
	elif fuel_delay>0: fuel_delay -= 1
	else:
		refuel(REFUEL_RATE*DT)

func refuel(amount: float) -> float:
	var paid := minf(fuel_debt,amount)
	fuel_debt -= paid
	var before := fuel
	fuel = minf(pacts.fuel,fuel+amount-paid)
	return paid+fuel-before

func _integrate(drive: Vector2) -> void:
	var axis := _drive_axis(drive)
	var speed := vel.length()
	var along := vel.normalized()
	var accel := -vel*(float(tune.linear)+float(tune.quadratic)*speed)
	var cap: float = tune.boost_speed if sustaining else tune.speed
	# Soft limits taper powered flight. Coasting keeps the momentum of a burn.
	var base := float(tune.accel)
	if sustaining:
		accel -= along*maxf(0.0,speed-cap)*8.0
	elif axis.dot(along)>0.0:
		# Releasing Shift while holding W must never brake harder than coasting.
		accel -= along*minf(base,maxf(0.0,speed-cap)*5.0)*axis.dot(along)
	var jets := axis*base
	if rebound_left>0 and not sustaining and not boosted:
		# Ease back in only the component still pushing into the obstacle.
		var axis_out := rebound.normalized()
		var inward := minf(0.0,jets.dot(axis_out))
		jets -= axis_out*inward*smoothstep(0.0,540.0,rebound.length())
	if axis!=Vector2.ZERO:
		var forward := axis.normalized()
		var braking := maxf(0.0,-jets.dot(along))*(float(tune.brake)-1.0)
		jets -= along*minf(braking,speed/DT)
		jets -= vel.slide(forward)*float(tune.lateral)
	if sustaining:
		# The main engine supplies base thrust even without WASD.
		jets += boost_dir*(float(tune.boost_accel)+(base if axis==Vector2.ZERO else 0.0))*burst
	thrust = boost_dir if boosted else (jets/base).limit_length(1.0)
	vel += (accel+jets)*DT
	if axis==Vector2.ZERO and not sustaining and vel.length_squared()<4: vel = Vector2.ZERO
	if fuel<=0: sustaining = false

# Measure cursor rotation independently of screen wrapping and ship motion.
func _drift(before: Vector2, turn: float) -> void:
	turns.append(turn)
	if turns.size()>TURN_WINDOW: turns.pop_front()
	drift_left = maxi(0,drift_left-1)
	# Only powered steps can start a drift. Keep a rolling window
	# so a sustained turn can straddle any two simulation ticks.
	powered_entries.append(before if burst>0 else Vector2.ZERO)
	if powered_entries.size()>TURN_WINDOW: powered_entries.pop_front()
	drift_ready = drift_left>0
	if drift_ready or rebound_left>0: return
	# A qualifying tap reserves a normal drift. Keep sampling the cursor
	# for six ticks even if Shift was released, without buying more thrust.
	var pending := drift_windup>0
	if pending:
		drift_windup -= 1
	elif burst<=0 or vel.length()<DRIFT_SPEED:
		return
	var rotation := 0.0
	for angle in turns: rotation += angle
	if absf(rotation)>=deg_to_rad(30):
		for entry in powered_entries:
			if entry.length()<DRIFT_SPEED or absf(entry.angle_to(vel))<deg_to_rad(24): continue
			if vel.length()>=DRIFT_SPEED and entry.length()>=PERFECT_DRIFT_SPEED and absf(rotation)>=deg_to_rad(70):
				_release_drift(true)
				return
			if not pending:
				drift_windup = DRIFT_WINDUP
	if pending and drift_windup==0: _release_drift(false)

func _release_drift(perfect: bool) -> void:
	perfect_turn = perfect
	drift_ready = true
	drift_left = DRIFT_STEPS
	drift_count += 1
	_clear_turn()

# The spectator log reserves four bits for the six windup and nine flare frames.
func drift_phase() -> int:
	if drift_windup>0: return drift_windup
	var flash := drift_left-DRIFT_STEPS+DRIFT_FLASH
	return DRIFT_WINDUP+flash if flash>0 else 0

func redline() -> float:
	return pacts.redline(heat/pacts.heat)

func overloaded() -> bool:
	return not locked and redline()>=1.0

# Only advanced Redline may keep the trigger down through overheat.
func full_heat() -> bool:
	return energy<=0 and not locked and pacts.advanced(Pacts.HEAT)

func can_overdrive() -> bool:
	return not locked and energy>0

func holds_heat(rapid: bool) -> bool:
	return rapid and pacts.active(Pacts.HEAT) and not locked

func _heat_lock() -> void:
	locked = true
	quiet = 0

# Gunfire and incoming thermal rounds share the last usable shot.
func add_heat(amount: float,firing: bool) -> void:
	quiet = 0
	energy -= amount
	if energy>=SHOT_HEAT: return
	energy = 0.0
	if not firing or not pacts.advanced(Pacts.HEAT): _heat_lock()

func _meter_heat(trigger: bool) -> void:
	if locked or energy>0: return
	var charge := Pacts.HEAT_DRAIN*DT
	if not trigger or not pacts.advanced(Pacts.HEAT) or budget+0.000001<charge:
		_heat_lock()
		return
	spent = charge

func restore_heat(fraction: float,was_locked: bool,elapsed: int) -> void:
	energy = clampf(fraction,0.0,1.0)*pacts.heat
	locked = was_locked
	quiet = elapsed
	if locked and energy>0:
		# An endless refit can add or remove a Frost Clip. Preserve cooling
		# progress instead of applying the old tick count to the new clock.
		quiet = COOL_WAIT+roundi(fraction*(lock_steps-COOL_WAIT))
	elif not locked and energy<=0 and not pacts.advanced(Pacts.HEAT):
		_heat_lock()

func vent(amount: float) -> void:
	energy = minf(pacts.heat,energy+amount)
	# Locked cooling is a timeline. Advance it too so the next step cannot
	# overwrite the vent or push the reactor back into a hotter state.
	if locked:
		quiet = maxi(quiet,COOL_WAIT+ceili(energy/pacts.heat*(lock_steps-COOL_WAIT)))
		if energy>=pacts.heat: locked = false

func _cool(trigger: bool, rapid: bool) -> void:
	quiet = 0 if shot else quiet+1
	if locked: locked_ticks += 1
	if not ignition_funded(rapid): dry_ticks += 1
	if holds_heat(rapid):
		quiet = 0
		return
	if full_heat(): return
	if quiet<=COOL_WAIT or (trigger and not locked and not rapid): return
	if locked:
		energy = pacts.heat*(quiet-COOL_WAIT)/(lock_steps-COOL_WAIT)
	else:
		var prior := energy
		energy = minf(pacts.heat,energy+COOL_RATE*DT)
		cooled = energy-prior
	if energy>=pacts.heat-0.00001:
		energy = pacts.heat
		locked = false

func step(drive: Vector2, look: Vector2, trigger: bool, impulse: Vector2, held := false, rapid := false, cursor_turn := INF, redirect := false) -> void:
	var last_aim := aim
	_turn(look)
	var before := vel
	shot = false
	spent = 0
	cooled = 0
	fuel_spent = 0
	heat_waivers = 0
	high_salvo.clear()
	salvo.clear()
	hot_start = -1
	full_start = -1
	boosted = false
	fire_cd = maxi(0,fire_cd-1)
	# Fade only the impact component. Steering and fresh thrust remain live.
	vel -= rebound
	_ignition(impulse,held,rapid)
	if redirect and boosted:
		# One ignition replaces the velocity, including the residual
		# bounce and tangential slide. No extra impulse or synthetic drift.
		rebound = Vector2.ZERO
		rebound_left = 0
		heading = boost_dir
		gun = heading
		yaw = 0
		vel = heading*float(tune.boost_speed)
		thrust = heading
		reversing = false
		_clear_turn()
		perfect_turn = false
		drift_left = 0
		drift_ready = false
		if fuel<=0: sustaining = false
	else:
		_integrate(drive)
	if thrust.length()>0.01: exhaust_dir = -thrust.normalized()
	if rebound_left>0:
		rebound_left -= 1
		rebound *= rebound_left/float(rebound_left+1)
		vel += rebound
	if not redirect or not boosted:
		_drift(before,last_aim.angle_to(aim) if is_inf(cursor_turn) else cursor_turn)
	_meter_heat(trigger)
	if trigger and not locked and fire_cd==0:
		shot_velocity = gun*(MUZZLE_SPEED+INHERIT*maxf(0.0,vel.dot(gun)))
		# Keep fractional intervals, including multiple shots per tick at high stacks.
		while interval_error<1.0 and not locked:
			# A single salvo can span the cap. Price each round before it
			# adds heat, including its share of the next firing interval.
			var power := redline()
			shot = true
			if power>=1.0 and hot_start<0: hot_start = salvo.size()
			if full_start<0 and energy<=0 and full_heat(): full_start = salvo.size()
			salvo.append(pacts.shot(rapid,power))
			high_salvo.append(energy>0 and heat>=0.75*pacts.heat)
			if not rapid:
				if pacts.roll(pacts.no_heat): heat_waivers += 1
				else: add_heat(SHOT_HEAT,true)
			interval_error += 60.0*fire_interval_scale/(Pacts.BASE_HZ*pacts.fire_rate(rapid,power))
			if tune.recoil: vel -= gun*4.0
			if interval_error<1.0 and full_heat() and spent==0: _meter_heat(true)
		fire_cd = floori(interval_error)
		interval_error -= fire_cd
	pos += vel*DT
	_cool(trigger,rapid)
