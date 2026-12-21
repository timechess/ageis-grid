extends RefCounted

const Exhaust := preload("TrailControl.gd")
const TrailArt := preload("res://src/render/TrailArt.gd")
var exhaust: Exhaust
const Hull := preload("HullControl.gd")
const HullArt := preload("res://src/render/HullArt.gd")
var hull: Hull
const Heat := preload("HeatDrive.gd")
const HeatArt := preload("res://src/render/HeatArt.gd")
var heat: Heat
const Etch := preload("EtchControl.gd")
const EtchArt := preload("res://src/render/EtchArt.gd")
var etch: Etch
const PulseArt := preload("res://src/render/PulseArt.gd")
const GunArt := preload("res://src/render/FireControlArt.gd")
const GrowthArt := preload("res://src/render/GrowthArt.gd")
const WeaponArt := preload("res://src/render/WeaponArt.gd")
# One instance per sortie. Only confirmed primary impacts can proc main effects.
const Run := preload("res://src/campaign/DockRun.gd")
const DuelUnit := preload("res://src/enemies/FleetUnit.gd")
const P := preload("Pacts.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Source := P.Source
const Triggers := preload("FlightTriggers.gd")
var flight: Triggers
const Growth := preload("ModuleGrowth.gd")
var growth: Growth
var live_fire := false
const Guns := preload("FireControl.gd")
var guns: Guns
# Raw quantities only. The target applies resistance once.
const POWER := {
	35:[75,75], 74:[35,50], 85:[100,150], 86:[1.2,2.0], 87:[6,9], 88:[8,12], 89:[140,220],
	91:[130,195], 92:[30,50], 93:[500,800], 94:[20,30],
	96:[160,240], 99:[70,105], 100:[500,800]}
const GROWTH := {
	35:[P.ASH,1.0,2.0], 74:[P.VOLLEY,1.0,2.0], 87:[P.FUEL,0.1,0.15], 88:[P.VOLLEY,0.6,0.9],
	96:[P.AIM,3.0,5.0], 99:[P.VOLLEY,1.0,2.0], 100:[P.REPAIR,2.0,3.0]}

static func magnitude(run: Run, n: int) -> float:
	var q := run.quality(n)
	var value: float = POWER[n][q-1]
	if GROWTH.has(n):
		var rule: Array = GROWTH[n]
		value += run.p.active_layers(rule[0])*float(rule[q])
	return value

static func lance_ratio(run: Run) -> float:
	var total := run.p.active_layers(P.AIM)+run.p.active_layers(P.VOLLEY)
	return 0.90+0.12*total if run.quality(126)==2 else 0.60+0.08*total

static func discharge_count(run: Run, ticks: int) -> int:
	return mini(10,ticks/60) if run.has(52) else 0

static func discharge_damage(run: Run) -> float:
	var stacks := run.p.active_layers(P.TIME)
	return run.p.base*((3.0+0.075*stacks) if run.quality(52)==2 else (2.0+0.05*stacks))

var pulse_ignitions := 0
var after_impact := -999
var lances := 0
var lance_damage := 0.0
var next_lance := 0
var lance_wait := 0
var lance_fired := 0
var silence_pending := false
var wheel_at := -999
var lance_contacts := {}
var bridge_at := -999
var bridge_close := -999
var r: Run
var p: P
var ship: Ship
var lab: Node2D
var now := 0
var cooldown := {}
var outer := 0.0
var until := 0
var at_limit := false
var low := 1.0
var depleted := false
var below_half := false
var hot_peak := false
var cooling := false
var last_drift := -999
var timed_hits := {}
var wrapped := -999
var first_block := false
var pulse_age := 0
enum Dial {OFF, MARK}
var dial_mode := Dial.OFF
var dials := {}
var cards: Array[Dictionary] = []
var rays: Array[Dictionary] = []
var same := 0
var streak := 0
var marked := 0
var block_dir := Vector2.ZERO

const GAIN_LIFE := 36
var gains := {}

func track_gain(t: int, amount: int) -> void:
	lab.audio.notify("gain",0.90+minf(0.32,amount*0.04))
	var previous_gain: Dictionary = gains.get(t,{})
	if not previous_gain.is_empty() and now-previous_gain.tick<=10:
		amount += int(previous_gain.amount)
	gains[t] = {"amount":amount,"tick":now}

static func lock_duration(run: Run) -> int:
	return roundi(Ship.LOCK_STEPS*(1.0-magnitude(run,92)/100.0)) if run.has(92) else Ship.LOCK_STEPS

func _init(host: Node2D, run: Run) -> void:
	lab = host
	r = run
	p = r.p
	ship = host.ship
	ship.lock_steps = lock_duration(r)
	exhaust = Exhaust.new(host,run)
	hull = Hull.new(host,run)
	heat = Heat.new(host,run)
	etch = Etch.new(host,run)
	guns = Guns.new(host,run)
	growth = Growth.new(host,run)
	flight = Triggers.new(host,run)
	p.layers_gained.connect(track_gain)
	var start: PackedInt32Array = r.before.get("start_layers",p.layers)
	for t in p.layers.size():
		if p.layers[t]>start[t]: track_gain(t,p.layers[t]-start[t])

# The campaign ends at the final refit. Carry timers, never unpaid damage.
# Checkpoints within endless restore the full flight state separately.
func carry_over() -> Dictionary:
	var keeps := {"cool":{},"flight":{},"age":pulse_age}
	for n: int in cooldown:
		if cooldown[n]>now: keeps.cool[n] = cooldown[n]-now
	for n: int in flight.cooldown:
		if flight.cooldown[n]>now: keeps.flight[n] = flight.cooldown[n]-now
	return keeps

func resume_effects(keeps: Dictionary) -> void:
	cooldown = keeps.cool.duplicate()
	flight.cooldown = keeps.flight.duplicate()
	pulse_age = keeps.age

func ready(n: int) -> bool:
	return r.has(n) and now>=int(cooldown.get(n,0))

func use(n: int) -> float:
	cooldown[n] = now+Run.DATA[n].cd
	return magnitude(r,n)

func glow(a: Vector2, b: Vector2, color: String, radius := 0.0, life := 16, kind := 0, damage := 0.0) -> void:
	rays.append({"a":a,"b":b,"color":Color(color),"radius":radius,"end":now+life,"life":life,"kind":kind,"damage":damage,"seen":{}})

# Pre-fired shots can acquire and follow a hull before it can take a hit.
func can_track(u: DuelUnit) -> bool:
	if not u or u.hp<=0 or not u.vulnerable or u.guard>0 or u.entry_delay>0: return false
	var boss: Variant = lab.sector.boss
	return not boss or (u!=boss.core and u.owner!=boss.core) or (not boss.transition and boss.time>0)

func valid(u: DuelUnit) -> bool:
	return lab.sector.intro==0 and can_track(u)

func hull_of(u: DuelUnit) -> DuelUnit:
	if u.parent: return u.parent
	return u.owner if u.owner else u

func nearest(at: Vector2,distance := INF,except: DuelUnit = null) -> DuelUnit:
	var found: DuelUnit
	var best := distance*distance
	for u: DuelUnit in lab.sector.units:
		if u==except or not valid(u) or not lab.sector._main(u): continue
		var gap := at.distance_squared_to(u.p)
		if gap<=best and (not found or gap<best):
			best = gap
			found = u
	return found

func damage(u: Variant, value: float, origin: Vector2) -> void:
	if value<=0 or u.hp<=0: return
	lab.sector.hit_unit(u,origin,Vector2.ZERO,true,value,Source.SIDE,true)

# A beam or explosion may sweep a ship and several of its attached hitboxes.
# Resolve the hull once if present. Exposed parts outside it remain valid hits.
func area_damage(targets: Array[DuelUnit], value: float, origin: Vector2, main_scale := 1.0) -> void:
	for u in targets:
		# Mines, bells and other detached objectives have owners too. Only
		# physically attached pods and spine segments share the hull here.
		if (u.parent and u.parent in targets) or (u.k=="scale" and u.owner in targets): continue
		damage(u,value*main_scale if main_scale!=1 and lab.sector._main(u) else value,origin)

func blast(a: Vector2, radius: float, value: float, color: String, kind := 0) -> void:
	glow(a,a,color,radius,16,kind)
	var targets: Array[DuelUnit] = []
	for u: DuelUnit in lab.sector.units:
		if not valid(u): continue
		if u.p.distance_to(a)<=radius+u.radius: targets.append(u)
	area_damage(targets,value,a)

# A muzzle may cross the seam while the hull is still in the arena.
# Delayed directions (e.g. the first two voices of a chord) can point
# back in. Find the exit of the visible interval, not the nearest edge.
func edge(a: Vector2, dir: Vector2) -> Vector2:
	var h: Vector2 = lab.sector.half_size
	var enter := 0.0
	var leave := INF
	for axis in 2:
		if is_zero_approx(dir[axis]):
			if absf(a[axis])>h[axis]: return a
			continue
		var lo := (-h[axis]-a[axis])/dir[axis]
		var hi := (h[axis]-a[axis])/dir[axis]
		enter = maxf(enter,minf(lo,hi))
		leave = minf(leave,maxf(lo,hi))
	if leave<=enter or not is_finite(leave): return a
	return (a+dir*leave).clamp(-h,h)

func beam(a: Vector2, b: Vector2, value: float, color: String, first := false, skip: Variant = null, width := 3.0, kind := 0) -> bool:
	# Return arrows retrace a finite shot, including point-blank contacts.
	if kind!=100:
		if a.is_equal_approx(b): return false
		var half: Vector2 = lab.sector.half_size
		if absf(a.x)>half.x or absf(a.y)>half.y: a = edge(b,a-b)
	var best := INF
	var victim: Variant = null
	var targets: Array[DuelUnit] = []
	var cuts := PackedVector2Array()
	for u: Variant in lab.sector.units:
		if u==skip or not valid(u): continue
		# A penetrating round may extend to one distinct hull further downrange.
		# Bell towers, scales and pods must never relay a second hit to the first.
		if skip!=null and (not lab.sector._main(u) or (u.p-skip.p).dot(b-a)<=0.0): continue
		var entry := Duel.contact(a-u.p,b-a,u.radius+width)
		if entry>1.0: continue
		if not first:
			targets.append(u)
			if kind==52: lance_contacts[u] = true
			# Freeze the crossing on the near edge before a lethal hit
			# moves the hull or removes it from the encounter.
			if kind in [100,101,126]: cuts.append(a.lerp(b,entry))
		elif entry<best:
			best = entry
			victim = u
	if victim:
		b = a.lerp(b,best)
		damage(victim,value,a)
	elif not first: area_damage(targets,value,a)
	if kind==99:
		for ray in rays:
			if ray.kind==99 and ray.end==now+13 and ray.a==a and ray.b.distance_squared_to(b)<1.0:
				ray.threads = int(ray.get("threads",1))+1
				return victim!=null or not targets.is_empty()
	glow(a,b,color,0,Hull.RETURN_AFTERGLOW if kind==100 else 13,kind)
	if kind in [100,101,126]: rays.back().contacts = cuts
	return victim!=null or not targets.is_empty()

# Save the low point before any same-frame pickup, armor proc or regeneration.
func observe_shield(value: float) -> void:
	var ratio := value/p.shield
	low = minf(low,ratio)
	if ratio<=0: depleted = true
	if ratio<0.5 and not below_half and ready(94):
		hull.outer(p.shield*use(94)*0.01,360)
	below_half = ratio<0.5

func paid(amount: float, cannon: bool) -> void:
	if amount<=0: return
	observe_shield(lab.duel.shield)
	if cannon and r.tick(67,8,amount): growth.earn(67)

func absorb(amount: float) -> float:
	if now>=until: outer = 0
	var take := minf(outer,amount)
	outer -= take
	if take>0:
		growth.damaged()
		glow(ship.pos,ship.pos,"8ad0e2",take,14,94)
	return flight.defer_damage(amount-take)

func hurt(old: float, shield: float, contact: Variant, rush: bool, direction: Vector2) -> void:
	if old>shield:
		growth.damaged()
		observe_shield(shield)
		if shield<=0:
			flight.broken()
			growth.earn(18)
		heat.loss(shield<=0)
	if not contact: return
	if old>0:
		after_impact = now
	if old>0 and now-last_drift<=120:
		growth.earn(69)
		last_drift = -999
	if not rush: return
	if old>0:
		if lab.duel.ram_ok and lab.duel.style.chain in [2,4]: growth.earn(47)
		flight.impact(contact,old,direction)

func drift(overlap: bool) -> void:
	flight.turn()
	if lab.sector.intro==0 and ready(80) and ship.overloaded() and not ship.locked:
		cooldown[80] = now+Run.DATA[80].cd
		growth.earn(80)
	if lab.duel.shield<p.shield*0.5: growth.earn(57)
	guns.drift()
	first_block = true
	last_drift = now
	if ship.perfect_turn: growth.earn(5)
	if overlap: growth.earn(44,ship.pos)
	if pulse_age: growth.earn(54)
	if now-wrapped<=120:
		growth.earn(60)
		wrapped = -999
	if ship.perfect_turn and ship.fuel>=p.fuel*0.5: growth.earn(78)

func wrap(landing: Vector2) -> void:
	guns.wrap(landing)
	flight.wrap(landing)
	wrapped = now
	growth.entrance = landing
	if lab.trail.live(): growth.earn(84,landing)
	if now-after_impact<=180:
		growth.earn(53)
		after_impact = -999

func block(point: Vector2, segment: int, dir: Vector2, drifted: bool) -> void:
	flight.log_action("block")
	if first_block:
		growth.earn(39)
		first_block = false
	if r.tick(17,3): growth.earn(17,point,dir)
	if r.tick(29,4): growth.earn(29)
	if drifted and r.tick(66,3,1,str(segment)): growth.earn(66,point,dir)
	exhaust.intercept(point,dir)

func wake_hit(u: Variant, dots: int) -> void:
	if r.tick(10,3): growth.earn(10,u.p)
	if r.tick(34,4,1,str(u.get_instance_id())): growth.earn(34,u.p)
	if dots: etch.colony(u)
	exhaust.prime(u)

func miss() -> void:
	streak = 0
	same = 0
	marked = 0

func count_hit(info: Dictionary, _part := false) -> void:
	streak += 1
	flight.count_hit(streak,info)
	if info.get("rapid",false) and r.tick(38,8): growth.earn(38)

func shed_marks(u: DuelUnit) -> void:
	exhaust.shed(u)
	etch.shed(u)
	guns.clear_subject(u)
	flight.clear_subject(u)
	dials.erase(u)
	if same==u.get_instance_id():
		same = 0
		marked = 0

func exposure(u: DuelUnit) -> float:
	if not dials.has(u) or now>=dials[u].end: return 1.0
	return 1.0+float(dials[u].bonus)

func primary(u: Variant, dots: int, point: Vector2, info: Dictionary, part: bool) -> void:
	if info.has("dial") and valid(u):
		if not dials.has(u) or now>=dials[u].end:
			glow(u.p,u.p,"bea6ff",u.radius+24,12)
			lab.audio.notify("ping",0.85)
		dials[u] = {"end":now+240,"bonus":info.dial}
	count_hit(info,part)
	if r.tick(1,6): growth.earn(1)
	var target := hull_of(u).get_instance_id()
	if same!=target: marked = 0
	same = target
	marked += 1
	if marked%3==0: growth.earn(24,point,info.dir)
	if streak%3==0: growth.earn(49,point,info.dir)
	if lab.duel.shield>0 and r.tick(30,5): growth.earn(30)
	heat.impact(u,point,info)
	guns.direct(u,point,info,part)

func part_hit(u: Variant, dots: int, point: Vector2, info: Dictionary) -> void:
	# A carried charge belongs to the round that hit. Do not count each pod
	# or each bell as a new ship for model-specific target effects.
	primary(u,dots,point,info,true)
	if u.guard>0: return
	flight.carried_hit(point,info)
	return_shot(point,info)

func hit(u: Variant, dots: int, point: Vector2, info: Dictionary) -> void:
	primary(u,dots,point,info,false)
	# The breaking hit may have replaced the entire shell. It still counted
	# as a primary impact, but its target-specific effects cannot carry over.
	if u.guard>0: return
	flight.primary_hit(u,dots,point,info)
	if u.guard>0: return
	if not r.endless and info.get("rapid",false) and r.has(48) and not timed_hits.has(u.get_instance_id()):
		timed_hits[u.get_instance_id()] = true
		growth.earn(48,point)
	flight.chord_hit(u)
	etch.primary(u)
	return_shot(point,info)

func return_shot(point: Vector2, info: Dictionary) -> void:
	if info.shield and ready(100):
		glow(point,info.start,"ffe094",Hull.ARROW_RADIUS,Hull.RETURN_WAIT,100,float(info.get("main",p.base))*use(100)/100)

func drift_rounds() -> int:
	return guns.echo_power if now<guns.echo_end and r.effect_enabled(41) else 0

func ignite(origin := Vector2.INF) -> void:
	hull.ignition(origin if origin.is_finite() else ship.pos)
	flight.flip()
	if lab.duel.pulse>0 and pulse_ignitions>0:
		ship.refuel(12)
		pulse_ignitions -= 1
		glow(ship.pos,ship.pos-ship.heading*114,"d0c2f0",0,13,27)
	if lab.sector.intro==0:
		growth.ignite(lab.duel.shield>0)
		if lab.duel.shield>0: growth.earn(2)
		if ready(23):
			var amount := 20.0 if r.quality(23)==2 else 10.0
			ship.refuel(amount)
			if not ship.holds_heat(lab.duel.pulse>0): ship.vent(amount)
			wheel_at = now
			cooldown[23] = now+Run.DATA[23].cd
			lab.audio.notify("ping",1.05)

# Firing time includes the interval between consecutive shots, only after
# the first real launch. A stopped trigger cannot restart it mid-cooldown.
func firing_clock(held: bool,hot: bool) -> void:
	live_fire = held and not ship.locked and (ship.shot or live_fire)
	growth.fire_clock(hot and not ship.locked,live_fire)
	heat.clock(held,live_fire,hot)
	guns.clock(held,live_fire)

func fire(a: Vector2, dir: Vector2, rapid: bool, shield: bool, hot: bool, main: float) -> Dictionary:
	var info := {"start":a,"dir":dir,"shield":shield,"track":0.0,"main":main,"rapid":rapid,"hot":hot}
	guns.stamp(info)
	heat.launch(info)
	if r.tick(15,15): growth.earn(15)
	if rapid and pulse_age>0 and pulse_age<=240 and dial_mode==Dial.MARK: info.dial = magnitude(r,88)/100.0
	if r.tick(126,5):
		beam(a,edge(a,dir),p.base*lance_ratio(r),"a2f6fc",false,null,6,126)
		lab.audio.notify("ping",1.28)
	return info

func reset_batch() -> void:
	dials.clear()
	lances = 0
	lance_contacts.clear()
	silence_pending = false
	exhaust.reset_batch()
	hull.reset_batch()
	heat.reset_batch()
	etch.reset_batch()
	guns.reset_batch()

func _open_pulse() -> void:
	flight.pulse()
	if ready(88):
		cooldown[88] = now+Run.DATA[88].cd
		dial_mode = Dial.MARK
	if ready(27):
		cooldown[27] = now+Run.DATA[27].cd
		pulse_ignitions = 3 if r.quality(27)==2 else 2
	silence_pending = ready(95)

func try_silence() -> void:
	if not silence_pending: return
	if pulse_age>36 or lab.duel.pulse<=0:
		silence_pending = false
		return
	var sparks := 0
	for b: Variant in lab.duel.active:
		if b.remaining<=0 or b.kind not in [Duel.Kind.DIRECT,Duel.Kind.ROW]: continue
		b.remaining = 0
		# Keep the flash budget bounded even during a full barrage.
		if sparks<40: glow(b.pos,b.pos,"9eeaff",0,10,95)
		sparks += 1
	if sparks:
		silence_pending = false
		cooldown[95] = now+Run.DATA[95].elite_cd if r.quality(95)==2 else now+Run.DATA[95].cd
		glow(ship.pos,ship.pos,"80daf1",lab.sector.half_size.length(),20,95)
		lab.audio.notify("ping",0.77)

func pulse(_full: bool) -> void:
	var d: Duel = lab.duel
	if d.pulse>0:
		pulse_age += 1
		if pulse_age%180==0: growth.earn(64)
		if pulse_age==240: growth.earn(33)
		if pulse_age==1: _open_pulse()
		try_silence()
		var bridge_live := p.bridge_stacks()>0
		if bridge_live and not ship.bridge_active:
			bridge_at = now
			lab.audio.notify("ping",1.06)
		ship.bridge_active = bridge_live
	elif pulse_age:
		flight.unspool()
		if ship.bridge_active: bridge_close = now
		ship.bridge_active = false
		silence_pending = false
		dial_mode = Dial.OFF
		pulse_ignitions = 0
		if ready(52) and lances==0:
			lances = discharge_count(r,pulse_age)
			lance_wait = 36
			lance_fired = 0
			lance_contacts.clear()
			lance_damage = discharge_damage(r)
			next_lance = now
		guns.voices.clear()
		pulse_age = 0

func check_peak() -> void:
	if ship.energy>0:
		at_limit = false
		return
	if at_limit: return
	at_limit = true
	hot_peak = true
	growth.earn(19)

func recovery() -> void:
	check_peak()
	observe_shield(lab.duel.shield)
	var ratio: float = lab.duel.shield/p.shield
	if ratio>=0.50 and depleted:
		depleted = false
		growth.earn(79)
	if ratio>=0.90:
		if low<0.80: growth.earn(6)
		low = 1
	var fraction := ship.heat/p.heat
	heat.temperature(fraction)
	if fraction>=0.75: cooling = true
	if heat.anneal_blocked: cooling = false
	if fraction<=0.50 and hot_peak:
		growth.earn(68)
		hot_peak = false
	if fraction<=0.45:
		if cooling and ship.quiet>ship.COOL_WAIT:
			growth.earn(31)
			heat.anneal()
			cooling = false

# Each visible hull covers an angular interval. Try the spaces between
# consecutive tangents as well as centres. Offset targets can overlap
# without either centre line crossing the other hull.
const LANCE_WIDTH := 6.0

func lance_direction(start: Vector2) -> Vector2:
	var bodies: Array[DuelUnit] = []
	for u: DuelUnit in lab.sector.units:
		if valid(u) and lab.sector._main(u): bodies.append(u)
	if bodies.is_empty():
		for u: DuelUnit in lab.sector.units:
			if valid(u): bodies.append(u)
	if bodies.is_empty(): return Vector2.ZERO
	var bearings := PackedFloat64Array()
	var bounds := PackedFloat64Array()
	for u in bodies:
		var offset := u.p-start
		var center := offset.angle()
		bearings.append(center)
		var radius := u.radius+LANCE_WIDTH
		if offset.length()<=radius: continue
		var spread := asin(radius/offset.length())
		bounds.append(fposmod(center-spread,TAU))
		bounds.append(fposmod(center+spread,TAU))
	bounds.sort()
	if bounds.size():
		bounds.append(bounds[0]+TAU)
		for i in bounds.size()-1: bearings.append((bounds[i]+bounds[i+1])*0.5)
	var aim := Vector2.ZERO
	var score := 0
	var distance := INF
	for bearing in bearings:
		var dir := Vector2.from_angle(bearing)
		var delta := edge(start,dir)-start
		if delta.is_zero_approx(): continue
		var weight := 0
		var nearest_hit := INF
		for u in bodies:
			var t := Duel.contact(start-u.p,delta,u.radius+LANCE_WIDTH)
			if t>1.0: continue
			weight += 1 if lance_contacts.has(u) else bodies.size()+2
			nearest_hit = minf(nearest_hit,t*t*delta.length_squared())
		if weight>score or (weight==score and nearest_hit<distance):
			score = weight
			aim = dir
			distance = nearest_hit
	return aim

func fire_lance() -> void:
	if lances<=0 or now<next_lance: return
	var half: Vector2 = lab.sector.half_size-Vector2.ONE
	var start := (ship.pos+ship.gun.orthogonal()*(85 if lance_fired%2 else -85)).clamp(-half,half)
	var dir := lance_direction(start)
	if dir.is_zero_approx() or not beam(start,edge(start,dir),lance_damage,"c2acef",false,null,LANCE_WIDTH,52):
		lance_wait -= 1
		if lance_wait<=0: lances = 0
		return
	if not lance_fired: cooldown[52] = now+Run.DATA[52].cd
	next_lance = now+4
	lances -= 1
	lance_fired += 1
	rays.back().radius = 1 if not lances else 0
	lab.audio.notify("ping",1.04+0.035*lance_fired)

func step() -> void:
	growth.step()
	try_silence()
	flight.step()
	fire_lance()
	if not dials.is_empty():
		for target: DuelUnit in dials.keys():
			if target.hp<=0 or now>=dials[target].end: dials.erase(target)
	if now>=until: outer = 0
	heat.step()
	exhaust.step()
	for f: Dictionary in rays.duplicate():
		var t: float = 1.0-(f.end-now)/float(f.life)
		if f.kind==127 and f.has("target"):
			var unit: DuelUnit = f.target
			if unit.hp<=0 or unit.stunned_until<now:
				rays.erase(f)
				continue
			f.a = unit.p
		if f.kind==96 and t<1: heat.rail(f)
		if f.kind==91: hull.front(f,t)
		if t>=1:
			if f.kind==100 and f.damage>0: hull.release_arrow(f)
			rays.erase(f)

func draw(c: Node2D) -> void:
	GrowthArt.draw(c,self)
	GunArt.gunner(c,guns)
	flight.draw(c)
	PulseArt.draw(c,self)
	EtchArt.draw(c,etch)
	HeatArt.draw(c,heat)
	TrailArt.draw(c,exhaust)

func draw_discharge(c: Node2D) -> void:
	HullArt.draw(c,hull)
	HeatArt.sweep(c,heat)
	draw_rays(c,rays,now,heat,hull,lab.steady)

static func draw_rays(c: Node2D, effects: Array, clock: float, heater: Heat, guard: Hull, steady: bool) -> void:
	for f: Dictionary in effects:
		var alpha := clampf((f.end-clock)/float(f.life),0,1)
		var col := Color(f.color,0.35+alpha*0.65)
		match int(f.kind):
			86,96,98,101,107: HeatArt.ray(c,heater,f,alpha)
			71,90,116: EtchArt.ray(c,f,alpha)
			27,52,75,76,95,115: PulseArt.ray(c,f,alpha,steady)
			35,51,81,85,89,99,104,106: GunArt.ray(c,f,alpha,steady)
			87,93,97,111,120: TrailArt.ray(c,f,alpha,steady)
			20,25,63,91,94,100,105,108,110,112,114,119: HullArt.ray(c,guard,f,alpha)
			126: WeaponArt.lance(c,f,alpha,steady)
			127: WeaponArt.blackout(c,f,alpha,steady)
			92: c.draw_line(f.a,f.a.move_toward(f.b,22),col,6,true)
			_:
				if f.a==f.b: c.draw_arc(f.a,maxf(1,f.radius*(1-alpha)),0,TAU,44,col,3,true)
				else: WeaponArt.beam(c,f.a,f.b,col,alpha,steady)
