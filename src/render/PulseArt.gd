extends RefCounted

const Face := preload("FireControlArt.gd")
const S := preload("ModuleState.gd")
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
	var m: PackedByteArray = fx.panel
	var steady: bool = fx.lab.steady
	if now<fx.wheel_at+28 and (m[S.FUEL] or m[S.COOLING]):
		_wheel(c,m,pos,exhaust,(now-fx.wheel_at)/28.0,steady)
	if m[S.BRIDGE]:
		var slide := smoothstep(0,12,m[S.BRIDGE_AGE])
		var power := m[S.BRIDGE]/240.
		for side: int in [-1,1]:
			var port := exhaust.orthogonal()*side
			var root := pos+port*(26+(1-slide)*15)
			var start := root+exhaust*(42+25*power)
			var latch := root+exhaust*(31-(53+power*15)*slide)
			var joint := start.lerp(latch,.52)+port*(9+12*(1-slide))
			var rail := PackedVector2Array([start,joint,latch])
			if m[S.BRIDGE_GRADE]==2:
				var post := joint+port*(7+9*slide)
				var brace := PackedVector2Array([start,post,latch])
				c.draw_polyline(brace,DEEP,8.,true)
				c.draw_polyline(brace,PEARL,3.6,true)
				Face.plate(c,joint,post+port*5,5.4,GOLD)
				Face.plate(c,start,post,4.2,STEEL)
				Face.plate(c,post,latch,3.8,PEARL)
			c.draw_polyline(rail,DEEP,11,true)
			c.draw_polyline(rail,STEEL,7.3,true)
			c.draw_polyline(PackedVector2Array([start+port*3,joint+port*3,latch+port*3]),PEARL,2.9,true)
			c.draw_circle(joint,7.9,DEEP)
			c.draw_arc(joint,5.5,0,TAU,8,PEARL,2.8,true)
			c.draw_line(joint-exhaust*3,joint+exhaust*3,WHITE,2,true)
			Face.plate(c,latch+exhaust*23,latch-exhaust*5,5.3,WHITE,m[S.BRIDGE_GRADE]==2)
			if ship.boosted or ship.sustaining:
				var tip := root+exhaust*(112+power*68)
				c.draw_polygon(PackedVector2Array([start-port*5,start+port*5,tip]),
						PackedColorArray([WHITE,PEARL,Color(PEARL,0)]))
	if m[S.STRING]:
		var tension := minf(1.,sqrt(m[S.STRING]*.025))
		var end := pos+Vector2(-70-14*tension,0)
		var amount := m[S.OWED]/100.0
		for side: int in [-1,1]:
			var tip := pos+Vector2(-47,45*side)
			var divider := end.lerp(tip,amount)
			c.draw_line(end,tip,DEEP,6,true)
			c.draw_line(divider,tip,ICE,2.6,true)
			c.draw_line(end,divider,Color("f2a483"),3.6,true)
			Face.plate(c,tip-Vector2(6,0),tip+Vector2(8,0),4.3,GOLD)
		Mark.gem(c,end,Vector2.RIGHT,ICE if amount==0 else GOLD,6+tension*3)
	if m[S.OPENING] and m[S.OPENING]<5:
		_opening(c,pos,m[S.OPENING]-1,m[S.WINDOW]/100.)
	if m[S.DIAL_WINDOW]:
		var t: float = m[S.DIAL_WINDOW]/240.
		var index := aim.rotated(1.1*t-.55)
		c.draw_arc(pos,73,aim.angle()-.55,aim.angle()-.55+1.10*t,20,Color(PEARL,.74),2.3,true)
		Face.plate(c,pos+index*58,pos+index*78,3.7,PEARL)
	for u: Variant in fx.dials:
		var left: int = fx.dials[u].end-now
		if left<=0 or u.hp<=0: continue
		var r: float = u.radius+18
		var end := TAU*left/240.-PI/2
		c.draw_arc(u.p,r,-PI/2,end,42,DEEP,6,true)
		c.draw_arc(u.p,r,-PI/2,end,42,PEARL,2.7,true)
		var teeth := 4+2*floori(m[S.VULNERABLE]/60.)
		for i in teeth:
			var angle := i*TAU/teeth-PI/2
			if angle>end: break
			var axis := Vector2.from_angle(angle)
			var top: Vector2 = u.p+axis*(r+6)
			c.draw_line(top-axis*10,top,PEARL,2.5,true)
			if m[S.INK_GRADE]==2:
				# A second pawl locks to each existing tick and clears
				# with it. Never obscure the turret in the middle.
				var bend := top+axis*9+axis.orthogonal()*13
				Face.plate(c,top-axis*3,bend,4.4,PEARL)
				c.draw_line(top+axis*6,top+axis*11,GOLD,3.,true)
		var hand := Vector2.from_angle(end)
		if m[S.INK_GRADE]==2:
			var nose: Vector2 = u.p+hand*(r+18)
			Face.plate(c,nose-hand.orthogonal()*21,nose+hand.orthogonal()*8,6.1,GOLD)
		Face.plate(c,u.p+hand*(r-8),u.p+hand*(r+13),5,WHITE,m[S.INK_GRADE]==2)
	if (fx.lances or (fx.pulse_age and fx.ready(52))) and not fx.lab.get("clock_show"):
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
	if m[S.SAND]:
		var ink := ICE if fx.lab.duel.pulse>0 else PEARL
		var elite := m[S.SAND_GRADE]==2
		var total := 9 if elite else 6
		var lifetime := m[S.SAND_LEFT]/(140.0 if elite else 80.0)
		var span := total*.115
		var start := n.angle()-span*.5
		c.draw_arc(pos,107,start,start+span,28,DEEP,5,true)
		c.draw_arc(pos,107,start,start+span*lifetime,28,ink,2.8,true)
		for i in m[S.SAND]:
			var v := Vector2.from_angle(start+.115*(i+.5))
			Mark.gem(c,pos+v*97,v,ink,5.8)
		var y := n.rotated(-span*.5-.18)
		var x := y.orthogonal()
		var sand := pos+y*101
		c.draw_polyline(PackedVector2Array([sand+y*11+x*8,sand+y*11-x*8,sand-y*11+x*8,sand-y*11-x*8,sand+y*11+x*8]),ink,2.8,true)
		c.draw_circle(sand+y*5,3,WHITE)
	if now<f.bubble_until:
		var remaining: int = f.bubble_until-now
		var fade := smoothstep(0,16,remaining)
		var radius: float = f.BUBBLE_RADIUS
		var sections := 12 if m[S.BUBBLE]==2 else 8
		var start := -PI*.5
		var interval := TAU/sections
		c.draw_circle(pos,radius,Color(PEARL,(.013 if steady else .032)*fade))
		c.draw_arc(pos,radius,start,start+TAU,100,Color(PEARL,.36*fade),1.9,true)
		for j in sections:
			var progress := clampf(remaining/30.-j,0,1)
			if progress<=0: continue
			var a := start+j*interval
			var v := Vector2.from_angle(a)
			c.draw_arc(pos,radius,a,a+interval*.87*progress,14,Color(PEARL,.79*fade),3.7,true)
			Mark.cut(c,pos+v*(radius-10),pos+v*(radius+3),Color(PEARL,fade),2.7)
		for b: Variant in fx.lab.duel.active:
			if b.remaining<=0 or f.motion_scale(b)>=1: continue
			var v: Vector2 = -b.velocity.normalized()
			var root: Vector2 = b.pos+v*(b.radius+6)
			var length := 28. if m[S.BUBBLE]==2 else 20.
			if not steady:
				c.draw_polygon(PackedVector2Array([root-v.orthogonal()*4,root+v.orthogonal()*4,root+v*length]),
						PackedColorArray([Color(PEARL,.62*fade),Color(PEARL,.62*fade),Color(PEARL,0)]))
			for j in 2:
				var base := root+v*j*10
				var fin := v.orthogonal()*(5-j)
				c.draw_line(base-fin,base+fin,Color(PEARL,(.84-j*.26)*fade),2.4,true)

