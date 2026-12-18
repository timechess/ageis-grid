extends RefCounted

# Localize only presentation. Simulation identifiers, save data, trigger
# lookups and modal commands stay stable when the player switches language.
const EN := preload("locale/English.gd").MESSAGES
const CARDS := preload("locale/ModulesEN.gd").CARDS
const DATA := preload("res://src/build/Modules.gd").DATA
static var english := false
static var bindings := {"move_up":"W","dash":"Shift","overdrive":"空格","fire":"左键","roll":"R","freeze":"F"}
static var card_text := {}

static func _index_cards() -> void:
	for i in range(1,DATA.size()):
		var d: Dictionary = DATA[i]
		var entry: Array = CARDS[d.name]
		card_text[d.name] = entry[0]
		card_text[d.normal] = entry[2]
		card_text[d.elite] = entry[3]
		card_text[d.note] = entry[4]
		card_text[d.story] = entry[5]

static func brief(d: Dictionary) -> String:
	# Two shelf blurbs can use the same Chinese with different English.
	return CARDS[d.name][1] if english else d.brief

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
