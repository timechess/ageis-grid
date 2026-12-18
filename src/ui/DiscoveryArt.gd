extends "InstrumentCase.gd"

# A mechanical orrery behind the offered pieces. All marks are painted
# below the cards. No light sweeps through effect text or hides a price.
func stage(ink: Color, t: float) -> void:
	var pivot := Vector2(960,534)
	var open := smoothstep(0,0.58,t)
	var beat := sin(open*PI)
	halo(pivot,710,Color("244966af"),1.88)
	halo(Vector2(960,111),218,Color(ink,0.22+beat*0.15),3.1)
	for i in 218:
		var a := fposmod(i*5.187456,TAU)
		var p := pivot+Vector2.from_angle(a)*(304+fposmod(i*72.923,604))
		disc(p,1.35 if i%9 else 2.35,Color(ink if i%3 else COLD,0.36))
		if i%9==0: halo(p,19,Color(ink,0.44))
	for s: int in [-1,1]:
		var a := (0.0 if s>0 else PI)+s*(1.0-open)*0.035
		for j in 3:
			var r := 763.0+j*19
			arc(pivot,r,Color(ink,0.32 if j==0 else 0.14),1.7,a-0.81,a+0.81)
		for j in range(-23,24):
			var v := Vector2.from_angle(a+j*PI/90)
			var major := j%4==0
			edge(pivot+v*760,pivot+v*(782 if major else 770),Color(ink,0.52 if major else 0.29),2.1 if major else 1.3)
			if major:
				var p := pivot+v*805
				tick(p,3,5,Color(ink,0.48))
				if j==0:
					arc(p,22,Color(ink,0.37),1.8)
					arc(p,29,Color(ink,0.57),1.5,a+0.32,a+5.94)
					tick(p,9,16,ink)
					halo(p,66,Color(ink,0.68))
		var d := Vector2(s,0)
		var p := Vector2(960,128)+d*156
		tick(p,4,9,ink)
		edge(p+d*17,p+d*219,Color(ink,0.72),1.6)
		edge(p+d*221,p+d*(244+144*open),Color(ink,0.35),1.3)
		tick(p+d*(244+144*open),3,4,ink)
	var focus := Vector2(960,59)
	for j in 3:
		var u := Vector2.from_angle(-PI/2+j*TAU/3)
		var d := u.orthogonal()
		var point := focus+u*(20+(1-open)*34)
		tri(point+u*15,point-d*10,point-u*12,ICE,ink,BRASS)
		tri(point+u*15,point-u*12,point+d*10,ink,VOID,ink.darkened(0.32))
	arc(focus,41,Color(ink,0.53),1.6)
	halo(focus,108,Color(ink,0.29+beat*0.46),1.7)
	tick(focus,3.2+beat*6.5,6+beat*9.0,ICE)
	flush()

func field(b: Rect2, center: Vector2, r: float, tone: Color, hot: bool, t: float) -> void:
	var start := b.position
	var left := start.x+14
	var top := start.y+21
	var w := b.size.x-28
	var flash := sin(smoothstep(0,0.62,t)*PI)
	film(Rect2(left,top,w,174),Color(tone,0.082 if hot else 0.055),Color(tone,0))
	for i in 12:
		var v := Vector2.from_angle(i*PI/6)
		var u := v.orthogonal()
		var outer := center+v*r*0.86
		var inner := center+v*r*0.21
		tri(outer-u*5,outer+u*5,inner,Color(tone,0.03),Color(tone,0.15),Color(ICE,0.09))
	halo(center,r*1.52,Color(tone,0.31+flash*0.19))
	for s: int in [-1,1]:
		var v := Vector2(s,0)
		var extent := w*0.5
		for i in 5:
			var p := center+v*(extent-i*7)
			if absf(p.x-center.x)<r*1.64: break
			var h := Vector2(0,4+4*i)
			edge(p-h,p+h,Color(tone,0.25+i*0.057),1.4)
		var a := start+Vector2(b.size.x*0.5,175)
		var end := a+v*(extent-4)
		var foot := end+Vector2(0,90)
		edge(end,foot,Color(tone,0.25),1.3)
		tick(end,2.3,5.3,Color(tone,0.60))
	var foot_y := b.end.y-74
	var base := BRASS.lerp(tone,0.26) if hot else tone
	rule(left,foot_y,w,Color(base,0.86 if hot else 0.44),0.5)
	film(Rect2(left,foot_y,w,61),Color(base,0.14 if hot else 0.052),Color(base,0))
	var m := Vector2(center.x,foot_y+34)
	for s: int in [-1,1]:
		var p := m+Vector2(s*w*0.37,0)
		edge(p-Vector2(s*15,0),p+Vector2(s*23,0),Color(base,0.58),1.7)
		tick(p,4,6.5,base)
		if hot: halo(p,41,Color(base,0.44))
	if flash>0:
		var star := Vector2(lerpf(left+6,left+w-6,smoothstep(0,0.62,t)),start.y+3)
		halo(star,42,Color(ICE,0.66*flash),1.9)
		tick(star,3,9,Color(ICE,flash))
	flush()


# The boss contract is a paired plate. The upper piece is safe to inspect,
# the lower piece commits the choice. Hinges and light tie the pair together.
func contract(b: Rect2, claim: Rect2, ink: Color, hot: bool, chosen: bool) -> void:
	var tone := BRASS if chosen else ink
	var y := b.end.y
	for s: int in [-1,1]:
		var x := b.get_center().x+s*(b.size.x/2-47)
		var a := Vector2(x,y)
		var q := Vector2(x,claim.position.y)
		edge(a,q,VOID,19)
		edge(a,q,tone.darkened(0.6),13)
		edge(a+Vector2.LEFT*3,q+Vector2.LEFT*3,Color(tone,0.84),3.5)
		for p: Vector2 in [a,q]:
			disc(p,6.5,VOID)
			disc(p,3,tone)
		var c0 := Vector2(claim.get_center().x+s*156,claim.get_center().y)
		for i in 3:
			var p := c0+Vector2(s*(i*12+(6 if hot else 0)),0)
			var tip := p-Vector2(s*10,0)
			var shade := Color(tone,(0.80-0.19*i)*(1.0 if hot or chosen else 0.43))
			edge(p-Vector2.DOWN*13,tip,shade,2.8)
			edge(p+Vector2.DOWN*13,tip,shade,2.8)
	if chosen:
		var axis := Vector2(b.get_center().x,(claim.position.y+y)*0.5)
		edge(axis-Vector2(35,0),axis+Vector2(35,0),Color(BRASS,0.57),1.6)
		tick(axis,6,8,BRASS)
		halo(axis,37,Color(BRASS,0.46))
	flush()

func verdict(ink: Color, age: float) -> void:
	var f := smoothstep(0,0.6,age)
	rule(183,177,1553,Color(ink,0.72),f*0.52)
	for s: int in [-1,1]:
		var d := Vector2(s,0)
		var p := Vector2(960,533)
		var angle := 0.0 if s>0 else PI
		for j in 3:
			arc(p,834+j*11,Color(ink,0.32 if j==0 else 0.13),1.6,angle-0.51,angle+0.51)
		for j in range(-18,19):
			var a := Vector2.from_angle(angle+j*0.026)
			edge(p+a*835,p+a*(858 if j%4==0 else 845),Color(ink,0.5 if j%4==0 else 0.22),1.8)
		for j in 3:
			var m := p+d*883+Vector2.DOWN*((j-1)*29)
			tick(m,6 if j==1 else 2,13 if j==1 else 4,ink)
			if j==1: halo(m,45,Color(ink,0.5))
	flush()
