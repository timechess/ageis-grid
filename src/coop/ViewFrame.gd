extends RefCounted

# A bounded independently decodable world anchor. The viewer interpolates
# between anchors, never between their irregular network arrival times.
const Wire := preload("Wire.gd")
const Sector := preload("res://src/combat/Sector.gd")
const ViewEffects := preload("ViewEffects.gd")
const Ordnance := preload("ViewOrdnance.gd")
const FlightLog := preload("FlightLog.gd")
const Audio := preload("res://src/audio/FlightAudio.gd")
const Unit := Sector.Unit
const Model := Sector.Model
const Trail := Sector.Trail
const DisplayState := preload("res://src/render/ModuleState.gd")
const LENGTH := 27
const REACTOR := 1<<13
const FUSE_SHIFT := 14
const FLAME_SHIFT := 16
const EMBER_SHIFT := 24
const SONIC_SHIFT := 26
const HEAT_SHIFT := 41 # 15 bits above SONIC_SHIFT
const Sonic := preload("res://src/render/SonicWake.gd")
const SHIP := ["pos","vel","heading","aim","gun","yaw","thrust","burst","boost_dir","exhaust_dir",
	"drift_ready","locked","rebound","rebound_left","boost_cd","sustaining","fuel","fuel_debt","turn_sign","buffered","buffer_left","fuel_delay","shot","boosted"]
const MOTION := ["speed","turn","angular","accel","brake","lateral","impulse","boost_accel","boost_speed","linear","quadratic","aux","trail","glow","gimbal","recoil"]
const DUEL := ["time","pulse","charge","armor","shield","hit_fx","armor_struck","reinforcement"]
const UNIT_FIELDS := ["p","face","hp","cap","flash","guard","ray","lock","cd","age","seq",
	"exposed","alarm","disruption","spin","jump","exit_point","joint","weak","load","offset","recoil","heading","v","entry_delay",
	"fleet_id","prize","radius","flank","vulnerable","prev","hit_tint"]
const RING_FIELDS := ["shield_ratio","heat_ratio","fuel_ratio","can_dash","locked","wing","sweep",
	"fuel_low","alert","armor_drain","heat_window"]
const HULL_FIELDS := ["bank","sweep","glow","scale","servo","_flash"]
const BOSS_FIELDS := ["phase","orientation","open","action","skill_tick","transition","stun","windup",
	"deflect","deflect_at","turn","length","sequence","radius"]
# Names shared across bosses can have different meanings. The dragon's
# jaws are a float while the crab's are references to live enemy units.
const POSE := {
	"K":["wing","gate","gate_ticks","lane","start_pos","finish","origin","apex","ambush","trail"],
	"J":["breath","pupil","deep","schools"],
	"D":["jaws","surge","spine","theta","start_pos","destination","halo","forming","lap_time",
		"sweep_axis","gate_line","gate_edge","gate_radius"],
	"O":["hand_time","eclipse","sealed","mirror_in","ghost","ghost_dir","ghost_active","echo",
		"theta","sweep","sweep_dir","hand_origin","hand_sign","shutters","chime","toll","pending",
		"rewind_left","rewind_path","reversed"],
	"A":["grip","exhaust","aim"],"R":["pluck","tonic"],"Y":["fold","flicker","trails"]
}
var sector := Sector.new()
var ids := {}
var threats := {}
var zones := {}
var shots := {}
var intercepts := {}
var tally := PackedByteArray()
var controls := PackedByteArray()
var tick := 0
var stamp := 0
var craft := Model.new()
var lights := []
var optics := 0
var accents := {}
var panel := DisplayState.blank()
var dials := {}
var faction_data := PackedByteArray()
var mark_flags := {}
var gauges := []
var palette := Color.WHITE
var options := 0
var ribbons := []
var flashes := {}
var beams := []
var sight := 113.0

static func _sample(body: Variant, keys: Array) -> Array:
	var result := []
	for key: String in keys: result.append(body.get(key))
	return result

