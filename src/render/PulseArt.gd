extends RefCounted

const Face := preload("FireControlArt.gd")
const Mark := preload("GrowthArt.gd")
const Weapon := preload("WeaponArt.gd")
const WHITE := Color("f0f6ff")
const STEEL := Color("8394b1")
const DEEP := Color("161b32")
const PEARL := Color("c7b9ef")
const ICE := Color("9adcea")
const GOLD := Color("e0ba82")

static func draw(c: Node2D,fx: Variant) -> void:
	var f: Variant = fx.flight
	var ship: Variant = fx.ship
	var pos: Vector2 = ship.pos
	var aim: Vector2 = ship.gun
	var n := aim.orthogonal()
	var now: int = fx.now
	var exhaust: Vector2 = -ship.heading
	if now<fx.wheel_at+90:
		var progress := clampf((now-fx.wheel_at)/22.0,0,1)
		for i in (2 if fx.wheel_double else 1):
			var side := -1 if i else 1
			var center := pos+exhaust*78+exhaust.orthogonal()*(side*13.0 if fx.wheel_double else 0.0)
			var ink := PEARL.lerp(Color(STEEL,0.55),progress)
			c.draw_arc(center,12,0,TAU,16,DEEP,5,true)
			c.draw_arc(center,12,0,TAU,16,ink,2,true)
			for j in 6:
				var v := exhaust.rotated(side*(TAU*progress+j*TAU/6))
				c.draw_line(center+v*6,center+v*15,ink,2.6,true)
			if progress<1.0: Mark.gem(c,center.lerp(pos+exhaust*34,progress),exhaust,WHITE,6.2)
	for i: int in fx.pulse_ignitions:
		var v := exhaust.rotated((i-(fx.pulse_ignitions-1)*0.5)*0.44)
		Face.plate(c,pos+v*55,pos+v*86,8,PEARL)
	if ship.bridge_discount:
		var slide := smoothstep(0,12,now-fx.bridge_at)
		for side: int in [-1,1]:
			var root := pos+exhaust.orthogonal()*27.0*side
			Face.plate(c,root+exhaust*44,root+exhaust*(36-62*slide),4.6,PEARL)
			if ship.boosted or ship.sustaining:
				Mark.cut(c,root+exhaust*41,root+exhaust*145,PEARL,3.6)
	if fx.dial_mode and fx.pulse_age<=240:
		var t: float = 1.0-fx.pulse_age/240.0
		if fx.dial_mode==fx.Dial.PRESSURE:
			for side: int in [-1,1]:
				var arm := aim.rotated(side*(0.08+0.68*t))
				Face.plate(c,pos+aim*33+n*side*10,pos+arm*85+n*side*10,6.5,PEARL,true)
		else:
			Mark.cut(c,pos+aim*42,pos+aim.rotated(1.1*t-0.55)*75,PEARL)
	for u: Variant in fx.dials:
		var left: int = fx.dials[u].end-now
		if left<=0 or u.hp<=0: continue
		var end := TAU*left/240.0-PI/2
		c.draw_arc(u.p,u.radius+14,-PI/2,end,40,DEEP,5,true)
		c.draw_arc(u.p,u.radius+14,-PI/2,end,40,PEARL,2.6,true)
		Mark.gem(c,u.p+Vector2.from_angle(end)*(u.radius+14),Vector2.from_angle(end),WHITE,5.0)
	if fx.lances or (fx.pulse_age and fx.ready(52)):
		var stored: int = fx.lances if fx.lances else fx.discharge_count(fx.r,fx.pulse_age)
		var waiting: bool = fx.lances>0 and fx.lance_wait<36 and fx.now>=fx.next_lance
		for side: int in [-1,1]:
			var center := pos+n*side*(69 if waiting else 85)
			if fx.lances and not waiting: center += aim*side*15
			var a := (n*side).angle()
			c.draw_arc(center,22,a-1.4,a+1.4,20,DEEP,6,true)
			c.draw_arc(center,22,a-1.4,a+1.4,20,Color(STEEL,0.82),2,true)
			Face.plate(c,center-aim*23,center+aim*(4 if waiting else 31),5,PEARL)
			for j in 5:
				var v := Vector2.from_angle(a+(j-2)*0.48)
				var charged: bool = stored>2*j+int((side>0)!=(fx.lances>0 and fx.lance_fired%2==1))
				Mark.cut(c,center+v*18,center+v*(30 if charged else 24),WHITE if charged else STEEL,3.2 if charged else 1.8)
	if fx.silence_pending:
		for side: int in [-1,1]:
			var tip := pos+n*side*86
			c.draw_polyline(PackedVector2Array([tip-aim*11,tip+n*side*7,tip+aim*11]),PEARL,2.8,true)
	if f.reserve and f.eligible(76):
		for i in 5:
			var v := exhaust.rotated((i-2)*0.23)
			var k := clampf(f.reserve/60.0-i,0,1)
			var middle := pos+v*(87-10*k)
			var h := v.orthogonal()*7
			var bow := PackedVector2Array([pos+v*77-h,middle,pos+v*77+h])
			c.draw_polyline(bow,Color(STEEL,0.75),2.4,true)
			if k>0: Mark.cut(c,pos+v*77-h,pos+v*77+h*(2*k-1),WHITE,3.0)
	if f.sand:
		var ink := ICE if fx.lab.duel.pulse>0 else PEARL
		var lifetime: float = (f.sand_end-now)/f.level(115,240,300)
		c.draw_arc(pos,113,n.angle()-0.54,n.angle()-0.54+1.08*lifetime,28,ink,1.7,true)
		for i: int in f.sand:
			var v := n.rotated((i-4)*0.11)
			Mark.gem(c,pos+v*105,v,ink,5.6)
		var sand := pos+n.rotated(-0.66)*105
		var y := n.rotated(-0.66)
		var x := y.orthogonal()
		c.draw_polyline(PackedVector2Array([sand+y*7+x*6,sand+y*7-x*6,sand-y*7+x*6,sand-y*7-x*6,sand+y*7+x*6]),ink,2.1,true)
		c.draw_circle(sand+y*(4 if fx.lab.duel.pulse else -4),2.6,WHITE)
	if now<f.ring_until:
		var gap := smoothstep(0,16,f.ring_until-now)
		var ready: bool = now>=f.reflect_at
		for i: int in f.petals:
			var a := now*0.012+TAU*i/4
			var v := Vector2.from_angle(a)
			var q := pos+v*152
			c.draw_arc(pos,152,a-0.64,a+0.64,22,Color(GOLD,gap*(0.85 if ready else 0.35)),2.2,true)
			if ready:
				for side: int in [-1,1]:
					Face.plate(c,pos+v.rotated(side*0.39)*152,q+v*6,5.4,Color(GOLD,gap))
				Mark.gem(c,q,v,WHITE,8.2)
	if now<f.bubble_until:
		var fade := smoothstep(0,16,f.bubble_until-now)
		var radius: float = f.BUBBLE_RADIUS
		c.draw_circle(pos,radius,Color(PEARL,0.027*fade))
		for j in 12:
			var a := now*0.009+j*TAU/12
			var v := Vector2.from_angle(a)
			c.draw_arc(pos,radius,a,a+0.35,14,Color(PEARL,0.66*fade),2.1,true)
			Mark.cut(c,pos+v*(radius-11*fade),pos+v*(radius+4),Color(PEARL,fade),2.3)
		for b: Variant in fx.lab.duel.active:
			if b.remaining<=0 or f.motion_scale(b)>=1: continue
			var v: Vector2 = -b.velocity.normalized()
			for j in 2:
				var base: Vector2 = b.pos+v*(b.radius+8+j*10)
				var fin := v.orthogonal()*(5-j)
				c.draw_line(base-fin,base+fin,Color(PEARL,0.84-j*0.26),2.5,true)

