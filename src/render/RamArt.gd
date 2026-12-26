extends RefCounted

const Bow := preload("res://src/build/BowWave.gd")
const Impact := preload("ImpactArt.gd")
const WHITE := Color("fffde1")
const ICE := Color("a6e3f4")
const GOLD := Color("eed292")

static func wreath(c: Node2D,p: Vector2,r: float,t: float,elite: bool,v: Vector2,debris: Variant,steady: bool) -> void:
	var f := 1.0-smoothstep(10,24,t)
	var front := r*(0.14+0.86*(1.0-pow(1.0-clampf(t/9.0,0.0,1.0),2.4)))
	var a := v.angle()
	c.draw_arc(p,r-1,0,TAU,150,Color(GOLD,0.61*f),2,true)
	for side: int in [-1,1]:
		var n := 13 if elite else 10
		var sweep := PI/n
		for j in n:
			var phi := a+side*(0.09+(j+0.5)*(PI-0.18)/n)
			var d := Vector2.from_angle(phi)
			var w := d.orthogonal()*side
			var h := front*sweep*0.41
			var pos := p+d*(front-8)
			var rootpt := pos-w*h-d*6.0
			var end := pos+w*h-d*(35 if elite else 27)
			var mid := rootpt.lerp(end,0.5)
			var tips := PackedVector2Array([rootpt,mid+d*10+w*7,end,mid-d*9-w*6])
			var heat := f*(0.74+0.25*cos(j*0.86-t*0.48))
			c.draw_colored_polygon(tips,Color("a97944",heat*0.7))
			c.draw_polyline(tips,Color(GOLD,heat),2.6,true)
			c.draw_line(rootpt,end,Color(WHITE,heat),2,true)
			c.draw_arc(p,front-3,phi-sweep*0.4,phi+sweep*0.4,10,Color(WHITE,heat),4,true)
			if elite:
				c.draw_line(rootpt-d*27,mid-d*30,Color(GOLD,0.74*heat),4,true)
				c.draw_line(mid-d*30,end-d*26,Color(WHITE,0.67*heat),1.6,true)
			if j%3==0:
				c.draw_line(pos-d*4,pos-d*24,Color(WHITE,f),3,true)
				if not steady: Impact.chips(c,pos-d*15,-d,0.55,t/24.0,4,GOLD)
		var x := v*side
		for j in 3:
			var base := p+x*(front-5-j*14)
			var u := x.orthogonal()*(19-j*3)
			c.draw_polyline(PackedVector2Array([base-x*11-u,base,base-x*11+u]),Color(WHITE if j==0 else GOLD,f),4,true)
	for point: Vector2 in debris:
		var d := p.direction_to(point)
		if d.is_zero_approx(): d = v
		if not steady and t<17: Impact.chips(c,point,d,1.0,t/17.0,7,GOLD)
		for side: int in [-1,1]:
			var q := point+d.orthogonal()*side*7
			c.draw_line(q-d*9,q+d*10,Color(WHITE,f),3.5,true)


static func shard(c: Node2D,p: Vector2,d: Vector2,length: float,width: float,col: Color) -> void:
	var n := d.orthogonal()*width
	c.draw_colored_polygon(PackedVector2Array([p,p+d*length*0.19+n,p+d*length,p+d*length*0.28-n*0.69]),col)

static func spray(c: Node2D,p: Vector2,v: Vector2,k: float,t: float,steady: bool) -> void:
	var f := 1.0-smoothstep(2,17,t)
	for j in (4 if steady else 18):
		var a := sin(j*71.63)
		var d := -v.rotated(a*1.39)
		var power := 0.5+0.5*sin(j*31.18)
		var dist := (16+power*125)*(1.0-pow(1.0-minf(1,t/17.0),3))
		var q := p+d*dist
		shard(c,q,d,(6+power*44)*f+1,(0.8+power*2)*f+0.1,Color(GOLD if j%3 else WHITE,f))
	if t<5 and not steady:
		for side: int in [-1,1]:
			shard(c,p,v.orthogonal()*side,68+65*k,5,Color(WHITE,f))
			shard(c,p,v.rotated(side*0.4),37,4,Color(GOLD,f))
		c.draw_circle(p,8,WHITE)

static func bow(c: Node2D,ray: Dictionary,t: float,steady: bool) -> void:
	var p: Vector2 = ray.a
	var v: Vector2 = p.direction_to(ray.b)
	var stacks := Bow.layers(ray.radius)
	var elite: bool = ray.petals==2
	var k := clampf(stacks/240.0,0.0,1.0)
	var reach := Bow.reach(stacks)
	var half := Bow.half_span(stacks)
	var time := float(Bow.travel(stacks))
	var tip := p+v*reach*clampf(t/time,0.0,1.0)
	var w := v.orthogonal()
	var f := 1.0-smoothstep(time,time+Bow.FADE,t)
	var count := Bow.STEPS
	var old := Vector2.ZERO
	for i in count+1:
		var y := 2.0*i/count-1.0
		var section := Bow.profile(stacks,y)
		var point := tip+w*half*y+v*section.y
		var depth := section.y-section.x
		var jitter := sin(123.456*i+t*0.42)
		var power := 0.5+0.5*cos(i*3.482+t*0.35)
		var axis := (-v+w*y*0.19).normalized()
		if i>0 and f>0.02 and (t<=time or power<f):
			var span := depth*(0.31+0.65*power)
			var base := point.lerp(old,0.65)
			var dark := Color("344550",0.83*f)
			c.draw_colored_polygon(PackedVector2Array([old,point,base+axis*(span+8)]),dark)
			var copper := Color("ffac50" if elite else "b6cfde",0.92*f)
			shard(c,base,axis,span+1,1.9+2.6*k,copper)
			if not steady and i%4==1:
				var end := base+axis*(span+power*18)
				shard(c,end,axis.rotated(0.14*jitter),9+power*(24+63*k),0.8+power*1.45,Color(GOLD if elite else ICE,f*0.85))
			if not steady and power>0.33 and absf(y)<0.84:
				var q := base+axis*(span+8+power*power*(72+90*k))
				shard(c,q,axis.rotated(jitter*0.17),3+16*power,0.7+power,Color(WHITE if i%3 else GOLD,f*power))
				c.draw_line(q+v*12,q+v*15,Color(WHITE,f*0.7),1.6,true)
			var size := 1.5+(0.23*depth)*(0.75+power*0.54)
			c.draw_line(old,point,Color("fff7d9",f),size,true)
			c.draw_line(old,point,Color("ffffff",f),size*0.55,true)
		old=point
	if not steady:
		for side: int in [-1,1]:
			for j in 4:
				var start := 0.17+0.12*j+0.06*sin(j*71.1)
				var a := tip
				for m in 10:
					var y := lerpf(start,0.94,m/10.0)
					var section := Bow.profile(stacks,y)
					var offset := lerpf(section.y,section.x,0.43+j*0.28)-6*j
					var b := tip+w*side*half*y+v*offset
					if m>0: c.draw_line(a,b,Color(WHITE if j%2==0 else GOLD,0.74*f*(1.0-m*0.068)),(1.8+k*2.2)*(1.0-m*0.09),true)
					a=b
	for i in mini(ray.cuts.size(),ray.contacts.size()):
		var elapsed: float=t-ray.cuts[i].x
		if elapsed>=0 and elapsed<17: spray(c,ray.contacts[i],v,k,elapsed,steady)
