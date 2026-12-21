extends Control

# The same hull, enemies and boss rigs as the game, posed above Horizon.
# Each composition leaves the port side clear for the navigation column.
const Mode := preload("res://src/campaign/Voyage.gd").Mode
const Chart := preload("StarChart.gd")
const Title := preload("TitleArt.gd")
const Catalogue := preload("archive/Bestiary.gd")
const Enemy := Catalogue.Art
const Fighter := preload("res://src/render/Starfighter.gd")
const Cyan := Color("61edff")
const Copper := Color("ff9858")
const White := Chart.WHITE
const R := Vector2.RIGHT
const D := Vector2.DOWN
const ZERO := Vector2.ZERO
const BENCH := Vector2(1392,506)
const SUN := Vector2(1440,420)
const WING := [
	["V",Vector2(1540,124),0.72,2.64,0.62],
	["V",Vector2(1429,178),0.88,2.64,0.74],
	["S",Vector2(1667,262),1.95,2.61,1.0],
	["C",Vector2(1749,594),1.64,-2.87,0.98],
	["C",Vector2(1850,744),1.0,-2.87,0.78]
]
var fleet: Array[Enemy] = []
var hero := Fighter.new()
var clock := 0.0
var mode: int = Mode.STANDARD

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in WING.size():
		var enemy := Enemy.new()
		add_child(enemy)
		enemy.hide()
		fleet.append(enemy)
	hero.showroom = true
	add_child(hero)
	hero.set_process(false)

func present(which: int,opponent: String,t: float) -> void:
	mode = which
	clock = t
	var sway := sin(clock*0.94)
	for i in fleet.size():
		fleet[i].visible = mode==Mode.SURVIVAL or (mode==Mode.RUSH and i==0)
	match which:
		Mode.STANDARD: _pose(Vector2(1392,451+sin(t*1.1)*8),0.97,7.05)
		Mode.SURVIVAL:
			_pose(Vector2(1268,526+sway*9),1.018+0.025*sway,5.24)
			for i in WING.size():
				var e := fleet[i]
				var a: Array = WING[i]
				e.preview = a[0]
				e.position = a[1]+Vector2(cos(clock+i),sin(clock*0.67+i))*9
				e.scale = Vector2.ONE*a[2]
				e.rotation = a[3]
				e.modulate = Color(a[4],a[4],a[4])
		Mode.AUTO:
			_pose(BENCH,0.047*sin(t*0.43),7.38)
		Mode.RUSH:
			var boss := fleet[0]
			var frame: Rect2 = Catalogue.FOOTPRINT[opponent]
			boss.preview = opponent
			boss.rotation = Catalogue.ROTATE[opponent]
			boss.scale = Vector2.ONE*minf(864/frame.size.x,603/frame.size.y)
			boss.position = SUN-frame.get_center()*boss.scale+Vector2(0,sway*7)
			boss.modulate = Color.WHITE
			_pose(Vector2(1289+sway*12,870+cos(t)*7),0.33,2.07)
	for e in fleet:
		if e.visible:
			e.preview_clock = 0.65+t*0.41
			e.queue_redraw()
	queue_redraw()

func _pose(at: Vector2,angle: float,ratio: float) -> void:
	hero.transform = Transform2D(angle,Vector2.ONE*ratio,0,at)
	hero.sweep = 0.12+0.11*sin(clock*1.61)
	hero._time = clock
	hero.queue_redraw()

func _draw() -> void:
	match mode:
		Mode.STANDARD:
			Title.yard.draw(self,ZERO,clock)
			Title.jets(self,hero.position,Vector2.UP.rotated(hero.rotation),hero.scale.x,clock)
		Mode.SURVIVAL: _chase()
		Mode.AUTO: _gantry()
		Mode.RUSH: _corona()

