extends RefCounted

const Tokens := preload("UiTokens.gd")
const L := preload("res://src/ui/FlightText.gd")

const UI := preload("StarChart.gd")
const MARK := preload("res://assets/Wordmark.svg")
const MARK_EN := preload("res://assets/WordmarkEN.svg")
const R := Vector2.RIGHT
const D := Vector2.DOWN
const TEXT := UI.WHITE
const MINT := UI.MINT
const DIM := UI.DIM
const ICE := Color("71e8ff")
const GOLD := UI.GOLD
const ORIGIN := Vector2(137,372)
const FULL := 610
const SIGNAL := Tokens.ACCENT_ORANGE
const STEEL := Color("aac1c9")
const ONYX := Color("0d171e")
static var yard := preload("OrbitalYard.gd").new()
const LABELS := ["开始航程","飞行教程","训练场","插件图鉴","敌人图鉴","设置","更新日志","新航程","通关记录","退出游戏","联机航程","特别航线"]

static func offset(size: Vector2) -> Vector2:
	return (size-Vector2(1920,1080))*0.5

static func button(size: Vector2,i: int,row: int,saved: bool) -> Rect2:
	var p := offset(size)+ORIGIN
	if i==0: return Rect2(p,Vector2(410 if saved else FULL,94))
	if i==7: return Rect2(p+Vector2(424,0),Vector2(186,94))
	if i==10: return Rect2(p+Vector2(0,108),Vector2(298,82))
	if i==11: return Rect2(p+Vector2(312,108),Vector2(298,82))
	var top := 234
	return Rect2(p+Vector2((row%2)*320,top+(row/2-1)*85),Vector2(290,72))

static func icon(c: CanvasItem,p: Vector2,i: int,col: Color) -> void:
	c.draw_set_transform(p)
	match i:
		11:
			c.draw_arc(Vector2.ZERO,14,-0.53,4.43,36,col,1.9,true)
			c.draw_line(Vector2(-18,10),Vector2(18,-10),col,2.1,true)
			UI.flare(c,Vector2(8,-10),8,col)
			c.draw_circle(Vector2(-8,5),3.6,col)
		10:
			for side: int in [-1,1]:
				var v := Vector2(9*side,5*side)
				c.draw_polyline(PackedVector2Array([v+Vector2(-9,9),v-D*12,v+Vector2(9,9),v+D*5,v+Vector2(-9,9)]),col,2.1,true)
		1:
			c.draw_polyline(PackedVector2Array([Vector2(-15,10),Vector2(0,-14),Vector2(15,10),Vector2(0,4),Vector2(-15,10)]),col,2.5,true)
			c.draw_line(D*8,D*15,col,2.5,true)
		5: UI.sliders(c,Vector2.ZERO,col)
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
	c.draw_set_transform(Vector2.ZERO)

static func signal_bar(c: Control,b: Rect2,t: float,large: bool) -> void:
	var p := b.position
	var q := b.end-R*14
	var cut := Vector2(b.size.y*0.38,0)
	var end := Vector2(q.x,p.y)
	var base := Vector2(p.x,q.y)
	# The selector is a single sliding vane with a machined leading edge.
	var top := Color("ffd287")
	var bottom := Color("eea03f")
	c.draw_polygon(PackedVector2Array([p,end, q-cut,base]),PackedColorArray([top,SIGNAL,bottom,SIGNAL]))
	c.draw_line(p,end,Color("ffe5b7"),2.3,true)
	c.draw_line(base,q-cut,Color("c37b27"),2.5,true)
	c.draw_polygon(PackedVector2Array([end+R*5,end+R*14,q-cut+R*14,q-cut+R*5]),PackedColorArray([top,top,bottom,bottom]))
	if large:
		for j in 4:
			var k := end-R*(18+j*12)
			c.draw_line(k+D*3,k-cut+D*(b.size.y-2),Color(ONYX,0.09+j*0.015),4.0,true)
		var tip := b.end-Vector2(108-3*sin(t*4.2),b.size.y/2)
		UI.chevron(c,tip,13,ONYX,4.2)
		UI.chevron(c,tip-R*17,13,Color(ONYX,0.65),4.2)