# Damage is instantaneous. The bright bevel travels along the existing
# shaft, while the two gold jaws belong to the last actual hit only.
static func lance(c: Node2D,a: Vector2,b: Vector2,axis: Vector2,ink: Color,alpha: float,last: bool,steady: bool) -> void:
	var length := a.distance_to(b)
	if length<1: return
	var n := axis.orthogonal()
	var power := smoothstep(0.0,0.8,alpha)
	var span := minf(205.0,length*0.47)
	var peak := minf(1.0,(1-alpha)*(2.5 if last else 1.6))
	if not steady:
		var head := b-axis*((length-span)*pow(1-peak,2))
		var ridge := head-axis*span*0.66
		var h := n*minf(13.0,span*0.14)*power
		c.draw_line(a,b,Color("9d85dc",0.24*power),22*power+2,true)
		if h.length_squared()>0.5:
			c.draw_polygon(PackedVector2Array([head,ridge+h,head-axis*span,ridge-h]),
				PackedColorArray([Color(WHITE,power),Color(ink,0.92*power),Color(ink,0),Color(PEARL,0.54*power)]))
		for sign_: int in [-1,1]:
			var mount := a+n*sign_*14
			Face.plate(c,mount-axis*18,a+axis*minf(82,length*0.57),6,Color(PEARL,power))
	Mark.cut(c,a,b,Color(ink,0.82*power),3.2+5*power)
	c.draw_line(a,b,Color(WHITE,power),2.1+1.8*power,true)
	if not last: return
	var light := smoothstep(0.0,0.56,alpha)
	var r := (35.0 if steady else 75.0-31*peak)*light
	for side: int in [-1,1]:
		Face.plate(c,b+(n*side-axis*0.57)*r,b-n*side*5,8*light,Color(GOLD,light))
		Face.plate(c,b+axis*side*r*1.58,b,5*light,Color(WHITE,light))

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var ink := Color(f.color,alpha)
	match int(f.kind):
		27,115:
			var front := a.lerp(b,1-alpha)
			Face.plate(c,front-v*20,front+v*6,4.2,ink)
		52:
			lance(c,a,b,v,ink,alpha,f.radius>0,steady)
		75:
			Weapon.beam(c,a,b,ink,alpha,steady)
			var edge := b-a
			for side: int in [-1,1]:
				var h := v.orthogonal()*side
				var from := a+h*11
				var to := b-edge*0.13
				if not steady: c.draw_line(from,to,Color(ink,alpha*0.7),2,true)
				Face.plate(c,b+h*34-v*24,b-h*5,5,Color(GOLD,alpha))
		76:
			var center := a.lerp(b,1-alpha)
			c.draw_arc(center,24+f.radius*(1-alpha),v.angle()-0.86,v.angle()+0.86,20,ink,3.4,true)
			Mark.gem(c,center,v,ink,7.1)
		95:
			if not f.radius:
				Mark.cut(c,a-Vector2(15*alpha,0),a+Vector2(15*alpha,0),ink,4.4)
				return
			for side in 2:
				var angle := PI*side+0.15
				c.draw_arc(a,f.radius*(1-0.67*alpha*alpha*alpha),angle,angle+2.82,56,ink,2.5+alpha*5,true)