static func _opening(c: Node2D,pos: Vector2,lit: int,left: float) -> void:
	var rack := pos+Vector2(0,-79)
	c.draw_line(rack-Vector2(31,0),rack+Vector2(31,0),DEEP,6,true)
	c.draw_line(rack-Vector2(31,0),rack+Vector2(62*left-31,0),PEARL,2.4,true)
	for i in 4:
		var at := rack+Vector2((i-1.5)*16,9)
		Face.plate(c,at+Vector2.DOWN*6,at-Vector2.DOWN*9,5.5,WHITE if i<lit else STEEL)
		if i<lit: c.draw_circle(at,3.4,PEARL)

static func _wheel(c: Node2D,m: PackedByteArray,pos: Vector2,axis: Vector2,t: float,steady: bool) -> void:
	var travel := 1-pow(1-t,2.4)
	var fade := 1-smoothstep(.51,1,t)
	var center := pos+axis*(87-38*travel)
	var brass := Color(GOLD,fade)
	var steel := Color(STEEL,fade)
	var axle := Color(DEEP,.91*fade)
	c.draw_circle(center,20,axle)
	c.draw_arc(center,19,0,TAU,26,steel,4,true)
	c.draw_arc(center,11,0,TAU,18,brass,2.4,true)
	for j in 6:
		var v := axis.rotated((1.20 if steady else 4.2)*travel+j*TAU/6)
		var at := center+v*14
		c.draw_line(at,at+v*11+v.orthogonal()*5,steel,5.8,true)
		c.draw_line(at,at+v*10+v.orthogonal()*5,Color(WHITE,.85*fade),2,true)
	for side: int in [-1,1]:
		var income := m[S.FUEL if side>0 else S.COOLING]/20.
		if income==0: continue
		var ink := brass if side>0 else Color(ICE,fade)
		# The two centrifugal weights are independent. The amber shoe
		# can open alone while the reactor is heat-locked.
		var d := axis.orthogonal()*side
		var lift := smoothstep(0,.20,t)*(1.-smoothstep(.44,.88,t))*income
		var radius := 26.+lift*(15. if steady else 22.)
		var pivot := center+d*radius
		var angle := d.angle()
		var sweep := .21+.49*lift
		c.draw_line(center+d*19,pivot,steel,5.5,true)
		c.draw_arc(center,radius,angle-sweep,angle+sweep,12,axle,9,true)
		c.draw_arc(center,radius,angle-sweep,angle+sweep,12,ink,4.7,true)
		var toe := center+d.rotated(side*sweep)*radius
		Face.plate(c,pivot-d*3,toe,3.4+2.6*lift,ink)
		var finish := pos+d*(20+15*sin(t*PI))+axis*28
		var mid := toe.lerp(finish,travel)
		c.draw_line(toe,mid,ink,2+income*1.8,true)
		Mark.gem(c,mid,-axis,ink,3.7+4.3*income)

