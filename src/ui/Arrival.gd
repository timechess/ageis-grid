extends Control

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Sortie := preload("SortieArt.gd")
const FONT := preload("res://assets/fonts/Dock.otf")
const MINT := Color("91d9e1")
const GOLD := Color("ffd382")
const DURATION := 1.85
var elapsed := 0.0
var funds := 0
var wave := 0
var animate := true

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)

func begin(run: RefCounted,motion := true) -> void:
	animate = motion
	wave = run.wave
	funds = run.p.funds
	elapsed = 0
	modulate.a = 1
	show()
	set_process(true)
	queue_redraw()

func finish() -> void:
	hide()
	set_process(false)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed>=DURATION:
		finish()
		return
	modulate.a = 1.0-smoothstep(DURATION-0.32,DURATION,elapsed)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		finish()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_SPACE,KEY_ESCAPE]:
		finish()

func line(y: float,msg: String,sz: int,c: Color) -> void:
	L.draw(self,FONT,Vector2(-480,y),msg,HORIZONTAL_ALIGNMENT_CENTER,960,sz,c)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("050e1a",0.93))
	draw_set_transform(size/2)
	var accent := GOLD if wave==15 else MINT
	var t := dial(self,elapsed,animate,accent)
	line(-93,L.t("第 %d 波    /    15")%wave,28,accent)
	line(11+15*(1-t),"休整港",76,Chart.WHITE)
	var ink := Color(GOLD,smoothstep(0.11,0.30,elapsed) if animate else 1.0)
	var funds_x := -FONT.get_string_size(str(funds),HORIZONTAL_ALIGNMENT_LEFT,-1,36).x*0.5
	Chart.coin(self,Vector2(funds_x-8,82),ink)
	Chart.label(self,Vector2(funds_x+19,95),str(funds),36,ink)
	for i in 15:
		var x := (i-7)*17.0
		var pt := Vector2(x,160+0.0019*(13200-x*x))
		if i==wave-1: Chart.flare(self,pt,9,Chart.WHITE)
		else: draw_line(pt+Vector2.UP*4,pt+Vector2.DOWN*4,GOLD if i<wave else Chart.LINE,3,true)
	Chart.label(self,Vector2(-130,352),"空格  /  单击",20,Chart.DIM,224,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.chevron(self,Vector2(76,345),8,Chart.DIM)
	Chart.chevron(self,Vector2(87,345),8,Chart.DIM)

static func dial(canvas: Control,time: float,motion: bool,ink: Color) -> float:
	var t := smoothstep(0,0.44,time) if motion else 1.0
	var p := Vector2.ZERO
	var size_r := 257.0+31*(1-t)
	var phase := time*0.19 if motion else 0.0
	Chart.glow(canvas,p,Vector2(674,347),Color("4b90bc34"))
	canvas.draw_circle(p,size_r-17,Color("071422d6"),true,-1,true)
	canvas.draw_arc(p,size_r-18,0,TAU,128,Color(ink,0.25),1.4,true)
	canvas.draw_arc(p,size_r,0,TAU,128,Color(ink,0.42),1.6,true)
	for i in 72:
		var v := Vector2.from_angle(i*TAU/72)
		var major := i%6==0
		canvas.draw_line(v*(size_r+4),v*(size_r+(18 if major else 10)),Color(ink,0.76 if major else 0.33),2.0 if major else 1.4,true)
	for side: int in [-1,1]:
		var start := Vector2.RIGHT*side
		var reach := 380+305*t
		for j in 3:
			var pos := start*(size_r+44)+Vector2.DOWN*(j-1)*9
			canvas.draw_line(pos,Vector2(side*(reach-j*39),pos.y),Color(ink,0.53-j*0.15),1.6,true)
		var pin := start*(size_r+32)+Vector2.DOWN*3
		canvas.draw_colored_polygon(PackedVector2Array([pin+Vector2.UP*15,pin-start*22,pin+Vector2.DOWN*15]),GOLD)
		var a := phase+side*PI/2
		canvas.draw_arc(p,size_r-8,a,a+1.44,48,Color(ink,0.82),2.4,true)
		Chart.flare(canvas,Vector2.from_angle(a)*(size_r-8),8,Chart.WHITE)
	Sortie.insignia(canvas,Vector2(0,-size_r+2),ink,false)
	return t