# Each anchor starts with the same flight profile on the viewing client.
# Carry only settings which actually differ, including module upgrades.
static func _motion(tune: Dictionary) -> Array:
	var fields := []
	for key: String in MOTION:
		fields.append(tune[key] if tune[key]!=Model.Tuning.BASE[key] else null)
	return fields

static func _read(body: Variant, keys: Array, data: Array) -> bool:
	if keys.size()!=data.size(): return false
	for i in keys.size():
		var key: String = keys[i]
		if data[i]==null: continue
		if typeof(body.get(key))!=typeof(data[i]): return false
		if data[i] is Array:
			for point: Variant in data[i]:
				if not point is Vector2: return false
			body.get(key).assign(data[i])
		else: body.set(key,data[i])
	return true

static func _pose(d: Sector) -> Array:
	var b: Variant = d.boss
	if not b: return []
	var refs := [-1,-1,-1]
	if b.core.k=="D":
		refs[0] = d.zones.find(b.seal)
		if b.gate.size()==2:
			refs[1] = d.zones.find(b.gate[0])
			refs[2] = d.zones.find(b.gate[1])
	elif b.core.k=="O":
		refs[0] = d.zones.find(b.heart)
		refs[1] = d.zones.find(b.second_hand)
		if not b.hands.is_empty(): refs[2] = d.zones.find(b.hands[0])
	return [_sample(b,BOSS_FIELDS+POSE[b.core.k]),b.color.to_rgba32(),b.regalia.enabled,b.regalia.left,d.mirror,refs]

static func _pose_parts(d: Sector, packet: Array) -> bool:
	var b: Variant = d.boss
	if not b: return packet.is_empty()
	if packet.size()!=6 or not packet[0] is Array or not packet[1] is int or not packet[2] is bool or not packet[3] is int or not packet[4] is bool: return false
	if not packet[5] is Array or packet[5].size()!=3: return false
	if not _read(b,BOSS_FIELDS+POSE[b.core.k],packet[0]): return false
	if b.phase<1 or b.phase>Sector.Stats.PHASES[b.core.k].size()+1: return false
	b.color = Color.hex(packet[1])
	b.regalia.enabled = packet[2]
	b.regalia.left = packet[3]
	d.mirror = packet[4]
	var refs := []
	for index: Variant in packet[5]:
		if not index is int: return false
		refs.append(d.zones[index] if index>=0 and index<d.zones.size() else null)
	if b.core.k=="D":
		if b.spine.size()<b.LINKS+1: return false
		b.seal = refs[0]
		if refs[1] and refs[2]: b.gate.assign([refs[1],refs[2]])
		# Severed scales no longer occupy the live sector, but their still
		# empty positions along the spine are important for the renderer.
		for j: int in b.LINKS: b.joints.append(Unit.new())
	elif b.core.k=="O":
		b.heart = refs[0]
		b.second_hand = refs[1]
		if refs[2]: b.hands.append(refs[2])
	for part in d.units:
		if part.owner!=b.core: continue
		match b.core.k:
			"D":
				if part.k=="scale" and part.joint>=0 and part.joint<b.LINKS: b.joints[part.joint] = part
			"A":
				if part.k=="vise": b.jaws.append(part)
			"R":
				if part.k=="peg": b.pegs.append(part)
			"Y":
				if part.k=="twin": b.twin = part
	return true

static func _trail(path: Trail, units := []) -> Array:
	var data := PackedByteArray()
	data.resize(mini(256,path.clouds.size())*13)
	var i := 0
	for c in path.clouds:
		if i>=data.size(): break
		Ordnance.put_vec(data,i,c.center)
		data.encode_u16(i+4,c.age)
		data.encode_half(i+6,c.radius)
		data.encode_half(i+8,c.phase)
		data[i+10] = path.segments.find(c.segment)+1
		data[i+11] = clampi(c.segment.fade+1,0,255)
		data[i+12] = int(c.through) | (int(c.segment.jet)<<1) | (int(c.segment.perfect)<<2) | (int(c.segment.track>0)<<3)
		if (c.segment.jet or c.segment.track>0) and not c.velocity.is_zero_approx():
			data[i+12] |= (roundi(c.velocity.angle()*16/TAU)&15)<<4
		i += 13
	var strength := []
	var guided := PackedByteArray()
	for segment in path.segments:
		strength.append(segment.durability)
		if segment.track<=0 or not segment.target: continue
		var target := units.find(segment.target)
		if target<0 or target>=80: continue
		if guided.is_empty(): guided.resize(path.segments.size()*2)
		var slot := (strength.size()-1)*2
		guided[slot] = target+1
		guided[slot+1] = mini(segment.track,90)
	var result := [data,strength,path.life,path.durability,path.flame]
	if not guided.is_empty(): result.append(guided)
	return result

