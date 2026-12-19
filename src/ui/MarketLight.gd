extends "DeckArt.gd"

# Card coordinates come directly from Dock.shelf. No panels over text or
# independent hit boxes, and no timers which could change shop state.
const GOLD := Color("ffcf79")
const RIME := Color("97ddff")
var cards: Array[Rect2] = []
var copies := PackedByteArray()
var frozen := false
var elapsed := 1.0

func reset(locked: bool) -> void:
	cards.clear()
	copies.clear()
	if frozen!=locked:
		frozen = locked
		elapsed = 0.0

func draw_shelf(canvas: CanvasItem, time: float, still := false) -> void:
	c = canvas
	if not cards.is_empty():
		var progress := 1.0 if still else smoothstep(0,0.44,elapsed)
		if frozen or progress<1.0: _ice(cards[0].position.y,progress)
	for i in cards.size():
		var b := cards[i]
		var left := (b.position.x-365)/1104
		if copies[i]: _gold(b,copies[i]>=2,time-left*0.21,still)
	flush()

func _wash(b: Rect2, square: float, tone: Color, power: float) -> void:
	if square<=0.0 or square>=1.0: return
	var y := lerpf(b.position.y+5,b.end.y-5,square)
	var near := minf(y-b.position.y,b.end.y-y)
	var width := b.size.x/2-maxf(4,19-near)
	var p := Vector2(b.get_center().x,y)
	var x := Vector2(width,0)
	var intensity := power*smoothstep(0,19,near)
	var light := Color(tone,0.24*intensity)
	var dark := Color(tone,0)
	var inset := Vector2(minf(17,width),0)
	strip(p-x+inset-Vector2(0,minf(58,y-b.position.y-4)),p+x-inset-Vector2(0,minf(58,y-b.position.y-4)),dark,dark,true)
	strip(p-x,p+x,light,light,false)
	strip(p-x+inset+Vector2(0,minf(12,b.end.y-y-4)),p+x-inset+Vector2(0,minf(12,b.end.y-y-4)),dark,dark,false)
	edge(p-x,p+x,Color(tone,0.42*intensity),1.6)
	for s: int in [-1,1]:
		halo(p+x*s,21,Color(tone,0.92*intensity))
		tick(p+x*s,2.5,8,Color(ICE,intensity))

func _gold(b: Rect2, pair: bool, time: float, still: bool) -> void:
	var cycle := fposmod(time,1.95 if pair else 2.83)
	var top := Vector2(b.get_center().x,b.position.y)
	var beat := 0.6 if still else 0.5+0.5*cos(time*4.12)
	# A persistent sigil still distinguishes a match while the sweep rests.
	var count := 3 if pair else 1
	rule(top.x-62,top.y-2,124,GOLD,0.5)
	halo(top,23,Color(GOLD,0.44+0.3*beat),2.0)
	for k in count:
		var p := top+Vector2((k-(count-1)*0.5)*16,-2)
		var h := 9.0 if p.x==top.x else 6.0
		tick(p,h*0.82,h+2,VOID)
		tick(p,h*0.59,h,GOLD)
		tick(p,2.2,0.55*h,Color("fff8cc"))
	if pair:
		for side: int in [-1,1]:
			var a := top+Vector2(side*(b.size.x/2-17),1)
			var u := Vector2(side*15,15)
			edge(a-Vector2(side*30,0),a,GOLD,2.4)
			edge(a,a+u,GOLD,2.4)
			edge(a+u,a+u+Vector2(0,b.size.y-32),Color(GOLD,0.51+beat*0.27),2.4)
			edge(a+Vector2(0,b.size.y-2),a+u+Vector2(0,b.size.y-32),GOLD,2.4)
	if not still: _wash(b,cycle/1.06,GOLD,1.17 if pair else 0.94)

# Frost travels along the common track. It never overlays the stock names,
# prices, match markers or the ice control's key binding.
func _ice(top: float,progress: float) -> void:
	var amount := progress if frozen else 1.0-progress
	var start := Vector2(352,top-15)
	var tip := start+Vector2(1113*amount,0)
	var strength := smoothstep(0,0.14,amount)
	edge(start,tip,Color(RIME,0.65*strength),7.0)
	edge(start,tip,Color(ICE,strength),2.0)
	film(Rect2(start.x,top-9,1113*amount,53),Color(RIME,0.16*strength),Color(RIME,0.0))
	for k in 37:
		var distance := 17+k*30
		if distance>1113*amount: break
		var p := start+Vector2(distance,0)
		var size := 3.0+posmod(k*k*289,7)
		tri(p-Vector2(9,0),p+Vector2(8,0),p+Vector2(-4,size),Color(RIME,0.19),Color(ICE,0.82),Color(RIME,0.65))
		if k%4==0:
			halo(p,19,Color(RIME,0.37))
			edge(p+Vector2(1,-2),p+Vector2(13,-2),ICE,2.8)
	if progress<1.0:
		halo(tip,41,Color(RIME,strength*0.9),1.4)
		tick(tip,6,12,ICE)
