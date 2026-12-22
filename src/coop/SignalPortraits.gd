extends RefCounted

# Columns follow the original pilot order. Rows keep the wire frame numbers.
const TINT := ["ff986a","82caff","f4c6ff","ba9cff","ffca70","7ee8d6"]
const HELMET := [
	"M18 41 L23 24 L34 15 H66 L77 24 L82 41 L69 36 H31 Z M41 21 H59 V32 H41 Z",
	"M20 45 L10 22 L34 34 L50 8 L66 34 L90 22 L80 45 L61 37 L50 46 L39 37 Z",
	"M43 20 A8 8 0 1 1 57 20 M19 52 Q18 27 50 21 Q82 27 81 52 L70 40 L50 34 L30 40 Z",
	"M16 42 L12 15 L39 26 L50 17 L61 26 L88 15 L84 42 L65 35 L50 42 L35 35 Z",
	"M16 40 L23 10 L43 28 H57 L77 10 L84 40 L62 33 L50 41 L38 33 Z",
	"M16 42 L25 25 L50 17 L75 25 L84 42 H73 L68 33 H32 L27 42 Z M26 22 H44 V32 H26 Z M56 22 H74 V32 H56 Z"
]
const EYES := [
	"M32 54 Q39 43 46 54 M54 54 Q61 43 68 54",
	"M33 49 L44 54 M67 49 L56 54",
	"M38 48 V55 M62 48 V55",
	"M33 50 L43 58 M43 50 L33 58 M57 50 L67 58 M67 50 L57 58",
	"M32 48 L44 53 L32 57 M68 48 L56 53 L68 57",
	"M32 50 Q39 60 46 50 M54 50 Q61 60 68 50"
]
const LOOK := [0,2,0,2,4,5,4,1,2,0,4,0,1,3,5,1,0,1]
const MOUTH := [
	"M44 61 Q50 68 56 61", "M44 64 L50 60 L56 64", "M46 61 H54",
	"M45 61 H55", "M44 61 Q50 72 56 61 Z", "M44 65 Q50 59 56 65"
]
# Confirmation, salute, affection, question, cheer, broken shield, then two more rows.
const SIGNAL := [
	"M40 81 L47 87 L61 73", "M39 86 L50 76 L61 86 M44 89 L50 84 L56 89",
	"M50 89 L40 80 Q38 70 50 76 Q62 70 60 80 Z", "M44 77 Q45 71 53 74 Q60 78 50 82 V83 M50 88 V89",
	"M50 72 V82 M50 87 V89 M42 76 L38 73 M58 76 L62 73", "M46 73 L39 76 L42 84 L47 88 M54 73 L61 76 L58 84 L53 88 M51 74 L48 81 L52 82 L49 88",
	"M42 87 Q37 82 43 74 M50 87 Q45 82 51 74 M58 87 Q53 82 59 74", "M40 74 L48 81 L40 88 M52 74 L60 81 L52 88",
	"M41 74 H59 L43 88 H57 Z", "M46 83 Q37 73 50 72 Q63 73 54 83 Z M47 88 H53",
	"M39 79 Q50 96 61 79 M44 74 V75 M56 74 V75", "M50 72 L60 76 L58 84 L50 89 L42 84 L40 76 Z",
	"M40 74 L47 77 L44 82 M60 74 L53 77 L56 82 M46 89 L50 84 L54 89", "M40 74 H60 L40 88 H60",
	"M39 86 L47 74 V86 Z M61 86 L53 74 V86 Z", "M43 81 A7 7 0 1 1 57 81 A7 7 0 1 1 43 81 M39 81 H45 M55 81 H61 M50 71 V76 M50 86 V91",
	"M38 82 Q44 73 50 81 Q56 89 62 80", "M42 81 H58 M50 73 V89"
]

static func atlas() -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1152" height="576" viewBox="0 0 600 300">'
	for i in SIGNAL.size():
		var col := i%6
		var face: int = LOOK[i]
		svg += '<g transform="translate(%d %d)" stroke="#%s" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="#102332">'%[100*col,100*(i/6),TINT[col]]
		svg += '<path d="M12 47 V34 L33 13 M67 13 L88 34 V47 M12 59 V67 L26 81 M74 81 L88 67 V59" fill="none" opacity=".52"/>'
		svg += '<path d="M21 43 L30 30 H70 L79 43 V59 L66 74 H34 L21 59 Z"/>'
		svg += '<path d="%s" fill="#%s" fill-opacity=".32"/>'%[HELMET[col],TINT[col]]
		svg += '<path d="M18 49 V60 M82 49 V60" stroke-width="5"/>'
		svg += '<path d="%s %s" stroke="#e2fbff" stroke-width="3.6" fill="none"/>'%[EYES[face],MOUTH[face]]
		svg += '<path d="M29 80 L36 70 H64 L71 80 L64 93 H36 Z"/>'
		svg += '<path d="%s" stroke-width="3" fill="none"/></g>'%SIGNAL[i]
	var img := Image.new()
	var err := img.load_svg_from_string(svg+"</svg>")
	assert(err==OK)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
