extends RefCounted

# The same impact can be present in several consecutive samples. Its stable
# ID and age place it once on the local timeline, even following packet loss.
const Feedback := preload("res://src/render/CombatFeedback.gd")
const Ordnance := preload("ViewOrdnance.gd")
const Stats := Ordnance.Sector.Stats
const STRIDE := 26
const KINDS := ["phase","stagger","collapse","sever","crack","graze","slipgate","bloom","clock",
	"weak","blocked","nova","slam","dash_hit","turn","warp","parry","gun","hit","drift","boost",
	"shield","armor","break","ready","pulse","win","loss","depart","emerge"]

static func capture(feedback: Feedback) -> Array:
	if feedback.events.is_empty(): return []
	var poses := []
	var data := PackedByteArray()
	data.resize(feedback.events.size()*STRIDE)
	var i := 0
	for fx in feedback.events:
		data.encode_s64(i,fx.get_instance_id())
		Ordnance.put_vec(data,i+8,fx.origin,4.0)
		data.encode_half(i+12,fx.axis.x)
		data.encode_half(i+14,fx.axis.y)
		data.encode_u32(i+16,fx.tint.to_rgba32())
		data.encode_u16(i+20,roundi(fx.age*1000))
		data.encode_u16(i+22,roundi(fx.life*1000))
		data[i+24] = KINDS.find(fx.kind)
		data[i+25] = (roundi(fx.seed_angle/0.13)&31) | (fx.facets<<5)
		if fx.encounter!="":
			# Only boss break effects need the location of detached parts.
			poses.append([i,fx.encounter,fx.angle,fx.radius,fx.bell_link,Array(fx.anchors)])
		i += STRIDE
	return [data,poses]

static func restore(packet: Array, events: Dictionary) -> bool:
	if packet.is_empty(): return true
	if packet.size()!=2 or not packet[0] is PackedByteArray or not packet[1] is Array: return false
	var data: PackedByteArray = packet[0]
	if data.size()%STRIDE or data.size()>Feedback.MAX_EVENTS*STRIDE or packet[1].size()>Feedback.MAX_EVENTS: return false
	for i in range(0,data.size(),STRIDE):
		var id := data.decode_s64(i)
		if events.has(id) or data[i+24]>=KINDS.size(): return false
		var fx := Feedback.Flash.new()
		fx.origin = Ordnance.vec(data,i+8,4.0)
		fx.axis = Vector2(data.decode_half(i+12),data.decode_half(i+14))
		fx.tint = Color.hex(data.decode_u32(i+16))
		fx.age = data.decode_u16(i+20)*0.001
		fx.life = data.decode_u16(i+22)*0.001
		fx.kind = KINDS[data[i+24]]
		fx.seed_angle = (data[i+25]&31)*0.13
		fx.facets = data[i+25]>>5
		if not fx.axis.is_finite() or fx.axis.length()>20000 or fx.life<=0 or fx.life>3: return false
		events[id] = fx
	for pose: Variant in packet[1]:
		if not pose is Array or pose.size()!=6 or not pose[0] is int or pose[0]<0 or pose[0]>=data.size() or pose[0]%STRIDE: return false
		if not pose[1] is String or pose[1] not in Stats.BOSSES or not pose[2] is float or not pose[3] is float: return false
		if not pose[4] is Vector2 or not pose[5] is Array or pose[5].size()>32: return false
		var fx: Feedback.Flash = events[data.decode_s64(pose[0])]
		if fx.kind not in ["collapse","sever","stagger"] or fx.encounter!="": return false
		fx.encounter = pose[1]
		fx.angle = pose[2]
		fx.radius = clampf(pose[3],0,2500)
		fx.bell_link = pose[4]
		for point: Variant in pose[5]:
			if not point is Vector2: return false
			fx.anchors.append(point)
	return true
