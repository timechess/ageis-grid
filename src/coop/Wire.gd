extends RefCounted

# Never deserialize objects, scenes or resources. Only primitive records leave
# the process. Bound both the compressed packet and its decoded size.
const MAX_RAW := 98304
const SCALARS := [TYPE_NIL,TYPE_BOOL,TYPE_INT,TYPE_FLOAT,TYPE_STRING,TYPE_VECTOR2,TYPE_PACKED_BYTE_ARRAY]

static func pack(event: Array, view := false) -> PackedByteArray:
	var raw := var_to_bytes(event)
	var packed := PackedByteArray()
	if raw.size()>MAX_RAW: return packed
	packed.resize(4)
	packed.encode_u32(0,raw.size())
	packed.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD if view else FileAccess.COMPRESSION_FASTLZ))
	return packed

static func plain(v: Variant, depth := 0) -> bool:
	if depth>10: return false
	match typeof(v):
		TYPE_ARRAY:
			if v.size()>512: return false
			for item: Variant in v:
				if not plain(item,depth+1): return false
		TYPE_DICTIONARY:
			if v.size()>256: return false
			for key: Variant in v:
				if typeof(key) not in [TYPE_INT,TYPE_STRING] or not plain(v[key],depth+1): return false
		TYPE_FLOAT: return is_finite(v)
		TYPE_VECTOR2: return v.is_finite()
		_: return typeof(v) in SCALARS
	return true

static func unpack(packet: PackedByteArray, view := false) -> Array:
	if packet.size()<5 or packet.size()>MAX_RAW: return []
	var length := packet.decode_u32(0)
	if length<=0 or length>MAX_RAW: return []
	var raw := packet.slice(4).decompress(length,FileAccess.COMPRESSION_ZSTD if view else FileAccess.COMPRESSION_FASTLZ)
	if raw.size()!=length: return []
	var message: Variant = bytes_to_var(raw)
	if not message is Array or message.size()<1 or not plain(message): return []
	return message
