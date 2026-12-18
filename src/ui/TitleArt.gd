extends RefCounted

const UI := preload("StarChart.gd")
const MARK := preload("res://assets/Wordmark.svg")
const R := Vector2.RIGHT
const D := Vector2.DOWN
const TEXT := UI.WHITE
const MINT := UI.MINT
const DIM := UI.DIM
const ICE := Color("71e8ff")
const GOLD := UI.GOLD
const ORIGIN := Vector2(213,414)
const LABELS := ["开始航程","飞行教程","训练场","插件图鉴","敌人图鉴","特技教程","更新日志","新航程","通关记录","退出游戏"]

static func offset(size: Vector2) -> Vector2:
	return (size-Vector2(1920,1080))*0.5

static func button(size: Vector2,i: int,row: int,saved: bool) -> Rect2:
	var p := offset(size)+ORIGIN
	if i==0: return Rect2(p,Vector2(378 if saved else 562,94))
	if i==7: return Rect2(p+Vector2(396,0),Vector2(166,94))
	return Rect2(p+Vector2((row%2)*292,124+(row/2-1)*83),Vector2(270,70))

static func options(size: Vector2,i: int) -> Rect2:
	return Rect2(offset(size)+Vector2(211+i*193,938),Vector2(179,57))

# Small, literal line symbols for secondary actions. Their shared origins keep
# labels aligned even while the selection bracket moves.
static func icon(c: CanvasItem,p: Vector2,i: int,col: Color) -> void:
	c.draw_set_transform(p)
	match i:
		1:
			c.draw_polyline(PackedVector2Array([Vector2(-15,10),Vector2(0,-14),Vector2(15,10),Vector2(0,4),Vector2(-15,10)]),col,2.5,true)
			c.draw_line(D*8,D*15,col,2.5,true)
		5:
			for k in 2:
				var d := D*(k*11-4)
				c.draw_polyline(PackedVector2Array([d-R*15,d-D*9,d+R*15]),col,2.7,true)
			c.draw_circle(D*13,2.4,col)
		2:
			c.draw_arc(Vector2.ZERO,12,0,TAU,36,col,2.2,true)
			for k in 4:
				var n := Vector2.from_angle(k*PI/2)
				c.draw_line(n*8,n*17,col,2.4,true)
			c.draw_circle(Vector2.ZERO,2.6,col)
		8:
			var pts := PackedVector2Array([Vector2(-11,-13),Vector2(11,-13),Vector2(9,0),Vector2(0,6),Vector2(-9,0),Vector2(-11,-13)])
			c.draw_polyline(pts,col,2.2,true)
			c.draw_line(D*6,D*13,col,2.4,true)
			c.draw_line(Vector2(-9,13),Vector2(9,13),col,2.4,true)
			UI.flare(c,-D*5,4.5,col)
		3:
			for k in 6:
				var a := Vector2.UP.rotated(k*PI/3)
				c.draw_line(a*16,a.rotated(PI/3)*16,col,2.3,true)
				if k%2==0: c.draw_line(Vector2.ZERO,a*16,col,2.2,true)
		4:
			c.draw_polyline(PackedVector2Array([Vector2(-16,-10),Vector2(0,-4),Vector2(16,-10),Vector2(12,6),Vector2(0,14),Vector2(-12,6),Vector2(-16,-10)]),col,2.1,true)
			for side: int in [-1,1]:
				c.draw_line(Vector2(9*side,-1),Vector2(4*side,2),col,2.6,true)
			c.draw_circle(-D*12,2.6,col)
		6:
			for k in 3:
				var y := (k-1)*10
				c.draw_line(Vector2(-7,y),Vector2(14 if k!=2 else 7,y),col,2.5,true)
				c.draw_line(Vector2(-15,y),Vector2(-12,y),col,2.5,true)
		7:
			c.draw_line(-R*13,R*13,col,2.6,true)
			c.draw_line(-D*13,D*13,col,2.6,true)
		9:
			c.draw_arc(Vector2.ZERO,13,-PI*0.32,PI*1.32,36,col,2.5,true)
			c.draw_line(-D*16,Vector2.ZERO,col,2.6,true)
		10:
			c.draw_polyline(PackedVector2Array([Vector2(-12,-4),Vector2(-6,-4),Vector2(1,-11),Vector2(1,11),Vector2(-6,4),Vector2(-12,4),Vector2(-12,-4)]),col,2,true)
			for k in 2: c.draw_arc(Vector2.ZERO,7+k*5,-0.76,0.76,16,col,2,true)
		11:
			c.draw_polyline(PackedVector2Array([Vector2(-6,7),Vector2(-6,-8),Vector2(10,-12),Vector2(10,4)]),col,2.5,true)
			for k in 2: c.draw_circle(Vector2(-9+k*16,7-k*3),4.4,col)
		12:
			UI.flare(c,Vector2(3,-1),10,col)
			UI.flare(c,Vector2(-10,7),4,col)
			c.draw_line(Vector2(-11,-5),Vector2(-5,-11),col,1.8,true)
	c.draw_set_transform(Vector2.ZERO)

