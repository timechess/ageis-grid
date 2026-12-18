extends RefCounted
# Shared grade / selection language for the shelf, fittings and archive.
const Chart := preload("StarChart.gd")
const INK := Color("081527")
const LINE := Color("344f68")
const WHITE := Color("effbff")
const GOLD := Color("ffcc79")
const MINT := Color("6cf7df")

static func bevel(c: CanvasItem,b: Rect2,tone: Color,tier: int,hot := false,elite := false,chosen := false) -> void:
	var trim := GOLD if elite else (MINT if chosen else tone)
	var rim := trim if hot or chosen or elite else Color(LINE.lerp(tone,0.16 if tier>2 else 0.04),0.69 if b.size.y>150 else 0.46)
	var cut := 14.0 if tier>=3 or elite else 6.0
	var bg := INK.lerp(Color("ac7741"),0.19) if elite else INK.lerp(tone,0.10 if hot or chosen else 0.041)
	if b.size.y<120 and not hot and not elite: bg = bg.darkened(0.23)
	Chart.plate(c,b,bg,rim,cut,2.1 if hot or chosen or elite else 1.4)
	var p := b.position
	var q := b.end
	var bright := tier>=5 or elite
	if tier>=3 or elite:
		var glint := GOLD if bright else tone
		var a := PackedVector2Array([p+Vector2(4,26),p+Vector2(4,cut+2),p+Vector2(cut+2,4),p+Vector2(32,4)])
		var d := PackedVector2Array([q-Vector2(4,26),q-Vector2(4,cut+2),q-Vector2(cut+2,4),q-Vector2(32,4)])
		c.draw_polyline(a,Color(glint,0.90 if bright else 0.50),2.2 if bright else 1.3,true)
		c.draw_polyline(d,Color(glint,0.68 if bright else 0.32),2.1 if bright else 1.3,true)
		if bright:
			c.draw_colored_polygon(PackedVector2Array([p+Vector2(4,22),p+Vector2(4,15),p+Vector2(15,4),p+Vector2(22,4)]),Color(glint,0.67))
	var half := b.size.x*(0.26 if elite or chosen else 0.13)
	var t := Vector2(b.get_center().x,p.y+1)
	c.draw_line(t-Vector2(half,0),t+Vector2(half,0),trim,2.7 if elite or hot else 1.8,true)
	if not hot and not chosen and not elite:
		var mark := GOLD if bright else (tone if tier>2 else LINE.lerp(tone,0.44))
		for j in tier:
			var h := t+Vector2((j-(tier-1)*0.5)*6,1)
			c.draw_line(h+Vector2(-0.9,2.5),h+Vector2(0.9,-2.5),mark,1.9,true)
	if bright or hot or chosen:
		Chart.glow(c,t+Vector2(0,4),Vector2(half*1.8,13),Color(trim,0.32))
	if elite or chosen:
		Chart.frame(c,b.grow(-5),Color(trim,0.70),cut-3.0,1.6)
		if elite:
			# Three linked facets distinguish a merger even on a gold tier-six card.
			for j in range(-1,2):
				var anchor := t+Vector2(j*12,0)
				var vx := Vector2(7,0)
				var vy := Vector2(0,10 if not j else 6)
				var gem := PackedVector2Array([anchor-vx,anchor-vy,anchor+vx,anchor+vy])
				c.draw_polygon(gem,PackedColorArray([GOLD,WHITE,GOLD,Color("aa682b")]))
				gem.append(gem[0])
				c.draw_polyline(gem,INK,1.5,true)
			Chart.flare(c,t,6,WHITE)
		else: Chart.flare(c,t,5,WHITE)

static func focus(c: CanvasItem,b: Rect2) -> void:
	# Opposite square corners on the two uncut shoulders. The slot can
	# retain its gold bevel and its faction colour under the brackets.
	for side: int in [-1,1]:
		var p := b.get_center()+Vector2(b.size.x+6,-b.size.y-6)*0.5*side
		var path := PackedVector2Array([p-Vector2(24*side,0),p,p+Vector2(0,23*side)])
		c.draw_polyline(path,Color(MINT,0.28),7,true)
		c.draw_polyline(path,WHITE,3.2,true)

static func seal(c: CanvasItem,p: Vector2,kind: String,ink: Color) -> void:
	match kind:
		"叠层":
			for j in 3:
				var q := p+Vector2(5*j-7,5)
				c.draw_line(q,q+Vector2(4,-10),ink,2.4,true)
		"调度":
			var a := Vector2(7,0)
			var d := Vector2(0,7)
			c.draw_polyline(PackedVector2Array([p-a,p-d,p+a,p+d,p-a]),ink,2,true)
			Chart.flare(c,p,3,ink)
		"经济":
			c.draw_arc(p,6,0,TAU,18,ink,2.2,true)
			c.draw_line(p-Vector2(2,-3),p+Vector2(2,-3),ink,2,true)
		"战力":
			Chart.flare(c,p,8,ink)

