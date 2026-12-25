extends RefCounted

const Exhaust := preload("res://src/build/TrailControl.gd")
const Unit := Exhaust.Unit
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const Weapon := preload("WeaponArt.gd")
const GOLD := Color("f4c285")
const BRONZE := Color("cd8457")
const SEA := Color("80c4bc")
const SILVER := Color("c5e1e8")
const DEEP := Color("0e2132")
const ICE := Color("def7ff")

static func clamp_mark(c: Node2D,at: Vector2,radius: float,tone: Color,phase: float,open := false) -> void:
	for side in 2:
		var a := phase+PI*side
		var v := Vector2.from_angle(a)
		var r := radius+(12 if open else 0)
		c.draw_arc(at,r,a-0.33,a+0.33,16,DEEP,6,true)
		c.draw_arc(at,r,a-0.33,a+0.33,16,tone,3.7,true)
		for dir: int in [-1,1]:
			var edge := v.rotated(0.33*dir)
			Face.plate(c,at+edge*(r+6),at+edge*(r-12),4.3,tone)

static func draw(c: Node2D,q: Exhaust) -> void:
	var now := q.now
	if now<q.guide_end:
		var v := -q.ship.heading
		for side: int in [-1,1]:
			var axis := v.rotated(0.44*side)
			var at := q.ship.pos+axis*74
			Face.plate(c,at-axis*29,at+axis*19,5.7,GOLD if now>=q.assign_at else BRONZE)
		if now>=q.assign_at: Mark.gem(c,q.ship.pos+v*74,v,ICE,6.8)
	if q.r.has(120):
		var marked: Unit
		for trail: Variant in q.lab.trail.clouds:
			var seg: Variant = trail.segment
			if seg.track<=0 or trail.through or seg.fade>=0 or not q.fx.valid(seg.target): continue
			if seg.target==marked: continue
			marked = seg.target
			clamp_mark(c,marked.p,marked.radius+24,GOLD,marked.p.angle_to_point(trail.center))
	if q.r.has(93):
		var stored := floori(q.r.progress.get("93:",0.0))
		meter(c,q.ship.pos,stored)
	for f in q.rings:
		var pos: Vector2 = f.pos
		var t: float = (f.end-now)/240.0
		for i in 3:
			var a := TAU*i/3.0+0.5
			c.draw_arc(pos,140,a,a+1.91,30,Color(SEA,0.37),2.5,true)
			if t>0: c.draw_arc(pos,140,a,a+1.91*t,30,SEA,3.6,true)
		var nearest: Unit = q.fx.nearest(q.ship.pos)
		if nearest:
			var v := pos.direction_to(nearest.p)
			Face.plate(c,pos+v*121,pos+v*160,9,SEA)

static func meter(c: Node2D,pos: Vector2,stored: int) -> void:
	for i in 3:
		var point: Vector2 = pos+Vector2(i*21-21,-70)
		c.draw_circle(point,10,DEEP)
		if stored>i: flare(c,point,22,GOLD,0.55)
		chip(c,point,Vector2(4,14),7,CORE if stored>i else Color("547488"))

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var ink := Color(f.color,alpha)
	match int(f.kind):
		87:
			if not f.radius:
				Weapon.beam(c,a,b,ink,alpha,steady)
				return
			var weak: bool = f.get("weak",false)
			var r: float = f.radius*(1-alpha*alpha*0.65)
			for j in 3:
				var angle := TAU*j/3+0.12
				var from := Vector2.from_angle(angle)
				var to := from.rotated(0.49 if weak else 0.85)
				c.draw_arc(a,r,angle,angle+(0.92 if weak else 1.57),24,Color(ink,alpha*(0.45 if weak else 0.83)),4,true)
				Face.plate(c,a+from*r,a+to*r,7.2,ink)
				if f.get("linked",false):
					c.draw_arc(a,r+8,angle,angle+1.22,27,Color(SILVER,alpha),2.9,true)
		93: counter(c,f,(1-alpha)*f.life/60.0,steady)
		97: nova(c,f,1-alpha,steady)
		120: clamp_mark(c,a,f.radius+alpha*42,ink,0.65)

const CORE := Color("fff9d5")
const COPPER := Color("e56932")

static func flare(c: Node2D,at: Vector2,r: float,tint: Color,alpha: float) -> void:
	if r<1 or alpha<0.01: return
	for i in range(8,0,-1):
		c.draw_circle(at,r*i/8.,Color(tint,alpha*(1.-i/9.)*0.3))

