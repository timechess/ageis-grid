extends RefCounted

const Heat := preload("res://src/build/HeatDrive.gd")
const P := Heat.P
const Face := preload("FireControlArt.gd")
const Mark := preload("GrowthArt.gd")
const COPPER := Color("db9766")
const GOLD := Color("f6c47e")
const WHITE := Color("fff5d9")
const ICE := Color("9bdef6")
const DARK := Color("131f32")
const EDGE := Color("a8bfce")

static func draw(c: Node2D,h: Heat) -> void:
	var ship := h.ship
	var p := ship.pos
	var v := ship.gun
	var w := v.orthogonal()
	var now := h.now
	if h.r.has(72) and ship.overloaded():
		var fire := smoothstep(0,11,11-now+h.last_sparks)
		for i in h.p.sparks(true):
			var side := -1 if i%2==0 else 1
			var root := p+w*side*(19+(i>>1)*11)
			var to := root+v*(35+fire*8)
			Face.plate(c,root+v*8,to,5.1,COPPER.lerp(GOLD,fire))
			if fire>0: Mark.cut(c,to,to+v*18*fire,Color(WHITE,fire),2.8)
	if now<h.arc:
		var life := clampf((h.arc-now)/(60*h.tier(86,1.2,2.4)),0,1)
		c.draw_arc(p,73,-PI/2,TAU*life-PI/2,54,GOLD,3.0,true)
		for i in 8:
			var a := TAU*i/8+now*0.012
			c.draw_arc(p,83,a+0.06,a+0.67,10,Color(EDGE,0.66),4,true)
			Mark.gem(c,p+Vector2.from_angle(a)*83,Vector2.from_angle(a),WHITE,5)
	if ship.locked and h.r.has(92) and ship.quiet<24:
		var f := ship.quiet/24.0
		for i in 4:
			var axis := v.rotated((i-1.5)*(0.38+f*1.5))
			var edge := p+axis*(38+f*(20 if h.red else 52))
			Face.plate(c,edge,edge+axis*(24-12*f),7,Color(ICE,1-f))

	if h.warm and h.r.has(96):
		var rack := p+v*36
		var progress := 1-h.rail_wait/39.0
		for i in 6:
			var at := rack+v*6.8*i
			Mark.cut(c,at-w*4,at+w*4,GOLD if progress*6>=i else COPPER,2.5)
	if now<h.thunder_end:
		var pinch := clampf((h.thunder_at-now)/24.0,0,1)
		for side: int in [-1,1]:
			var root := p+v*25+w*side*(21-12*pinch)
			var to := p+v*56+w*side*(12-11*pinch)
			Face.plate(c,root,to,7,ICE,now>=h.thunder_at)
		var ratio := (h.thunder_end-now)/180.0
		c.draw_arc(p,74,v.angle()-0.7,v.angle()-0.7+1.4*ratio,26,ICE,2.8,true)
	if h.r.has(101) and h.fx.cooling:
		var t := clampf((ship.heat/h.p.heat-0.45)/0.30,0,1)
		for side: int in [-1,1]:
			var axis := Vector2.LEFT.rotated(-0.06+side*(0.39*t+0.08))
			Mark.cut(c,p+axis*68,p+axis*82,ICE,3.6)
	if now<h.anneal_end or now<h.beam_end or now<h.fx.guns.pierce_end:
		var pulse_ := 0.5+0.5*cos(now*0.18)
		for side: int in [-1,1]:
			var at := p+w*side*(16+3*pulse_)
			c.draw_line(at-v*25,at+v*30,Color(ICE,0.18+0.16*pulse_),12,true)
			c.draw_line(at-v*19,at+v*26,Color(ICE,0.78),3,true)
		var armed := now<h.anneal_end
		var remaining := (h.anneal_end-now)/240.0 if armed else (h.beam_end-now)/180.0
		if now<h.fx.guns.pierce_end: remaining = (h.fx.guns.pierce_end-now)/300.0
		for side: int in [-1,1]:
			var root := p+v*34+w*side*13
			Face.plate(c,root,root+v*34-w*side*7,4,ICE)
			c.draw_line(root,root+v*33*remaining,WHITE,3.0,true)
	var hits := int(h.r.progress.get("107:",0))
	if hits>0 or now-h.piston<10:
		var pulse := 1-smoothstep(0,10,now-h.piston)
		var handle := p+v*(30-pulse*15)
		Mark.cut(c,handle-v*16,handle+v*14,COPPER,6.4)
		for side: int in [-1,1]:
			Face.plate(c,handle+w*23*side,handle+v*9,9,GOLD,hits==9)
		if hits:
			var a := v.angle()-0.72
			c.draw_arc(p,85,a,a+1.44*hits/10.0,24,COPPER,2.6,true)

