extends RefCounted

const GRADES := ["D","C","B","A","S","SS","SSS"]
const NAMES := ["起飞","流畅","果敢","王牌","星芒","超新星","奇点"]
const LIMITS := [0,80,180,320,510,760,1040]
signal effect(kind: String, at: Vector2, axis: Vector2)
# A boss can pair an existing visual with a separate positional sound.
signal visual(kind: String, at: Vector2, axis: Vector2)
var now := 0
var points := 0
var scoring := true
var rank := 0
var peak := 0
var best := 0
var last := -300
var recent := {}
var counts := {}
var notice := ""
var streak := 0
var ignition := -100
# The first eight steps still belong to the impact. An early second press
# is remembered, but holding the original press can never queue a launch.
const KICK_STEPS := 8
const RETURN_WINDOW := 36
const RETURN_FLIGHT := 21
const CHAIN_LIMIT := 5
const CHAIN_GAP := 105
const MAX_IMPACT := 3.6
var redirect := -1
var waiting_dir := Vector2.ZERO
var redirect_press := -999
var return_until := -1
var redirected := false
var peak_chain := 0
var last_ram := -300
var last_repair := -300
var last_block := -300
var last_graze := -300
var grazes := 0
var last_attack := -300
var last_drift := -300
var dash_echo := 0
var chain := 0
var targets := {}
var normal := Vector2.ZERO
var speed := 0.0
var perfect := false
var repeat_contact := false
var bank := -1
var speed_fx := 0.0
var guards := 0

func add(tag: String, value: int) -> void:
	var repeat := now-int(recent.get(tag,-300))<150
	if tag=="主炮命中" and repeat and streak>4 and now-last_drift>180 and now-last_ram>180: return
	if scoring: points += roundi(value*(0.25 if repeat else 1.0))
	recent[tag] = now
	counts[tag] = int(counts.get(tag,0))+1
	streak += 1
	last = now
	notice = tag
	while rank<6 and points>=LIMITS[rank+1]: rank += 1
	peak = maxi(rank,peak)
	best = maxi(best,points)

func returning() -> bool:
	return now<return_until

func cancel_redirect() -> void:
	waiting_dir = Vector2.ZERO
	redirect = -1
	return_until = -1
	redirected = false

func begin(ship: Variant, push: Vector2, shielded := true, rapid := false) -> Vector2:
	now += 1
	redirected = false
	if now-last>180:
		points = 0
		rank = 0
		streak = 0
	if now-last_ram>CHAIN_GAP: chain = 0
	if not shielded:
		cancel_redirect()
		return push
	if now>redirect:
		waiting_dir = Vector2.ZERO
		if push!=Vector2.ZERO: return_until = -1
		return push
	if push!=Vector2.ZERO:
		redirect_press = now
		waiting_dir = push.normalized()
	if waiting_dir.is_zero_approx() or now-last_ram<KICK_STEPS: return Vector2.ZERO
	if not ship.can_ignite(rapid):
		waiting_dir = Vector2.ZERO
		return Vector2.ZERO
	var direction := waiting_dir
	waiting_dir = Vector2.ZERO
	redirect = -1
	redirected = true
	return_until = now+RETURN_FLIGHT
	dash_echo = now+16
	add("定向弹射",95)
	return direction

func move(ship: Variant, drift: bool) -> void:
	speed = ship.vel.length()
	speed_fx = lerpf(speed_fx,smoothstep(530,1000,speed),0.09)
	if ship.boosted: ignition = now
	if drift:
		last_drift = now
		if ship.pacts.active(ship.pacts.FLAME): ship.refuel(5)
		var good: bool = ship.perfect_turn
		add("完美漂移" if good else "漂移",150 if good else 50)
		if good:
			bank = now+90
			ship.refuel(8)
			effect.emit("turn",ship.pos,ship.vel.normalized())

func wrap(at: Vector2, delta: Vector2, half: Vector2) -> void:
	var rim := at
	for axis in 2:
		if delta[axis]!=0: rim[axis] = signf(delta[axis])*half[axis]
	var inward := -delta.sign().normalized()
	visual.emit("depart",rim,inward)
	effect.emit("emerge",rim-delta.sign()*half*2,-inward)

func spend() -> float:
	var mult := 1.0
	if bank>=now:
		bank = -1
		mult += 0.25
	return mult

func can_hit(id: int) -> bool:
	# A new paid, directional ignition can return to the same hull. A
	# sustained burn or overlap still uses the normal per-target cooldown.
	return now-last_ram>=KICK_STEPS if returning() else (now-last_ram>=9 and now-int(targets.get(id,-300))>=24)

static func impact_scale(velocity: float, precise: bool, hits: int, drift: bool) -> float:
	var speed_bonus := 1.0+0.2*smoothstep(300,1000,velocity)
	var chain_bonus := 1.0+0.2*(clampi(hits,1,CHAIN_LIMIT)-1)
	return minf(MAX_IMPACT,speed_bonus*chain_bonus*(1.2 if precise else 1.0)*(1.25 if drift else 1.0))

func impact(d: Variant, ship: Variant, id: int, axis: Vector2) -> bool:
	if not can_hit(id): return false
	normal = axis
	perfect = d.ramming and now-ignition<9
	var fresh := now-int(targets.get(id,-300))>CHAIN_GAP
	var next := mini(CHAIN_LIMIT,chain+1) if d.ramming and (returning() or fresh) else 1
	var damage: float = d.pacts.ram(d.shield,impact_scale(speed,perfect,next,bank>=now))
	var extra: bool = perfect and d.mods!=null and bool(d.mods.terminal.is_salvage)
	if not d.ram_target(damage*(1.5 if extra else 1.0)):
		return_until = -1
		return false
	repeat_contact = not fresh
	last_ram = now
	targets[id] = now
	spend()
	chain = next
	peak_chain = maxi(peak_chain,chain)
	dash_echo = now
	waiting_dir = Vector2.ZERO
	return_until = -1
	redirect = now+RETURN_WINDOW
	ship.boost_cd = 0
	if not d.ramming: return true
	add("精准冲撞" if perfect else "冲撞",250 if perfect else 65)
	if chain>1: add("连续弹射",120)
	effect.emit("slam" if perfect else "dash_hit",ship.pos,axis)
	if perfect:
		d.shock(ship.pos,id)
		if d.mods: d.mods.flight.shockwave(ship.pos,damage,axis)
	return true
