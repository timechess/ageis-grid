extends Control

const Chart := preload("StarChart.gd")
const L := preload("FlightText.gd")
const Archive := preload("archive/Bestiary.gd")
const Crew := preload("res://src/coop/SquadArt.gd")
const Room := Crew.Room
const Rules := Room.Rules
const DURATION := Rules.APPROACH_MS*0.001
const SUN := Vector2(1440,420)
const MID := HORIZONTAL_ALIGNMENT_CENTER
const GOLD := Chart.GOLD
const WHITE := Chart.WHITE
const ICE := Chart.MINT
const FIRE := Color("fd864f")
var flow: Variant
var sky := ShaderMaterial.new()
var opponent := Archive.Art.new()
var pilots: Array[Dictionary] = []
var total := 0
var elapsed := 0.0
var linked := false
var steady := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var field := ColorRect.new()
	sky.shader = preload("res://assets/shaders/Horizon.gdshader")
	sky.set_shader_parameter("route",3)
	field.material = sky
	field.mouse_filter = MOUSE_FILTER_IGNORE
	field.show_behind_parent = true
	add_child(field)
	field.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(opponent)
	resized.connect(_pose)
	finish()

func solo(head: String, points: int) -> void:
	pilots.clear()
	total = points
	_begin(head,false)
	set_process(true)

# Use the room deadline even after a lost packet or captain transfer. Only
# active ships contribute. Spectators see exactly the same chart.
func follow(room: Room) -> void:
	var ms := room.approach_left()
	if not ms:
		if linked: finish()
		return
	var active := room.active()
	if not linked or active.size()!=pilots.size():
		pilots.clear()
		total = 0
		for id: int in active:
			var pilot: Dictionary = room.s.pilots[id]
			pilots.append({"id":id,"name":pilot.name,"life":pilot.life,"strategy":pilot.strategy,"frame":pilot.get("frame",0)})
			total += pilot.life
	if not linked: _begin(room.head(),true)
	_seek(DURATION-ms*0.001)

func _begin(head: String, team: bool) -> void:
	linked = team
	elapsed = 0.0
	steady = flow.lab.steady
	opponent.preview = head
	opponent.rotation = Archive.ROTATE[head]
	flow.lab.audio.notify("ui_chart")
	show()
	_pose()

func _seek(seconds: float) -> void:
	if elapsed<1.74 and seconds>=1.74: flow.lab.audio.notify("ui_clasp")
	elapsed = seconds
	if elapsed>=DURATION: finish()
	else: _pose()

func _process(delta: float) -> void:
	_seek(elapsed+delta)

func handle(event: InputEvent) -> void:
	if linked: return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT: finish()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_SPACE]: finish()

func finish() -> void:
	hide()
	set_process(false)
	linked = false

func _pose() -> void:
	if not visible or opponent.preview=="": return
	var t := _time()
	sky.set_shader_parameter("canvas_size",size)
	sky.set_shader_parameter("clock",t)
	var reveal := smoothstep(1.28,2.12,t)
	var rect: Rect2 = Archive.FOOTPRINT[opponent.preview]
	var ratio := minf(735/rect.size.x,548/rect.size.y)
	opponent.scale = Vector2.ONE*ratio*lerpf(0.88,1.0,reveal)
	opponent.position = size*0.5-Vector2(960,540)+SUN-rect.get_center()*opponent.scale+Vector2(0,7*sin(t*1.5))
	opponent.modulate = Color("191122").lerp(WHITE,reveal)
	opponent.preview_clock = 0.65+0.49*t
	opponent.queue_redraw()
	modulate.a = 1.0-smoothstep(DURATION-0.25,DURATION,elapsed)
	self_modulate.a = 1.0-smoothstep(DURATION-0.54,DURATION-0.22,elapsed)
	opponent.modulate.a = self_modulate.a
	queue_redraw()

func _time() -> float:
	return 2.9 if steady else elapsed

func _mid(p: Vector2, text: String, pt: int, color: Color, width: float) -> void:
	Chart.label(self,p-Vector2(width*0.5,0),text,pt,color,width,MID)

func _draw() -> void:
	var t := _time()
	draw_rect(Rect2(Vector2.ZERO,size),Color("030a17",0.19))
	draw_set_transform(size/2-Vector2(960,540))
	var hub := Vector2(780,509) if linked else Vector2(520,505)
	var radius := 202.0 if linked else 264.0
	var ignite := smoothstep(1.42,1.78,t)
	var flash := ignite*(1.0-smoothstep(1.78,2.5,t))
	Chart.glow(self,hub,Vector2.ONE*560,Color(ICE,0.09+0.12*flash))
	if linked:
		for i in pilots.size(): _pilot(i,hub,radius,t)
	_dial(hub,radius,t,flash)
	_target(t,ignite,flash)

