extends RefCounted

const Tool := preload("ImpactArt.gd")
const ICE := Color("92e6ff")
const MINT := Color("b7f67c")
const JADE := Color("6fe5ce")
const HEAT := Color("fa7042")
const BRASS := Color("ffce73")
const WHITE := Color("fff7dc")

static func counter(c: Node2D,p: Vector2,v: Vector2,hits: int) -> void:
	for j in 10:
		var axis := v.rotated(j*0.16-0.72)
		c.draw_line(p+axis*73,p+axis*85,BRASS if j<hits else Tool.STEEL,4,true)

static func gate(c: Node2D,pos: Vector2,t: float,ready: bool) -> void:
	for i in 3:
		var a := TAU*i/3.0+0.5
		var axis := Vector2.from_angle(a)
		Tool.slide(c,pos+axis*132,axis.orthogonal(),18,7,JADE,ready,1.0)
		c.draw_arc(pos,140,a,a+1.91,30,Color(JADE,0.37),2.5,true)
		if t>0: c.draw_arc(pos,140,a,a+1.91*t,30,JADE,3.6,true)

static func stores(c: Node2D,p: Vector2,v: Vector2,ice: int,fuel: int) -> void:
	for i in mini(2,ice):
		var pt := p+v.orthogonal()*(21 if i else -21)+v*36
		blade(c,pt-v*17,v,34,7,ICE)
	for i in mini(2,fuel):
		Tool.slide(c,p+v.orthogonal()*(35 if i else -35)-v*13,v,19,7,HEAT,false,0.94)

static func blade(c: Node2D,p: Vector2,d: Vector2,h: float,w: float,col: Color) -> void:
	if h<0.5 or w<0.1 or d.is_zero_approx(): return
	var n := d.orthogonal()*w
	var a := p+d*h*0.29
	var b := p+d*h
	c.draw_colored_polygon(PackedVector2Array([p,a+n,b,a-n]),col)
	c.draw_colored_polygon(PackedVector2Array([p,a+n,b]),Color(WHITE,0.37*col.a))

static func burst(c: Node2D,p: Vector2,r: float,col: Color,n: int,t: float) -> void:
	var push := 1-pow(1-t,3)
	var fade := 1-smoothstep(0.25,1,t)
	for j in n:
		var d := Vector2.from_angle(j*2.4)
		var a := p+d*r*push*(0.59+0.31*sin(73.18*j))
		blade(c,a,d,r*(0.08+0.19*absf(cos(j*43.1)))*fade,1.9,Color(col,fade))

static func chain(c: Node2D,a: Vector2,b: Vector2,elite: bool,fade: float) -> void:
	var v := a.direction_to(b)
	if v.is_zero_approx(): return
	var w := v.orthogonal()
	var count := clampi(roundi(a.distance_to(b)/29),1,72)
	var last := a
	for j in range(1,count+1):
		var q := a.lerp(b,float(j)/count)
		for s: int in [-1,1]:
			var n := w*s
			c.draw_line(last+n*7,q-n*7,Color(JADE,fade),3.3,true)
			c.draw_line(last+n*8,q+n*8,Color(BRASS if elite else ICE,fade),1.6,true)
		last = q
	for s: int in [-1,1]:
		var q := a+w*36*s
		Tool.slide(c,q,-v,21,8,JADE,elite,fade)
		blade(c,q-w*29*s,w*s,34,7,Color(BRASS,fade))

