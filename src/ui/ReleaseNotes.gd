extends Control

# Only changes to the way a voyage is played belong on this screen.
const Chart := preload("StarChart.gd")
const L := Chart.L
const Routes := preload("ModePanel.gd")
const Text := preload("EffectText.gd")
const Cover := Routes.Art
const VIEW := Routes.VIEW
const BOX := Rect2(98,70,1724,940)
const EXIT := Rect2(1553,94,206,54)
const BANNER := Rect2(163,206,907,330)
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const DIM := Chart.DIM
const WHITE := Chart.WHITE
const LINE := Chart.LINE
const VERSION := "0.9.3"
const HISTORY := [
	["0.9.0","联机航程","两到四人分守航线，接力清场，合力击破同一位首领。"],
	["0.6.0","航程计分","每过一波结算得分。选择苦难，换取更高的得分倍率。"],
	["0.5.0","苦难与无尽","首领奖励附带苦难，后续敌人更强。通关后可带着原装配挑战无尽。"]
]

var flow: Control
var pointer := Vector2.INF
var scene: Cover
var window := Control.new()
var last_paint := -1.0
var offset: Vector2:
	get: return (size-VIEW)*0.5

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	window.mouse_filter = MOUSE_FILTER_IGNORE
	window.clip_contents = true
	window.size = BANNER.size
	add_child(window)
	resized.connect(_layout)
	hide()

func _layout() -> void:
	window.position = BANNER.position+offset
	queue_redraw()

func open() -> void:
	if not scene:
		scene = Cover.new()
		scene.scale = Vector2.ONE*0.48
		scene.position = Vector2(-7,-80)
		window.add_child(scene)
		var caption := Node2D.new()
		window.add_child(caption)
		caption.draw.connect(_headline.bind(caption))
	pointer = Vector2.INF
	show()
	_layout()
	advance(flow.clock,true)

func advance(clock: float,force := false) -> void:
	if not force and (flow.lab.steady or clock-last_paint<1.0/24.0): return
	last_paint = clock
	scene.present(Routes.Mode.SURVIVAL,"",clock)

func handle(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position-offset
		queue_redraw()
	var close: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_U]
	if event is InputEventMouseButton and event.pressed:
		close = event.button_index==MOUSE_BUTTON_RIGHT or (event.button_index==MOUSE_BUTTON_LEFT and EXIT.has_point(pointer))
	if not close: return
	hide()
	flow.hero.show()
	flow.selected = 6
	flow.option_focus = -1
	flow.last_mouse = flow.get_local_mouse_position()
	flow.queue_redraw()

func _headline(c: CanvasItem) -> void:
	var h := BANNER.size.y
	var shade := Color("08141df5")
	var clear := Color(shade,0)
	c.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(577,0),Vector2(531,h),Vector2(0,h)]),PackedColorArray([shade,clear,clear,shade]))
	Chart.label(c,Vector2(52,113),"V "+VERSION,32,GOLD)
	Chart.label(c,Vector2(48,208),"全面优化",68,WHITE,406)
	c.draw_line(Vector2(53,248),Vector2(158,248),GOLD,3.4,true)
	c.draw_rect(Rect2(Vector2.ONE,BANNER.size-Vector2.ONE*2),Color(MINT,0.39),false,1.5,true)

func _routes() -> void:
	Chart.label(self,Vector2(BANNER.position.x,581),"V 0.9.2    "+L.t("特别航线"),25,MINT)
	for route in range(1,Routes.HEADINGS.size()):
		var pt := Vector2(BANNER.position.x+69,657+127*(route-1))
		if route>1:
			var a := Vector2(BANNER.position.x,pt.y-60)
			draw_line(a,a+Vector2(BANNER.size.x,0),Color(LINE,0.67),1.5,true)
		var ink: Color = Routes.ACCENTS[route]
		Chart.glow(self,pt,Vector2(86,69),Color(ink,0.14))
		Routes.route_mark(self,pt,route,ink)
		Chart.label(self,pt+Vector2(76,-5),Routes.HEADINGS[route],32,ink,737)
		Chart.label(self,pt+Vector2(76,39),Routes.COPY[route],27,WHITE,737)

func _history() -> void:
	var start := Vector2(1147,261)
	var down := Vector2.DOWN*256
	draw_line(start,start+down*(HISTORY.size()-1),LINE,2,true)
	for i in HISTORY.size():
		var item: Array = HISTORY[i]
		var pt := start+down*i
		draw_circle(pt,17,Chart.INK)
		Chart.flare(self,pt,13,MINT)
		Chart.label(self,pt+Vector2(47,9),"V "+item[0],26,MINT)
		Chart.label(self,pt+Vector2(46,68),item[1],38,WHITE,562)
		var pos := pt+Vector2(47,122)
		for line in Text.effect_lines(L.t(item[2]),564,25):
			Chart.label(self,pos,line,25,DIM)
			pos.y += 39

func _draw() -> void:
	if not visible: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("030b139e"))
	draw_set_transform(offset)
	Chart.console(self,BOX,96,GOLD)
	Chart.label(self,Vector2(163,139),"更新日志",43,WHITE)
	var over := EXIT.has_point(pointer)
	Chart.control(self,EXIT,MINT,false,over)
	Chart.label(self,EXIT.position+Vector2(0,36),"返回    Esc",23,MINT if over else WHITE,EXIT.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(BANNER,Color("081420"))
	Chart.glow(self,BANNER.position+Vector2(652,173),Vector2(390,151),Color("3878ad38"))
	_routes()
	_history()
