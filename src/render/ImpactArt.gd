extends RefCounted

const STEEL := Color("738da3")
const DARK := Color("112233")
const ICE := Color("edf7ff")
const INK := Color("bbf782")
const GOLD := Color("ffb25d")
const WHITE := Color("fff6d2")

static func slide(c: Node2D,p: Vector2,v: Vector2,h: float,r: float,tint: Color,elite: bool,f: float) -> void:
	var w := v.orthogonal()
	var a := p-v*h
	var b := p+v*h
	var bevel := a+v*5
	var pts := PackedVector2Array([a-w*r*0.5,bevel-w*r,b-w*r*0.6,b+v*3,b+w*r*0.6,bevel+w*r,a+w*r*0.5])
	c.draw_colored_polygon(pts,Color(DARK,f))
	c.draw_polyline(pts,Color(STEEL,f),1.6,true)
	c.draw_line(pts[1],pts[2],Color(ICE,f),1.2,true)
	c.draw_line(bevel,b,Color(tint,f),2.8,true)
	c.draw_line(b-v*4,b+v*3,Color(WHITE,f),1.5,true)
	if elite:
		for j in 2:
			var notch := bevel+v*j*4
			c.draw_line(notch-w*r*0.78,notch+w*r*0.78,Color(GOLD,f),2,true)

# The actuators return with the ship. The released front stays in world space.
static func armed(c: Node2D,hull: Node2D,grade: int,effects: Array,clock: float) -> void:
	var v := Vector2.from_angle(hull.rotation-PI/2)
	if grade>0:
		for side: int in [-1,1]:
			var n := v.orthogonal()*side
			slide(c,hull.position+n*26+v*13,v,16,5,GOLD,grade==2,0.9)
		return
	for f: Dictionary in effects:
		if f.kind!=148: continue
		var age: float = clock-f.end+f.life
		if age<0 or age>=18: continue
		var k := clampf(float(f.layers)/120,0,1)
		var thrust := smoothstep(0,4,age)*(1-smoothstep(6,17,age))
		var fade := 1-smoothstep(10,18,age)
		for side: int in [-1,1]:
			var n := v.orthogonal()*side
			for j in 3:
				var offset := 14+(38+12*k-j*15)*thrust
				var base := hull.position+n*(26+j*(10+3*k))+v*offset
				slide(c,base,v,19+(9+9*k)*thrust-j*5,7+3*thrust,GOLD,f.petals==2,fade)
		return

static func prime(c: Node2D,p: Vector2,r: float,count: int) -> void:
	for j in 4:
		var a := PI/4+j*PI/2
		var v := Vector2.from_angle(a)
		var at := p+v*(r+14+(9-count)*5)
		c.draw_arc(p,r+13,a-0.26,a+0.26,8,Color(INK,0.46),1.6,true)
		slide(c,at,v.orthogonal(),9,4,INK,false,0.82)

static func chips(c: Node2D,p: Vector2,axis: Vector2,k: float,t: float,count: int,metal: Color) -> void:
	var fade := 1-smoothstep(0.22,1,t)
	var travel := 1-(1-t)*(1-t)
	for j in count:
		var sign_ := 1 if j%2 else -1
		var dir := axis.rotated(sign_*(0.24+fmod(j*1.77,1.22)))
		var d := (11+fmod(23.7*j,40))*(0.7+k*0.76)
		var q := p+dir*(3+d*travel)
		c.draw_line(q,q+dir*(3+fmod(j*3.5,9))*fade,Color(WHITE if j%3==0 else metal,fade),1.6,true)

static func seal(c: Node2D,p: Vector2,v: Vector2,r: float,fade: float) -> void:
	var w := v.orthogonal()
	for side: int in [-1,1]:
		var n := w*side
		var a := p+n*r*0.59-v*r*0.85
		var b := p+n*r
		var e := p+n*r*0.59+v*r*0.85
		c.draw_polyline(PackedVector2Array([a,b,e]),Color(INK,fade),3,true)
		c.draw_line(a,a+v*r*0.34-n*r*0.17,Color(WHITE,fade),2,true)
	for i in 3:
		var q := p+v*(i-1)*r*0.31
		var span := (w*0.44+v*0.17)*r
		c.draw_line(q-span,q+span,Color(INK,fade),maxf(1.5,r*0.14),true)

