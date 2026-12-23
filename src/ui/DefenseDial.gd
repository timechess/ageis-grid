extends RefCounted

const Chart := preload("StarChart.gd")
const Rules := preload("res://src/rules/DefenseClock.gd")
const ALERT := Color("ff897c")

static func timer_ink(ms: int) -> Color:
	if ms<=10000: return ALERT
	return Chart.GOLD if ms<=30000 else Chart.MINT

# Keep the zeroed clock in place while the reserve takes over the beat.
static func draw(c: CanvasItem, p: Vector2, left: int, reserve: int, alpha := 1.0, defense := 0, compact := false) -> void:
	var ms := Rules.regular_ms(left,reserve)
	var seconds := ceili(ms/1000.0)
	var count := Rules.strength(left,reserve) if reserve else defense
	var extra := reserve>0 and ms==0
	var clock := Chart.DIM if extra else timer_ink(ms)
	var ink := ALERT if count<=10 else (Chart.GOLD if extra else Chart.MINT)
	var beat := (posmod(left-1,1000)+1)*0.001 if extra and left>0 else 0.0
	var flash := smoothstep(0.72,1.0,beat)
	var time := "%02d:%02d"%[seconds/60,seconds%60]
	if compact:
		var dial := p+Vector2(13,-9)
		var tone := Color(clock,alpha)
		c.draw_circle(dial,11,tone,false,2.3,true)
		c.draw_polyline(PackedVector2Array([dial+Vector2(0,-7),dial,dial+Vector2(5,3)]),tone,2.3,true)
		Chart.label(c,p+Vector2(34,0),time,24,tone,78)
		c.draw_line(p+Vector2(119,-18),p+Vector2(119,0),Color(Chart.DIM,0.5*alpha),1.5)
		var hub := p+Vector2(151,-9)
		var accent := Color(ink.lerp(Chart.WHITE,flash),alpha)
		if extra:
			Chart.glow(c,hub,Vector2(42,35),Color(ink,(0.22+flash*0.18)*alpha))
			if beat>0: c.draw_arc(hub,18,-PI/2,-PI/2+TAU*beat,40,accent,2.4,true)
		# Twin ramparts around the central beacon distinguish the line from ship shields.
		for side: int in [-1,1]:
			var dx := Vector2.RIGHT*side
			c.draw_polyline(PackedVector2Array([hub+dx*5+Vector2.UP*6,hub+dx*12+Vector2.UP*9,
				hub+dx*10+Vector2.DOWN*3,hub+dx*2+Vector2.DOWN*10]),accent,3,true)
		c.draw_colored_polygon(PackedVector2Array([hub+Vector2(0,-11),hub+Vector2(4,-2),hub+Vector2(0,5),hub+Vector2(-4,-2)]),accent)
		Chart.label(c,p+Vector2(176,0),str(count),24,accent,45)
		return
	if extra:
		Chart.glow(c,p+Vector2(151,-9),Vector2(109,32),Color(ink,(0.12+flash*0.16)*alpha))
		var bar := p+Vector2(84,9)
		c.draw_line(bar,bar+Vector2(142,0),Color(ink,0.24*alpha),2)
		c.draw_line(bar,bar+Vector2(142*beat,0),Color(ink,alpha),3)
	Chart.label(c,p,time,25,Color(clock,alpha),75)
	Chart.label(c,p+Vector2(85,-1),"防线强度",20,Color(ink if extra else Chart.DIM,alpha),83)
	Chart.label(c,p+Vector2(170,1),str(count),27+roundi(4*flash),Color(ink.lerp(Chart.WHITE,flash),alpha),56,HORIZONTAL_ALIGNMENT_RIGHT)