# Hot, narrow core and a much wider, transparent plume. Curve the trail
# away from the column, keeping both ends attached to the moving nozzles.
func _jet(bend: float,length: float) -> void:
	var axis := Vector2.UP.rotated(hero.rotation)
	var side := axis.orthogonal()
	var ratio := hero.scale.x
	for s: int in [-1,1]:
		var start := hero.transform*(Fighter.NOZZLE*Vector2(s,1))
		var span := length+sin(4.7*clock+s)*13.0
		var tint := Cyan if mode==Mode.RUSH else Color("60ffdf")
		var turn := bend+16*s
		for i in 5:
			var r: float = ratio*[9.5,5.7,3.1,1.8,0.7][i]
			var limit: float = [1.12,1.0,0.94,0.80,0.55][i]
			var ink: Color = [Color("189bde2a"),Color(tint,0.26),Color(tint,0.77),Color("b4fff9"),White][i]
			var a := start
			var width := side*r
			var hot := ink
			for k in range(1,13):
				var f := limit*k/12.0
				var b := start-axis*(f*span)+side*(turn*f*f)
				var v := side*r*(1.0-0.83*f)
				var cold := Color(tint,ink.a*pow(1.0-k/12.0,1.2))
				draw_polygon(PackedVector2Array([a+width,a-width,b-v,b+v]),PackedColorArray([hot,hot,cold,cold]))
				a = b
				width = v
				hot = cold
		for k in 21:
			var f := fposmod(k*0.626+clock*(0.64+k%4*0.1)+s*0.27,1.0)
			var p := start-axis*f*span+side*(sin(k*69.8)*ratio*6.1+f*f*turn)
			var trail := (-axis+2.0*side*turn*f/span)*(8+k%6*5)
			draw_line(p,p+trail,Color(tint,0.68*(1.0-f)),1.4,true)
		Chart.glow(self,start,Vector2.ONE*12.0*ratio,Color(tint,0.72))

func _bolt(p: Vector2,axis: Vector2,w: float,ink: Color) -> void:
	var n := axis.orthogonal()*w
	var tail := p-axis*18*w
	var clear := Color(ink,0)
	Chart.glow(self,p,Vector2.ONE*w*6,Color(ink,0.74))
	for i in 3:
		var hot := Color(ink,0.13) if i==0 else (ink if i==1 else White)
		var v := n*(3.0 if i==0 else (1.0 if i==1 else 0.54))
		draw_polygon(PackedVector2Array([p+axis*w,p+v,tail,p-v]),PackedColorArray([hot,hot,clear,hot]))
	draw_circle(p,w*0.74,White,true,-1,true)

func _chase() -> void:
	var axis := Vector2.UP.rotated(hero.rotation)
	var side := axis.orthogonal()
	Chart.glow(self,hero.position,Vector2(352,317),Color("0517219c"))
	_jet(-192,681)
	for i in 53:
		var f := fposmod(i*0.7231+clock*(0.26+0.03*(i%4)),1.0)
		var p := Vector2(1980,141)+side*(sin(i*13.546)*578)-axis*(f*1200)
		if p.x>945:
			draw_line(p,p-axis*(21+i%7*15),Color(Cyan,0.23*sin(f*PI)),1.4,true)
	# The two wings close from different directions.
	for k in 2:
		var e := fleet[k+2]
		var dir := Vector2.from_angle(e.rotation)
		for i in 3:
			var step := fposmod(i/3.0+clock*0.26,1.0)
			var p := e.position+dir*(62+step*534)+dir.orthogonal()*(-76 if k==0 else -40)
			_bolt(p,dir,3.8+step*1.9,Color("ff764c"))
	for s: int in [-1,1]:
		var p := hero.transform*(Fighter.MUZZLE*Vector2(s,1))
		_bolt(p+axis*(124+27*s),axis,5.7,Cyan)
		Chart.glow(self,p,Vector2.ONE*52,Color("52faff9c"))
		Chart.flare(self,p,13.0,Cyan)

