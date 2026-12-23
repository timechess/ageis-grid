extends RefCounted

# Keep a shared silhouette at cargo and discovery sizes.
const Marks := preload("ModuleMarks.gd")
const DATA := preload("res://src/build/Modules.gd").DATA
const TONES := preload("EffectText.gd").ACCENT

# Only a major faction can colour an item's backing. A transfer can supply
# a major after the printed tags, so inspect the actual list in all views.
const NEUTRAL := Color("a0a8ad")

static func fleet(tags: Array, fallback := Color.TRANSPARENT) -> Color:
	for tag: int in tags:
		if tag>=0 and tag<6: return Color(TONES[tag])
	return fallback

func paint(canvas: Control, offset: Vector2, n: int, center: Vector2, side: float, _tags: Array,recorded_tier := 0) -> void:
	canvas.draw_set_transform(offset)
	Marks.paint(canvas,recorded_tier if recorded_tier else DATA[n].tier,center,side,true)
	Marks.paint(canvas,n,center,side*0.86)