# Damage is instantaneous. The bright bevel travels along the existing
# shaft, while the two gold jaws belong to the last actual hit only.
static func lance(c: Node2D,a: Vector2,b: Vector2,axis: Vector2,ink: Color,alpha: float,last: bool,steady: bool,radius: float) -> void:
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
	Mark.cut(c,a,b,Color(ink,0.82*power),radius*2.0)
	c.draw_line(a,b,Color(WHITE,power),2.1+1.8*power,true)
	if not last: return
	var light := smoothstep(0.0,0.56,alpha)
	var r := (35.0 if steady else 75.0-31*peak)*light
	for side: int in [-1,1]:
		Face.plate(c,b+(n*side-axis*0.57)*r,b-n*side*5,8*light,Color(GOLD,light))
		Face.plate(c,b+axis*side*r*1.58,b,5*light,Color(WHITE,light))

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool,ship: Vector2) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var ink := Color(f.color,alpha)
	match int(f.kind):
		103:
			if f.slots==4: _opening(c,ship,4,alpha)
			var at := ship+Vector2((f.slots-2.5)*16,-70)
			var amount := clampf(f.radius/14.,0,1)
			if amount>0:
				var tip := a.lerp(at,1-pow(alpha,2))
				var tail := a.lerp(at,smoothstep(.12,.95,1-alpha))
				c.draw_line(tail,tip,Color(PEARL,alpha*(.4+.6*amount)),2+amount*2,true)
				Mark.gem(c,tip,a.direction_to(at),Color(WHITE,alpha),4+5*amount)
			else:
				Mark.cut(c,at-Vector2(5,0),at+Vector2(5,0),Color(STEEL,alpha),2.5)
		115:
			var front := a.lerp(ship,1-pow(alpha,2))
			if not steady: c.draw_line(a.lerp(ship,1-alpha),front,ink,2.2,true)
			Mark.gem(c,front,v,ink,4.5+f.radius)
			if alpha<.53:
				var normal := (-v).angle()
				c.draw_arc(ship,52,normal-.6,normal+.6,18,Color(ICE,alpha*1.78),2.4+f.radius*.5,true)
		52:
			lance(c,a,b,v,ink,alpha,f.get("last",false),steady,maxf(6,f.radius))
		76:
			var direction := 1 if f.radius>0 else -1
			var travel := 1-pow(alpha,3.)
			var pivot := ship+Vector2(-79+direction*52*travel,0)
			var stress := smoothstep(0,.19,1-alpha)
			var flutter := sin(18*(1-alpha))*alpha*stress
			var rebound := -direction*(9.+14.*alpha)*flutter if not steady else 0.
			for side: int in [-1,1]:
				var pin := ship+Vector2(-47,45*side)
				var latch := pin+Vector2(-12,side*(10+9*travel))
				Face.plate(c,pin+Vector2(11,0),latch,5.2,Color(GOLD,alpha),f.get("petals",0)==2)
				var mid := pin.lerp(pivot,.47)+Vector2(rebound,0.)
				c.draw_polyline(PackedVector2Array([pin,mid,pivot]),Color(DEEP,alpha),6.2,true)
				c.draw_polyline(PackedVector2Array([pin,mid,pivot]),ink,3.1,true)
				if not steady:
					var echo := mid-Vector2(direction*alpha*(18.+6.*flutter),0)
					c.draw_polyline(PackedVector2Array([latch,echo,pivot]),Color(ink,alpha*.54),2.2,true)
					var point := latch.lerp(pivot,travel)
					Mark.gem(c,point,Vector2.RIGHT,Color(WHITE,alpha),4.8)
			Mark.gem(c,pivot,Vector2.RIGHT,ink,7+minf(7,f.radius*.26))

static func meter(c: Control,fx: Variant,o: Vector2,alpha: float) -> void:
	var d: Variant = fx.lab.duel
	var w := 312.0
	var now: int = fx.now
	if d.pulse>0 and fx.ship.bridge_active:
		var edge := o+Vector2(w*minf(1.0,d.pulse/float(d.pulse_duration)),9)
		c.draw_line(o+Vector2(0,9),edge,Color(ICE,alpha),2.4,true)
		c.draw_line(edge,edge-Vector2(0,8),Color(WHITE,alpha),2.2,true)
	elif now-fx.bridge_close<14:
		var h := smoothstep(0,14,now-fx.bridge_close)
		c.draw_line(o+Vector2(0,10-6*h),o+Vector2(w*d.charge/100.0,10-6*h),Color(PEARL,(1-h)*alpha),2,true)