# The target is stamped immediately. The travelling die traces the transfer.
static func imprint(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	if alpha<=0: return
	var p: Vector2 = f.a
	var dst: Vector2 = f.b
	var age := (1-alpha)*float(f.life)
	var k := clampf(float(f.layers)/120,0,1)
	var size := 9+9*k
	var v := p.direction_to(dst)
	if v.is_zero_approx(): v = Vector2.RIGHT
	var r := minf(f.radius,85)
	var fresh := 1-smoothstep(11,15,age)
	var fade := (0.35+0.65*fresh)*(1-smoothstep(18,36,age))
	if fresh>0:
		for j in 4:
			var d := Vector2.from_angle(PI/4+j*PI/2)
			var eject := 12*smoothstep(0,6,age) if j==f.slots-1 else 0.0
			slide(c,p+d*(r+14+eject),d.orthogonal(),13,6,STEEL if j<f.slots else INK,f.petals==2,fresh)
	var distance := p.distance_to(dst)
	var a := p+v*minf(r+6,distance*0.28)
	var b := dst-v*minf(28,distance*0.22)
	if a.distance_to(b)>size*2:
		var progress := smoothstep(0,12,age)
		rubbing(c,a,b,v,size,progress,fresh,fade,steady,f.petals==2)
		if fresh>0 and distance>size*6:
			seal(c,a,v,size*1.15,fresh)
			var point := a.lerp(b,progress)
			var opacity := smoothstep(0,3,age)*(1-smoothstep(9,13,age))
			c.draw_circle(point,size*1.6,Color(DARK,0.66*opacity))
			seal(c,point,v,size*1.53,opacity)
	if not f.first: return
	var press := 1-smoothstep(0,5,age)
	var stamp := size*(1.75+0.48*press)
	seal(c,dst,v,stamp,fade)
	if f.petals==2 and fresh>0:
		# Point-blank transfers have no space for a track. The moving
		# shoes on the stamp carry the grade on their own.
		for side: int in [-1,1]:
			var n := v.orthogonal()*side
			var center := dst+n*(stamp+6.+9.*press)
			var lip := center+n*(6.+6.*press)
			var wide := v*(stamp*.71)
			var vertices := PackedVector2Array([center-wide,lip-wide*.6,lip+wide*.6,center+wide])
			c.draw_polygon(vertices,PackedColorArray([Color(DARK,fresh),Color(INK,fresh),
					Color(WHITE,fresh),Color(STEEL,fresh)]))
			c.draw_line(center-wide,center+wide,Color(DARK,fresh),3.4,true)
			c.draw_line(lip-wide*.6,lip+wide*.6,Color(INK,fresh),3.1,true)
			for j: int in [-1,1]:
				var knee := center+wide*j
				c.draw_line(knee,knee-n*14-v*j*7,Color(WHITE,fresh),3.,true)
	if not steady and age<22: chips(c,dst,v,k,age/22,6+int(6*k),INK)

static func rubbing(c: Node2D,a: Vector2,b: Vector2,v: Vector2,size: float,progress: float,fresh: float,fade: float,steady: bool,raised: bool) -> void:
	var distance := a.distance_to(b)
	var count := clampi(int(distance/27),2,26)
	var u := v*(distance/count)*0.41
	var w := v.orthogonal()
	for n in count:
		var t := (n+0.5)/count
		if fresh>0 and distance>size*3 and absf(t-progress)*distance<size*1.6: continue
		var q := a.lerp(b,t)
		var z := w*size*(0.45+0.55*sin(t*PI))*(0.42+0.58*fresh)
		var ink := fade*(1.0 if t<progress else 0.45)
		if raised and fresh>0 and n%2==0:
			# Teeth travel with the fresh impression. Where several beams
			# stack, each spent track drops back to the bare ink.
			var load := 1.-smoothstep(.0,.44,absf(t-progress))
			for side: int in [-1,1]:
				var root := q+(z+v*6)*side
				var edge := root+w*side*(7.+load*7)-u
				var lip := edge+u*1.63
				c.draw_polygon(PackedVector2Array([root-u,edge,lip,root+u]),
						PackedColorArray([Color(DARK,ink),Color(INK,ink),Color(WHITE,ink),Color(STEEL,ink)]))
				c.draw_line(edge,lip,Color(INK,ink),2.8,true)
		if not steady and fresh>0:
			var edge := z+v*5
			c.draw_colored_polygon(PackedVector2Array([q-u-edge,q+u-edge,q+u+edge,q-u+edge]),Color("488355",0.28*ink))
			if n%3==1:
				for side: int in [-1,1]:
					var tip := q+edge*side
					c.draw_line(tip-u,tip+u*0.1,Color(INK,ink*0.76),2,true)
		for m in 3:
			if m!=1 and fresh<=0: continue
			var base := q+u*(m-1)*0.6
			var span := (z+v*8)*(0.98 if m==1 else (0.62 if m==2 else 0.35))
			c.draw_line(base-span,base+span,Color(WHITE if m==1 else INK,ink),2 if m==1 else 1.3,true)

const RIDGE_COLORS := [WHITE,GOLD,Color("b75527"),Color("703723")]
const RIDGE_DEPTH := [0.0,0.12,0.35,0.72,1.0]

static func hammer(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	if alpha<=0: return
	var p: Vector2 = f.a
	var v := p.direction_to(f.b)
	if v.is_zero_approx(): return
	var angle := v.angle()
	var reach := float(f.radius)
	var age := (1-alpha)*float(f.life)
	var k := clampf(float(f.layers)/120,0,1)
	var travel := 11+4*k
	var fade := 1-smoothstep(travel-1,travel+10,age)
	# The faint boundary and contact flashes are immediate. The pressure
	# ridge moves outward over 11–15 frames and never applies a second hit.
	if fade>0:
		c.draw_arc(p,reach-1,angle-PI/3,angle+PI/3,60,Color(GOLD,0.55*fade),2,true)
		for side: int in [-1,1]:
			var d := v.rotated(side*PI/3)
			c.draw_line(p+d*55,p+d*reach,Color(GOLD,0.21*fade),1.6,true)
			c.draw_line(p+d*(reach-29),p+d*reach,Color(GOLD,0.85*fade),3,true)
		var push := 1-pow(1-clampf(age/travel,0,1),1.65)
		var front := lerpf(68,reach,push)
		for i in 24:
			var start := angle-PI/3+i*PI/36
			var u := Vector2.from_angle(start+0.002)
			var z := Vector2.from_angle(start+PI/36-0.002)
			var fracture := sin(i*7.55)
			var rim := front-3-(0.5+0.5*fracture)*(8+10*k)
			var depth := minf(rim-30,(31+47*k)*(0.68+0.32*absf(cos(i*1.23))))
			var low := rim-depth
			for layer in 4:
				var outer := rim-depth*float(RIDGE_DEPTH[layer])
				var inner := rim-depth*float(RIDGE_DEPTH[layer+1])
				var tone := Color(RIDGE_COLORS[layer],fade*(0.95-layer*0.21)*(0.83+0.17*fracture))
				c.draw_colored_polygon(PackedVector2Array([p+u*outer,p+z*outer,p+z*inner,p+u*inner]),tone)
			c.draw_line(p+u*rim,p+z*rim,Color(WHITE,fade),4,true)
			c.draw_line(p+u*low,p+z*low,Color(GOLD,0.81*fade),3,true)
			c.draw_line(p+u*low,p+u*rim,Color(DARK,0.7*fade),3,true)
			if f.petals==2 and i%3==1:
				# Staggered dovetail keys, kept inside the original ridge.
				var mid := u.lerp(z,.5).normalized()
				var key := p+mid*(low+depth*.47)
				var lock := minf(depth*.5,11.+18.*push)
				var w := mid.orthogonal()*clampf(front*.048,3.,17.)
				var a := key-mid*lock
				var b := key+mid*lock
				c.draw_polygon(PackedVector2Array([a-w*.72,a+w*.72,b+w,b-w]),PackedColorArray([
						Color(STEEL,fade),Color(DARK,fade),Color(GOLD,fade),Color(ICE,fade)]))
				c.draw_line(a-w*.63,b-w*.84,Color(WHITE,fade),2.6,true)
				c.draw_line(key-w*.86,key+w*.86,Color(DARK,fade),3.4,true)
			if steady: continue
			for m in 4:
				var axis := u.lerp(z,0.17+m*0.22)
				var tail := low-11-29*absf(sin(i*13+m*3.6))
				var end := tail-11-54*absf(cos(i*4+m*7.2))
				if end>45: c.draw_line(p+axis*tail,p+axis*end,Color(GOLD,fade*(0.54-m*0.08)),2.4 if m==0 else 1.4,true)
			if i%3!=1 and low>60:
				c.draw_line(p+u*(low-12),p+z*(rim-12),Color(WHITE,0.74*fade),2.6,true)
		for j in 3:
			var ring := front-97-j*27
			if ring>70: c.draw_arc(p,ring,angle-0.99+j*0.08,angle+0.99-j*0.08,60,Color(GOLD,fade*(0.41-j*0.12)),6-j*2,true)
	var peak := 1-smoothstep(2,9,age)
	var crowded: bool = f.contacts.size()>5
	for q: Vector2 in f.contacts:
		var d := p.direction_to(q)
		if d.is_zero_approx(): d = v
		var w := d.orthogonal()*(9+12*k)*(0.74 if crowded else 1.0)
		if peak>0:
			c.draw_line(q-w,q+w,Color(GOLD,peak),6,true)
			c.draw_line(q-w,q+w,Color(WHITE,peak),2,true)
			c.draw_line(q-d*6,q+d*9,Color(WHITE,peak),2,true)
		if not steady: chips(c,q,d,k,1-alpha,4 if crowded else 8+int(k*8),GOLD)