func _pilot(i: int, hub: Vector2, radius: float, t: float) -> void:
	var pilot := pilots[i]
	var ink: Color = Crew.COLORS[pilot.id-1]
	var row := i-(pilots.size()-1)*0.5
	var alpha := smoothstep(0.02+i*0.09,0.32+i*0.09,t)
	var pos := Vector2(128,hub.y+row*132.0)
	var join := smoothstep(0.46+0.155*i,1.03+0.155*i,t)
	var a := pos+Vector2(310,0)
	var b := hub+Vector2.LEFT.rotated(-0.31*row)*(radius+16)
	var lane := PackedVector2Array()
	var control := a+Vector2(100,0)
	var end := b+(b-hub).normalized()*88
	var head := a.bezier_interpolate(control,end,b,join)
	for j in 33: lane.append(a.bezier_interpolate(control,end,b,j/32.0))
	draw_polyline(lane,Color(ink,alpha*(0.35+0.25*join)),1.7,true)
	if not flow.comms.sticker(self,pilot.id,pos,103,alpha): Crew.portrait(self,pos,pilot.id,pilot.strategy,36,ink,alpha,pilot.frame)
	var pt := L.fitted(Chart.FONT,pilot.name,166,25)
	draw_string(Chart.FONT,pos+Vector2(55,9),pilot.name,HORIZONTAL_ALIGNMENT_LEFT,176,pt,Color(WHITE,alpha))
	Chart.label(self,pos+Vector2(233,12),str(pilot.life),36,Color(ink,alpha),54,HORIZONTAL_ALIGNMENT_RIGHT)
	Chart.glow(self,head,Vector2(37,28),Color(ink,0.51*alpha))
	Chart.flare(self,head,10+6*sin(PI*join),Color(ink,alpha))

func _dial(hub: Vector2, r: float, t: float, flash: float) -> void:
	var blend := smoothstep(0.10,0.7,t)
	draw_circle(hub,r,Color("061822",0.81*blend))
	draw_circle(hub,r+15,Color(ICE,0.21*blend),false,1.7,true)
	draw_circle(hub,r-26,Color(ICE,0.15*blend),false,1.5,true)
	for j in 120:
		var ray := Vector2.from_angle(TAU*j/120)
		draw_line(hub+ray*(r-9),hub+ray*(r-19 if j%5==0 else r-14),Color(ICE,0.47*blend),1.6,true)
	var angle := -PI*0.5
	var score := 0.0
	for i in maxi(1,pilots.size()):
		var life: int = pilots[i].life if linked else total
		var ink: Color = Crew.COLORS[pilots[i].id-1] if linked else ICE
		var share := TAU*life/total
		var add := smoothstep(0.94+i*0.155,1.34+i*0.13,t) if linked else smoothstep(0.38,1.59,t)
		score += life*add
		if add>0: draw_arc(hub,r,angle+0.012,angle+0.012+(share-0.024)*add,130,ink,6.4,true)
		angle += share
	var k := r/207.0
	var words := Color(ICE,blend)
	_mid(hub+Vector2(0,-72*k),"防线强度",roundi(27*k),words,r*1.48)
	_mid(hub+Vector2(0,50*k),str(roundi(score)),roundi((115+flash*8)*k),Color(WHITE,blend),r*1.5)
	var base := hub+Vector2(0,111*k)
	Chart.label(self,base-Vector2(124*k,0),"03:00",roundi(31*k),Color(Chart.DIM,blend),108*k,HORIZONTAL_ALIGNMENT_RIGHT)
	Chart.label(self,base+Vector2(1,0),"+ %d s"%total,roundi(31*k),Color(GOLD,smoothstep(1.6,1.9,t)),123*k)
	Chart.glow(self,hub,Vector2(r*1.75,34),Color(ICE,0.44*flash))

func _target(t: float, ignite: float, flash: float) -> void:
	Chart.glow(self,SUN,Vector2.ONE*563,Color(FIRE,0.1+0.25*flash))
	for j in 7:
		var a := TAU*j/7+t*0.033
		draw_arc(SUN,393,a+0.07,a+TAU/7-0.07,40,Color(GOLD,0.15+0.38*ignite),1.6,true)
		Chart.flare(self,SUN+Vector2.from_angle(a)*393,9,Color(GOLD,0.43+0.57*ignite))
	var reveal := smoothstep(1.28,1.94,t)
	var at := Vector2(SUN.x,885)
	var region := L.t("第 %d 波")%15+"    /    "+L.t("终焉星域")
	_mid(at,region,27,Color(GOLD,smoothstep(0.04,0.5,t)),490)
	for dir: int in [-1,1]:
		var p := at+Vector2((180 if L.english else 152)*dir,-10)
		draw_line(p,p+Vector2(125*reveal*dir,0),Color(GOLD,0.62*reveal),1.5,true)
		Chart.flare(self,p,7,Color(GOLD,reveal))
	_mid(at+Vector2(0,89+20*(1.0-reveal)),Rules.Stats.caption(opponent.preview),68,Color(WHITE,reveal),781)
