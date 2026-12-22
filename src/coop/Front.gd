extends RefCounted

# A pilot keeps the Sector and loadout they cleared with. Replace enemies
# only. No new battle, new hull, free fuel, per-port triggers or batch heal.
const Sector := preload("res://src/combat/Sector.gd")
const Unit := Sector.Unit
const Model := Sector.Model
const Rules := preload("Routes.gd")
var sent := {}
var epoch := 0
var last_update := 0

static func clearance(a: Vector2, b: Vector2, size: Vector2) -> float:
	var d := (a-b).abs()
	return d.min((size-d).abs()).length()

static func spawn(d: Sector, pos: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var gap := -INF
	for i in 32:
		var pair := i>>1
		var x := 260+195*(pair%4)
		var y := (125+248*((pair>>2)%2))*(1 if pair<8 else -1)
		var p := Vector2(x,y)*(1 if i%2==0 else -1)*d.arena_size/Vector2(1920,1080)
		p = p.clamp(-d.half_size+Vector2(95,125),d.half_size-Vector2(95,125))
		var room := clearance(p,pos,d.arena_size)-220
		# Reserve the crew list and personal leak counters at entry. Once
		# ships start moving the corresponding instruments fade locally.
		var screen := (p+d.half_size)*Vector2(1920,1080)/d.arena_size
		var crew := screen.clamp(Vector2.ZERO,Vector2(354,438))
		var tally := screen.clamp(Vector2(1480,0),Vector2(1920,313))
		room = minf(room,minf(screen.distance_to(crew),screen.distance_to(tally))-120)
		for other in d.units:
			if other.hp>0:
				room = minf(room,clearance(p,other.p,d.arena_size)-other.radius-112)
		if room>gap:
			best = p
			gap = room
	return best

func enter(d: Sector, ship: Model, s: Dictionary) -> void:
	epoch = s.seq
	sent.clear()
	d.relay = true
	d.finished = false
	d.intro = 0
	d.active.clear()
	d.zones.clear()
	d.explosions.clear()
	d.units.clear()
	d.incoming = ""
	d.incoming_at.clear()
	d.ram_unit = null
	d.mirror = false
	d.batch_id += 1
	d.battle = 0
	d.defeated.clear()
	d.wave = 0
	d.waves = PackedStringArray([""])
	d.total_hull = 0
	for uid: int in s.field: d.total_hull += d.voyage.hp(s.ships[uid].k)
	sync(d,ship,s)

func _restore(d: Sector, u: Unit, a: Array) -> void:
	u.hp = clampi(a[0],1,u.cap)
	u.cd = clampi(a[5],25,600)
	# A new field has no aim locks, warning zones or temporary attachments.
	# Clocks count down before steering. Re-arm only an unfired attack.
	if u.k in Sector.Wing.TYPES:
		u.cd = maxi(75,u.cd) if a[5]>0 else maxi(-47,a[5])
	elif u.k=="E": u.cd = maxi(105,u.cd) # weave
	elif u.k=="N": u.cd = maxi(Sector.Shell.LOAD+1,u.cd)
	elif u.k=="L": u.cd = maxi(111,u.cd) # laser orb
	elif u.k=="V": u.cd = maxi(49,u.cd) # intercept
	u.age = clampi(a[6],0,7200)
	for part in d.units:
		if part.parent==u:
			part.hp = clampi(a[1 if part.offset.y>0 else 2],0,part.cap)

func sync(d: Sector, ship: Model, s: Dictionary) -> void:
	if not d.relay or epoch!=s.seq: return
	var slots := []
	d.left = 0
	for uid: int in s.field:
		if sent.has(uid): continue
		if slots.size()<Rules.LIMIT: slots.append(uid)
		else: d.left += d.voyage.hp(s.ships[uid].k)
	var present := {}
	# A leaving player's hulls withdraw without triggering kills or prizes.
	for u in d.units:
		if u.fleet_id>0:
			if not u.fleet_id in slots:
				u.hp = 0
				for x in d.units:
					if x.owner==u or x.parent==u: x.hp = 0
			elif u.hp>0: present[u.fleet_id] = true
	d.units = d.units.filter(func(u: Unit) -> bool: return u.hp>0)
	var lineup := ""
	for uid: int in slots:
		var k: String = s.ships[uid].k
		lineup += k
		if present.has(uid): continue
		var point := spawn(d,ship.pos)
		var state: Array = s.wounds.get(uid,[])
		if not state.is_empty():
			var last := Vector2(state[3],state[4])
			if absf(last.x)+85<d.half_size.x and absf(last.y)+115<d.half_size.y and clearance(ship.pos,last,d.arena_size)>235:
				point = last
		var u := d.deploy(k,point,slots.find(uid))
		u.fleet_id = uid
		u.prize = s.ships[uid].prize
		if not state.is_empty(): _restore(d,u,state)
		d.style.effect.emit("crack",point,u.face)
	d.waves[0] = lineup
	d.health = d.left
	for u in d.units:
		if u.fleet_id>0 or u.parent: d.health += u.hp
	if not d.units.is_empty():
		d.sentry = d.units[0].p
		d.old_sentry = d.sentry

# A read-only counter for the displayed sample. The captain remains the
# sole authority on the actual cost and rewards, including any withdrawals.
func tally(d: Sector, s: Dictionary) -> PackedByteArray:
	var counts := PackedByteArray()
	if not d.relay: return counts
	counts.resize(Rules.CAPACITY)
	for uid: int in s.field:
		if not sent.has(uid) and uid not in d.defeated:
			counts[s.ships[uid].owner-1] += 1
	return counts

static func hulls(d: Sector) -> Dictionary:
	var saved := {}
	for u in d.units:
		if u.hp<=0 or u.fleet_id==0: continue
		var state := [u.hp,0,0,roundi(u.p.x),roundi(u.p.y),u.cd,u.age]
		for part in d.units:
			if part.parent==u: state[1 if part.offset.y>0 else 2] = maxi(0,part.hp)
		saved[u.fleet_id] = state
	return saved

# Reconcile before the phase attack reads the number of intact joints.
# Each local arena keeps its own positions and targeting. A late arrival
# inherits the gaps without re-playing old impacts, stuns or rewards.
static func _parts(d: Sector, parts: Dictionary) -> void:
	var b := d.boss
	for u in d.units:
		if u.part_slot<0 or u.dead or u.hp<=0 or not parts.has(u.part_slot): continue
		var row: Array = parts[u.part_slot]
		if row[0]>=u.hp: continue
		if row[0]>0:
			u.hp = row[0]
			if b.time>0: u.flash = maxi(u.flash,3)
			continue
		# The socket actually hit owns the event and closes its mate.
		if not row[1]: continue
		if b.time==0 and u.k=="scale":
			b.inherit_gap(u)
		elif d.voyage.seat==row[1]:
			d.kill(u,row[2])
		else:
			u.dead = true
			u.hp = 0
			b.remote_break = true
			b.destroyed(d,u)
			b.remote_break = false

static func shared(d: Sector, core: Dictionary, published := -1) -> void:
	if not d.boss or core.is_empty(): return
	var b := d.boss
	var same_shell: bool = b.phase==core.phase
	b.core.hp = core.hp if published<0 else published
	d.health = b.core.hp
	if not core.parts.is_empty() and (same_shell or core.key=="D"): _parts(d,core.parts)
	if core.hp==0:
		if not b.core.dead: d.kill(b.core)
		d.finished = true
	elif not same_shell:
		# Late arrivals join the current shell without replaying missed attacks.
		if b.time==0:
			b.phase = core.phase
			b.core.seen_hp = b.core.hp
		else:
			b.phase = core.phase-1
			b.change_phase(d)
		d.shared_damage = 0
		b.clear_hits()