static func navigation(c: Control,b: Rect2,i: int,active: bool,clock: float,progress: String) -> void:
	var p := b.position
	var y := b.size.y*0.5
	var line := p+D*b.size.y
	var main := i in [0,10,11]
	var saved := not progress.is_empty()
	var ink := ONYX if active else (STEEL if i==9 else TEXT)
	if active:
		signal_bar(c,b,clock,i==0 and not saved)
	elif main or i==7:
		c.draw_polygon(PackedVector2Array([p,p+R*b.size.x,b.end-R*32,line]),PackedColorArray([Color("1d303aeb"),Color("12242dcd"),Color("111b2184"),Color("192831ce")]))
		c.draw_line(p,p+R*b.size.x,Color("526773"),1.7,true)
		c.draw_line(p,line,SIGNAL if i==0 else Color("87adb9"),4.8,true)
	if i==0:
		UI.label(c,p+Vector2(34,43 if saved else 61),"继续航程" if saved else LABELS[0],36,ink)
		if saved:
			const V := preload("res://src/campaign/Voyage.gd")
			var level: int = c.session.archive.progress.get("difficulty",V.HARD)
			UI.label(c,p+Vector2(238,42),V.LEVELS[level],22,ink if active else STEEL,b.size.x-293,HORIZONTAL_ALIGNMENT_RIGHT)
			UI.label(c,p+Vector2(35,75),progress,20,ink if active else STEEL,b.size.x-78)
		elif not active:
			UI.chevron(c,b.end-Vector2(68,y),13,SIGNAL,3.8)
		return
	if i in [10,11]:
		icon(c,p+Vector2(40,y),i,ONYX if active else ICE)
		UI.label(c,p+Vector2(78,y+11),LABELS[i],29,ink,b.size.x-102)
		return
	var special := i==7
	icon(c,p+Vector2(29 if special else 46,y),i,ink if active else Color("84acba"))
	var left := 57 if special else 87
	UI.label(c,p+Vector2(left,y+10),LABELS[i],25 if special else 28,ink,b.size.x-left-32)

static func brand(c: Control) -> void:
	var p := offset(c.size)+Vector2(125,143)
	var mark := MARK_EN if L.english else MARK
	var bounds := Rect2(p+Vector2(1,18),Vector2(686,109)) if L.english else Rect2(p,Vector2(686,170))
	c.draw_texture_rect(mark,Rect2(bounds.position+D*6,bounds.size),false,Color("284b5bb0"))
	c.draw_texture_rect(mark,bounds,false)
	var y := p.y-30
	var at := Vector2(p.x+29,y-9)
	c.draw_arc(at,15,-1.06,4.10,36,ICE,1.8,true)
	c.draw_line(at+Vector2(-22,11),at+Vector2(21,-11),ICE,1.7,true)
	UI.flare(c,at,10,ICE)
	UI.label(c,Vector2(p.x+70,y),"星  轨  协  议" if L.english else "A E G I S     /     G R I D",22,STEEL)
	c.draw_line(Vector2(p.x+(236 if L.english else 318),y-8),Vector2(p.x+463,y-8),Color("48626e"),1.6,true)
	UI.label(c,Vector2(p.x+480,y),L.t("试玩版   ")+str(ProjectSettings.get_setting("application/config/version")),21,STEEL,145,HORIZONTAL_ALIGNMENT_RIGHT)
	var a := offset(c.size)+ORIGIN+Vector2(0,213)
	c.draw_line(a,a+R*FULL,Color("49616c"),1.6,true)
	c.draw_line(a,a+R*92,STEEL,2.8,true)

static func shipyard(c: Control,t: float) -> void:
	yard.draw(c,offset(c.size),t)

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
