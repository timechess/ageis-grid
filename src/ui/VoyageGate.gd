extends Control
# Scene continuity only. WaveCue owns the centred announcements. The shop
# warning is driven by the room's remaining time even while reconnecting.
const Rules := preload("res://src/coop/Routes.gd")
const Title := preload("TitleArt.gd")
const CYAN := Color("6cd8f0")
const GOLD := Color("dda66a")
enum { IDLE, CHART, PORT, BLEND, LAUNCH }
var art := preload("TransitArt.gd").new()
var mode := IDLE
var steady := false
var seconds := 0.0
var previous: Texture2D
var blend_time := 0.0
var hull: Node2D
var fading: Array[CanvasItem] = []
var origin_size := 1.0

var vessel := preload("res://src/render/Starfighter.gd").new()
var ink := preload("InstrumentCase.gd").new()
var manifest: Control
var start := Vector2.ZERO
var bearing := Vector2.UP
var time := 0.0
var first := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	ink.c = self
	art.c = self
	vessel.showroom = true
	add_child(vessel)
	finish()

func finish() -> void:
	mode = IDLE
	previous = null
	for node in fading:
		if is_instance_valid(node): node.modulate.a = 1.0
	fading.clear()
	hull = null
	vessel.modulate.a = 1.0
	if manifest:
		manifest.modulate.a = 1.0
		manifest = null
	hide()
	vessel.hide()
	vessel.set_process(false)
	modulate.a = 1.0
	set_process(false)

func chart(view: Control, hero: Node2D, clock: float) -> void:
	finish()
	mode = CHART
	manifest = view
	manifest.modulate.a = 0.0
	first = clock
	start = hero.position
	bearing = Vector2.UP.rotated(hero.rotation)
	vessel.position = start
	vessel.scale = hero.scale
	vessel.rotation = hero.rotation
	vessel.show()
	vessel.set_process(true)
	begin()

func port(ms: int, reduced: bool) -> void:
	if ms>Rules.PORT_WARN_MS or ms<0:
		if mode==PORT: finish()
		return
	if mode!=PORT:
		finish()
		mode = PORT
		show()
	steady = reduced
	seconds = ms/1000.0
	queue_redraw()

# Only the game's last rendered frame is retained during a dissolve.
# The new scene is already interactive. No viewport is copied per frame.
func dissolve(duration := 0.27) -> void:
	finish()
	if DisplayServer.get_name()=="headless" or Engine.get_frames_drawn()<2: return
	var shot := get_viewport().get_texture().get_image()
	if not shot or shot.is_empty(): return
	previous = ImageTexture.create_from_image(shot)
	blend_time = duration
	mode = BLEND
	begin()

func release(lab: Variant=null, berth: Node2D=null) -> void:
	dissolve(0.25 if berth else 0.22)
	if not previous or not lab or lab.steady: return
	mode = LAUNCH
	if not berth: return
	# Track the actual combat hull so steering during the reveal never
	# leaves a second ship behind, even at a different aspect ratio.
	hull = lab.hull
	start = berth.position
	origin_size = berth.scale.x
	vessel.position = start
	vessel.scale = berth.scale
	vessel.rotation = 0
	vessel.sweep = berth.sweep
	vessel.modulate.a = 0
	vessel.show()
	fading.assign([hull,lab.rings,lab.wake])
	for node in fading: node.modulate.a = 0

func begin() -> void:
	time = 0.0
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	time += delta
	if manifest:
		if not manifest.visible or time>=0.69:
			finish()
			return
		# Launch into the existing planet view without zooming the camera.
		var u := maxf(0.0,(time-0.072)/0.40)
		vessel.position = start+bearing*(1130.0*u*u-13.0*sin(smoothstep(0,0.177,time)*PI))
		manifest.modulate.a = smoothstep(0.457,0.671,time)
		modulate.a = 1.0-smoothstep(0.316,0.473,time)
	else:
		if time>=blend_time: previous = null
		if time>=(0.64 if mode==LAUNCH else blend_time):
			finish()
			return
		if hull:
			var dest := hull.get_global_transform_with_canvas()
			# Hold the berth pose while its image dissolves, then bank away.
			var u := smoothstep(0.17,0.56,time)
			var handover := smoothstep(0.47,0.60,time)
			vessel.position = start.lerp(dest.origin,u)+Vector2(-42,-16)*sin(PI*u)
			vessel.rotation = lerp_angle(0.0,dest.get_rotation(),u)
			vessel.scale = Vector2.ONE*lerpf(origin_size,dest.x.length(),u)
			vessel.modulate.a = smoothstep(0,0.15,time)*(1.0-handover)
			for node in fading: node.modulate.a = handover
	queue_redraw()

func _draw() -> void:
	match mode:
		CHART: crossing()
		PORT:
			art.warning(size,seconds,steady)
			if seconds<=Rules.PORT_LOCK_MS/1000.0:
				art.market(size,1.0-seconds*1000.0/Rules.PORT_LOCK_MS,steady)
		BLEND,LAUNCH:
			if previous:
				draw_texture_rect(previous,Rect2(Vector2.ZERO,size),false,Color(Color.WHITE,1.0-smoothstep(0,blend_time,time)))
			if mode==LAUNCH: art.launch(size,time)

func crossing() -> void:
	var push := smoothstep(0,0.23,time)
	var drift := first+time
	var side := bearing.orthogonal()
	var p := vessel.position
	Title.shipyard(self,drift+push*2.6)
	Title.brand(self)
	Title.jets(self,p,bearing,vessel.scale.x,drift+push*0.82)
	for i in 47:
		var dist := fposmod(118.89*i+time*(123.0+41*(i%5))+push*315.0,1582.0)-667.0
		var q := start+side*(fposmod(157.01*i,1340.0)-670)-bearing*dist
		var tail := q-bearing*(19+push*(16+i%8*12))
		ink.edge(q,tail,Color(CYAN if i%6 else GOLD,push*(0.11+(i%4)*0.07)),1.7)
	for s: int in [-1,1]:
		var jet := p-bearing*32*vessel.scale.x+side*s*8.5*vessel.scale.x
		for i in 4:
			var h := side*(42.0-i*11)*push
			var end := jet-bearing*(1320-i*198)*push
			var color := Color(CYAN.lerp(Color.WHITE,i*0.28),push*(0.27+i*0.18))
			ink.tri(jet+h,jet-h,end,color,color,Color(CYAN,0))
		ink.halo(jet,97,Color(CYAN,push*0.88),1.7)
		ink.halo(jet,44,Color(Color.WHITE,push))
	ink.flush()