# The live beam tracks the current barrel continuously. Contact cuts below
# belong to the exact 15-tick sample. Neither needs a synthetic sweep.
static func sweep(c: Node2D,h: Heat) -> void:
	if not h.beam_live: return
	var origin: Vector2 = h.lab.hull.position+h.ship.gun*h.lab.MUZZLE_OFFSET
	var end: Vector2 = h.fx.edge(origin,h.ship.gun)
	var strike := clampf((h.beam_at-h.now)/15.0,0.0,1.0)
	if h.lab.steady:
		Mark.cut(c,origin,end,ICE,3.6)
		return
	var v := h.ship.gun
	var w := v.orthogonal()
	var length := origin.distance_to(end)
	var pulse := strike*strike
	c.draw_line(origin,end,Color(DARK,0.70),10,true)
	c.draw_line(origin,end,Color(ICE,0.11+0.14*pulse),18+4*pulse,true)
	c.draw_line(origin,end,Color(ICE,0.56),6.6,true)
	c.draw_line(origin,end,Color("effbff",0.87+0.13*pulse),3.0+pulse,true)
	# A pair of narrow, travelling vanes leaves the aiming line visible.
	# Suppress the travel when the barrel points out of the viewport.
	if length<154: return
	var lead := 39.0+(length-82.0)*(1.0-strike)
	for s: int in [-1,1]:
		var n: Vector2 = w*s
		var heel: Vector2 = origin+v*maxf(12,lead-91)+n*4
		var cap: Vector2 = origin+v*lead+n*8
		var tip: Vector2 = origin+v*(lead+39)+n*2
		c.draw_polygon(PackedVector2Array([heel,cap,tip]),PackedColorArray([Color(ICE,0.0),Color(ICE,0.78),WHITE]))
		c.draw_line(cap,tip,Color(ICE,0.80),2.0,true)

static func ray(c: Node2D,h: Heat,f: Dictionary,alpha: float) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var w := v.orthogonal()
	match int(f.kind):
		86: Face.plate(c,a,a.lerp(b,1-alpha),5,Color(GOLD,alpha))
		96:
			var t := smoothstep(0.0,0.2,alpha)
			var bright := smoothstep(0.73,1,alpha)
			c.draw_line(a,b,Color(COPPER,t*0.34),12,true)
			c.draw_line(a,b,Color(WHITE,t*(0.73+0.27*bright)),2.7+1.6*bright,true)
			var count := mini(90,floori(a.distance_to(b)/23))
			for i in count:
				var at := a.lerp(b,(i+0.5)/count)
				var cut := false
				for p: Vector2 in f.cuts:
					if p.distance_squared_to(at)<17*17:
						cut = true
						break
				if cut: continue
				for side: int in [-1,1]:
					var base := at+w*side*6
					c.draw_line(base-v*7,base+v*5,Color(COPPER,t*0.85),2.4,true)
		98:
			# A forked discharge follows the confirmed shot. Geometry is
			# derived from its lifetime so drawing never consumes combat RNG.
			if v.is_zero_approx(): return
			var length := a.distance_to(b)
			var steps := clampi(ceili(length/36),4,32)
			var phase := floorf(alpha*4)+a.x*0.01
			var path := PackedVector2Array([a])
			for i in range(1,steps):
				var k := float(i)/steps
				var side := sin(phase+i*15.75)
				var point := a.lerp(b,k)+w*side*minf(length*0.09,17)*sin(PI*k)
				path.append(point)
				if i%4==2:
					var fork := point+w*side*32+v*17
					c.draw_polyline(PackedVector2Array([point,point+w*side*20+v*5,fork,fork+w*side*14+v*16]),Color(ICE,alpha*0.82),1.8,true)
			path.append(b)
			c.draw_polyline(path,Color(ICE,alpha*0.22),11,true)
			c.draw_polyline(path,Color(ICE,alpha*0.9),4.3,true)
			c.draw_polyline(path,Color(WHITE,alpha),1.8,true)
			Mark.gem(c,b,v,Color(WHITE,alpha),14)
		101:
			if not h.beam_live: return
			for obj: Vector2 in f.contacts:
				var width := 19.0+17.0*(1.0-alpha)
				Mark.cut(c,obj-w*width,obj+w*width,Color(ICE,alpha),3.8)
				if h.lab.steady or alpha<0.10: continue
				Mark.gem(c,obj,w,Color(WHITE,alpha),14.0*alpha)
				for side: int in [-1,1]:
					var n: Vector2 = w*side
					var spark := obj+n*(width-4)-v*(1-alpha)*24
					c.draw_line(spark,spark+n*alpha*15-v*alpha*12,Color(GOLD,alpha),2.5,true)
		107:
			for j in 4:
				var axis := Vector2.from_angle(j*PI/2+PI/4)
				var tip := a+axis*35
				var tone := Color(GOLD,alpha)
				c.draw_line(tip,a+axis.rotated(PI/2)*35,tone,4.2*alpha,true)
				var t := 1-0.85*alpha*alpha*alpha
				var angle := axis.angle()
				var r: float = f.radius*t
				c.draw_arc(a,r,angle-0.45,angle+0.45,17,Color(COPPER,alpha*0.79),4.8*alpha,true)
				Face.plate(c,a+axis.rotated(-0.32)*r,a+axis.rotated(0.12)*r,10,tone)
