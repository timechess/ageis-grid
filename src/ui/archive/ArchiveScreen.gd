extends Control

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("res://src/ui/StarChart.gd")
const EffectText := preload("res://src/ui/EffectText.gd")

# The two read-only title screens share focus, hit testing and text metrics.
const FONT := preload("res://assets/fonts/Dock.otf")
const BG := Color("0a1016")
const SURFACE := Color("101c23")
const FRAME := Color("3c4e56")
const MINT := Color("89dbda")
const GOLD := Color("ffcc78")
const WHITE := Color("edf7ff")
const DIM := Color("a2b5bf")
const COOL := Color("78c3f6")
const BACK := Rect2(1640,32,213,60)
const VIEW := Vector2(1920,1080)
var flow: Control
var offset := Vector2.ZERO
var pointer := Vector2.INF
var hits := {}
var content_bottom := 0.0
var registers := preload("res://src/ui/IndexArt.gd").new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func open() -> void:
	flow.hero.hide()
	pointer = Vector2.INF
	hits.clear()
	show()
	queue_redraw()

func close() -> void:
	hide()
	flow.hero.show()
	flow.last_mouse = flow.get_local_mouse_position()
	flow.queue_redraw()

func text(x: float, y: float, value: String, sz := 23, ink := WHITE, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,FONT,Vector2(x,y),value,align,w,sz,ink)

func mid(box: Rect2, value: String, sz := 22, ink := WHITE) -> void:
	text(box.position.x,box.get_center().y+sz*0.36,value,sz,ink,box.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func panel(box: Rect2, surface := SURFACE, border := FRAME) -> void:
	Chart.plate(self,box,surface,border,14 if box.size.y>110 else 10,1.6)

func hot(box: Rect2, key: String) -> bool:
	hits[key] = box
	return box.has_point(pointer)

func tab(box: Rect2, key: String, caption: String, on := false, ink := MINT) -> void:
	var over := hot(box,key)
	if key.get_slice(" ",0) in ["panel","section","mode","tactics"] or key.begins_with("page ") and box.size.x>=200:
		Chart.tab(self,box,ink,on,over)
	else: Chart.control(self,box,ink,on,over)
	mid(box,caption,22,ink if on or over else WHITE)

func background(title: String, sub: String,scope: RefCounted = null) -> void:
	hits.clear()
	offset = (size-VIEW)*0.5
	draw_set_transform(offset)
	registers.c = self
	if scope:
		scope.c = self
		scope.console_base(Rect2(-offset,size))
	else:
		draw_rect(Rect2(-offset,size),BG)
	Chart.header(self,Rect2(-offset,size),Vector2(45,80),118)
	text(105,78,title,42,WHITE,218)
	text(347,76,sub,23,DIM)
	tab(BACK,"back","返回标题   Esc")

func paragraph(x: float,y: float,w: float,body: String,sz := 22,ink := WHITE) -> float:
	var lines: PackedStringArray = EffectText.effect_lines(body,w,sz)
	for line in lines:
		text(x,y,line,sz,ink)
		y += sz+11
	content_bottom = maxf(content_bottom,y-15.0)
	return y

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE: close()
		else: key_pressed(event.keycode)
	elif event is InputEventMouse:
		pointer = event.position-offset
		if event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				key_pressed(KEY_UP if event.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_DOWN)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				for action: String in hits:
					if not hits[action].has_point(pointer): continue
					if action=="back": close()
					else: choose(action)
					break
	queue_redraw()

func key_pressed(_key: Key) -> void:
	pass

func choose(_action: String) -> void:
	pass
