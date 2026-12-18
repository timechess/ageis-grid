extends "InstrumentCase.gd"

# Card coordinates come directly from Dock.shelf. No panels over text or
# independent hit boxes, and no timers which could change shop state.
const GOLD := Color("ffcf79")
const RIME := Color("97ddff")
const DEEP := Color("548fc6")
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
	for i in cards.size():
		var b := cards[i]
		var left := (b.position.x-365)/1104
		var u := 1.0 if still else clampf((elapsed-0.115*left)/(0.37 if frozen else 0.32),0,1)
		if frozen or u<1.0: _ice(b,u,i)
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

func _ice(b: Rect2, u: float, index: int) -> void:
	var progress := smoothstep(0.0,1.0,u)
	var fill := progress if frozen else 1.0-progress
	var glass := Color(RIME,0.105*fill)
	var dark := Color(DEEP,0.03*fill)
	var a := b.position+Vector2(6,7)
	var z := b.end-Vector2(6,7)
	tri(a,Vector2(z.x,a.y),z,glass,glass,dark)
	tri(a,z,Vector2(a.x,z.y),dark,glass,dark)
	for s: int in [-1,1]:
		var x := b.get_center().x+s*(b.size.x/2-4)
		var y := b.position.y+16
		var span := b.size.y-32
		var rail := Vector2(x,y)
		edge(rail,rail+Vector2(0,span*fill),Color(RIME,fill),2.0)
		for m: int in [0,1]:
			var corner := rail+Vector2(0,m*span)
			var h := Vector2(-s,0)
			var v := Vector2(0,1-m*2)
			var power := smoothstep(0.02,0.45,fill) if m==0 else smoothstep(0.66,1.0,fill)
			if power<=0: continue
			# Each corner has one scored plane and two smaller spurs.
			var silver := Color(ICE,0.82*power)
			var shadow := Color(DEEP,0.17*power)
			var cold := Color(RIME,0.50*power)
			var k := corner+(h-v)*12
			var long := (48+posmod(31*index+48*m+s*12,62))*power
			tri(corner,k,corner+h*12+v*long,silver,cold,shadow)
			tri(k,k+h*long*0.71,corner+h*16+v*6,cold,shadow,Color(ICE,0.1*power))
			edge(corner,k,silver,2)
			edge(k,k+h*long*0.6,cold,1.7)
			edge(corner,corner+h*10+v*long*0.65,cold,1.5)
			for j in 4:
				var q := corner+v*(8+j*long*0.36)
				var depth := 6.0+posmod(j*37+5*s+index*7,14)
				if q.y<b.position.y+32 or (q.y>b.position.y+117 and q.y<b.end.y-69): depth *= 0.31
				var tip := q+h*depth*power-v*5
				tri(q,q+v*16,tip,cold,shadow,Color(ICE,0.38*power))
				edge(q,tip,silver,1.2)
			halo(k,29,Color(RIME,0.46*power))
		if not frozen:
			for j in 7:
				var pos := Vector2(x,y+17+posmod(139*j+43*index+s*79,212))
				pos += Vector2(s*(6+posmod(j*13,23))*u,42*u*u-26*u)
				var shard := Vector2.from_angle(j*1.71+s*u*2.7)*(5+posmod(index*6+j*7,9))*fill
				tri(pos+shard,pos-shard,pos+shard.orthogonal()*0.52,Color(ICE,fill),Color(RIME,0.2*fill),Color(DEEP,fill))
	if frozen and u<1.0: _wash(b,progress,RIME,1.35)