func _gantry() -> void:
	# Two independent sets of illuminated contacts against the dark port.
	Chart.glow(self,BENCH,Vector2.ONE*650,Color("061326ed"))
	Chart.glow(self,BENCH,Vector2.ONE*456,Color("13579288"))
	for j in range(-10,11):
		var reach := sqrt(435.0*435.0-j*j*40*40)
		var a := BENCH+R*(j*40)
		var b := BENCH+D*(j*40)
		draw_line(a-D*reach,a+D*reach,Color("85ddff16"),1.3,true)
		draw_line(b-R*reach,b+R*reach,Color("85ddff16"),1.3,true)
	draw_arc(BENCH,437,0,TAU,192,Color("97ddff50"),1.4,true)
	draw_arc(BENCH,397,0,TAU,192,Color("0a1726d0"),32,true)
	draw_arc(BENCH,413,0,TAU,192,Color("779fc373"),2,true)
	draw_arc(BENCH,381,0,TAU,192,Color("b3deff66"),2,true)
	for j in 120:
		var ray := Vector2.from_angle(TAU*j/120.0)
		var major := j%5==0
		draw_line(BENCH+ray*388,BENCH+ray*(407 if major else 396),Color(Cyan,0.63 if major else 0.21),2.1,true)
	for j in 4:
		var a := j*PI/2+clock*0.073
		draw_arc(BENCH,366,a+0.13,a+1.27,48,Color("64dfff70"),2.0,true)
		draw_arc(BENCH,433,a,a+0.32,16,Cyan,3.7,true)
		draw_arc(BENCH,431,a-0.03,a+0.36,16,Color("6eeaff29"),12,true)
		var p := BENCH+Vector2.from_angle(a+0.32)*433
		Chart.glow(self,p,Vector2.ONE*34,Color("6aefffba"))
		draw_circle(p,4,White)
	# Paired alignment marks sit on the extension of each docking rail.
	for s: int in [-1,1]:
		for k: int in [-1,1]:
			var normal := Vector2(0.79*s,0.613*k)
			var cross := normal.orthogonal()
			var z := BENCH+normal*390
			draw_line(z+normal*46,z-normal*58,Color("0b1c2b"),58,true)
			draw_line(z+normal*46,z-normal*58,Color("3b5369"),44,true)
			draw_line(z+normal*45,z-normal*53,Color("1d3148"),38,true)
			for j in 5:
				var point := z+normal*(32-j*12)
				draw_line(point-cross*12,point+cross*12,Color("5c7e95"),3.0,true)
			for j: int in [-1,1]:
				var pin := z+cross*j*16
				draw_line(pin-normal*80,pin-normal*13,Cyan,3.5,true)
				draw_line(pin-normal*130,pin-normal*84,Color(Cyan,0.46),1.6,true)
			var led := z-normal*42
			draw_line(led-cross*10,led+cross*10,Chart.GOLD,5.0,true)
			Chart.glow(self,led,Vector2.ONE*41,Color("ffa95791"))
	for s: int in [-1,1]:
		var lamp := hero.transform*(Fighter.NOZZLE*Vector2(s,1))
		Chart.glow(self,lamp,Vector2(112,136),Color("4abffca1"))

func _corona() -> void:
	for j in 7:
		var a := j*TAU/7-clock*0.014
		var ray := Vector2.from_angle(a)
		var p := SUN+ray*415
		draw_arc(SUN,415,a+0.063,a+TAU/7-0.063,48,Color("ffac765b"),1.7,true)
		draw_arc(SUN,420,a-0.27,a+0.27,24,Color("ffd6a233"),1.4,true)
		Chart.glow(self,p,Vector2.ONE*43,Color("ffaf6566"))
		Chart.flare(self,p,10.4,Chart.GOLD)
	for j in 100:
		var f := fposmod(0.736*j+clock*(0.048+j%6*0.005),1.0)
		var ray := Vector2.from_angle(j*3.846)
		var p := SUN+ray*(320+f*323)
		var color := Color(Copper,(1.0-f)*(0.47+0.36*sin(j*13.0)))
		draw_line(p,p+ray*(6+posmod(j*71,17)),color,1+j%3*0.8,true)
		if j%4==0: Chart.glow(self,p,Vector2.ONE*15,color)
	_jet(38,342)
