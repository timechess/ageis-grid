extends RefCounted

const Lining := preload("BeamLining.gd")
const Gun := preload("res://src/build/FireControl.gd")
const ICE := Color("76cbff")
const IRIS := Color("c4acff")
const JADE := Color("63eadb")
const WHITE := Color("f7ffff")
const COPPER := Color("ffc082")
const STEEL := Color("314960")
const EDGE := Color("adc6d4")

# A single optional pose word keeps the spectator independent of the loadout.
# 9 bits remaining, 8 focus, 3 latches, 3 grades, 2 memories, 2 x 12-bit headings, 2 hammer grade.
static func state(g: Gun) -> int:
	var bits := clampi(g.pierce_end-g.now,0,300)
	if bits:
		bits |= clampi(g.p.active_layers(g.P.AIM),0,240)<<9
		if g.r.quality(85)==2: bits |= 1<<20
	if g.r.has(126):
		var count := clampi(int(g.r.progress.get("126:",0)),0,4)
		bits |= count<<17
		if count and g.r.quality(126)==2: bits |= 1<<21
	for i in 2:
		var index := 11+12*i
		if index>=g.voices.size(): break
		if i==0 and g.r.quality(99)==2: bits |= 1<<22
		bits |= 1<<(23+i)
		bits |= (roundi(g.voices[index].angle()*4096/TAU)&4095)<<(25+i*12)
	if g.r.has(148) and g.p.active(g.P.REPAIR) and g.fx.ready(148):
		bits |= g.r.quality(148)<<49
	return bits

static func plate(c: Node2D,a: Vector2,v: Vector2,n: Vector2,length: float,tint: Color,elite: bool) -> void:
	var b := a+v*length
	var bevel := a+v*5+n*5
	c.draw_colored_polygon(PackedVector2Array([a,bevel,b+n*3-v*5,b,a-n*2+v*5]),STEEL)
	c.draw_line(bevel,b+n*3-v*5,EDGE,1.2,true)
	c.draw_line(a+v*3,b,tint,2,true)
	c.draw_line(b-v*6,b,WHITE,1.3,true)
	if elite: c.draw_line(bevel,bevel+v*7,COPPER,2.7,true)

static func ready_parts(c: Node2D,p: Vector2,v: Vector2,bits: int,hurt: float) -> void:
	if not bits or hurt>=10: return
	var w := v.orthogonal()
	var left := bits&511
	var focus := ((bits>>9)&255)/240.0
	if left:
		var opened := smoothstep(0,12,300-left)*smoothstep(0,18,left)
		for side: int in [-1,1]:
			var n := w*side
			for j in 2:
				var a := p+v*(19-j*10)+n*(7+opened*(4+j*(7+10*focus)))
				plate(c,a,v,n,21+opened*(11+focus*23)-6*j,ICE,bool(bits&(1<<20)))
				for k in 3:
					var tab := a+v*(6+k*5)
					c.draw_line(tab,tab+n*4+v*2,WHITE if left>k*100 else STEEL,1.3,true)
	for i in 2:
		if not (bits&(1<<(23+i))): continue
		var dir := Vector2.from_angle(((bits>>(25+12*i))&4095)*TAU/4096.0)
		var base := p+v*30+dir*(16+9*i)
		plate(c,base,dir,dir.orthogonal(),20,IRIS,bool(bits&(1<<22)))
		c.draw_line(base+dir*21,base+dir*27,IRIS,1.6,true)
	for i in mini(4,(bits>>17)&7):
		var n := w*(1 if i%2 else -1)
		var base := p+v*(7+21*(i>>1))+n*(31 if left else 21)
		plate(c,base,v,n,17,JADE,bool(bits&(1<<21)))
		c.draw_line(base+v*7,base+v*11-n*7,JADE,2,true)