func sonic_state() -> int:
	return (options>>SONIC_SHIFT)&((1<<(HEAT_SHIFT-SONIC_SHIFT))-1)

# One sparse record per marked component. Never call HeatLoad.level here:
# it would expire stacks in the pilot simulation during packet capture.
const MARK_BYTES := 10
static func _marks(out: PackedByteArray, u: Unit, index: int, lab: Variant) -> void:
	var ink := u.etch
	var now: int = lab.sector.style.now
	var times := u.scorch.times
	if not (ink.stacks or ink.pulse) and (times.is_empty() or now-times[-1]>120): return
	var flags := int(ink.vaulted)
	if lab.fx and not lab.fx.valid(u): flags |= 2
	if lab.fx and lab.fx.flight.charging_seal(u): flags |= 8
	if lab.fx and ink.stacks>=Model.Pacts.ETCH_LIMIT and lab.fx.flight.eligible(116): flags |= 4
	var first := clampi(now-times[0],0,121) if times.size()>1 else 121
	var last := clampi(now-times[-1],0,121) if not times.is_empty() else 121
	out.append_array(PackedByteArray([index,ink.stacks,ink.last_stacks,ink.fresh,ink.pulse,ink.next,
		roundi(fposmod(ink.axis.angle(),TAU)*255/TAU),flags,first,last]))

func _restore_marks(data: PackedByteArray) -> bool:
	if data.size()<9 or (data.size()-9)%MARK_BYTES or data.size()>9+MARK_BYTES*sector.units.size(): return false
	if data[4]>63 or data[5]>7: return false
	faction_data = data.slice(0,9)
	var previous := -1
	sector.style.now = tick
	for i in range(9,data.size(),MARK_BYTES):
		var index := data[i]
		if index<=previous or index>=sector.units.size() or data[i+3]>6 or data[i+4]>6 or data[i+7]>15: return false
		previous = index
		var u := sector.units[index]
		var ink := u.etch
		if data[i+8]>121 or data[i+9]>121 or data[i+8]<data[i+9]: return false
		ink.stacks = data[i+1]
		ink.last_stacks = data[i+2]
		ink.fresh = data[i+3]
		ink.pulse = data[i+4]
		ink.next = data[i+5]
		ink.axis = Vector2.from_angle(data[i+6]*TAU/255.0)
		ink.vaulted = bool(data[i+7]&1)
		mark_flags[u] = data[i+7]
		for j in range(8,10):
			var age := data[i+j]
			if age<=120: u.scorch.times.append(tick-age)
	return true