static func navigation(c: Control,b: Rect2,i: int,active: bool,clock: float,progress: String) -> void:
	var p := b.position
	var y := b.size.y*0.5
	if i==0:
		var saved := not progress.is_empty()
		if active:
			UI.launch(c,b,clock,saved)
		else:
			UI.plate(c,b,Color("102237"),Color("48677f"),17)
			for k in 3: UI.chevron(c,b.end-Vector2(33+k*15,y),12,Color(DIM,0.81-k*0.23),3.4)
		var ink := UI.INK if active else Color("b2c7d8")
		UI.label(c,p+Vector2(30,44 if saved else 60),"继续航程" if saved else LABELS[0],34,ink)
		if saved:
			var sz := 19
			while sz>16 and UI.FONT.get_string_size(progress,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>b.size.x-85: sz -= 1
			UI.label(c,p+Vector2(30,75),progress,sz,ink,b.size.x-56)
		return
	var special := i==7
	var ink := MINT if active else (DIM if i==9 else TEXT)
	if active or special:
		UI.plate(c,b,Color("154352") if active else Color("0f2036"),MINT if active else UI.LINE,12,1.8)
		if active:
			c.draw_line(p+D*14,p+D*(b.size.y-1),MINT,4,true)
			if not special: UI.chevron(c,b.end-Vector2(25-sin(clock*5)*2,y),8,MINT,2.7)
	else:
		c.draw_line(p+D*b.size.y,b.end,Color("30495f"),1.3,true)
	icon(c,p+Vector2(30 if special else 34,y),i,ink if active else Color("84b7ce"))
	UI.label(c,p+Vector2(57 if special else 74,y+9),LABELS[i],25 if special else 27,ink)

static func draw_options(c: Control,b: Rect2,i: int,name: String,value: String,active: bool) -> void:
	var ink := MINT if active else DIM
	if active: UI.plate(c,b,Color("103447"),ink,7)
	var p := b.position
	icon(c,p+Vector2(18,29),10+i,ink)
	UI.label(c,p+Vector2(42,36),name,21,ink)
	UI.label(c,p+Vector2(0,36),value,21,MINT if value!="关" else DIM,b.size.x-17,HORIZONTAL_ALIGNMENT_RIGHT)
	if i<2: c.draw_line(b.end+Vector2(6,-41),b.end+Vector2(6,-16),UI.LINE,1.6,true)

static func brand(c: Control) -> void:
	var p := offset(c.size)+Vector2(209,217)
	UI.glow(c,p+Vector2(280,79),Vector2(486,174),Color("388dd02d"))
	c.draw_texture_rect(MARK,Rect2(p+Vector2(0,6),Vector2(584,145)),false,Color("17537894"))
	c.draw_texture_rect(MARK,Rect2(p,Vector2(584,145)),false)
	var y := p.y-39
	var at := Vector2(p.x+24,y-9)
	c.draw_arc(at,15,-1.06,4.10,36,ICE,1.8,true)
	c.draw_line(at+Vector2(-22,11),at+Vector2(21,-11),ICE,1.7,true)
	UI.flare(c,at,10,MINT)
	UI.label(c,Vector2(p.x+60,y),"A E G I S    /    G R I D",23,ICE)
	c.draw_line(Vector2(p.x+306,y-8),Vector2(p.x+402,y-8),Color("41768b"),1.5,true)
	UI.label(c,Vector2(p.x+420,y),"试玩版   "+str(ProjectSettings.get_setting("application/config/version")),21,DIM,144,HORIZONTAL_ALIGNMENT_RIGHT)

static func astrolabe(c: Control,center: Vector2,t: float) -> void:
	UI.glow(c,center,Vector2(442,419),Color("02101fdf"))
	for i in 3:
		var r := 322.0+i*44
		var tone := GOLD if i==2 else ICE
		var a := (1 if i!=1 else -1)*0.051*t+i*2.44-1.73
		var start := a-0.55
		c.draw_arc(center,r,0,TAU,224,Color(tone,0.26),1.5,true)
		c.draw_arc(center,r,start,a,44,Color(tone,0.82),2.6,true)
		var node := center+Vector2.from_angle(a)*r
		UI.glow(c,node,Vector2(30,30),Color(tone,0.73))
		UI.flare(c,node,9.0 if i==2 else 6.0,TEXT)
	for i in 120:
		var v := Vector2.from_angle(i*TAU/120)
		var major := i%10==0
		c.draw_line(center+v*366,center+v*(381 if major else 372),Color(ICE,0.77 if major else 0.41),2 if major else 1.5,true)
		if major:
			var a := i*TAU/120
			c.draw_arc(center,352,a-0.053,a+0.053,10,Color(ICE,0.55),2,true)
	for i in 4:
		var d := Vector2.from_angle(i*PI/2)
		var p := center+d*410
		var n := d.orthogonal()*6
		c.draw_colored_polygon(PackedVector2Array([p-n,p+n,p-d*12]),GOLD)

static func jets(c: Control,p: Vector2,axis: Vector2,scale: float,t: float) -> void:
	var side := axis.orthogonal()
	for s: int in [-1,1]:
		var port := p-axis*32*scale+side*(s*8.5*scale)
		var length := 543.0+sin(4.7*t+s)*15
		for i in 5:
			var width: Vector2 = side*[46.0,28.0,19.0,10.0,4.0][i]
			var dist: float = length*[1.12,1.01,0.98,0.83,0.53][i]
			var inside: Color = [Color("2385eb24"),Color("2dd9fe62"),Color("59edffad"),Color("a2fffbe6"),TEXT][i]
			var tail := port-axis*dist+side*(63.0+11.0*s)
			var mid := port-axis*dist*0.47+side*12
			var low := Color(ICE,inside.a*0.42)
			c.draw_polygon(PackedVector2Array([port+width,port-width,mid-width*0.64,tail,mid+width*0.64]),PackedColorArray([inside,inside,low,Color(ICE,0.0),low]))
		for k in 19:
			var f := fposmod(k*0.626+t*(0.64+k%4*0.1)+s*0.27,1.0)
			var v := port-axis*f*length+side*(sin(k*69.8)*39.0+f*f*56)
			c.draw_line(v,v-axis*(10+k%6*6),Color(ICE,0.7*(1.0-f)),1.6,true)
		UI.glow(c,port,Vector2(79,79),Color("74faffde"))