static func fire(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	if alpha<=0: return
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var length := a.distance_to(b)
	var dir: Vector2 = (b-a)/length if length>0.001 else f.get("axis",Vector2.RIGHT)
	var w := dir.orthogonal()
	var kind := int(f.kind)
	var tint := ICE if kind==85 else (IRIS if kind==99 else JADE)
	var minimum := 12.0 if kind==126 else 6.0
	var maximum := 58.0 if kind==126 else (36.0 if kind==99 else 44.0)
	var width := clampf(float(f.radius)*2.0,minimum,maximum)
	var strength := inverse_lerp(minimum,maximum,width)
	var age := 1-alpha
	var fade := 1-smoothstep(0.07,0.78,age)
	var extent := smoothstep(0,0.42,age)
	var elite: bool = f.get("petals",0)==2
	# One capsule, including the near and far caps used by Duel.contact.
	# Only the translucent halo and tracers extend outside the solid band.
	if fade>0:
		if length>0.001:
			var power := fade*(0.55 if steady else 1.0)
			c.draw_line(a,b,Color(tint,0.14*power),width+6+10*strength,true)
			c.draw_line(a,b,Color(tint,fade*(1.0-.47*strength)*(1.-.22*extent)),width,true)
			if strength>0:
				var rim := w*(width*0.5-1)
				for side: int in [-1,1]:
					c.draw_line(a+rim*side,b+rim*side,Color(tint,fade),2,true)
				c.draw_line(a,b,Color(tint,.29*fade),width*.73,true)
		c.draw_circle(a,width*0.5,Color(tint,fade*(1.0-0.32*strength)),true,-1,true)
		if length>0.001:
			c.draw_circle(b,width*0.5,Color(tint,fade*(1.0-0.32*strength)),true,-1,true)
			if width>10. and length>=21.:
				var detail := Lining.new()
				detail.c = c
				detail.render(f,dir,width*.5,age,fade,elite,steady)
			var spine := (.72-.42*strength) if kind!=99 else (.65-.44*strength)
			c.draw_line(a,b,Color(WHITE,fade),width*spine*(1-.68*age),true)
			var tip := a.lerp(b,extent)
			c.draw_line(tip.move_toward(a,78),tip,Color(WHITE,fade),width*(.86-.50*strength),true)
		for sign_: int in [-1,1]:
			var p := a+w*sign_*(width*0.5+5+8*extent)
			c.draw_line(p-dir*10,p+dir*12,Color(COPPER if elite else tint,fade),2.6,true)
	if kind==126 and age<0.44:
		# The four loaded jaws close, then kick back along the new bearing.
		var close := smoothstep(0,0.14,age)
		var intensity := 1-smoothstep(0.19,0.44,age)
		for i in 4:
			var n := w*(1 if i%2 else -1)
			var heel := a+n*(22-13*close)+dir*((i>>1)*17-15-10*extent)
			c.draw_line(heel,heel+dir*14,Color(EDGE,intensity),4,true)
			c.draw_line(heel+dir*14,heel+dir*18-n*5,Color(COPPER if elite else JADE,intensity),2,true)
	if kind==99:
		var threads := clampi(int(f.get("threads",1)),1,3)
		for j in threads:
			var root := a+dir*minf(length,9+j*7)
			c.draw_line(root-w*9,root+w*9,Color(COPPER if elite else WHITE,alpha),2,true)
		if length>26 and not steady:
			for side: int in [-1,1]:
				var path := PackedVector2Array()
				var steps := clampi(ceili(length/12),32,96)
				for j in steps+1:
					var u := float(j)/steps
					var offset := sin(PI*u)*sin(u*TAU*2-age*7)*minf(length*.18,5+strength*19+threads*2)
					path.append(a.lerp(b,u)+w*offset*side)
				c.draw_polyline(path,Color(tint,.68*alpha),1.65+.81*strength,true)
		if f.get("first",false): contact(c,b,dir,tint,kind,alpha,strength,steady)
		return
	if not steady:
		for side: int in [-1,1]:
			var n := w*side
			if kind==85:
				for j in 6+int(16*strength):
					var t := 10+j*29+age*(62+16*(j%4))
					if t+21>=length: break
					var q := a+dir*t+n*(width*0.5+1+(0.6+strength)*((j*7)%9)+age*9)
					c.draw_line(q,q+dir*(5+j%5*3)-n*(3+4*strength),Color(tint,alpha*0.84),1.3+strength,true)
			else:
				for j in 3:
					var t := 24+j*121+extent*(33+11*j)
					if t+48>=length: break
					var q := a+dir*t+n*(width*.5+2)
					var h := (6+9*strength)*(1.-.69*extent)
					var flange := q+dir*7+n*h
					var lip := flange+dir*(24+7*strength)
					c.draw_line(q,flange,Color(COPPER if elite else JADE,alpha),3.2,true)
					c.draw_line(flange,lip,Color(tint,.85*alpha),3.4,true)
					c.draw_line(lip,lip+dir*9-n*h,Color(WHITE,alpha),2.5,true)
	for at: Vector2 in f.get("contacts",[]):
		contact(c,at,dir,tint,kind,alpha,strength,steady)

static func contact(c: Node2D,p: Vector2,v: Vector2,tint: Color,kind: int,alpha: float,k: float,steady: bool) -> void:
	var t := 1-alpha
	var peak := 1-smoothstep(0.02,0.43,t)
	var w := v.orthogonal()
	var reach := (12+35*k)*(0.65+0.55*sin(t*PI))*(0.65 if kind==99 else 1.0)
	if peak>0:
		if kind==99:
			c.draw_arc(p+v*reach,reach, v.angle()+PI-0.96,v.angle()+PI+0.96,16,Color(WHITE,peak),2.4,true)
		else:
			for side: int in [-1,1]:
				var tip := p+w*side*reach+v*(9 if kind==126 else -6)
				c.draw_line(p,tip,Color(tint,peak),5,true)
				c.draw_line(p,tip,Color(WHITE,peak),2,true)
				if kind==126: c.draw_line(p-v*7,tip-v*11,Color(COPPER,peak),1.7,true)
	if steady: return
	for j in 6+int(14*k):
		var axis := v.rotated((1 if j%2 else -1)*(1.02+fmod(j*2.39,1.51)))
		var spark := p+axis*(4+(1-alpha*alpha)*(12+((j*17)%39)))-v*(t*t*12)
		var tone := COPPER if kind==126 and j%3==0 else (WHITE if j%3 else tint)
		c.draw_line(spark,spark+axis*alpha*(3+j%9),Color(tone,alpha),1.6,true)
