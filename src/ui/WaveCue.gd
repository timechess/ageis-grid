extends Control

# The dial is a phase announcement, independent of scene dissolves.
# Never extend a formation, pause a relay or delay a room vote from here.
const Arrival := preload("Arrival.gd")
const Chart := preload("StarChart.gd")
const L := preload("FlightText.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const CLEAR_TIME := 1.10
const BOSS_TIME := 1.95
var clearing := false
var steady := false
var age := 0.0
var duration := 0.0
var label := ""
var detail := ""
var tint := Chart.MINT
var compact := false
var auto_clear := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	finish()

func finish() -> void:
	clearing = false
	auto_clear = false
	hide()
	set_process(false)

func _begin(delay: float, span: float, reduced: bool) -> void:
	steady = reduced
	age = -delay
	duration = span
	modulate.a = 0
	show()
	set_process(true)
	queue_redraw()

static func finale(plan: Voyage) -> bool:
	return plan.id==15 and not plan.endless and plan.mode in [Voyage.Mode.STANDARD,Voyage.Mode.AUTO]

func enter(plan: Voyage, reduced: bool, continuing := false) -> void:
	clearing = false
	auto_clear = false
	compact = continuing
	var target := plan.boss_key
	tint = Chart.MINT
	label = "Battle start" if L.english else "进入战斗"
	if plan.mode==Voyage.Mode.RUSH:
		detail = L.t(Voyage.Stats.caption(target))
	elif plan.endless>0 and plan.mode!=Voyage.Mode.SURVIVAL:
		detail = L.t("无尽  %02d")%plan.endless
	else:
		detail = ("Wave %02d" if L.english else "第 %d 波")%(plan.id+plan.endless)
	if target!="":
		if plan.groups[0]==target: label = "Boss battle" if L.english else "首领战"
		if plan.mode!=Voyage.Mode.RUSH: detail += "   ·   "+L.t(Voyage.Stats.caption(target))
		if finale(plan):
			label = "Final battle" if L.english else "最终决战"
		tint = Chart.GOLD
	# Endless formations share the field. One compact announcement covers
	# both events inside the next formation's 52 or 72 safe ticks.
	var short := plan.endless>0 and target==""
	if continuing:
		label = L.t("本波肃清")
		detail = ("Next   ·   " if L.english else "下一波   ·   ")+detail
		_begin(0.0,0.76 if short else 1.06,reduced)
	elif short:
		_begin(0.12,0.68,reduced)
	else:
		_begin(0.21,0.90,reduced)

func clear_field(message: String, boss: bool, reduced: bool, plan: Voyage = null) -> float:
	auto_clear = plan!=null and plan.mode==Voyage.Mode.AUTO and finale(plan) and not plan.cooperative
	clearing = true
	compact = false
	label = L.t(message)
	detail = ""
	tint = Chart.GOLD if boss else Chart.MINT
	if auto_clear:
		detail = L.t("自律航程")+"   ·   15 / 15"
		# Keep the last strike visible, then trace the fifteen completed stops.
		_begin(0.90,1.10 if reduced else 2.10,reduced)
		return duration-age
	var span := BOSS_TIME if boss else CLEAR_TIME
	# Leave the explosion visible before the crest comes into focus.
	_begin(span-0.99,0.99,reduced)
	return span

func _process(dt: float) -> void:
	age += dt
	if age>=duration:
		finish()
		return
	modulate.a = smoothstep(0.0,0.16,age)*(1.0-smoothstep(duration-0.23,duration,age))
	queue_redraw()

func _draw() -> void:
	if age<0: return
	var u := 1.0 if steady else smoothstep(0,0.34,age)
	var zoom := (0.55 if compact else 0.76)*(0.948+0.052*u)
	draw_rect(Rect2(Vector2.ZERO,size),Color("041323",0.18 if compact else 0.38))
	draw_set_transform(size/2,0,Vector2.ONE*zoom)
	Arrival.dial(self,age,not steady,tint)
	if auto_clear: _route_arc()
	var y := 24.0 if detail=="" else 8.0
	var width := 442
	var pt := L.fitted(Chart.FONT,label,width,73)
	draw_string(Chart.FONT,Vector2(-width/2,y),label,HORIZONTAL_ALIGNMENT_CENTER,width,pt,Chart.WHITE)
	if detail!="":
		var small := L.fitted(Chart.FONT,detail,366,29)
		draw_string(Chart.FONT,Vector2(-183,86),detail,HORIZONTAL_ALIGNMENT_CENTER,366,small,tint)
	else:
		Chart.flare(self,Vector2(0,99),13,tint)
	for side: int in [-1,1]:
		var x := Vector2.RIGHT*side
		for j in 3:
			var a := x*(35+23*j)+Vector2.UP*(100 if detail!="" else 79)
			draw_line(a,a+x*14,Color(tint,0.90-0.24*j),3.2,true)

func _route_arc() -> void:
	var progress := 1.0 if steady else smoothstep(0.16,1.42,age)
	var start := PI*0.78
	var sweep := PI*0.56
	draw_arc(Vector2.ZERO,182,start-sweep,start,64,Color(tint,0.24),2,true)
	if progress>0: draw_arc(Vector2.ZERO,182,start-sweep*progress,start,64,tint,3,true)
	for i in 15:
		var point := Vector2.from_angle(start-sweep*i/14.0)*182
		var lit := i<=progress*14
		var ink := tint if lit else Chart.DIM
		draw_circle(point,8,Chart.INK)
		if i+1 in Voyage.BOSS: Chart.flare(self,point,14 if lit else 8,ink)
		else: draw_circle(point,4,ink)
	if not steady: Chart.flare(self,Vector2.from_angle(start-sweep*progress)*182,17,Chart.WHITE)