static func dial(c: CanvasItem,p: Vector2,r: float,ink: Color,phase := 0.0) -> void:
	Chart.glow(c,p,Vector2(2.32,1.62)*r,Color(ink,0.26))
	c.draw_arc(p,r*0.88,0,TAU,88,Color(ink,0.34),1.4,true)
	c.draw_arc(p,r*1.03,0,TAU,96,Color(ink,0.27),1.2,true)
	for k in 48:
		var v := Vector2.from_angle(phase+k*TAU/48)
		var major := k%6==0
		c.draw_line(p+v*r*0.94,p+v*r*(1.07 if major else 0.996),Color(ink,0.82 if major else 0.44),2.1 if major else 1.3,true)
		if k%12==0:
			var q := p+v*r*0.9
			var u := v.orthogonal()*5
			c.draw_colored_polygon(PackedVector2Array([q+u,q-u,q-v*10]),GOLD)
		if k%4==0:
			var a := p+v*r*0.76
			var u := v.orthogonal()*10
			c.draw_polygon(PackedVector2Array([a-u,a+u,p+v*r*0.3]),PackedColorArray([Color(ink,0.06),Color(ink,0.06),Color(ink,0.28)]))
	for side: int in [-1,1]:
		var v := Vector2.RIGHT*side*r
		c.draw_line(p+v*1.16,p+v*1.71,Color(ink,0.46),1.5,true)
		Chart.flare(c,p+v*1.32,6,ink)

static func reward(c: CanvasItem,b: Rect2,tone: Color,hot: bool,tier: int,phase: float) -> void:
	var p := b.position
	var q := b.end
	var dx := Vector2(22,0)
	var dy := Vector2(0,22)
	var ne := Vector2(q.x,p.y)
	var sw := Vector2(p.x,q.y)
	var rim := PackedVector2Array([p+dx,ne-dx,ne+dy,q-dy,q-dx,sw+dx,sw-dy,p+dy])
	var steel := Color("112338").lerp(tone,0.115 if hot else 0.043)
	var lower := INK.lerp(tone,0.035 if hot else 0.014)
	c.draw_polygon(rim,PackedColorArray([steel,steel,steel,lower,lower,lower,lower,steel]))
	rim.append(rim[0])
	var accent := GOLD if tier>=5 else tone
	c.draw_polyline(rim,LINE.lerp(accent,0.67 if tier>=5 else 0.51),1.8 if tier>=5 else 1.6,true)
	if hot:
		# The inner rim indicates focus independently of rank and faction.
		c.draw_polyline(rim,Color(WHITE,0.87),2.5,true)
		Chart.glow(c,b.position+Vector2(b.size.x*0.5,7),Vector2(b.size.x*0.63,62),Color(GOLD,0.17))
	for j in 4:
		var signum := Vector2(-1 if j%2 else 1,-1 if j>=2 else 1)
		var t := b.get_center()-b.size*signum*0.5
		var corner := PackedVector2Array([t+Vector2(55,6)*signum,t+Vector2(21,6)*signum,t+Vector2(6,21)*signum,t+Vector2(6,55)*signum])
		c.draw_polyline(corner,Color(accent,0.94 if hot else 0.66),2.3 if tier>2 else 1.4,true)
		if tier>=5:
			c.draw_colored_polygon(PackedVector2Array([corner[1],corner[2],t+Vector2(6,34)*signum,t+Vector2(34,6)*signum]),Color(GOLD,0.46))
	var middle := Vector2(b.get_center().x,p.y)
	c.draw_line(middle-dx*2.6,middle+dx*2.6,Color(accent,0.63),1.8,true)
	for j in tier:
		Chart.flare(c,middle+Vector2((j-(tier-1)*0.5)*16,0),6.8,accent)
	if hot: foil(c,b,phase,GOLD)

static func foil(c: CanvasItem,b: Rect2,t: float,ink: Color) -> void:
	var u := fposmod(t,1.0)
	if u>=0.66: return
	u /= 0.66
	var x := lerpf(b.position.x+14,b.end.x-15,u)
	var opacity := sin(u*PI)
	var p := Vector2(x,b.position.y+1)
	Chart.glow(c,p,Vector2(40,14),Color(ink,opacity*0.83))
	Chart.flare(c,p,6,Color(WHITE,opacity))
	Chart.glow(c,Vector2(x,b.end.y-1),Vector2(27,9),Color(ink,opacity*0.71))
