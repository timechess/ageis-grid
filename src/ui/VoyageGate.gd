extends Control
# A purely visual continuation of the title pose and a separate launch rail.
# No timer gates the voyage, steps the combat model or consumes an input.
const Title := preload("TitleArt.gd")
const Chart := preload("StarChart.gd")
const CYAN := Color("6cd8f0")
const STEEL := Color("375775")
const DARK := Color("081526")
const GOLD := Color("dda66a")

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
	vessel.showroom = true
	add_child(vessel)
	finish()

func finish() -> void:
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

func release() -> void:
	finish()
	begin()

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
		if time>=0.42:
			finish()
			return
		modulate.a = 1.0-smoothstep(0.14,0.42,time)
	queue_redraw()

func _draw() -> void:
	if manifest: crossing()
	else: rails()

func crossing() -> void:
	var push := smoothstep(0,0.23,time)
	var drift := first+time
	var side := bearing.orthogonal()
	var p := vessel.position
	Title.astrolabe(self,start,drift+push*2.6)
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

func rails() -> void:
	# The central combat area is visible on the first physics step.
	var u := smoothstep(0,0.40,time)
	var mid := size*0.5
	for side: int in [-1,1]:
		var x := Vector2.RIGHT*side
		var y := Vector2.DOWN
		var outside := mid+x*(mid.x+12)
		var hub := outside-x*(114-236*u)
		for sy: int in [-1,1]:
			var v := y*sy
			var p := hub+v*125
			var q := p-x*67+v*73
			var z := q+v*minf(176,mid.y*0.31)
			var tip := z+x*203+v*36
			ink.strip(hub,outside,DARK,DARK,true)
			ink.strip(p,outside+v*125,DARK,DARK,false)
			ink.strip(q,outside+v*198,STEEL,DARK,false)
			ink.strip(z,outside+v*absf(z.y-mid.y),DARK,DARK,false)
			ink.tri(z,outside+v*absf(z.y-mid.y),tip,DARK,DARK,DARK)
			ink.stroke(PackedVector2Array([hub,p,q,z,tip]),STEEL,13)
			ink.stroke(PackedVector2Array([hub,p,q,z,tip]),CYAN,2.3)
			ink.edge(p+x*12,q+x*12,GOLD,2.4)
			for j in 7:
				var a := q+x*26+v*(27+j*19)
				ink.edge(a,a+x*44-v*11,Color(CYAN,0.65-j*0.066),6.0)
			ink.halo(q,72,Color(CYAN,0.59))
			ink.tick(q,3.4,9,Chart.WHITE)
		ink.edge(hub-y*72,hub+y*72,GOLD,3)
		for j in 17:
			var p := hub-x*(8+fposmod(j*27.29,137))+y*(fposmod(137.33*j,1041.0)-570+u*275)
			ink.edge(p,p+y*(35+7*(j%5)),Color(CYAN,0.13+j%4*0.094),1.9)
	ink.flush()
