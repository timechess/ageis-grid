extends RefCounted

# Localize only presentation. Simulation identifiers, save data, trigger
# lookups and modal commands stay stable when the player switches language.
const EN := preload("locale/English.gd").MESSAGES
const CARDS := preload("locale/ModulesEN.gd").CARDS
const DATA := preload("res://src/build/Modules.gd").DATA
static var english := false
static var bindings := {"move_up":"W","dash":"Shift","overdrive":"空格","fire":"左键","roll":"R","freeze":"F"}
static var card_text := {}

const ROMAN := ["","I","II","III","IV","V","VI"]
const FIELDS := {"name":0,"normal":1,"elite":2,"note":3,"story":4}

static func module_text(id: int, field: String) -> String:
	var body: String = CARDS[id][FIELDS[field]] if english else DATA[id][field]
	return body.format(bindings) if "{" in body else body

static func effect(id: int, elite := false) -> String:
	return module_text(id,"elite" if elite else "normal")

# Names also appear inside transaction summaries. Longer text always uses
# the model ID and field, so identical source sentences can differ in English.
static func _index_cards() -> void:
	for i: int in DATA:
		card_text[DATA[i].name] = CARDS[i][0]

static func list(names: PackedStringArray) -> String:
	return (", " if english else "、").join(names)

static func t(source: String) -> String:
	var message := source
	if english:
		if card_text.is_empty(): _index_cards()
		message = EN.get(source,card_text.get(source,source))
	if "{" in message: return message.format(bindings)
	return message

static func fmt(pattern: String,values: Array) -> String:
	# Resolve names and descriptors before substitution, not the completed line.
	for i in values.size():
		if values[i] is String: values[i] = t(values[i])
	return t(pattern)%values

static func fitted(font: Font,s: String,w: float,pt: int) -> int:
	if w<=0: return pt
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	if width>w:
		pt = maxi(12,floori(pt*w/width))
		while pt>12 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>w: pt -= 1
	return pt

static func draw(c: CanvasItem,font: Font,p: Vector2,source: String,align: HorizontalAlignment,w: float,pt: int,color: Color) -> void:
	var s := t(source)
	if english or "{" in source: pt = fitted(font,s,w,pt)
	c.draw_string(font,p,s,align,w,pt,color)
