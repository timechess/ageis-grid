extends RefCounted

# Command pennants have a bar, a dovetail and a flat two-ink stencil.
# Tier rails belong to modules, bare silhouettes to faction badges.
const S := preload("res://src/build/Strategies.gd")
const INK := ["84ebe0","ffce80","c7b6ff"]
const CLOTH := ["155761","784626","453778"]
const SHADOW := ["0d303d","402522","271f4a"]
const FIGURES := [
	[],
	# Additional practice, rotation, repeat departure, inspection
	["M20 46 L43 26 66 46 V58 L43 40 20 58 Z M20 64 L43 46 56 56 49 64 43 60 20 77 Z","M60 52 H69 V60 H78 V69 H69 V77 H60 V69 H51 V60 H60 Z"],
	["M19 42 L37 25 V35 H66 L77 45 H37 V55 Z M81 58 L63 75 V65 H34 L23 55 H63 V45 Z","M43 25 H53 V31 H43 Z M47 69 H57 V75 H47 Z"],
	["M15 59 H61 L53 69 H25 Z M38 22 V54 H17 Z M43 30 L58 54 H43 Z","M55 24 L71 40 55 56 V46 L61 40 55 34 Z M69 24 L85 40 69 56 V46 L75 40 69 34 Z"],
	["M43 22 A22 22 0 1 0 56 62 L71 77 79 69 64 54 A22 22 0 0 0 43 22 Z M43 29 A15 15 0 1 1 43 59 A15 15 0 1 1 43 29 Z","M30 44 L35 39 41 45 51 34 56 39 41 54 Z"],
	# Tailwind, veterans, crossing, alignment
	["M16 42 Q26 18 51 23 Q61 24 68 31 L76 23 V47 H52 L61 38 Q41 22 24 46 Z M84 56 Q74 80 49 75 Q39 74 32 67 L24 75 V51 H48 L39 60 Q59 76 76 52 Z","M52 39 L44 50 H49 L47 59 58 46 H52 Z"],
	["M32 22 L38 35 52 36 41 46 44 60 32 53 19 60 22 46 12 36 26 35 Z M68 22 L74 35 88 36 78 46 81 60 68 53 56 60 59 46 48 36 62 35 Z","M23 63 L32 59 50 66 68 59 77 63 50 76 Z"],
	["M17 24 L37 26 34 30 52 48 68 31 62 25 83 24 82 45 76 39 59 56 67 64 74 58 75 76 56 75 61 70 20 31 17 34 Z","M16 75 L17 55 23 61 39 45 46 52 30 68 36 74 Z"],
	["M19 26 H27 V33 H19 Z M31 21 H45 V39 H31 Z M49 26 H81 V33 H49 Z M19 60 H51 V67 H19 Z M55 55 H69 V73 H55 Z M73 60 H81 V67 H73 Z","M19 43 H81 V51 H19 Z"],
	# Joint fire, focal point, requisition, substitution
	["M43 64 V32 L50 20 57 32 V64 Z M24 62 L16 37 21 26 30 34 37 62 Z M63 62 L70 34 79 26 84 37 76 62 Z","M27 67 H39 L40 74 H30 Z M43 68 H57 V76 H43 Z M61 67 H73 L70 74 H60 Z"],
	["M18 25 H40 V33 H26 V44 H18 Z M82 25 V44 H74 V33 H60 V25 Z M18 71 V52 H26 V63 H40 V71 Z M82 71 H60 V63 H74 V52 H82 Z","M50 25 L56 41 72 48 56 54 50 71 44 54 28 48 44 41 Z"],
	["M16 26 H29 L35 48 H68 L76 34 H83 L73 57 H38 L40 61 H73 V67 H32 L23 33 H16 Z M40 68 A5 5 0 1 1 39.9 68 Z M64 68 A5 5 0 1 1 63.9 68 Z","M47 19 H57 V31 H67 L52 45 37 31 H47 Z"],
	["M18 28 H47 V22 L62 33 47 45 V38 H18 Z M82 69 H53 V76 L38 64 53 53 V59 H82 Z","M72 25 L82 39 72 53 62 39 Z M28 45 L38 59 28 73 18 59 Z"],
	# Remote cable, listening, graduation, copies
	["M17 28 H27 V20 H34 V28 H41 V20 H48 V28 H51 V40 Q51 52 39 53 V59 Q39 66 47 66 H58 Q65 66 65 59 V53 H74 V61 Q74 75 58 75 H46 Q30 75 30 61 V53 Q17 51 17 40 Z","M57 25 H82 V44 L76 50 H63 L57 44 Z M62 31 V38 H67 V31 Z M72 31 V38 H77 V31 Z"],
	["M54 21 Q79 21 79 44 Q79 56 67 61 Q61 64 60 69 Q57 78 46 76 Q35 74 34 64 L42 60 Q44 69 48 68 Q52 68 53 62 Q55 57 62 53 Q70 49 70 42 Q70 29 55 29 Q42 29 42 43 H33 Q33 21 54 21 Z","M48 45 Q48 35 57 35 Q66 36 64 44 Q63 48 51 54 L47 49 56 43 Z M24 28 L29 33 Q19 41 28 49 L23 55 Q8 41 24 28 Z"],
	["M14 38 L50 22 86 38 50 54 Z M29 50 L50 59 71 50 V64 Q50 79 29 64 Z","M77 44 L83 41 V60 L86 69 H74 L77 60 Z M45 38 L50 35 55 38 50 41 Z"],
	["M18 23 H56 L62 29 H25 V61 H18 Z M31 34 H67 L79 46 V75 H31 Z M39 42 V67 H71 V49 H64 V42 Z","M43 48 H61 V54 H43 Z M43 58 H66 V63 H43 Z"],
	# Turret, screen
	["M22 67 H79 V75 H22 Z M28 62 V50 Q29 34 45 34 L60 45 Q67 50 67 62 Z M51 34 L72 20 81 31 62 43 Z","M35 52 A7 7 0 1 0 49 52 A7 7 0 1 0 35 52 Z M68 47 L81 43 V51 L70 54 Z"],
	["M46 21 H54 V27 Q78 30 83 53 Q72 47 62 53 Q50 47 38 53 Q28 47 17 53 Q22 30 46 27 Z M27 42 Q34 34 43 33 L37 42 Z","M46 55 H54 V67 Q53 78 41 76 Q31 75 31 64 H39 Q39 70 43 69 Q46 69 46 65 Z M66 54 L69 60 76 63 69 66 66 73 63 66 56 63 63 60 Z"],
	# Furnace, salvage, delivery, analysis, forecast, prism
	["M15 49 H85 L78 58 H73 L65 75 H35 L27 58 H22 Z M35 58 L40 68 H60 L65 58 Z","M29 44 Q23 33 37 26 Q35 35 42 36 Q41 25 52 17 Q54 30 62 32 L66 24 Q78 38 69 44 Z"],
	["M28 22 H57 V32 H47 V41 L38 51 31 44 37 37 V32 H28 Z M17 53 H27 Q27 64 38 64 Q50 64 50 53 H60 Q60 74 38 74 Q17 74 17 53 Z","M63 28 A15 15 0 1 0 63 58 A15 15 0 1 0 63 28 Z M63 34 L69 43 63 52 57 43 Z"],
	["M32 23 H68 L79 36 H45 L40 40 H21 Z M23 41 H40 V68 H23 Z M45 41 H55 Q42 55 55 68 H45 Z","M67 39 A18 18 0 1 0 67 75 A18 18 0 1 0 67 39 Z M64 45 V59 L73 65 77 60 70 56 V45 Z"],
	["M27 21 H63 V29 H56 V40 L74 64 Q80 75 67 75 H23 Q11 75 17 64 L35 40 V29 H27 Z M42 29 V43 L25 67 H66 L49 43 V29 Z","M32 63 L40 51 47 54 53 51 60 63 Z M68 27 A6 6 0 1 0 68 39 A6 6 0 1 0 68 27 Z M76 45 A4 4 0 1 0 76 53 A4 4 0 1 0 76 45 Z"],
	["M61 17 L68 30 84 33 73 44 75 60 61 53 47 60 49 44 38 33 54 30 Z","M14 54 L40 39 45 46 19 62 Z M20 69 L43 53 41 63 28 76 Z M37 75 L61 58 70 62 51 75 Z"],
	["M50 20 L70 56 60 52 50 36 35 63 H56 L69 71 H20 Z","M11 44 H37 L33 52 H11 Z M45 49 L56 42 83 28 V37 L61 47 H84 V55 H60 L83 64 V73 L56 60 Z"]
]
static var cache := {}