static func rail(c: Node2D,f: Dictionary,t: float,k: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var fade := 1-smoothstep(0.75,1,t)
	c.draw_line(a,b,Color("863326",fade),12,true)
	c.draw_line(a,b,Color(HEAT,fade*(1-0.62*t)),8,true)
	var count := clampi(int(a.distance_to(b)/24),1,74)
	for j in count:
		var pt := a.lerp(b,(j+0.5)/count)
		var side := v.orthogonal()*(1 if j%2 else -1)
		c.draw_line(pt-v*8,pt+v*6,Color(WHITE.lerp(BRASS,t),fade),2.7,true)
		if not steady:
			var heat := 0.72+0.28*cos(j*7.1+t*23)
			blade(c,pt,side.rotated(0.3*sin(j)),(6+20*k)*heat*(1-t),2,Color(HEAT,fade))
	for point: Vector2 in f.cuts:
		c.draw_line(point-v*9,point+v*9,Color(WHITE,fade),5,true)

static func anneal(c: Node2D,f: Dictionary,t: float,k: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var fade := 1-smoothstep(0.18,1,t)
	c.draw_line(a,b,Color(ICE,fade),6,true)
	c.draw_line(a,b,Color(WHITE,fade),2.5,true)
	var length := a.distance_to(b)
	for j in mini(20,int(length/72)):
		if j%3==1: continue
		var q := a+v*(27+j*72+(0.0 if steady else 36*t))
		for side: int in [-1,1]:
			var n := v.orthogonal()*side
			blade(c,q+n*4,n.rotated(side*0.76),11+k*29,5,Color(ICE,fade))
			if not steady: blade(c,q+n*6-v*14,n.rotated(side*0.95),10+k*16,3,Color(BRASS if f.petals==2 else ICE,fade))
	for point: Vector2 in f.contacts:
		Tool.chips(c,point,-v,k,t,3 if steady else 8,ICE)

static func lightning(c: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var w := v.orthogonal()
	var prev := a
	var fade := 1-smoothstep(0.22,1,t)
	var scale := minf(1,a.distance_to(b)/240)
	for j in range(1,17):
		var offset := sin(j*9.1)*24+sin(j*39.4+floorf(t*4))*21
		var pt := a.lerp(b,j/16.0)+w*offset*sin(PI*j/16.0)*scale*(0.5 if steady else 1.0)
		c.draw_line(prev,pt,Color(ICE,0.4*fade),9,true)
		c.draw_line(prev,pt,Color(WHITE,fade),3,true)
		if not steady and j%3==2:
			var d := w*(1 if j%2 else -1)*scale
			var tip := pt+d*36-v*16
			c.draw_polyline(PackedVector2Array([pt,tip,pt+d*51-v*8,pt+d*68-v*36]),Color(ICE,fade),2,true)
			if f.petals==2: blade(c,tip,v,21,3,Color(BRASS,fade))
		prev = pt
	if not steady: burst(c,b,88,ICE,25,t)

# The press vents through the gaps between its five jaws. The brief
# yellow seam gives way to dark scale and ballistic drops of hot metal.
static func pour(c: Node2D,p: Vector2,r: float,t: float) -> void:
	var hot := smoothstep(0.07,0.18,t)*(1-smoothstep(0.19,0.66,t))
	var fade := 1-smoothstep(0.51,1,t)
	var u := smoothstep(0.03,0.21,t)
	for j in 5:
		var v := Vector2.from_angle(TAU*j/5-0.38)
		var w := v.orthogonal()
		var q := p+v*(r*(0.73-0.47*u+0.54*smoothstep(0.25,0.69,t)))
		for side: int in [-1,1]:
			var foot := q+w*side*40
			Tool.slide(c,foot,-v,31,13,HEAT,true,fade)
			for k in 3:
				var root := foot+v*(k*12-11)
				c.draw_line(root-w*8,root+w*8,Color(BRASS,fade*(0.44+hot*0.56)),4,true)
		c.draw_line(q-w*52,q+w*52,Color(HEAT,hot),11,true)
		c.draw_line(q-w*47,q+w*47,Color(WHITE,hot),4,true)
		var jet := v.rotated(PI/5)
		var n := jet.orthogonal()
		var reach := r*(0.24+0.68*smoothstep(0.13,0.39,t))
		for k in 3:
			var a := p+jet*(17+k*8)
			blade(c,a,jet,reach-k*31,(31-k*11)*hot,Color([HEAT,BRASS,WHITE][k],hot))
		for k in 12:
			var seed_ := j*29+k
			var age := clampf((t-0.12-0.09*sin(seed_*39.0))*1.3,0,1)
			var vel := jet.rotated(0.37*sin(seed_*73.1))
			var a := p+vel*r*(0.3+0.63*age*(2-age))+n*age*age*49*sin(seed_*13.6)
			var ink := BRASS.lerp(Color("bb3c16"),age)
			if k%3==0:
				var tang := vel.rotated(age*8)
				blade(c,a,tang,21,6,Color("52281f",fade))
				c.draw_line(a,a+tang*14,Color(ink,fade),2,true)
			else:
				blade(c,a,-vel,6+42*(1-age),2.2,Color(ink,fade*minf(1,age*18)))
	c.draw_circle(p,41*hot,Color(BRASS,hot))
	c.draw_circle(p,28*hot,Color(WHITE,hot))

# A broken shield sends out a crest. Each cleared projectile gives up
# a curling thread of water at its last position. No gameplay projectiles.
static func undertow(c: Node2D,p: Vector2,points: Variant,t: float) -> void:
	var fade := 1-smoothstep(0.5,1,t)
	for i in 7:
		var axis := Vector2.from_angle(i*TAU/7+0.21)
		var angle := axis.angle()+t*0.61
		var radius := 53+106*(1-pow(1-t,4))
		c.draw_arc(p,radius,angle,angle+0.57,16,Color(JADE,fade*0.75),5,true)
		c.draw_arc(p,radius+6,angle+0.23,angle+0.61,12,Color(ICE,fade),2,true)
	for q: Vector2 in points:
		var offset := q-p
		var span := offset.length()
		if span<6: continue
		var d := offset/span
		var u := clampf((t-minf(0.29,span*0.00032))*1.42,0,1)
		var rim := smoothstep(0.0,0.10,u)*(1-smoothstep(0.30,0.86,u))
		var tip := q+d.orthogonal()*27*u
		var last := tip
		for k in 9:
			var age := maxf(0,u-k*0.041)
			var turn := age*age*1.29
			var a := p+offset.rotated(turn)*(1-0.78*age)
			if k:
				c.draw_line(last,a,Color(ICE.lerp(JADE,k*0.11),rim),5.2-0.5*k,true)
			else:
				var v := d.rotated(turn-1.2*age)
				c.draw_arc(a,6,v.angle(),v.angle()+PI,7,Color(JADE,rim),2.4,true)
				c.draw_circle(a+v.orthogonal()*11,2.6,Color(ICE,rim))
			last = a
		for s: int in [-1,1]:
			blade(c,q+d.orthogonal()*s*(6+u*31),d.rotated(s*0.72),21,4,Color(JADE,1-smoothstep(0,0.36,u)))

static func furnace(c: Node2D,p: Vector2,r: float,t: float,elite: bool,steady: bool) -> void:
	var fade := 1-smoothstep(0.39,0.86,t)
	var slam := smoothstep(0,0.24,t)
	var back := smoothstep(0.29,0.95,t)
	c.draw_arc(p,r-1,0,TAU,92,Color(HEAT,0.64*fade),2,true)
	for j in 5:
		var d := Vector2.from_angle(TAU*j/5-0.38)
		var q := p+d*(160-89*slam+74*back)
		var angle := d.angle()
		c.draw_arc(p,r-10,angle-0.36,angle+0.36,15,Color(BRASS,fade),5,true)
		for side: int in [-1,1]:
			blade(c,q+d.orthogonal()*side*18,d.rotated(0.12*side),47+48*slam,17,Color(HEAT,fade))
		Tool.slide(c,q,-d,39,23 if elite else 17,BRASS,elite,fade)
		c.draw_line(p+d*26,q-d*29,Color(WHITE,fade),6,true)
	if not steady:
		blade(c,p-Vector2(71,0),Vector2.RIGHT,176,17,Color(WHITE,fade*slam))
		burst(c,p,r*0.87,BRASS,62 if elite else 42,t)

static func jet(c: Node2D,f: Dictionary,t: float,k: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var length := a.distance_to(b)
	var fade := 1-smoothstep(0.2,0.75,t)
	var flame := 1-smoothstep(0.4,1,t)
	c.draw_line(a,b,Color("de491f",fade),2*f.radius,true)
	c.draw_line(a,b,Color("fe922f",fade),35,true)
	c.draw_line(a,b,Color(WHITE,fade),17,true)
	for j in 12:
		var pos := (j+fmod(t*3,1.0))/12.0
		for side: int in [-1,1]:
			var tip := a.lerp(b,pos)+v.orthogonal()*side*19
			var spread := 0.32+0.65*absf(sin(j*4.8+side+8*t))
			var plume := minf(length*(1-pos),spread*(54+78*k))
			blade(c,tip,v.rotated(side*spread*0.54),plume,6+10*k,Color(HEAT,0.72*flame))
			if not steady: blade(c,tip,v.rotated(side*spread*0.29),plume*0.6,5,Color(BRASS,flame))
	if not steady:
		for point: Vector2 in f.contacts: Tool.chips(c,point,-v,k,t,13,HEAT)

static func colony(c: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var p: Vector2 = f.a
	if f.has("target") and f.target.hp>0: p = f.target.p
	var grow := smoothstep(0,0.34,t)
	var fade := 1-smoothstep(0.55,1,t)
	var r := minf(92,f.radius)
	for j in 8:
		var d := Vector2.from_angle(f.axis.angle()+TAU*j/8)
		var root := p+d*(r-6)
		var joint := root+(d*(24+17*grow)+d.orthogonal()*11)*grow
		c.draw_line(root,joint,Color(MINT,fade),2.8,true)
		for i in (2 if f.petals==16 else 1):
			var end := joint+d.rotated(0.56-i*1.1)*(25*grow)
			c.draw_line(joint,end,Color(MINT,fade),2.6,true)
			blade(c,end,d,20*fade,8*grow,Color(BRASS.lerp(MINT,t),fade))
	if not steady: burst(c,p,r+65,MINT,19,t)

static func tremor(c: Node2D,f: Dictionary,t: float) -> void:
	var fade := 1-smoothstep(0.42,1,t)
	var p: Vector2 = f.a
	c.draw_arc(p,f.radius-1,0,TAU,80,Color(MINT,fade*0.56),2,true)
	for j in 10:
		var a := j*TAU/10
		var v := Vector2.from_angle(a)
		Tool.slide(c,p+v*61,v,11,5,MINT if j<f.slots else Tool.STEEL,false,fade)
		for m in (2 if f.first else 1):
			var r := 72+104*(1-pow(1-t,3))-m*29
			c.draw_arc(p,r,a-0.25,a+0.25,13,Color(MINT,fade),6-m,true)
			c.draw_line(p+v*r,p+v*(r-18),Color(WHITE,fade),2,true)

static func orbit(c: Node2D,f: Dictionary,t: float,k: float,steady: bool) -> void:
	var fade := 1-smoothstep(0.46,1,t)
	var p: Vector2 = f.a
	if not f.radius:
		var w := p.direction_to(f.b).orthogonal()
		for side: int in [-1,1]:
			var path := PackedVector2Array()
			for i in 25:
				var u := i/24.0
				path.append(p.lerp(f.b,u)+w*sin(PI*u)*side*(40+57*k)*(1-0.6*t))
			c.draw_polyline(path,Color(JADE,fade*0.85),3,true)
		return
	c.draw_arc(p,f.radius-1,0,TAU,96,Color(JADE,fade*0.54),2,true)
	for j in 3:
		var a := TAU*j/3+(0.3*t if not steady else 0.0)
		var d := Vector2.from_angle(a)
		var q := p+d*(204-93*smoothstep(0,0.28,t)+85*smoothstep(0.3,1,t))
		Tool.slide(c,q+d*6,-d,39+17*k,15,JADE,f.petals==2,fade)
		blade(c,q,-d,78+48*k,14+16*k,Color(JADE,fade))
		blade(c,q,-d,65,7,Color(WHITE,fade))
		c.draw_arc(p,268,a-0.52,a+0.52,22,Color(JADE,fade),4,true)
	if not steady: burst(c,p,254,JADE,37,t)

static func frost(c: Node2D,f: Dictionary,t: float,k: float,steady: bool) -> void:
	var p: Vector2 = f.a
	var fade := 1-smoothstep(0.46,1,t)
	var grow := 1-pow(1-minf(1,t*2.7),3)
	c.draw_arc(p,f.radius-1,0,TAU,90,Color(ICE,fade*0.7),2,true)
	for j in 12:
		var d := Vector2.from_angle(TAU*j/12)
		var length := (58+68*k)*(1.0 if j%2 else 0.65)
		var q := p+d*(171-length*fade)*grow
		blade(c,q,d,length*fade*grow,5+(6+6*k)*fade,Color(ICE,fade))
		if not steady:
			blade(c,q+d*9,d.rotated(0.35),length*0.54*fade*grow,6,Color(WHITE,fade))
			blade(c,q+d*9,d.rotated(-0.35),length*0.42*fade*grow,5,Color(BRASS if f.petals==2 else ICE,fade))
	if not steady: burst(c,p,149,ICE,32,t)

static func silence(c: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var fade := 1-smoothstep(0.25,1,t)
	for j in 4:
		var d := Vector2.from_angle(j*PI/2)
		Tool.slide(c,f.a+d*(54+t*16),d.orthogonal(),17,5,ICE,false,fade)
	for q: Vector2 in f.contacts:
		var d := q.direction_to(f.a)
		for s: int in [-1,1]:
			var n := d.orthogonal()*s
			blade(c,q+n*(4+24*t),n,16,4,Color(ICE,fade))
		if not steady: blade(c,q,d,19+t*69,1.8,Color(WHITE,fade))

static func blackout(c: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var p: Vector2 = f.a
	var fade := 1-smoothstep(0.78,1,t)
	if f.life<=27:
		if f.get("first",false) and not steady: undertow(c,p,f.contacts,t)
		for j in 11:
			var axis := Vector2.from_angle(j*2.4)
			blade(c,p+axis*(54+73*t),axis.rotated(0.37),35+39*absf(sin(j*32)),9,Color(ICE,1-t))
		return
	var r := float(f.radius)+18
	for j in 4:
		var d := Vector2.from_angle(PI/4+j*PI/2)
		var n := d.orthogonal()
		var q := p+d*(r+(0.0 if steady else 28*(1-smoothstep(0,0.09,t))))
		c.draw_polyline(PackedVector2Array([q-d*19-n*18,q,q-d*19+n*18]),Color(ICE,fade),3,true)
	for s: int in [-1,1]:
		var top := p+Vector2(s*5,-r-8)
		c.draw_line(top,top+Vector2.UP*17,Color(WHITE,fade),5,true)
	c.draw_arc(p,r,-PI/2,-PI/2+TAU*(1-t),54,Color(ICE,0.83*fade),2,true)
