extends Node2D

# Keep the animated overlay separate. A stationary port should not re-layout
# hundreds of labels just to move a glint along the rim of the reactor.
const Plate := preload("ModulePlate.gd")
const Chart := preload("StarChart.gd")
const CENTER := Vector2(909,272)
const ACTION := Rect2(1484,871,406,100)
var clock := 0.0
var overflow := false
var market := preload("MarketLight.gd").new()
var elite: Array[Rect2] = []
var link := Vector2.ZERO
var shade := Color.WHITE
var age := 1.0
var ready_to_launch := false
var promoted := Rect2()
var reveal := 1.0
var delivered := Rect2()
var delivery_time := 2.0
var flights: Array[Dictionary] = []
var arrivals: Array[Rect2] = []
var flip := 1.0

func begin(enabled: bool, frozen := false) -> void:
	market.reset(frozen)
	market.elapsed = 1.0
	flights.clear()
	arrivals.clear()
	age = 1.0
	reveal = 1.0
	delivery_time = 2.0
	clock = 0.0
	set_process(enabled)
	visible = enabled

func promote(slot: Rect2) -> void:
	promoted = slot
	reveal = 0.0

func deliver(slot: Rect2) -> void:
	delivered = slot
	delivery_time = 0.0

func pulse(slot: Rect2,tone: Color) -> void:
	delivery_time = 2.0
	link = slot.get_center()
	shade = tone
	age = 0.0

func send(start: Vector2,end: Vector2,ink := Plate.GOLD,delay := 0.0) -> void:
	flights.append({"a":start,"b":end,"ink":ink,"t":-delay})

func stock(rect: Rect2) -> void:
	if flip>=0.43: arrivals.clear()
	arrivals.append(rect)
	flip = 0.0

func transit() -> void:
	if flip<0.43:
		for rect in arrivals:
			var shine := Color(Plate.MINT,(1.0-smoothstep(0.13,0.43,flip))*0.83)
			var front := rect.grow(-6)
			var span := front.size.x*smoothstep(0,0.38,flip)
			front.size.x = maxf(15,span)
			Chart.frame(self,front,shine,6,1.6)
			Chart.flare(self,Vector2(front.end.x,front.position.y),7,shine)
	for trace in flights:
		var t := float(trace.t)
		if t<0.0: continue
		var u := smoothstep(0,0.49,t)
		var a: Vector2 = trace.a
		var b: Vector2 = trace.b
		var pt := a.lerp(b,u)+Vector2.UP*(62*sin(u*PI))
		var ink := Color(trace.ink,1.0-smoothstep(0.5,0.72,t))
		var tip := Vector2.from_angle(t*6.0)*7
		Chart.glow(self,pt,Vector2(52,38),Color(ink,ink.a*0.49))
		draw_polyline(PackedVector2Array([pt+tip,pt+tip.orthogonal(),pt-tip,pt-tip.orthogonal(),pt+tip]),ink,2.3,true)
		Chart.flare(self,pt,4+u*2,ink)

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	clock += dt
	market.elapsed += dt
	flip += dt
	for i in range(flights.size()-1,-1,-1):
		flights[i].t += dt
		if flights[i].t>=0.72: flights.remove_at(i)
	age += dt
	reveal += dt
	delivery_time += dt
	queue_redraw()

func _draw() -> void:
	if overflow:
		var glow := 0.5+0.5*sin(clock*4.3)
		var red := Color("ff4938")
		for side: int in [-1,1]:
			var anchor := Vector2(911+549*side,545)
			Chart.glow(self,anchor,Vector2(52,97),Color(red,0.19+0.34*glow))
			draw_line(anchor-Vector2(0,48),anchor+Vector2(0,48),Color(red,0.45+glow*0.55),4)
		Chart.glow(self,Vector2(471,465),Vector2(133,36),Color(red,0.08+0.18*glow))
	market.draw_shelf(self,clock)
	transit()
	# Light travels up the two launch rails. Keep the hull itself unobscured.
	for side: int in [-1,1]:
		var rail := CENTER+Vector2(126*side,0)
		var y := fposmod(clock*91.0,362.0)
		var pt := rail+Vector2(0,163-y)
		var intensity := smoothstep(0,34,y)*(1.0-smoothstep(294,326,y))
		draw_line(pt,pt+Vector2.DOWN*12,Color(Plate.MINT,intensity*0.84),2.7,true)
		Chart.glow(self,pt,Vector2(13,28),Color(Plate.MINT,0.33*intensity))
	for b in elite: Plate.foil(self,b,clock*0.28+b.position.x*0.00034,Plate.GOLD)
	if reveal<0.96 and promoted in elite:
		# Time stands still while discovery covers the port.
		var progress := reveal/0.96
		var strength := 1.0-smoothstep(0.42,1.0,progress)
		var mid := promoted.get_center()
		Chart.frame(self,promoted.grow(3),Color(Plate.GOLD,0.93*strength),16,3)
		Chart.glow(self,mid,promoted.size*0.87,Color(Plate.GOLD,0.12*strength))
		var x := lerpf(promoted.position.x+15,promoted.end.x-15,smoothstep(0.0,0.78,progress))
		for side: int in [-1,1]:
			var p := Vector2(x if side<0 else 2*mid.x-x,mid.y+side*promoted.size.y*0.5)
			Chart.glow(self,p,Vector2(71,21),Color(Plate.GOLD,0.65*strength))
			Chart.flare(self,p,11,Color(Color.WHITE,strength))
	if delivery_time<1.4:
		var strength := 1.0-smoothstep(0.86,1.4,delivery_time)
		var rim := Color(Plate.MINT,strength)
		Chart.frame(self,delivered.grow(2),rim,13,2.8)
		var p := delivered.position+Vector2(delivered.size.x*0.5,delivered.size.y)
		var span := (delivered.size.x*0.5-14)*smoothstep(0,0.52,delivery_time)
		for side: int in [-1,1]:
			Chart.flare(self,p+Vector2(side*span,0),7,rim)
	if ready_to_launch:
		var head := Vector2(ACTION.end.x-88+fposmod(clock*114,69),ACTION.get_center().y)
		Chart.glow(self,head,Vector2(26,58),Color(Plate.GOLD,0.32))
	if age<0.46:
		var portion := age/0.46
		var head := link.lerp(CENTER,smoothstep(0.0,0.8,portion))
		var tail := link.lerp(CENTER,smoothstep(0.16,1.0,portion))
		var alpha := 1.0-smoothstep(0.65,1.0,portion)
		draw_line(tail,head,Color(shade,0.41*alpha),7,true)
		draw_line(tail,head,Color(Color.WHITE,0.96*alpha),2.5,true)
		Chart.glow(self,head,Vector2(50,37),Color(shade,0.84*alpha))
		Chart.flare(self,head,12,Color(Color.WHITE,alpha))
