extends Node

const T := preload("res://src/ui/UiTokens.gd")
var count := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func contrast(a: Color,b: Color,minimum: float) -> void:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	var ratio := (maxf(x,y)+0.05)/(minf(x,y)+0.05)
	check(ratio>=minimum,"%s on %s: %.2f" % [a,b,ratio])

func _ready() -> void:
	for bg: Color in [T.BG,T.PANEL,T.PANEL_HI]:
		for fg: Color in [T.TEXT,T.TEXT_DIM,T.TEXT_FAINT,T.ACCENT_CYAN,T.GOLD]:
			contrast(fg,bg,4.5)
		for fg: Color in [T.DANGER,T.SUCCESS,T.WARN,T.PURPLE,T.ACCENT_ORANGE]:
			contrast(fg,bg,3.0)
	contrast(T.INK,T.ACCENT_ORANGE,4.5)
	check(T.FONT_HINT>=18 and T.FONT_BUTTON>=22 and T.FONT_HUD>=22,"Readable type")
	print("Contrast checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