static func capture(lab: Variant, epoch: int, stamp_ms: int, counts := PackedByteArray()) -> PackedByteArray:
	var d: Sector = lab.sector
	var craft_: Model = lab.ship
	var entities := []
	var visual: PackedByteArray = lab.factions.pack(lab.tick)
	var hazards := []
	var fx := []
	for u: Unit in d.units.slice(0,80):
		_marks(visual,u,entities.size(),lab)
		var fields := _sample(u,UNIT_FIELDS)
		# The spectator has no voyage. Send the actual tender timer in its
		# unused cooldown slot, leaving the authoritative unit untouched.
		if u.k=="H": fields[UNIT_FIELDS.find("cd")] = d.tender_delay(u)
		var link := d.units.find(u.link) if u.k in ["H","L","r"] else -1
		entities.append([u.get_instance_id(),u.k,d.units.find(u.parent),d.units.find(u.owner),fields,link])
	for z: Sector.Zone in d.zones.slice(0,48):
		var zone := [z.tag,z.shape,z.a,z.b,z.width,z.windup,z.duration,z.age,z.breach,z.reach,z.inward,z.spent,z.visible_from,z.get_instance_id()]
		if z.flight or z.passage or z.slide!=Vector2.ZERO or z.spin or not z.rail_cue.is_empty():
			zone.append([z.flight,z.passage,z.carried,z.slide,z.spin,z.pivot,z.rail_cue,z.voice_position()])
		hazards.append(zone)
	for f: Dictionary in d.explosions.slice(0,20):
		var blast := [f.p,f.r,f.life]
		if f.has("etched") or f.has("axis"): blast.append_array([f.get("axis"),f.get("etched")])
		fx.append(blast)
	var flags := (int(lab.pip)<<3) | (int(lab.aligned)<<4)
	flags |= clampi(lab.confirm,0,6)<<5
	if craft_.pacts.active(Model.Pacts.HEAT):
		flags |= REACTOR | (craft_.pacts.fuse_rank<<FUSE_SHIFT)
		flags |= clampi(craft_.pacts.layers[Model.Pacts.HEAT],0,240)<<HEAT_SHIFT
	var beams_ := []
	flags |= Sonic.state(craft_.pacts,d.ramming,d.style.now-d.style.last_ram)<<SONIC_SHIFT
	flags |= clampi(craft_.pacts.active_layers(Model.Pacts.FLAME),0,240)<<FLAME_SHIFT
	if lab.fx:
		if lab.fx.r.has(93):
			flags |= (1+clampi(floori(lab.fx.r.progress.get("93:",0.0)),0,2))<<EMBER_SHIFT
		if lab.fx.heat.beam_live:
			flags |= 256 | (clampi(lab.fx.heat.beam_at-lab.tick,0,15)<<9)
		# Attach persistent tells without creating combat rays on the pilot.
		var signals := []
		var charge: int = floori(lab.fx.terminal.frost/30)+4*floori(lab.fx.terminal.reserve/20)
		var hits := int(lab.fx.r.progress.get("107:",0))
		if charge or hits:
			signals.append([150,craft_.pos,8,{"slots":charge,"petals":hits}])
		if lab.fx.hull.anchor_until>lab.tick:
			signals.append([108,lab.fx.hull.tether,lab.fx.hull.anchor_until-lab.tick,{"petals":lab.fx.r.quality(108)}])
		for orbit: Dictionary in lab.fx.exhaust.rings:
			if orbit.end>lab.tick and signals.size()<6:
				signals.append([87,orbit.pos,orbit.end-lab.tick,{"first":orbit.left>=0}])
		# Timed ship attachments are not shots. The spectator reconstructs
		# their remaining life from the same tick as the owner.
		var h: Variant = lab.fx.heat
		var flight: Variant = lab.fx.flight
		if h.arc>lab.tick: signals.append([86,craft_.pos,h.arc-lab.tick,{}])
		if h.thunder_end>lab.tick: signals.append([98,craft_.pos,h.thunder_end-lab.tick,{"slots":clampi(h.thunder_at-lab.tick,0,24)}])
		if lab.fx.r.has(101) and maxi(h.beam_end,h.anneal_end)>lab.tick:
			signals.append([101,craft_.pos,maxi(h.beam_end,h.anneal_end)-lab.tick,{"first":h.anneal_end>lab.tick}])
		if lab.fx.wheel_at+28>lab.tick: signals.append([23,craft_.pos,lab.fx.wheel_at+28-lab.tick,{}])
		if flight.bubble_until>lab.tick: signals.append([109,craft_.pos,flight.bubble_until-lab.tick,{}])
		if flight.owed>0 and flight.due>lab.tick:
			signals.append([119,craft_.pos,flight.due-lab.tick,{"slots":flight.receipts}])
		if lab.fx.hull.wedge_end>lab.tick and lab.fx.hull.blocks>0:
			signals.append([20,craft_.pos,lab.fx.hull.wedge_end-lab.tick,{"slots":lab.fx.hull.blocks}])
		for drop: Dictionary in flight.bubbles:
			if drop.expires>lab.tick: signals.append([112,drop.pos,drop.expires-lab.tick,{"first":d.shield<lab.fx.p.shield}])
		if lab.fx.pulse_age and lab.fx.ready(52):
			signals.append([52,craft_.pos,8,{"slots":lab.fx.discharge_count(lab.fx.r,lab.fx.pulse_age),"layers":roundi(lab.fx.lance_power()*120)}])
		for item: Array in signals:
			item[3]["linked"] = true
			beams_.append([item[1],craft_.pos,0,0.0,lab.tick+item[2],item[2],item[0],0.0,item[3]])
		var visible_rays: Array = lab.fx.rays.duplicate()
		if visible_rays.size()+beams_.size()>32:
			# Preserve time-critical volleys and impact cues during screen clears.
			var priority := []
			var secondary := []
			for ray: Dictionary in visible_rays:
				if ray.kind in [52,75,91,93,97,104,148] or (ray.kind in [107,127] and ray.get("first",false)):
					priority.append(ray)
				else: secondary.append(ray)
			secondary.reverse()
			visible_rays = priority+secondary
		for ray: Dictionary in visible_rays.slice(0,32-beams_.size()):
			if ray.kind==120 and ray.has("target") and (ray.target.hp<=0 or ray.target.guard>0): continue
			var origin: Vector2 = ray.target.p if ray.has("target") and ray.target.hp>0 else ray.a
			var props := {}
			for key: String in ["axis","first","layers","petals","slots","threads","weak","linked","contacts","cuts"]:
				if ray.has(key): props[key] = Array(ray[key]) if ray[key] is PackedVector2Array else ray[key]
			beams_.append([origin,ray.b,ray.color.to_rgba32(),float(ray.radius),ray.end,ray.life,int(ray.kind),float(ray.damage),props])
	var logbook: FlightLog = lab.flight_log
	var input := logbook.controls if logbook else PackedByteArray()
	var pose := _sample(lab.hull,HULL_FIELDS)
	if lab.fx:
		var stamps := PackedByteArray()
		for unit: Unit in lab.fx.dials:
			var index := d.units.find(unit)
			var left: int = lab.fx.dials[unit].end-lab.tick
			if index>=0 and index<80 and left>0 and unit.hp>0:
				stamps.append(index)
				stamps.append(mini(240,left))
		pose.append([DisplayState.sample(lab.fx),Audio.Bank.encode(lab.fx.sound_ticks,lab.tick),stamps])
	pose.append(visual)
	if lab.fx:
		var parts := preload("res://src/render/BeamArt.gd").state(lab.fx.guns)
		if parts: pose.append(parts)
	var arrivals := []
	if d.relief:
		for flight in d.relief.flights:
			var lead := flight.entering[0]
			arrivals.append([lead.fleet_id,lead.k,lead.prize,flight.state()])
	var body := [epoch,lab.tick,stamp_ms,d.arena_size,d.level,d.intro,_sample(d,DUEL),
		_sample(craft_,SHIP),_motion(craft_.tune),entities,hazards,Ordnance.threats(d),
		Ordnance.shots(logbook,lab.tick,lab.details),_trail(lab.trail,d.units),fx,_pose(d),
		_sample(lab.rings,RING_FIELDS),pose,input,
		lab.weapons.shot_color(d.pacts).to_rgba32(),flags,ViewEffects.capture(lab.feedback),beams_,lab.aim_distance(),
		logbook.impacts(lab.tick) if logbook else {},counts,arrivals]
	return Wire.pack(body,true)