static func family(id: int) -> int:
	return 2 if S.faction(id)>=0 else int(not S.CARDS[id].active)

static func color(id: int) -> Color:
	return Color(INK[family(id)])

const EDGES := ["","d6e7f8","ffc142","a3f6ff"]

static func border(frame: int,active := true) -> String:
	if frame<1 or frame>=EDGES.size(): return ""
	var tone: String = "#"+EDGES[frame]
	var lower := tone
	var upper := tone
	if frame==3:
		tone = "#78fff0"
		lower = "#c9adff"
		upper = "#ffaace"
	# Separate side rails, a pointed lower hem and one to three inlaid
	# studs make the levels identifiable at crew-portrait size.
	var hem := "V95 L50 81" if active else "V81 L50 97"
	var edge := hem+(" 91 95" if active else " 91 81")
	var path := '<path d="M9 15 %s V15" fill="none" stroke="#081627" stroke-width="10"/>'%edge
	path += '<path d="M9 15 %s" fill="none" stroke="%s" stroke-width="5"/>'%[hem,tone]
	path += '<path d="M91 15 %s" fill="none" stroke="%s" stroke-width="5"/>'%[hem,upper]
	path += '<path d="M9 67 %s V66" fill="none" stroke="%s" stroke-width="5"/>'%[edge,lower]
	if frame>=2:
		var drop := 0 if active else -11
		path += '<g transform="translate(0 %d)">'%drop
		path += '<path d="M9 61 L23 86 9 92 Z M91 61 L77 86 91 92 Z" fill="%s"/>'%lower
		path += '<path d="M10 72 L17 85 10 88 Z M90 72 L83 85 90 88 Z" fill="#fff7c2"/></g>'
		path += '<path d="M7 13 L23 13 10 24 Z M93 13 H77 L90 24 Z" fill="%s"/>'%tone
	if frame==3:
		path += '<path d="M9 15 V52 M91 46 V72" stroke="#ffdc77" stroke-width="6"/>'
		path += '<path d="M9 50 V82 M91 18 V41" stroke="#5bf5ff" stroke-width="6"/>'
		if not active: path += '<g transform="translate(0 175) scale(1 -1)">'
		path += '<path d="M7 93 L50 77 93 93 V99 L50 84 7 99 Z" fill="#ff83cb"/>'
		path += '<path d="M7 93 L50 77 V84 L7 99 Z" fill="#65ffda"/>'
		path += '<path d="M50 74 l8 7 -8 8 -8 -8 Z" fill="#fff1b6"/>'
		if not active: path += '</g>'
	for j in frame:
		var x := 50+(j*2-frame+1)*8
		path += '<path d="M%d 4 l5 5 -5 5 -5 -5 Z" fill="#102434"/>'%x
	return path

