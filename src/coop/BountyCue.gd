extends Control

const Chart := preload("res://src/ui/StarChart.gd")
const GOLD := Chart.GOLD
const DURATION := 1.20
var age := 0.0
var steady := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	finish()

func begin(reduced: bool) -> void:
	steady = reduced
	age = 0.0
	modulate.a = 0.0
	show()
	set_process(true)

func finish() -> void:
	hide()
	set_process(false)

func _process(dt: float) -> void:
	age += dt
	if age>=DURATION:
		finish()
		return
	modulate.a = smoothstep(0.0,0.10,age)*(1.0-smoothstep(0.82,DURATION,age))
	queue_redraw()

func _draw() -> void:
	var t := 0.55 if steady else age
	var open := smoothstep(0.0,0.26,t)
	var pulse := 1.0-smoothstep(0.24,0.65,t)
	var half := size*0.5
	draw_rect(Rect2(Vector2.ZERO,size),Color("020a13c9"))
	draw_set_transform(half)
	var radius := 319.0+85*(1.0-open)
	Chart.glow(self,Vector2.ZERO,Vector2(1030,530),Color(GOLD,0.13+0.08*pulse))
	draw_arc(Vector2.ZERO,radius,0,TAU,128,Color(GOLD,0.41),2,true)
	for i in 72:
		var dir := Vector2.from_angle(i*TAU/72)
		draw_line(dir*(radius+9),dir*(radius+(29 if i%6==0 else 16)),Color(GOLD,0.72 if i%6==0 else 0.34),2,true)
	for side: int in [-1,1]:
		var a := side*PI/2-0.74+0.66*t
		draw_arc(Vector2.ZERO,radius-12,a,a+1.05,36,GOLD,3,true)
		Chart.flare(self,Vector2.from_angle(a+1.05)*(radius-12),10,GOLD)
	var h := 108.0+46*open
	draw_rect(Rect2(-half.x,-h,size.x,h*2),Color("08141ef5"))
	Chart.glow(self,Vector2.ZERO,Vector2(1030,216),Color(GOLD,0.13))
	for side: int in [-1,1]:
		var rail := Vector2(0,h*side)
		draw_line(rail-Vector2.RIGHT*half.x,rail+Vector2.RIGHT*half.x,Color(GOLD,0.52),2,true)
		var inset := 396.0+(half.x-396.0)*(1.0-open)
		for j in 3:
			Chart.chevron(self,Vector2(side*(inset+j*31),0),-side*48,Color(GOLD,1.0-j*0.32),10)
		for end: int in [-1,1]:
			var tip := rail+Vector2.RIGHT*end*half.x*smoothstep(0.07,0.56,t)
			draw_line(rail,tip,Color(GOLD,0.85),3,true)
			Chart.flare(self,tip,13,GOLD)
	draw_set_transform(half+Vector2.UP*h,0,Vector2.ONE*2.85)
	draw_circle(Vector2.ZERO,14,Chart.INK)
	Chart.coin(self,Vector2.ZERO,GOLD)
	draw_set_transform(half,0,Vector2.ONE*(0.89+0.11*open))
	var en := Chart.L.english
	Chart.label(self,Vector2(-340,-50),"BOUNTY DRAFT" if en else "赏金轮选",36,GOLD,680,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.label(self,Vector2(-370,83),"YOUR TURN" if en else "轮到你选择",108,Chart.WHITE,740,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.flare(self,Vector2.DOWN*h,17,GOLD)