static func meter(c: Control,fx: Variant,o: Vector2,alpha: float) -> void:
	var d: Variant = fx.lab.duel
	var w := 312.0
	var now: int = fx.now
	if now-fx.wheel_at<23 and not d.pulse:
		var to := o+Vector2(d.charge*w/100,0)
		var a := clampf(1-(now-fx.wheel_at)/23.0,0,1)
		c.draw_line(to-Vector2(fx.wheel_gain*w/100,0),to,Color(WHITE,a*alpha),4,true)
	if d.pulse>0 and not d.sustaining_time:
		if fx.dial_mode==fx.Dial.PRESSURE and fx.pulse_age<24:
			var h := clampf(1.0-fx.pulse_age/24.0,0,1)
			var to := o+Vector2((d.pulse+fx.pulse_age)*w/d.pulse_duration,0)
			for i in 2:
				var step := Vector2(w*60/d.pulse_duration,0)
				var at := to+step*i*h+Vector2(0,11*(1-h))
				c.draw_line(at,at+step*h*0.91,Color(PEARL,alpha*h),5,true)
		if d.bridge_ticks<=0: return
		var count := clampi(roundi(fx.p.extension_ticks/(120.0 if fx.r.quality(56)==2 else 90.0)),1,3)
		var span: float = w*d.bridge_ticks/d.pulse_duration/count
		for i in count:
			var filled := clampf(float(d.pulse)*count/d.bridge_ticks-i,0,1)
			if filled<=0.0: continue
			var at := o+Vector2(span*i,8)
			var end := at+Vector2(span*filled,0)
			var tone := WHITE if fx.ship.bridge_discount else PEARL
			c.draw_line(at,end,Color(tone,alpha),2.1,true)
			c.draw_line(end,end+Vector2(0,-8),Color(WHITE,alpha*0.86),2.2,true)
	elif now-fx.bridge_close<14:
		var h := smoothstep(0,14,now-fx.bridge_close)
		c.draw_line(o+Vector2(0,10-6*h),o+Vector2(w*d.charge/100.0,10-6*h),Color(PEARL,(1-h)*alpha),2,true)