static func chip(c: Node2D,at: Vector2,d: Vector2,width: float,tint: Color) -> void:
	if width<0.18 or d.length_squared()<0.2 or tint.a<0.015: return
	var n := d.normalized().orthogonal()*width
	c.draw_colored_polygon(PackedVector2Array([at-d*0.24,at+n,at+d,at-n]),tint)

static func sparks(c: Node2D,at: Vector2,age: float,angle: float,force: float,steady: bool) -> void:
	if age<0 or age>=0.28: return
	var alpha := 1.-smoothstep(0.015,0.28,age)
	var light := alpha*(0.36 if steady else 1.)
	flare(c,at,force*(68+age*360),COPPER,0.77*light)
	flare(c,at,force*48,CORE,light)
	for i in int(force*30):
		var d := Vector2.from_angle(angle+sin(i*8.71)*1.38+cos(i*5.41)*0.48)
		var speed := (800.+560.*sin(i*1.87))*force
		var dist := speed*(1.-exp(-4.*age))*0.25
		chip(c,at+d*dist,d*(8.+speed*0.045)*alpha,(2.6+1.4*cos(i*2.7))*alpha,Color(GOLD if i%2 else CORE,alpha))
	for i in 4:
		var axis := Vector2.from_angle(angle+i*PI*0.5)
		chip(c,at,axis*exp(-age*17.)*force*(124 if i%2 else 188),6.*alpha,Color(CORE,light))

static func gather(c: Node2D,at: Vector2,t: float,k: float,steady: bool) -> void:
	var pull := t*t
	var r := lerpf(96.+k*32.,20.,pull)
	var light := 0.42 if steady else 1.
	flare(c,at,74.+74.*t,COPPER,light*(0.32+0.56*t))
	flare(c,at,36.+t*36.,GOLD,light)
	for i in 3:
		var angle := TAU*i/3.+1.14*t
		var u := Vector2.from_angle(angle)
		var p := at+u*r
		c.draw_arc(at,r,angle-.52,angle+.52,20,DEEP,10,true)
		c.draw_arc(at,r,angle-.52,angle+.52,20,GOLD,4.5,true)
		chip(c,p,-u*30.,11.,BRONZE)
		chip(c,p,-u*26.,5.,CORE)
	for i in 18:
		var axis := Vector2.from_angle(i*2.4+t*.42)
		var dist := 16.+(r+52.)*fposmod(i*.37-t*1.7,1.)
		chip(c,at+axis*dist,-axis*minf(dist,18.+t*26.),2.8,Color(CORE,0.45+0.55*t))
	c.draw_circle(at,8.+pull*(12.+7.*k),CORE)
	for side: int in [-1,1]:
		chip(c,at,Vector2.RIGHT*side*(22.+110.*pull),3.+pull*4.,Color(CORE,light))

# Derive every ember from the ray itself so it follows simulation time,
# including freezes and spectator interpolation, without a particle emitter.
static func cinders(c: Node2D,a: Vector2,b: Vector2,age: float,k: float,steady: bool,hit: bool) -> void:
	if age<0.10 or age>=Exhaust.AFTERGLOW/60.: return
	var axis := a.direction_to(b)
	var count := clampi(ceili(a.distance_to(b)*(0.038+0.026*k)),0,54)
	var phase := a.x*0.017+a.y*0.031
	for i in count+(9 if hit else 0):
		var seed_angle := phase+i*2.4+2.1*sin(i*5.13)
		var u := fposmod(i*0.618+phase,1.) if i<count else 1.
		var t := age-0.10-0.11*u-0.045*(1.+sin(seed_angle))
		var life := 0.42+0.08*cos(i*5.67+phase)
		if t<=0. or t>=life: continue
		var fade := smoothstep(0.,0.055,t)*(1.-smoothstep(0.24,1.,t/life))
		var dir := Vector2.from_angle(seed_angle)
		var drift := dir*(49.+25.*sin(i*3.87+phase))+axis*24.
		if i>=count: drift = dir*(76.+37.*cos(i*1.8))
		var pos := a.lerp(b,u)+drift*(1.-exp(-5.*t))*0.52
		var size := (2.3+1.2*k+cos(i*1.73))*sqrt(fade)
		var tint := CORE.lerp(COPPER,t/life)
		if not steady: c.draw_circle(pos,size*2.45,Color(COPPER,0.22*fade))
		c.draw_circle(pos,size,Color(tint,fade),true,-1.,true)

