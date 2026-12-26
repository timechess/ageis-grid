extends RefCounted

const Mod := preload("res://src/build/ModuleRules.gd")
const DisplayState := preload("res://src/render/ModuleState.gd")
var panel := DisplayState.blank()
const Bank := preload("res://src/audio/CombatBank.gd")
const Exhaust := preload("TrailControl.gd")
var exhaust: Exhaust
const Hull := preload("HullControl.gd")
var hull: Hull
const Heat := preload("HeatDrive.gd")
var heat: Heat
const Etch := preload("EtchControl.gd")
var etch: Etch
# One instance per sortie. Only confirmed primary impacts can proc main effects.
const Run := preload("res://src/campaign/DockRun.gd")
const Event := Run.Catalog.Event
const DuelUnit := preload("res://src/enemies/FleetUnit.gd")
const P := preload("Pacts.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Source := P.Source
const Triggers := preload("FlightTriggers.gd")
var flight: Triggers
const Growth := preload("ModuleGrowth.gd")
var growth: Growth
const Terminals := preload("TerminalControl.gd")
var terminal: Terminals
var live_fire := false
const Guns := preload("FireControl.gd")
var guns: Guns
static func discharge_count(run: Run, ticks: int) -> int:
	return mini(10,ticks/60) if run.has(52) else 0

var after_impact := -999
signal lance_launched(ray: Dictionary, index: int, total: int)
var lances := 0
var lance_damage := 0.0
var next_lance := 0
var lance_wait := 0
var lance_fired := 0
var silence_pending := false
var wheel_at := -999
var wheel_fuel := 0.0
var wheel_cooling := 0.0
var sound_ticks := {}
var last_hot_shot := -999
var lance_contacts := {}
var bridge_at := -999
var bridge_close := -999
var capabilities: Dictionary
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
	return roundi(Ship.LOCK_STEPS*(1.0-run.magnitude(92)/100.0)) if run.has(92) else Ship.LOCK_STEPS

func _init(host: Node2D, run: Run) -> void:
	lab = host
	r = run
	capabilities = run.capabilities()
	p = r.p
	ship = host.ship
	ship.lock_steps = lock_duration(r)
	exhaust = Exhaust.new(host,run)
	hull = Hull.new(host,run)
	heat = Heat.new(host,run)
	etch = Etch.new(host,run)
	guns = Guns.new(host,run)
	growth = Growth.new(host,run)
	terminal = Terminals.new(host,run)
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
	return r.magnitude(n)

# A muted pilot still sends events. The viewer never reruns the trigger.
func accent(key: String) -> void:
	if sound_ticks.has(key) and now-int(sound_ticks[key])<Bank.spacing(key): return
	sound_ticks[key] = now
	lab.audio.notify(key,Bank.star_pitch(guns.stars) if key=="star_load" else 1.0,true)

func glow(a: Vector2, b: Vector2, color: String, radius := 0.0, life := 16, kind := 0, damage := 0.0) -> void:
	if Bank.ON_RAY.has(kind): accent(Bank.ON_RAY[kind])
	var ray := {"a":a,"b":b,"color":Color(color),"radius":radius,"end":now+life,"life":life,"kind":kind,"damage":damage,"seen":{}}
	# These values only describe the appearance of this shot. The wire format
	# stores half stacks and the original firing grade, even after a loadout change.
	if kind in [20,35,51,63,76,81,87,89,90,95,96,98,100,101,105,106,107,110,112,114,115,116,120,
			146,147,149,150,151,154,164,166,169]:
		ray.petals = r.quality(kind)
		var tag := -1
		match kind:
			35,149: tag = P.ASH
			51,146: tag = P.AIM
			63: tag = P.RAM
			76,164: tag = P.COOL
			116,166: tag = P.ETCH
			147: tag = P.VOLLEY
			154: tag = P.WAVE
			87,151: tag = P.FUEL
			96: tag = P.AIM
			100: tag = P.REPAIR
			101,150: tag = P.COOL
		if tag>=0: ray.layers = clampi(roundi(p.active_layers(tag)*0.5),0,120)
	rays.append(ray)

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

func damage(u: Variant, value: float, origin: Vector2) -> bool:
	if value<=0 or u.hp<=0: return false
	return lab.sector.hit_unit(u,origin,Vector2.ZERO,true,value,Source.SIDE,true)

# A beam or explosion may sweep a ship and several of its attached hitboxes.
# Resolve the hull once if present. Exposed parts outside it remain valid hits.
func area_damage(targets: Array[DuelUnit], value: float, origin: Vector2, main_scale := 1.0, contacts: Variant = null) -> void:
	for u in targets:
		# Mines, bells and other detached objectives have owners too. Only
		# physically attached pods and spine segments share the hull here.
		if (u.parent and u.parent in targets) or (u.k=="scale" and u.owner in targets): continue
		var point := u.p
		if damage(u,value*main_scale if main_scale!=1 and lab.sector._main(u) else value,origin) and contacts!=null:
			contacts.append(point)

func blast(a: Vector2, radius: float, value: float, color: String, kind := 0,life := 16) -> Dictionary:
	glow(a,a,color,radius,life,kind)
	var ring: Dictionary = rays.back()
	var targets: Array[DuelUnit] = []
	for u: DuelUnit in lab.sector.units:
		if not valid(u): continue
		if u.p.distance_to(a)<=radius+u.radius: targets.append(u)
	if kind==107:
		var bodies := {}
		for u in targets: bodies[hull_of(u)] = true
		ring.first = bodies.size()>=4
		if ring.first:
			accent("anvil_cast")
			ring.life = 42
			ring.end = now+ring.life
		else: accent("piston_tap")
	if kind==35: ring.contacts = []
	area_damage(targets,value,a,1.0,ring.get("contacts"))
	return ring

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

# Sample before hits can grant more stacks. The same radius travels to spectators.
func optical_radius(id: int) -> float:
	var stacks := 0
	for tag: int in Run.DATA[id].scale: stacks += p.active_layers(tag)
	var t := clampf(stacks/240.0,0,1)
	match id:
		85: return lerpf(3,22,t)
		99: return lerpf(3,18,t)
		126: return lerpf(6,29,t)
	return 3.0

func beam(a: Vector2, b: Vector2, value: float, color: String, first := false, skip: Variant = null, width := 3.0, kind := 0) -> bool:
	# Return arrows retrace a finite shot, including point-blank contacts.
	if kind!=100:
		if a.is_equal_approx(b): return false
		var half: Vector2 = lab.sector.half_size
		if absf(a.x)>half.x or absf(a.y)>half.y: a = edge(b,a-b)
	var bearing := a.direction_to(b) if kind==99 else Vector2.ZERO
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
			if kind in [52,100,101,126,146,151,164]: cuts.append(a.lerp(b,entry))
		elif entry<best:
			best = entry
			victim = u
	if victim:
		b = a.lerp(b,best)
		damage(victim,value,a)
	elif not first: area_damage(targets,value,a)
	if kind==99:
		for ray in rays:
			if ray.kind==99 and ray.end-ray.life==now and ray.a==a and ray.b.distance_squared_to(b)<1.0:
				ray.threads = int(ray.get("threads",1))+1
				return victim!=null or not targets.is_empty()
	var life := Hull.RETURN_AFTERGLOW if kind==100 else 13
	if kind==99: life = 21
	if kind==126: life = 18
	if kind==151: life = 32
	if kind==146: life = 17
	if kind==164: life = 15
	glow(a,b,color,width if kind in [100,146,151,164] else 0.0,life,kind)
	if kind in [99,126]:
		rays.back().radius = width
		rays.back().petals = r.quality(kind)
		if kind==99:
			rays.back().first = victim!=null
			if a==b: rays.back().axis = bearing
	if kind in [52,100,101,126,146,151,164]: rays.back().contacts = cuts
	return victim!=null or not targets.is_empty()

# Save the low point before any same-frame pickup, armor proc or regeneration.
func observe_shield(value: float) -> void:
	var ratio := value/p.shield
	low = minf(low,ratio)
	if ratio<=0: depleted = true

func paid(amount: float, cannon: bool) -> void:
	if amount<=0: return
	observe_shield(lab.duel.shield)
	if cannon:
		accent("crystal_feed")
		growth.record(Event.CANNON_SHIELD_SPENT,Vector2.INF,Vector2.ZERO,amount)
		terminal.paid(amount)

func absorb(amount: float) -> float:
	if now>=until: outer = 0
	var take := minf(outer,amount)
	outer -= take
	if take>0:
		glow(ship.pos,ship.pos,"8ad0e2",take,14,94)
	return flight.defer_damage(amount-take)

func hurt(old: float, shield: float, contact: Variant, rush: bool, direction: Vector2) -> void:
	if old>shield:
		observe_shield(shield)
		if shield<=0:
			flight.broken()
		heat.loss(shield<=0)
	if not contact: return
	if old>0:
		after_impact = now
		if now-maxi(last_drift,wrapped)<=120:
			growth.record(Event.TURN_RAM)
			last_drift = -999
		_finish_wrap()
	if not rush: return
	if old>0:
		if lab.duel.ram_ok and lab.duel.style.chain in [2,4]: growth.record(Event.RAM_CHAIN)
		flight.impact(contact,old,direction)

func drift(overlap: bool) -> void:
	flight.turn()
	growth.drift()
	if lab.sector.intro==0 and ready(80) and growth.high():
		cooldown[80] = now+Run.DATA[80].cd
		growth.earn(80)
	if lab.duel.shield<p.shield*0.5: growth.record(Event.LOW_SHIELD_TURN)
	guns.drift()
	first_block = true
	last_drift = now
	growth.record(Event.DRIFT)
	if ship.perfect_turn: growth.record(Event.PERFECT_TURN)
	if overlap: growth.record(Event.TRAIL_OVERLAP,ship.pos)
	if pulse_age: growth.record(Event.RAPID_TURN)
	_finish_wrap()

func _finish_wrap() -> void:
	if now-wrapped<=120:
		growth.record(Event.WRAP_TURN)
		wrapped = -999

func wrap(landing: Vector2) -> void:
	flight.wrap(landing)
	guns.load_comet()
	wrapped = now
	growth.entrance = landing

func block(point: Vector2, segment: int, dir: Vector2, drifted: bool) -> void:
	flight.log_action("block")
	if drifted:
		terminal.trail_contact(segment,point)
		if first_block:
			growth.record(Event.FIRST_INTERCEPT)
			first_block = false
		if lab.duel.shield<p.shield and ready(161) and growth.earn(161,point,dir):
			cooldown[161] = now+Run.DATA[161].cd
			terminal.restore(4)
	if drifted: growth.record(Event.TRAIL_INTERCEPT,point,dir,1.0,str(segment))
	exhaust.intercept(point,dir)

func wake_hit(u: Variant, dots: int) -> void:
	if dots: etch.colony(u)
	exhaust.prime(u)

func miss() -> void:
	growth.hot_ticks = 0
	streak = 0
	same = 0
	marked = 0

func count_hit(info: Dictionary, _part := false) -> void:
	streak += 1
	flight.count_hit(streak,info)

func shed_marks(u: DuelUnit) -> void:
	exhaust.shed(u)
	etch.shed(u)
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
			accent("dial_brake")
		dials[u] = {"end":now+240,"bonus":info.dial}
	count_hit(info,part)
	var shielded: bool = lab.duel.shield>0
	growth.hit(info,point)
	var target := hull_of(u).get_instance_id()
	if same!=target: marked = 0
	same = target
	marked += 1
	if marked%3==0: growth.earn(24,point,info.dir)
	if lab.duel.shield>0: growth.record(Event.SHIELDED_HIT)
	heat.impact(u,point,info)
	guns.direct(u,point,info,part)
	terminal.primary(u,point,info,marked,shielded)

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
	flight.chord_hit(u)
	etch.primary(u,info.get("main",p.base))
	return_shot(point,info)

# One launch pays heat and shield once. Each intersected hull receives a real direct hit.
func laser(info: Dictionary) -> void:
	var a: Vector2 = info.start
	var b := edge(a,info.dir)
	var radius := optical_radius(85) if info.laser==85 else 3.0
	var hits := {}
	for u: DuelUnit in lab.sector.units:
		if not valid(u): continue
		var entry := Duel.contact(a-u.p,b-a,u.radius+radius)
		if entry<=1: hits[u] = entry
	var targets := hits.keys()
	targets.sort_custom(func(x: DuelUnit,y: DuelUnit) -> bool: return hits[x]<hits[y])
	var cuts := PackedVector2Array()
	for u: DuelUnit in targets:
		if not valid(u) or u.parent in hits or (u.k=="scale" and u.owner in hits): continue
		var point := a.lerp(b,hits[u])
		var value: float = info.main*terminal.bonus(info.hot)*guns.distance_bonus(u.p)
		if not lab.sector.hit_unit(u,point,-info.dir,info.rapid,value,Source.MAIN,false,info.get("moon",0.0),false,a): continue
		cuts.append(point)
		if lab.sector._main(u): hit(u,u.etch.stacks,point,info)
		elif u.k not in lab.sector.Light.TYPES and (u.owner or u.parent): part_hit(u,u.etch.stacks,point,info)
	if cuts.is_empty(): miss()
	if info.has("path"): heat.trace(info,b)
	if info.laser==85:
		glow(a,b,"9fdef1",radius,16,85)
		rays.back().petals = r.quality(85)
	else: glow(a,b,"9fdef1",radius,13,101)
	rays.back().contacts = cuts

func return_shot(point: Vector2, info: Dictionary) -> void:
	if info.shield and ready(100):
		glow(point,info.start,"ffe094",Hull.ARROW_RADIUS,Hull.RETURN_WAIT,100,float(info.get("main",p.base))*use(100)/100)
		if info.has("seam"):
			rays.back().seam = info.seam
			rays.back().cuts = Array(info.seam)

func drift_rounds() -> int:
	return guns.echo_power if now<guns.echo_end and r.effect_enabled(41) else 0

func ignite(origin := Vector2.INF) -> void:
	hull.ignition(origin if origin.is_finite() else ship.pos)
	flight.flip()
	if lab.sector.intro==0:
		terminal.ignition()
		if lab.duel.shield>0 and p.active(P.RAM): accent("prow_wash")
		growth.ignite(lab.duel.shield>0)
		if lab.duel.shield>0: growth.record(Event.SHIELDED_IGNITION)
		if ready(23):
			var amount := 20.0 if r.quality(23)==2 else 10.0
			wheel_fuel = ship.refuel(amount)
			var energy := ship.energy
			if not ship.holds_heat(lab.duel.pulse>0): ship.vent(amount)
			wheel_cooling = ship.energy-energy
			wheel_at = now
			cooldown[23] = now+Run.DATA[23].cd
			if wheel_fuel>0 or wheel_cooling>0: accent("wheel_spin")

# Firing time includes the interval between consecutive shots, only after
# the first real launch. A stopped trigger cannot restart it mid-cooldown.
func firing_clock(held: bool,hot: bool) -> void:
	live_fire = held and not ship.locked and (ship.shot or live_fire)
	heat.clock(held,live_fire,hot)
	guns.clock(held,live_fire)

func fire(a: Vector2, dir: Vector2, rapid: bool, shield: bool, hot: bool, main: float, high := false) -> Dictionary:
	var info := {"start":a,"dir":dir,"shield":shield,"track":0.0,"main":main,"rapid":rapid,"hot":hot}
	info.high = high
	if hot and p.active(P.HEAT):
		if now-last_hot_shot>24: accent("kiln_bite")
		last_hot_shot = now
	growth.launch(info)
	terminal.fire(a,dir)
	guns.stamp(info)
	heat.launch(info)
	growth.record(Event.FIRE)
	if rapid and pulse_age>0 and pulse_age<=240 and dial_mode==Dial.MARK: info.dial = r.magnitude(88)/100.0
	if r.tick(126,Mod.LANCE_INTERVAL):
		var target := nearest(a)
		if target:
			beam(a,edge(a,a.direction_to(target.p)),info.main*Mod.lance(r.p,r.quality(126)),"a2f6fc",false,null,optical_radius(126),126)
			lab.audio.notify("star_lance")
	return info

func reset_batch() -> void:
	sound_ticks.clear()
	last_hot_shot = -999
	wheel_at = -999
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
	if p.active(P.TIME): accent("escapement_pair")
	terminal.overdrive()
	flight.pulse()
	if ready(88):
		cooldown[88] = now+Run.DATA[88].cd
		dial_mode = Dial.MARK
	silence_pending = ready(95)

func try_silence() -> void:
	if not silence_pending: return
	if pulse_age>36 or lab.duel.pulse<=0:
		silence_pending = false
		return
	var sparks := PackedVector2Array()
	for b: Variant in lab.duel.active:
		if b.remaining<=0 or b.kind not in [Duel.Kind.DIRECT,Duel.Kind.ROW]: continue
		b.remaining = 0
		# Keep the flash budget bounded even during a full barrage.
		if sparks.size()<40: sparks.append(b.pos)
	if not sparks.is_empty():
		silence_pending = false
		cooldown[95] = now+Run.DATA[95].elite_cd if r.quality(95)==2 else now+Run.DATA[95].cd
		glow(ship.pos,ship.pos,"80daf1",lab.sector.half_size.length(),24,95)
		rays.back().contacts = sparks

func pulse(_full: bool) -> void:
	var d: Duel = lab.duel
	if d.pulse>0:
		pulse_age += 1
		if pulse_age==1: _open_pulse()
		try_silence()
		var bridge_live := p.bridge_stacks()>0
		if bridge_live and not ship.bridge_active:
			bridge_at = now
			accent("bridge_slide")
		ship.bridge_active = bridge_live
	elif pulse_age:
		flight.unspool()
		if ship.bridge_active: bridge_close = now
		ship.bridge_active = false
		silence_pending = false
		dial_mode = Dial.OFF
		if ready(52) and lances==0:
			lances = discharge_count(r,pulse_age)
			lance_wait = 36
			lance_fired = 0
			lance_contacts.clear()
			lance_damage = p.shot(true,ship.redline())*r.magnitude(52)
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

func recovery() -> void:
	check_peak()
	observe_shield(lab.duel.shield)
	var ratio: float = lab.duel.shield/p.shield
	if ratio>=0.50 and depleted:
		depleted = false
		growth.record(Event.SHIELD_RECOVERED)
	if ratio>=0.90:
		low = 1
	var fraction := ship.heat/p.heat
	heat.temperature(fraction)
	if fraction>=0.75: cooling = true
	if heat.anneal_blocked: cooling = false
	if fraction<=0.50 and hot_peak:
		hot_peak = false
	if fraction<=0.45:
		if cooling and ship.quiet>ship.COOL_WAIT:
			growth.record(Event.ANNEAL)
			heat.anneal()
			cooling = false

# The luminous core is a capsule. The diffuse bloom outside it is cosmetic.
func lance_power() -> float:
	return minf(240, p.layers[P.TIME]) / 240.0

func lance_radius() -> float:
	return 6.0 + 18.0 * lance_power()

# Each visible hull covers an angular interval. Try the spaces between
# consecutive tangents as well as centres. Offset targets can overlap
# without either centre line crossing the other hull.
func lance_direction(start: Vector2) -> Vector2:
	var width := lance_radius()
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
		var radius := u.radius+width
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
			var t := Duel.contact(start-u.p,delta,u.radius+width)
			if t>1.0: continue
			weight += 1 if lance_contacts.has(u) else bodies.size()+2
			nearest_hit = minf(nearest_hit,t*t*delta.length_squared())
		if weight>score or (weight==score and nearest_hit<distance):
			score = weight
			aim = dir
			distance = nearest_hit
	return aim

# While a solo freeze holds the flight clock, only the four-tick
# discharge interval advances. Never tick other procs, fuel or cooldowns.
func advance_frozen_lances() -> void:
	if lances<=0 or lances+lance_fired!=10: return
	if next_lance>now: next_lance-=1
	fire_lance()

func fire_lance() -> void:
	if lances<=0 or now<next_lance: return
	var half: Vector2 = lab.sector.half_size-Vector2.ONE
	var start := (ship.pos+ship.gun.orthogonal()*(85 if lance_fired%2 else -85)).clamp(-half,half)
	var radius := lance_radius()
	var dir := lance_direction(start)
	if dir.is_zero_approx() or not beam(start,edge(start,dir),lance_damage,"c2acef",false,null,radius,52):
		lance_wait -= 1
		if lance_wait<=0: lances = 0
		return
	if not lance_fired: cooldown[52] = now+Run.DATA[52].cd
	next_lance = now + (4 if lances + lance_fired == 10 else 12)
	lances -= 1
	lance_fired += 1
	var ray: Dictionary = rays.back()
	ray.radius = radius
	ray.last = not lances
	ray.slots = lance_fired
	ray.threads = lance_fired+lances
	lance_launched.emit(ray,lance_fired,lance_fired+lances)

func step() -> void:
	growth.step()
	terminal.step()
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
		if f.kind==91: hull.front(f)
		if t>=1:
			if f.kind==100 and f.damage>0: hull.release_arrow(f)
			rays.erase(f)
