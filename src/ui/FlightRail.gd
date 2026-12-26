extends "DeckArt.gd"

# Keep a fixed datum for each group. Only the engraved readouts need a font.
# A half of the upper coaming slopes outwards from the inner end of the rail.
const SMOKE := Color("071421")
const RIDGE := Color("91b3c7")
const MINT := Color("55f3dc")
const SNOW := Color("eef9ff")
const PINK := Color("ff6481")
const LILAC := Color("c7aaff")
const WARM := Color("ffc173")

func _cheek(start: Vector2,dir: Vector2,span: float,drop: float,alpha: float) -> void:
	var end := start+dir*span
	var toe := end+Vector2.DOWN*drop-dir*27
	var low := start+Vector2.DOWN*drop
	sheet(start,end,low,toe,Color(SMOKE,0.87*alpha),Color(VOID,0.43*alpha))
	sheet(start,end,start+Vector2.DOWN*6,end+Vector2.DOWN*6-dir*3,Color(RIDGE,0.30*alpha),Color(RIDGE,0.03*alpha))
	edge(end,toe,Color(RIDGE,0.46*alpha),1.6)
	edge(toe,low,Color(RIDGE,0.37*alpha),1.45)
	var lock := end.lerp(toe,0.65)
	edge(lock+dir*5,toe+dir*5,Color(RIDGE,0.66*alpha),3.4)
	edge(low,low+dir*33,Color(SNOW,0.62*alpha),2.4)

func hull_plate(alpha: float) -> void:
	_cheek(Vector2.ZERO,Vector2.RIGHT,584,64,alpha)
	var join := Vector2(282,36)
	edge(join+Vector2(4,-15),join+Vector2(-4,15),Color(RIDGE,0.44*alpha),2)
	for i in 3:
		var p := Vector2(21+i*8,2)
		edge(p,p+Vector2(-4,10),Color(WARM,(1.0-0.25*i)*alpha),4)

func _insignia(o: Vector2,shield: bool,ink: Color) -> void:
	var up := Vector2(0,-13)
	var bottom := o-up
	var top := o+up
	halo(o,30,Color(ink,ink.a*0.18))
	for side: int in [-1,1]:
		var a := o+Vector2(side*12,-7)
		var b := o+Vector2(side*(9 if shield else 12),7 if shield else 6)
		tri(top,o,a,Color(ink,ink.a*0.19),Color(ink,ink.a*0.10),Color(ink,ink.a*0.21))
		edge(top,a,ink,2.7)
		edge(a,b,ink,2.7)
		edge(b,bottom,ink,2.7)
		if not shield:
			var middle := o+Vector2(0,-6)
			edge(middle,o+Vector2(7*side,4),ink,3.5)
		else:
			edge(o+Vector2(0,6),o+Vector2(5*side,2),ink,2)
			edge(o+Vector2(5*side,2),o+Vector2(5.8*side,-3.8),ink,2)

func reserve(left: float,shield: bool,ratio: float,tint: Color) -> void:
	var alpha := tint.a
	_insignia(Vector2(left+13,36),shield,tint)
	var p := Vector2(left+149,30)
	var count := 5 if shield else 10
	var pitch := 98.0/count
	var cut := Vector2(-5 if shield else 0,12)
	for j in count:
		var a := p+Vector2(j*pitch,0)
		var b := Vector2(pitch-(3.3 if shield else 2.4),0)
		sheet(a,a+b,a+cut,a+b+cut,Color(RIDGE,alpha*0.36),Color(RIDGE,alpha*0.15))
		var fraction := clampf(ratio*count-j,0,1)
		if fraction>0:
			b *= fraction
			sheet(a,a+b,a+cut,a+b+cut,tint,tint.darkened(0.22))
			edge(a,a+b,Color(SNOW,alpha*0.65),1.9)
	if ratio<=0:
		edge(p+cut*0.5,p+cut*0.5+Vector2(95,0),tint,2.2)