static func counter(c: Node2D,f: Dictionary,age: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var axis := a.direction_to(b)
	var k := float(f.layers)/120.
	if f.radius>0:
		gather(c,a,clampf(age*60./Exhaust.WINDUP,0.,1.),k,steady)
		return
	var fired: bool = f.get("first",false)
	var alpha := 1.-smoothstep(.15,.35,age) if fired else 1.-smoothstep(.09,.217,age)
	sparks(c,a,age,axis.angle()+PI,1.08 if fired else 0.55,steady)
	for j in 3:
		var angle := j*TAU/3.+age*6.
		c.draw_arc(a,18+age*238.,angle,angle+1.48,18,Color(GOLD,alpha),4,true)
	if not fired: return
	# A point-blank hit never extends through the target.
	var tip := a.lerp(b,smoothstep(0.,0.05,age))
	var warmth := 1.-smoothstep(.16,.56,age)
	var tail := a.lerp(b,smoothstep(.22,.39,age))
	if warmth>0. and a.distance_squared_to(tip)>0.5:
		for j in 6:
			c.draw_line(a,tip,Color(COPPER,0.115*warmth*warmth),(16.+j*(5.+10.*k))*(.35+.65*warmth),true)
		c.draw_line(a,tip,Color(COPPER.lerp(GOLD,warmth),warmth),2.+10.*warmth,true)
	var hit: bool = not f.get("contacts",[]).is_empty()
	cinders(c,a,b,age,k,steady,hit)
	if alpha<=0.: return
	if tip.distance_squared_to(tail)>0.5:
		for side: int in [-1,1]:
			var offset := axis.orthogonal()*side*(10.+k*8.)*alpha
			var p := tail.lerp(tip,clampf(age*5.,0.,1.))
			chip(c,p+offset,-axis*minf(84.,p.distance_to(tail)),2.6,Color(GOLD,alpha))
		c.draw_line(tail,tip,Color(CORE,alpha),2.+4.*alpha,true)
		chip(c,tip,axis*32.,6.*alpha,Color(Color.WHITE,alpha))
	if not f.weak:
		for side: int in [-1,1]:
			var wing := Vector2.from_angle(axis.angle()+side*1.39)
			chip(c,a+wing*(18.+age*393.),wing*32,8.,Color(BRONZE,alpha))
	if hit:
		sparks(c,b,age-(0.045 if a!=b else 0.),axis.angle(),0.75+0.66*k,steady)

static func nova(c: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var at: Vector2 = f.a
	var k := float(f.layers)/120.
	if not f.radius:
		for i in 3:
			var angle := i*TAU/3.-1.24
			var u := Vector2.from_angle(angle+(1.-t)*1.4)
			var p := at+u*(26.+(1.-t)*74.)
			c.draw_arc(at,165,angle-.32,angle+.32,18,Color(GOLD,.57),3.4,true)
			c.draw_arc(at,p.distance_to(at),u.angle()-.73,u.angle()-.12,20,GOLD,4.8,true)
			chip(c,p,-u*34,16,DEEP)
			chip(c,p,-u*30,11,BRONZE)
			chip(c,p+u.orthogonal()*4,-u*26,4.6,CORE)
		flare(c,at,46+t*48,GOLD,.35+.53*t)
		c.draw_circle(at,6.+t*(7+4*k),CORE)
		for i in 10:
			var u := Vector2.from_angle(i*2.4+t*1.8)
			chip(c,at+u*(16+110*fposmod(i*.43-t,1.)),-u*14.,1.7,Color(CORE,t))
		return
	var fade := 1.-smoothstep(.18,1.,t)
	var grow := 1.-exp(-10.*t)
	var light := fade*(.32 if steady else 1.)
	flare(c,at,192*grow,COPPER,light)
	flare(c,at,100,GOLD,light)
	for i in 3:
		var angle := i*TAU/3.-1.24
		var axis := Vector2.from_angle(angle)
		c.draw_arc(at,f.radius*grow,angle-.78,angle+.78,48,Color(GOLD,fade),6.2,true)
		c.draw_arc(at,f.radius*grow*.91,angle-.32,angle+.36,22,Color(CORE,fade),3.4,true)
		if not f.weak: c.draw_arc(at,f.radius*grow*.73,angle-.55,angle+.14,21,Color(CORE,fade),3,true)
		if f.linked: c.draw_arc(at,f.radius*grow*.97,angle+.76,angle+1.2,18,Color(SILVER,fade),3,true)
		sparks(c,at,t*.28,angle,.74+.56*k,steady)
		chip(c,at+axis*12,axis*grow*fade*136,14.*fade,Color(CORE,fade))
	c.draw_circle(at,exp(-3.4*t)*50.,Color(Color.WHITE,light))
