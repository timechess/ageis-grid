extends RefCounted

const Heat := preload("res://src/build/HeatDrive.gd")
const P := Heat.P
const S := preload("ModuleState.gd")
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
	var m: PackedByteArray = h.fx.panel
	if m[S.SPARKS]:
		var fire := 1.0-smoothstep(0,8,m[S.SPARK_AGE])
		for lane in m[S.SPARKS]:
			var port := w*(-1 if lane%2==0 else 1)
			var root := p+port*(18+(lane>>1)*9)
			var tip := root+v*(24-fire*5)
			var foot := root+v*(12-(lane>>1)*2)
			c.draw_line(foot,tip,DARK,7.9,true)
			c.draw_line(foot,tip,COPPER,4.2,true)
			c.draw_line(foot+port*2,tip+port*2,EDGE,1.8,true)
			c.draw_line(tip-port*3,tip+port*3,GOLD,3.8,true)
			if fire>0:
				c.draw_polygon(PackedVector2Array([tip-port*3,tip+port*3,tip+v*(9+fire*20)]),
						PackedColorArray([Color(WHITE,fire),Color(GOLD,fire),Color(COPPER,0)]))
	if now<h.arc:
		var full := 144 if m[S.CROWN]==2 else 72
		var life := clampf((h.arc-now)/float(full),0,1)
		var rise := 1.0-smoothstep(0,11,full-(h.arc-now))
		var shine := smoothstep(0,8,h.arc-now)
		var angle := -PI*.5
		for i in 8:
			var charge := clampf(8*life-i,0,1)
			if charge<=0: continue
			var a := angle+TAU*(i+.5)/8
			var d := Vector2.from_angle(a)
			var r := 73+rise*(14+6*cos(i*3))
			var rim := p+d*(r+7+7*charge)
			for side: int in [-1,1]:
				var root := p+d.rotated(side*.32)*r
				Face.plate(c,root,rim,4.6,Color(EDGE,shine),m[S.CROWN]==2)
			c.draw_arc(p,r-1,a-.33,a-.33+.66*charge,12,Color(GOLD,shine),3.9,true)
			Mark.gem(c,rim,d,Color(WHITE,shine),5)
	if m[S.LOCK_LEFT]:
		var ratio := clampf(float(m[S.LOCK_LEFT])/maxi(m[S.LOCK_DURATION],1),0,1)
		var count := 3 if m[S.LOCK_GRADE]==2 else 5
		for i in count:
			var remaining := clampf(ratio*count-i,0,1)
			if remaining<=0: continue
			var axis := Vector2.LEFT.rotated(((i+.5)/count-.5)*1.48)
			var root := p+axis*(66+pow(1-remaining,2)*18)
			Face.plate(c,root+axis*(11+10*remaining),root-axis*3,5.4,Color(ICE,remaining))
			Mark.cut(c,root-axis.orthogonal()*4,root+axis.orthogonal()*4,Color(WHITE,remaining),2.5)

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
			for j in 2:
				var d := v.rotated(side*(0.25+0.46*j))
				preload("HeavyArt.gd").blade(c,p+d*64-d.orthogonal()*12,d.orthogonal(),24,8,ICE)
		var ratio := (h.thunder_end-now)/180.0
		c.draw_arc(p,74,v.angle()-0.7,v.angle()-0.7+1.4*ratio,26,ICE,2.8,true)
	if h.r.has(101) and h.fx.cooling:
		var t := clampf((ship.heat/h.p.heat-0.45)/0.30,0,1)
		for side: int in [-1,1]:
			var axis := Vector2.LEFT.rotated(-0.06+side*(0.39*t+0.08))
			Mark.cut(c,p+axis*68,p+axis*82,ICE,3.6)
	if now>=h.fx.guns.pierce_end and (now<h.anneal_end or now<h.beam_end):
		var pulse_ := 0.5+0.5*cos(now*0.18)
		for side: int in [-1,1]:
			var at := p+w*side*(16+3*pulse_)
			c.draw_line(at-v*25,at+v*30,Color(ICE,0.18+0.16*pulse_),12,true)
			c.draw_line(at-v*19,at+v*26,Color(ICE,0.78),3,true)
		var armed := now<h.anneal_end
		var remaining := (h.anneal_end-now)/240.0 if armed else (h.beam_end-now)/180.0
		for side: int in [-1,1]:
			for j in 3:
				preload("ImpactArt.gd").slide(c,p+v*(38-j*11)+w*side*(15+j*7),v,16-j*2,4,ICE,h.r.quality(101)==2,0.88)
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
			preload("HeavyArt.gd").counter(c,p,v,hits)