func drive(x: float,speed: float,limit: float,reverse: bool,boost: bool,alpha: float) -> void:
	_cheek(Vector2(x,0),Vector2.LEFT,415,64,alpha)
	var dir := -1 if reverse else 1
	var tint := WARM if boost else SNOW
	var tip := Vector2(x-352,35)
	for i in 3:
		var f := tip+Vector2(dir*(1-i)*11,0)
		var a := Color(tint,alpha*(1.0 if boost or i==0 else 0.26))
		for side: int in [-1,1]:
			var q := f+Vector2(-8*dir,side*11)
			sheet(f,q,f-Vector2(dir*6,0),q-Vector2(dir*5,0),a,a)
	var at := Vector2(x-246,43)
	for i in 24:
		var h := 9.0+11.0*i/23.0
		var a := at+Vector2(i*9,0)
		var v := Vector2(h*0.32,-h)
		var white := Color(RIDGE,alpha*0.34)
		if speed*24>i:
			white = Color(MINT if i/24.0<limit else WARM,alpha)
		var w := Vector2(6.3,0)
		sheet(a,a+w,a+v,a+v+w,white.darkened(0.26),white)
	for i in 5:
		var tooth := at+Vector2(i*54+2,5)
		edge(tooth,tooth+Vector2(0,3),Color(RIDGE,alpha*0.72),1.7)
	var notch := at+Vector2(216*limit,5)
	tri(notch,notch+Vector2(-4,6),notch+Vector2(4,6),Color(WARM,alpha),Color(WARM,alpha),Color(WARM,alpha))

func header(cx: float,w: float,alpha: float) -> void:
	for side: int in [-1,1]:
		_cheek(Vector2(cx,0),Vector2(side,0),w*0.5+48,74,alpha)

func flagship(cx: float,w: float,alpha: float,tone: Color) -> void:
	# Keep the boss flanges clear of the two corner instruments.
	for side: int in [-1,1]:
		var top := Vector2(cx,0)
		var drop := Vector2(0,67)
		var end := top+Vector2(side*(w*0.5-4),0)
		var foot := end+drop-Vector2(side*29,0)
		sheet(top,end,top+drop,foot,Color(SMOKE,0.78*alpha),Color(VOID,0.24*alpha))
		edge(top+drop,foot,Color(RIDGE,0.32*alpha),1.4)
		edge(foot,foot-Vector2(side*52,0),Color(tone,0.74*alpha),2.3)
		rule(cx if side==1 else end.x,3,w*0.5-4,Color(RIDGE,alpha*0.53))

func wave(cx: float,ratio: float,batches: int,active: int,alpha: float) -> void:
	header(cx,424,alpha)
	var p := Vector2(cx-210,53)
	var lit := Color(PINK,alpha)
	film(Rect2(p-Vector2(3,2),Vector2(426,13)),Color(VOID,alpha*0.95),Color(SMOKE,alpha*0.82))
	film(Rect2(p,Vector2(420,9)),Color(PINK,alpha*0.14),Color(PINK,alpha*0.28))
	var w := 420.0*clampf(ratio,0,1)
	if w>0.01:
		film(Rect2(p,Vector2(w,9)),lit.lerp(Color(SNOW,alpha),0.22),lit.darkened(0.30))
		var head := p+Vector2(w,4.5)
		halo(head,19,Color(PINK,alpha*0.54),1.34)
		edge(head-Vector2(0,5),head+Vector2(0,5),Color(SNOW,alpha),2.4)
	for i in range(1,10):
		var m := p+Vector2(42*i,0)
		edge(m,m+Vector2(0,9 if i%5==0 else 4),Color(SMOKE,0.96*alpha),3.0 if i%5==0 else 2.0)
	for j in batches:
		var center := Vector2(cx+199-(batches-1-j)*26,31)
		var t := Color(WARM if j==active else (MINT if j<active else RIDGE),alpha)
		if j==active:
			halo(center,23,Color(t,alpha*0.52))
			for side: int in [-1,1]:
				var s := center+Vector2(10*side,0)
				edge(s-Vector2(0,3),s+Vector2(0,3),t,1.9)
		if j<=active: tick(center,7,10,t)
		else:
			for k in 4:
				edge(center+Vector2.from_angle(k*PI/2)*7,center+Vector2.from_angle((k+1)*PI/2)*7,Color(t,0.64*alpha),1.7)

