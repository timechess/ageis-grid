extends RefCounted

# Small rolling history of physics input. A spectator can start on any
# anchor, run FlightModel between anchors and recover two missing datagrams.
const Model := preload("res://src/flight/FlightModel.gd")
const HISTORY := 12
const STRIDE := 13
const CASING := ["rail","pressure","glass","ember","moon","guide","hot","white_core"]
var controls := PackedByteArray()
var flying := []
var expired := []
var intercepts := {}
var serial := 0

static func angle16(v: Vector2) -> int:
	return roundi(v.angle()*32768.0/PI)&65535

static func angle_at(data: PackedByteArray, offset: int) -> Vector2:
	return Vector2.from_angle(data.decode_s16(offset)*(PI/32768.0))

func command(m: Model, drive: Vector2, look: Vector2, fire: bool, push: Vector2,
		held: bool, rapid: bool, redirect: bool, turn: float, pulse: bool) -> void:
	var flags := int(fire) | (int(held)<<1) | (int(rapid)<<2) | (int(redirect)<<3)
	flags |= (int(m.shot)<<4) | (int(m.boosted)<<5) | (int(m.drift_ready)<<6) | (int(m.locked)<<7)
	flags |= (int(push!=Vector2.ZERO)<<8) | (int(pulse)<<9) | (int(is_finite(turn))<<10)
	flags |= (m.drift_phase()<<11) | (int(m.drift_ready and m.perfect_turn)<<15)
	var at := controls.size()
	controls.resize(at+STRIDE)
	controls.encode_u16(at,flags)
	controls.encode_s8(at+2,roundi(clampf(drive.x,-1,1)*127))
	controls.encode_s8(at+3,roundi(clampf(drive.y,-1,1)*127))
	controls.encode_u16(at+4,angle16(m.aim if look==Vector2.ZERO else look))
	controls.encode_u16(at+6,angle16(push))
	controls.encode_u16(at+8,angle16(m.gun))
	controls.encode_u16(at+10,(roundi(turn*32768.0/PI)&65535) if is_finite(turn) else 0)
	controls[at+12] = roundi(clampf(m.burst,0,1)*255)
	if controls.size()>HISTORY*STRIDE: controls = controls.slice(STRIDE)

# Reproduce movement, recoil and thrust only. A command cannot register
# damage, create a real projectile, consume inventory or award a bounty.
static func replay(m: Model, data: PackedByteArray, at: int) -> void:
	var f := data.decode_u16(at)
	var drive := Vector2(data.decode_s8(at+2),data.decode_s8(at+3))/127.0
	var push := angle_at(data,at+6) if f&256 else Vector2.ZERO
	var turn := data.decode_s16(at+10)*(PI/32768.0) if f&1024 else INF
	# Authoritative trigger edge includes heat locks and fractional fire rates.
	m.fire_cd = 0 if f&16 else 2
	m.locked = false
	m.energy = m.pacts.heat
	m.interval_error = 0.0
	m.step(drive,angle_at(data,at+4),bool(f&1),push,bool(f&2),bool(f&4),turn,bool(f&8))
	m.gun = angle_at(data,at+8)
	m.shot = bool(f&16)
	m.boosted = bool(f&32)
	m.drift_ready = bool(f&64)
	m.locked = bool(f&128)
	m.burst = data[at+12]/255.0

func launch(tick: int, muzzle: Vector2, velocity: Vector2, kind: int) -> void:
	serial += 1
	flying.append([serial,tick,0,muzzle,velocity,kind,0])

# Preserve the original packet size. The chord velocity reaches the exact
# current point from the original muzzle at the snapshot tick.
func steer(i: int,tick: int,pos: Vector2) -> void:
	var shot: Array = flying[i]
	shot[4] = (pos-shot[3])*(60.0/(tick-shot[1]+1))

static func mask(info: Dictionary) -> int:
	var flags := 0
	for i in CASING.size():
		if info.get(CASING[i],false): flags |= 1<<i
	return flags

func retire(i: int, tick: int, info: Dictionary) -> void:
	if i>=flying.size(): return
	var shot: Array = flying.pop_at(i)
	shot[2] = tick
	shot[6] = mask(info)
	expired.append(shot)
	while expired.size()>64 or expired[0][2]<tick-HISTORY: expired.pop_front()

func expire(id: int, tick: int) -> void:
	intercepts[id] = tick
	if intercepts.size()>256: intercepts.erase(intercepts.keys()[0])

func impacts(tick: int) -> Dictionary:
	for id: int in intercepts.keys():
		if intercepts[id]>=tick-HISTORY: break
		intercepts.erase(id)
	return intercepts

func projectiles(tick: int, details: Array) -> Array:
	var result := []
	for i in mini(flying.size(),144):
		var shot: Array = flying[i]
		if i<details.size(): shot[6] = mask(details[i])
		result.append(shot)
	for shot: Array in expired:
		if shot[2]>=tick-HISTORY: result.append(shot)
	return result
