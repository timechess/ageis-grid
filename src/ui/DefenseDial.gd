extends RefCounted

const Chart := preload("StarChart.gd")
const Rules := preload("res://src/rules/DefenseClock.gd")
const ALERT := Color("ff897c")

static func timer_ink(ms: int) -> Color:
	if ms<=10000: return ALERT
	return Chart.GOLD if ms<=30000 else Chart.MINT

# Keep the zeroed clock in place while the reserve takes over the beat.
static func draw(c: CanvasItem, p: Vector2, left: int, reserve: int, alpha := 1.0, defense := 0) -> void:
	var ms := Rules.regular_ms(left,reserve)
	var seconds := ceili(ms/1000.0)
	var count := Rules.strength(left,reserve) if reserve else defense
	var extra := reserve>0 and ms==0
	var clock := Chart.DIM if extra else timer_ink(ms)
	var ink := ALERT if count<=10 else (Chart.GOLD if extra else Chart.MINT)
	var beat := (posmod(left-1,1000)+1)*0.001 if extra and left>0 else 0.0
	var flash := smoothstep(0.72,1.0,beat)
	if extra:
		Chart.glow(c,p+Vector2(151,-9),Vector2(109,32),Color(ink,(0.12+flash*0.16)*alpha))
		var bar := p+Vector2(84,9)
		c.draw_line(bar,bar+Vector2(142,0),Color(ink,0.24*alpha),2)
		c.draw_line(bar,bar+Vector2(142*beat,0),Color(ink,alpha),3)
	Chart.label(c,p,"%02d:%02d"%[seconds/60,seconds%60],25,Color(clock,alpha),75)
	Chart.label(c,p+Vector2(85,-1),"防线强度",20,Color(ink if extra else Chart.DIM,alpha),83)
	Chart.label(c,p+Vector2(170,1),str(count),27+roundi(4*flash),Color(ink.lerp(Chart.WHITE,flash),alpha),56,HORIZONTAL_ALIGNMENT_RIGHT)