func capacitor(o: Vector2,ratio: float,live: bool,ready: bool,borrow: bool,alpha: float) -> void:
	var tone := PINK if borrow else LILAC
	var lit := live or ready
	var fill := Color(tone,alpha if lit else 0.83*alpha)
	var on := Color(SNOW,alpha)
	var grey := Color(RIDGE,alpha*0.51)
	var lo := o+Vector2(0,43)
	for side: int in [-1,1]:
		var v := Vector2(side,0)
		var crown := o+Vector2(0,-47)
		var arm := crown+v*178
		var heel := lo+v*126
		var lip := o+v*214+Vector2(0,-13)
		sheet(crown,arm,o,lip,Color(SMOKE,alpha*0.27),Color(VOID,alpha*0.80))
		sheet(o,lip,lo,heel,Color(VOID,alpha*0.80),Color(SMOKE,alpha*0.54))
		var elbow := o+v*163+Vector2(0,16)
		var hook := elbow+v*33-Vector2(0,31)
		var shoulder := hook+v*44-Vector2(0,7)
		edge(elbow,elbow-v*7,grey,1.6)
		edge(elbow-v*66,elbow-v*117,grey,1.6)
		edge(elbow,hook,grey,1.6)
		var blade := o+v*167
		sheet(shoulder,blade,hook,elbow,Color(RIDGE,0.44*alpha),Color(STEEL,alpha))
		edge(shoulder,blade,Color(RIDGE,0.68*alpha),1.7)
		edge(shoulder,hook,Color(SNOW,0.70*alpha),1.4)
		edge(blade,elbow,grey,1.4)
		var focus := o+v*171+Vector2(0,-5)
		var tip := focus+v*28-Vector2(0,23)
		edge(focus,tip,Color(STEEL,alpha),6.8)
		edge(focus,tip,fill if lit else grey,3.5)
		if lit:
			halo(focus,36,Color(tone,0.48*alpha))
			edge(elbow+v*9,hook+v*9,on if ready else fill,2.7)
		if ready:
			var jaw := o+v*143+Vector2(0,-23)
			for i in 2:
				var end := jaw+v*i*12
				var rune := Color(tone,alpha*(1.0-0.40*i))
				edge(end,end+v*9-Vector2(0,9),rune,3.2)
				edge(end,end+v*9+Vector2(0,9),rune,3.2)
		elif live:
			edge(shoulder,blade,fill,2.8)
			var plume := shoulder+v*32-Vector2(0,11)
			tri(shoulder,hook,plume,fill,Color(tone,alpha*0.54),Color(tone,0))
		var tip2 := lo+v*119
		edge(tip2,tip2+v*27-Vector2(0,16),grey,1.6)
	var start := o-Vector2(156,1)
	for i in 20:
		var a := start+Vector2(15.6*i,0)
		var span := Vector2(11.6 if i%5==4 else 13.5,0)
		var r := clampf(ratio*20-i,0,1)
		var h := Vector2(0,9)
		sheet(a,a+span,a+h,a+span+h,Color(tone,alpha*0.33),Color(tone,alpha*0.17))
		if r>0:
			span *= r
			sheet(a,a+span,a+h,a+span+h,on if lit else fill.lightened(0.15),fill.darkened(0.27))
	if ratio>0:
		var at := start+Vector2(312*ratio-2,4)
		halo(at,20,Color(tone,0.46*alpha),1.65)
		edge(at-Vector2.DOWN*6,at+Vector2.DOWN*6,on,2.2)