func decode(a: Array, epoch: int) -> bool:
	if a.size()!=LENGTH or a[0]!=epoch or not a[24] is Dictionary: return false
	if not a[26] is Array or a[26].size()>Sector.Relay.LIMIT: return false
	if not a[25] is PackedByteArray or a[25].size() not in [0,4]: return false
	tally = a[25]
	for count in tally:
		if count>20: return false
	for i: int in [1,2,4,5,19,20]:
		if not a[i] is int: return false
	for i: int in [6,7,8,9,10,13,14,15,16,17,21,22]:
		if not a[i] is Array: return false
	for i: int in [11,12,18]:
		if not a[i] is PackedByteArray: return false
	if not a[3] is Vector2 or a[3].x<600 or a[3].y<400 or a[3].length()>20000: return false
	if not a[23] is float or a[9].size()>80 or a[10].size()>48 or a[21].size()>24 or a[22].size()>32: return false
	tick = a[1]
	stamp = a[2]
	if tick<0 or tick>100000 or stamp<0: return false
	intercepts = a[24]
	for id: Variant in intercepts:
		if not id is int or not intercepts[id] is int or intercepts[id]>tick: return false
	controls = a[18]
	if controls.size()%FlightLog.STRIDE or controls.size()>FlightLog.HISTORY*FlightLog.STRIDE: return false
	var d := sector
	d.arena_size = a[3]
	d.half_size = d.arena_size/2
	d.level = clampi(a[4],1,15)
	d.intro = clampi(a[5],0,72)
	d.until_fire = -1
	if not _read(d,DUEL,a[6]) or not _read(craft,SHIP,a[7]) or not _read(craft.tune,MOTION,a[8]): return false
	if craft.pos.length()>40000 or craft.vel.length()>40000: return false
	for key: String in MOTION:
		if craft.tune[key] is float and (craft.tune[key]<0.0 or craft.tune[key]>20000): return false
	if craft.tune.turn<=0 or craft.tune.angular<=0 or craft.tune.boost_speed<=0 or craft.tune.trail<=0: return false
	for row: Variant in a[9]:
		if not row is Array or row.size()!=6 or not row[0] is int or not row[1] is String or not row[2] is int or not row[3] is int or not row[4] is Array or not row[5] is int: return false
		var k: String = row[1]
		if k not in Sector.Stats.ROWS and k not in Sector.Stats.PARTS: return false
		var u := d.make(k,Vector2.ZERO,1)
		if not _read(u,UNIT_FIELDS,row[4]) or u.cap<1: return false
		if ids.has(row[0]) or u.radius<=0 or u.radius>2500 or u.p.length()>40000 or u.v.length()>40000: return false
		ids[row[0]] = u
		if k in Sector.BOSSES:
			if d.boss: return false
			d.boss = Sector.BOSSES[k].new()
			d.boss.core = u
			d.boss.arena = d.half_size
	for i in d.units.size():
		var u := d.units[i]
		var row: Array = a[9][i]
		if row[2]>=0 and row[2]<i: u.parent = d.units[row[2]]
		if row[3]>=0 and row[3]<i: u.owner = d.units[row[3]]
		if row[5]>=0 and row[5]<d.units.size():
			var link := d.units[row[5]]
			if u.k=="H" and link.k!="H": u.link = link
			if u.k=="L" and link.k=="orb": u.link = link
			if u.k=="r" and link.k not in ["r","H"] and link.k.length()==1 \
					and link.k in (Sector.Stats.NORMAL+Sector.Stats.ELITE):
				u.link = link
	if not a[26].is_empty():
		if d.boss: return false
		d.relief = Sector.Relay.new()
		var occupied := {}
		for u in d.units: occupied[u.fleet_id] = true
		for row: Variant in a[26]:
			if not _matches(row,[TYPE_INT,TYPE_STRING,TYPE_INT,TYPE_ARRAY]): return false
			if row[0]<100 or row[0]>=500 or occupied.has(row[0]): return false
			if row[1].length()!=1 or row[1] not in (Sector.Stats.NORMAL+Sector.Stats.ELITE): return false
			if row[2]<0 or row[2]>3 or not Sector.Relay.valid(row[3]): return false
			d.relief.resume(row[0],row[1],row[2],row[3],d.half_size)
			occupied[row[0]] = true
	for z: Variant in a[10]:
		if not z is Array or z.size() not in [14,15] or not z[13] is int or not z[0] is String or not z[1] is int or not z[2] is Vector2 or not z[3] is Vector2 or not z[12] is int: return false
		if not z[4] is float or not z[5] is int or not z[6] is int or not z[7] is int or not z[8] is float or not z[9] is float or not z[10] is bool or not z[11] is bool: return false
		var area := d.zone(z[0],null,z[1],z[2],z[3],z[4],maxi(1,z[5]),maxi(1,z[6]))
		zones[z[13]] = area
		area.age = z[7]
		area.breach = z[8]
		area.reach = z[9]
		area.inward = z[10]
		area.spent = z[11]
		area.visible_from = clampi(z[12],0,area.windup-1)
		if z.size()==15:
			var motion: Variant = z[14]
			if not _matches(motion,[TYPE_BOOL,TYPE_BOOL,TYPE_BOOL,TYPE_VECTOR2,TYPE_FLOAT,TYPE_VECTOR2,TYPE_STRING,TYPE_VECTOR2]): return false
			if motion[6]!="" and not Audio.STRIKE_DB.has(Audio.strike_key(motion[6])): return false
			area.flight = motion[0]
			area.passage = motion[1]
			area.carried = motion[2]
			area.slide = motion[3]
			area.spin = motion[4]
			area.pivot = motion[5]
			area.rail_cue = motion[6]
			area.voice_at = motion[7]
		if d.boss and area.tag=="phase_"+d.boss.core.k: d.boss.phase_field = area
	if not _pose_parts(d,a[15]): return false
	if not Ordnance.restore_threats(a[11],d,threats) or not Ordnance.restore_shots(a[12],tick,shots): return false
	ribbons = a[13]
	if ribbons.size() not in [5,6] or not ribbons[0] is PackedByteArray or ribbons[0].size()%13 or ribbons[0].size()>3328: return false
	if not ribbons[1] is Array or not ribbons[2] is int or not ribbons[3] is int or not ribbons[4] is bool: return false
	if ribbons[2]<1 or ribbons[3]<1: return false
	if ribbons.size()==6:
		if not ribbons[5] is PackedByteArray or ribbons[5].size()!=2*ribbons[1].size(): return false
		for slot in range(0,ribbons[5].size(),2):
			var target: int = ribbons[5][slot]
			var remaining: int = ribbons[5][slot+1]
			if target>d.units.size() or remaining>90 or (target==0)!=(remaining==0): return false
	for strength: Variant in ribbons[1]:
		if not strength is int: return false
	for i in range(0,ribbons[0].size(),13):
		var r: float = ribbons[0].decode_half(i+6)
		if r<=0 or r>1024 or not is_finite(r) or not is_finite(ribbons[0].decode_half(i+8)): return false
	for f: Variant in a[14]:
		if not f is Array or f.size() not in [3,5] or not f[0] is Vector2 or not f[1] is float or not f[2] is int: return false
		var blast := {"p":f[0],"r":f[1],"life":f[2]}
		if f.size()==5:
			for j in range(3,5):
				if f[j]==null: continue
				if not f[j] is Vector2 or f[j].length()>1.001: return false
				blast["axis" if j==3 else "etched"] = f[j]
		d.explosions.append(blast)
	gauges = a[16]
	lights = a[17]
	if lights.size()>HULL_FIELDS.size() and lights[HULL_FIELDS.size()] is Array:
		var extra: Array = lights[HULL_FIELDS.size()]
		if not _matches(extra,[TYPE_PACKED_BYTE_ARRAY,TYPE_PACKED_BYTE_ARRAY,TYPE_PACKED_BYTE_ARRAY]): return false
		if not DisplayState.valid(extra[0]) or not Audio.Bank.decode(extra[1],tick,accents): return false
		panel = extra[0]
		var stamps: PackedByteArray = extra[2]
		if stamps.size()%2 or stamps.size()>sector.units.size()*2: return false
		for i in range(0,stamps.size(),2):
			if stamps[i]>=sector.units.size() or stamps[i+1]>240 or not stamps[i+1]: return false
			var unit := sector.units[stamps[i]]
			if dials.has(unit): return false
			dials[unit] = {"end":tick+stamps[i+1]}
		lights = lights.slice(0,HULL_FIELDS.size())+lights.slice(HULL_FIELDS.size()+1)
	if lights.size()==HULL_FIELDS.size()+2:
		if not lights[-1] is int or lights[-1]<0 or lights[-1]>>51: return false
		optics = lights[-1]
		lights = lights.slice(0,-1)
	if lights.size()==HULL_FIELDS.size()+1:
		if not lights[-1] is PackedByteArray or not _restore_marks(lights[-1]): return false
		lights = lights.slice(0,HULL_FIELDS.size())
	if not _matches(gauges,[TYPE_FLOAT,TYPE_FLOAT,TYPE_FLOAT,TYPE_BOOL,TYPE_BOOL,TYPE_VECTOR2,TYPE_FLOAT,TYPE_BOOL,TYPE_FLOAT,TYPE_FLOAT,TYPE_FLOAT]) or not _matches(lights,[TYPE_FLOAT,TYPE_FLOAT,TYPE_FLOAT,TYPE_VECTOR2,TYPE_FLOAT,TYPE_FLOAT]): return false
	palette = Color.hex(a[19])
	options = a[20]
	if not ViewEffects.restore(a[21],flashes): return false
	for ray: Variant in a[22]:
		if not _matches(ray,[TYPE_VECTOR2,TYPE_VECTOR2,TYPE_INT,TYPE_FLOAT,TYPE_INT,TYPE_INT,TYPE_INT,TYPE_FLOAT,TYPE_DICTIONARY]) or ray[5]<1: return false
		var effect := {"a":ray[0],"b":ray[1],"color":Color.hex(ray[2]),"radius":ray[3],
			"end":ray[4],"life":ray[5],"kind":ray[6],"damage":ray[7],"contacts":[],"cuts":[],
			"axis":Vector2.RIGHT,"first":false,"layers":1,"petals":0,"slots":0,"threads":1,"weak":false,"linked":false}
		for key: Variant in ray[8]:
			if key not in ["axis","first","layers","petals","slots","threads","weak","linked","contacts","cuts"]: return false
			var prop: Variant = ray[8][key]
			if typeof(prop)!=typeof(effect[key]): return false
			if prop is int and (prop<0 or prop>128): return false
			if prop is Array:
				for point: Variant in prop:
					if not point is Vector2: return false
			effect[key] = prop
		beams.append(effect)
	sight = clampf(a[23],113.0,5000.0)
	return true

