extends RefCounted

# Shared by the dock, the handbook and the tactical displays. Shapes are
# authored on a 100-unit square. Empty space is transparent at every scale.
const Glyphs := preload("ModuleGlyphs.gd")
const SIZES := [32,40,48,56,64,80,96,112,144,176,224,288,384]
static var cache := {}

# A frame identifies the shop tier. The gold outline of an entire fitted
# slot remains reserved for an elite.
const TRIM := ["","91a2ab","77c3b6","72b9ec","bbdef1","efb778","ff8760"]
const RAILS := [
	"",
	"M5 27 V6 H26 M74 6 H95 V27 M95 73 V94 H74 M26 94 H5 V73",
	"M30 6 H15 L5 16 V36 M70 6 H85 L95 16 V36 M95 64 V84 L85 94 H70 M30 94 H15 L5 84 V64",
	"M32 6 H20 L5 21 V79 L20 94 H32 M68 6 H80 L95 21 V79 L80 94 H68",
	"M5 24 V40 M95 24 V40 M95 60 V82 L83 94 H17 L5 82 V60",
	"M7 19 V81 M93 19 V81 M19 94 H40 M81 94 H60",
	"M7 19 V81 M93 19 V81 M19 93 H34 M81 93 H66"
]
const INSETS := [
	"", "",
	"M3 43 H7 V57 H3 Z M93 43 H97 V57 H93 Z",
	"M39 92 H61 L56 97 H44 Z",
	"M3 22 L21 4 H31 L3 32 Z M97 22 L79 4 H69 L97 32 Z M5 42 L10 50 L5 58 L1 50 Z M95 42 L90 50 L95 58 L99 50 Z",
	"M2 18 L18 2 H28 L2 28 Z M98 18 L82 2 H72 L98 28 Z M2 82 L18 98 H28 L2 72 Z M98 82 L82 98 H72 L98 72 Z M50 87 L57 94 L50 99 L43 94 Z",
	"M2 17 L17 2 H26 L2 26 Z M98 17 L83 2 H74 L98 26 Z M1 29 L10 38 V62 L1 71 Z M99 29 L90 38 V62 L99 71 Z M2 83 L17 98 H29 L2 71 Z M98 83 L83 98 H71 L98 71 Z M34 86 L50 92 L66 86 L50 99 Z"
]

# Faceted capitals on a 48 × 34 plate, with a common 26-unit cap height.
const ROMAN := preload("FlightText.gd").ROMAN
const STEM := "M0 4H11L8 8V26L11 30H0L3 26V8Z"
const WEDGE := "M0 4H10L8 7L13 22L18 7L16 4H26L23 8L15 30H11L3 8Z"
static var ranks: Dictionary[int,Texture2D] = {}

static func rank_svg(tier: int) -> String:
	var letters: String = ROMAN[tier]
	var x := 24.0-(letters.length()*14-3+(15 if letters.contains("V") else 0))*0.5
	var body := ""
	for letter in letters:
		var stem := letter=="I"
		var facet := "M0 4H5.5V30H0L3 26V8Z" if stem else "M0 4H5L13 26V30H11L3 8Z"
		body += '<g transform="translate(%s 0)">'%x
		body += '<path d="%s" fill="url(#metal)" stroke="#09131d" stroke-width="1.8"/>'%(STEM if stem else WEDGE)
		body += '<path d="%s" fill="url(#metal)"/>'%(STEM if stem else WEDGE)
		body += '<path d="%s" fill="#ffffff" opacity=".34"/></g>'%facet
		x += 14 if stem else 29
	var metal := '<linearGradient id="metal" x2="0" y2="1"><stop stop-color="#ffffff"/><stop offset=".48" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>'%[Color(TRIM[tier]).lightened(0.27).to_html(false),TRIM[tier]]
	return '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="34"><defs>'+metal+'</defs>'+body+'</svg>'

static func rank(c: CanvasItem,tier: int,center: Vector2,height := 26.0) -> void:
	if not ranks.has(tier):
		var image := Image.new()
		var err := image.load_svg_from_string(rank_svg(tier),3.0)
		assert(err==OK)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		ranks[tier] = ImageTexture.create_from_image(image)
	var size := Vector2(48,34)*(height/26.0)
	c.draw_texture_rect(ranks[tier],Rect2(center-size/2,size),false)

static func bezel(tier: int) -> String:
	var tint: String = TRIM[tier]
	var rim := '<path fill="none" stroke="#%s" stroke-width="2.7" opacity="0.82" d="%s"/>'%[tint,RAILS[tier]]
	if tier>1: rim += '<path fill="#%s" d="%s"/>'%[tint,INSETS[tier]]
	for i in tier:
		var x := 50.0+(i-(tier-1)*0.5)*7.1
		rim += '<path fill="#%s" d="M%.2f 3 h4.6 l-2 6 h-4.6 Z"/>'%[tint,x-1.3]
	return '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">'+rim+'</svg>'

static func paint(canvas: Control, n: int, center: Vector2, side: float, frame := false) -> void:
	# Quantize physical sizes so animating a projector never grows the cache
	# without bound. Supersample once, then draw a single textured rectangle.
	var pixels := side*canvas.get_screen_transform().x.length()
	var size := 512
	for step: int in SIZES:
		if pixels<=step*1.08:
			size = step
			break
	var key := Vector3i(n,size,int(frame))
	if not cache.has(key):
		var image := raster(n,size,frame)
		cache[key] = ImageTexture.create_from_image(image)
	canvas.draw_texture_rect(cache[key],Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),false)

static func raster(n: int, size: int, frame := false) -> Image:
	var img := Image.new()
	var source := bezel(n) if frame else svg(n)
	var err := img.load_svg_from_string(source,size*2.0/100.0)
	assert(err==OK,"Invalid mark for module %d"%n)
	img.fix_alpha_edges()
	img.resize(size,size,Image.INTERPOLATE_LANCZOS)
	return img

static func ramp(id: String, a: String, b: String) -> String:
	var highlight := '<stop offset="0.37" stop-color="#e3eff6"/><stop offset="0.43" stop-color="#c9dce8"/>' if id=="silver" else ""
	return '<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="38" y1="8" x2="62" y2="92"><stop offset="0" stop-color="#%s"/>%s<stop offset="1" stop-color="#%s"/></linearGradient>'%[id,a,highlight,b]

static func svg(n: int) -> String:
	var inks: Array = Glyphs.FIGURES[n][0]
	var defs := ramp("silver","f5fbff","a3bbcb")+ramp("steel","abc6d7","617f94")
	defs += ramp("signal",inks[0],inks[1])
	return '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100"><defs>'+defs+'</defs>'+symbol(n)+'</svg>'

static func cut(d: String, finish := "silver") -> String:
	return '<path fill="url(#%s)" d="%s"/>'%[finish,d]

static func symbol(n: int) -> String:
	var g: Array = Glyphs.FIGURES[n]
	if n==1:
		# Six paired teeth. One pair records the most recent salvo.
		var ring := ""
		for i in 6:
			var ink := "signal" if i==0 else ("steel" if i in [2,3] else "silver")
			ring += '<g transform="rotate(%d 50 50)">'%(i*60)+cut(g[1],ink)+'</g>'
		return ring+cut(g[3],"signal")
	var s := cut(g[1])+cut(g[2],"steel")+cut(g[3],"signal")
	if n==81: return '<g transform="rotate(16 50 50)">'+s+'</g>'
	return s
