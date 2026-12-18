extends RefCounted

# Copy an explicit list of plain values, preserving typed arrays on restore.
static func capture(obj: Object, names: Array) -> Dictionary:
	var d := {}
	for key: String in names: d[key] = obj.get(key)
	return d.duplicate(true)

static func restore(obj: Object, data: Dictionary, names: Array) -> void:
	for key: String in names:
		var source: Variant = data[key]
		var destination: Variant = obj.get(key)
		if destination is Array: destination.assign(source)
		else: obj.set(key,source)