static func _matches(row: Variant, types: Array) -> bool:
	if not row is Array or row.size()!=types.size(): return false
	for j in types.size():
		if typeof(row[j])!=types[j]: return false
	return true

func show_trail(path: Trail) -> void:
	path.life = ribbons[2]
	path.durability = ribbons[3]
	path.flame = ribbons[4]
	var data: PackedByteArray = ribbons[0]
	path.clouds.clear()
	path.segments.clear()
	var known := {}
	for i in range(0,data.size(),13):
		var id := int(data[i+10])-1
		var bits := data[i+12]
		if not known.has(id):
			var segment := Trail.Segment.new()
			segment.id = id
			segment.fade = int(data[i+11])-1
			segment.durability = ribbons[1][id] if id>=0 and id<ribbons[1].size() else 0
			segment.jet = bool(bits&2)
			segment.perfect = bool(bits&4)
			segment.track = int(bool(bits&8))
			if segment.jet and panel[DisplayState.EMBER]: segment.residual = panel[DisplayState.EMBER]*.75
			if segment.track and ribbons.size()==6 and id>=0 and 2*id+1<ribbons[5].size():
				var target: int = ribbons[5][2*id]-1
				segment.track = ribbons[5][2*id+1]
				if target>=0: segment.target = sector.units[target]
			path.segments.append(segment)
			known[id] = segment
		var c := Trail.Cloud.new()
		c.center = Ordnance.vec(data,i)
		c.previous = c.center
		c.age = data.decode_u16(i+4)
		c.radius = data.decode_half(i+6)
		c.phase = data.decode_half(i+8)
		c.through = bool(bits&1)
		c.segment = known[id]
		if c.segment.jet or c.segment.track: c.velocity = Vector2.from_angle((bits>>4)*TAU/16)
		path.clouds.append(c)
	path.queue_redraw()