static func svg(id: int,frame := 0) -> String:
	var f := family(id)
	var ink: String = INK[f]
	var paths: Array = FIGURES[id]
	var active: bool = S.CARDS[id].active
	var cloth := "M10 10 H90 V96 L50 82 10 96 Z" if active else "M10 10 H90 V81 L50 98 10 81 Z"
	var inner := "M13 12 H87 V91 L50 78 13 91 Z" if active else "M13 12 H87 V78 L50 93 13 78 Z"
	var trim := border(frame,active)
	return ('<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">'
		+'<path d="%s" fill="#%s" stroke="#%s" stroke-width="2"/>'%[cloth,CLOTH[f],ink]
		+'<path d="%s" fill="#%s"/>'%[inner,SHADOW[f]]
		+'<path d="M3 4 H97 V14 H3 Z" fill="#%s"/>'%ink
		+'<path d="M9 7 H16 V11 H9 Z M84 7 H91 V11 H84 Z" fill="#112438"/>'
		+'<path d="%s" fill="#fcfaf0" fill-rule="evenodd"/>'%paths[0]
		+'<path d="%s" fill="#%s" fill-rule="evenodd"/>'%[paths[1],ink]+trim+'</svg>')

static func raster(id: int, pixels: int,frame := 0) -> Image:
	var image := Image.new()
	var result := image.load_svg_from_string(svg(id,frame),pixels/50.0)
	assert(result==OK,"Invalid command pennant %d"%id)
	image.fix_alpha_edges()
	image.resize(pixels,pixels,Image.INTERPOLATE_LANCZOS)
	return image

static func paint(canvas: Control, id: int, center: Vector2, side: float, tint := Color.WHITE,frame := 0) -> void:
	if not S.valid(id): return
	var pixels := side*canvas.get_screen_transform().x.length()
	var step := 256 if pixels>128 else (128 if pixels>64 else 64)
	var key := Vector3i(id,step,clampi(frame,0,3))
	if not cache.has(key): cache[key] = ImageTexture.create_from_image(raster(id,step,key.z))
	canvas.draw_texture_rect(cache[key],Rect2(center-Vector2.ONE*side/2.0,Vector2.ONE*side),false,tint)
