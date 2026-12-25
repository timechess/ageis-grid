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
