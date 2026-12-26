extends RefCounted

const Sector := preload("res://src/combat/Sector.gd")
const FlightLog := preload("FlightLog.gd")
# Fixed width fields avoid serializing an array of Variants per round.
# Positions resolve to 1/8 world unit, speeds to 1/4 unit per second.
const THREAT := 25
const SEEKING := 0x80
const SHOT := 20
const MAX_THREATS := 512
const MAX_SHOTS := 208

static func put_vec(bytes: PackedByteArray, i: int, v: Vector2, factor := 8.0) -> void:
	bytes.encode_s16(i,clampi(roundi(v.x*factor),-32768,32767))
	bytes.encode_s16(i+2,clampi(roundi(v.y*factor),-32768,32767))

static func vec(bytes: PackedByteArray, i: int, factor := 8.0) -> Vector2:
	return Vector2(bytes.decode_s16(i),bytes.decode_s16(i+2))/factor

static func threats(d: Sector) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(mini(d.active.size(),MAX_THREATS)*THREAT)
	var i := 0
	for b in d.active:
		if i==data.size(): break
		data.encode_u32(i,b.id)
		put_vec(data,i+4,b.pos)
		put_vec(data,i+8,b.velocity,4.0)
		data.encode_u16(i+12,b.age if b.pattern else maxi(0,b.lifetime-b.remaining))
		data.encode_u16(i+14,b.remaining)
		data.encode_half(i+16,b.radius)
		data[i+18] = b.kind
		data[i+19] = b.pattern
		data[i+20] = b.motif | (SEEKING if b.seeking else 0)
		# Only one of these is used by any given visual pattern.
		if b.kind==Sector.Kind.FIELD: put_vec(data,i+21,b.end)
		elif b.pattern==Sector.Path.HOUR: put_vec(data,i+21,b.departure,4.0)
		elif b.seeking and b.wake.size()>1:
			# A straight-path seeker has no curve payload. Preserve its recent
			# turn for the viewer without adding samples to every packet.
			data.encode_float(i+21,(b.pos-b.wake[0]).angle_to(b.velocity)*2.0/(b.wake.size()-1))
		else: data.encode_float(i+21,b.curve)
		i += THREAT
	return data

static func restore_threats(data: PackedByteArray, d: Sector, index: Dictionary) -> bool:
	if data.size()%THREAT or data.size()>THREAT*MAX_THREATS: return false
	for i in range(0,data.size(),THREAT):
		var b := Sector.Threat.new()
		b.id = data.decode_u32(i)
		if index.has(b.id): return false
		b.pos = vec(data,i+4)
		b.velocity = vec(data,i+8,4.0)
		b.previous = b.pos-b.velocity/60.0
		b.age = data.decode_u16(i+12)
		b.remaining = data.decode_u16(i+14)
		b.radius = data.decode_half(i+16)
		b.kind = data[i+18]
		b.pattern = data[i+19]
		b.motif = data[i+20] & ~SEEKING
		b.seeking = (data[i+20] & SEEKING)!=0
		if b.seeking and (b.kind!=Sector.Kind.DIRECT or b.pattern!=Sector.Path.STRAIGHT): return false
		if b.kind==Sector.Kind.FIELD: b.end = vec(data,i+21)
		elif b.pattern==Sector.Path.HOUR: b.departure = vec(data,i+21,4.0)
		else: b.curve = data.decode_float(i+21)
		if not is_finite(b.radius) or b.radius<=0 or b.radius>1024 or not is_finite(b.curve): return false
		if b.pattern>Sector.Path.HOUR or b.kind>=Sector.Kind.size(): return false
		d.active.append(b)
		index[b.id] = b
	return true

static func shots(logbook: FlightLog, tick: int, details: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	if not logbook: return bytes
	var records := logbook.projectiles(tick,details)
	bytes.resize(records.size()*SHOT)
	var i := 0
	for shot: Array in records:
		bytes.encode_u32(i,shot[0])
		bytes.encode_u32(i+4,shot[1])
		bytes.encode_u16(i+8,shot[2]-shot[1]+1 if shot[2] else 0)
		put_vec(bytes,i+10,shot[3])
		put_vec(bytes,i+14,shot[4],4.0)
		bytes[i+18] = shot[5]
		bytes[i+19] = shot[6]
		i += SHOT
	return bytes

static func restore_shots(bytes: PackedByteArray, tick: int, index: Dictionary) -> bool:
	if bytes.size()%SHOT or bytes.size()>MAX_SHOTS*SHOT: return false
	for i in range(0,bytes.size(),SHOT):
		var id := bytes.decode_u32(i)
		var start := bytes.decode_u32(i+4)
		var duration := bytes.decode_u16(i+8)
		var muzzle := vec(bytes,i+10)
		var speed := vec(bytes,i+14,4.0)
		if index.has(id) or start>tick or duration>132 or bytes[i+18]>4: return false
		var info := {"start":muzzle}
		for j in FlightLog.CASING.size():
			if bytes[i+19]&(1<<j): info[FlightLog.CASING[j]] = true
		index[id] = {"start":start,"stop":start+duration-1 if duration else start+130,
			"p":muzzle,"v":speed,"kind":bytes[i+18],"info":info}
	return true
