extends "InstrumentCase.gd"

const Chart := preload("StarChart.gd")
const RED := Color("ff3541")
const TEAL := Chart.MINT
const AMBER := Chart.GOLD
const X := Vector2.RIGHT
const Y := Vector2.DOWN

# Blend inward from the actual edges of the viewport, including ultrawide.
# Even at the peak of the pulse the middle of the shop is untinted.
func warning(size: Vector2, seconds: float, steady: bool) -> void:
	var ramp := 1.0-smoothstep(1.0,10.0,seconds)
	var pulse := 0.45 if steady else 0.5+0.5*cos(TAU*seconds)
	var strength := (0.19+0.20*ramp+0.18*pulse)*smoothstep(0.25,0.98,seconds)
	var radius := size.y*(0.105+0.046*ramp+0.016*pulse)
	for side: int in [-1,1]:
		var corner := Vector2.ZERO if side==1 else size
		var far := size*side
		for axis: Vector2 in [X,Y]:
			var width := axis*side*radius
			var length := far*(Vector2.ONE-axis)
			film(Rect2(corner,length+width),Color(RED,strength*0.65),Color(RED,0),axis==X)
			film(Rect2(corner,length+width*0.30),Color(RED,strength*0.60),Color(RED,0),axis==X)
			edge(corner,corner+length,Color(RED,strength),7)
	flush()

# Only the market closes. The rest of the scene stays visible.
func market(size: Vector2, t: float, steady: bool) -> void:
	var u := 1.0 if steady else smoothstep(0.0,0.49,t)
	var seal := 1.0 if steady else smoothstep(0.40,0.58,t)
	var center := size/2+Vector2(-49,277)
	var half := Vector2(563,209)
	c.draw_rect(Rect2(Vector2.ZERO,size),Color(VOID,0.41*u))
	for side: int in [-1,1]:
		var x := X*side
		var base := center+x*half.x
		var tip := base-x*half.x*u
		var top := base-Y*half.y
		var bottom := base+Y*half.y
		var span := tip-base
		film(Rect2(top,span+Y*half.y*2),Color("223542"),Color("0b1621"))
		for i in 8:
			var a := top+Y*(i+1)*46
			edge(a,a+span,Color(VOID,0.83),4)
			edge(a+Y*3,a+span+Y*3,Color(BLUE,0.40),1.3)
		for j: int in [-1,1]:
			var h := base+Y*j*(half.y-11)
			edge(h,h+span,BLUE,18)
			edge(h,h+span,VOID,13)
			edge(h,h+span*0.88,Color(AMBER,0.7),2)
		edge(top,bottom,BLUE,4)
		edge(top+span,bottom+span,VOID,19)
		edge(top+span,bottom+span,AMBER,3)
		for k in 4:
			var mid := tip+x*(109+k*43)
			if (mid-base).dot(x)>-24: continue
			var color := Color(AMBER,0.85-k*0.18)
			stroke(PackedVector2Array([mid+x*20-Y*35,mid,mid+x*20+Y*35]),color,7)
		halo(tip,104,Color(AMBER,0.42))
	flush()
	if seal>0:
		c.draw_circle(center,70*seal,VOID,true,-1,true)
		c.draw_arc(center,63*seal,0,TAU,48,AMBER,2,true)
		c.draw_arc(center-Y*5,16*seal,-PI,0,24,Color(AMBER,seal),6,true)
		c.draw_rect(Rect2(center-Vector2(24,6),Vector2(48,34)),Color(AMBER,seal))
		c.draw_circle(center+Y*8,5,VOID)
		c.draw_line(center+Y*8,center+Y*18,VOID,4)

func launch(size: Vector2, t: float) -> void:
	var center := size/2
	var speed := smoothstep(0,0.62,t)
	for i in 62:
		var angle := i*2.39996
		var axis := Vector2(cos(angle),sin(angle)*0.63)
		var start := center+axis*(175+fposmod(i*103.7+speed*980,1150))
		var tail := start+axis*(46+i%7*16)
		edge(start,tail,Color(TEAL if i%7 else AMBER,(0.11+0.038*(i%5))*(1-speed)*smoothstep(0,0.15,t)),1.8)
	flush()
