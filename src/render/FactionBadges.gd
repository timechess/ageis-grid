extends RefCounted

const BADGES := [
	preload("res://assets/badges/M01_赤线重工.png"),
	preload("res://assets/badges/M02_破阵舰团.png"),
	preload("res://assets/badges/M03_借时者.png"),
	preload("res://assets/badges/M04_蚀刻学会.png"),
	preload("res://assets/badges/M05_彗尾航社.png"),
	preload("res://assets/badges/M06_折盾工坊.png"),
	preload("res://assets/badges/S01_精准.png"),
	preload("res://assets/badges/S02_连珠.png"),
	preload("res://assets/badges/S03_活甲.png"),
	preload("res://assets/badges/S04_余烬.png"),
	preload("res://assets/badges/S05_冷凝.png"),
	preload("res://assets/badges/S06_长燃.png"),
	preload("res://assets/badges/S07_幸运签.png"),
	preload("res://assets/badges/S08_分红.png"),
	preload("res://assets/badges/S09_回澜.png"),
	preload("res://assets/badges/S10_荣誉席位.png"),
	preload("res://assets/badges/S11_共研.png"),
	preload("res://assets/badges/S12_独行.png")]

# One closed outline or a few strokes per minor, on a 24-unit grid.
const SMALL := {
	6: "M12 2 V8 M12 16 V22 M2 12 H8 M16 12 H22 M19 12 A7 7 0 1 1 5 12 A7 7 0 1 1 19 12",
	7: "M3 12 H21 M3 9 V15 M12 7 V17 M21 9 V15",
	8: "M4 4 H20 V13 L12 21 L4 13 Z M8 10 L12 14 L16 10",
	9: "M12 2 Q12 9 5 12 Q4 20 12 21 Q23 19 18 9 L15 13 Z",
	10: "M12 2 V22 M3 7 L21 17 M3 17 L21 7 M9 5 L12 8 L15 5 M9 19 L12 16 L15 19",
	11: "M3 9 L21 3 L15 17 L10 13 L3 21 L6 12 Z",
	12: "M5 6 L17 3 L20 18 L8 21 Z M10 10 L15 9 M11 14 L14 13",
	13: "M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 M9 12 L12 9 L15 12 L12 15 Z",
	14: "M2 14 Q7 3 15 5 Q22 6 20 13 Q18 17 14 12 M4 19 Q10 16 14 19 H21",
	16: "M14 12 A6 6 0 1 1 2 12 A6 6 0 1 1 14 12 M22 12 A6 6 0 1 1 10 12 A6 6 0 1 1 22 12"
}
static var small_cache := {}

static func texture(tag: int,side: float) -> Texture2D:
	if side>28 or not SMALL.has(tag): return BADGES[tag]
	var size := 24 if side<=24 else 32
	var key := Vector2i(tag,size)
	if not small_cache.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
		svg += '<path fill="none" stroke="white" stroke-width="2.4" stroke-linejoin="round" d="%s"/></svg>'%SMALL[tag]
		var img := Image.new()
		var err := img.load_svg_from_string(svg,size/24.0)
		assert(err==OK)
		small_cache[key] = ImageTexture.create_from_image(img)
	return small_cache[key]
