extends RefCounted

# Short engravings are drawn in world space, below every hostile projectile.
# Nothing here creates an attack, a pickup, a shield or an extra stack.
const Growth := preload("res://src/build/ModuleGrowth.gd")
const Flight := preload("res://src/flight/FlightModel.gd")
const HUD := preload("DiegeticHUD.gd")
const ICE := Color("93ece8")
const SILVER := Color("d6e6f4")
const STEEL := Color("596d89")
const AMBER := Color("f9c283")
const COPPER := Color("ff8b62")
const QUARTZ := Color("b6a7ef")
const INK := Color("071423")
const O := Vector2.ZERO
const U := Vector2.UP

static func cut(c: Node2D,a: Vector2,b: Vector2,ink: Color,width := 2.8) -> void:
	c.draw_line(a,b,Color(INK,ink.a*0.8),width+2.6,true)
	c.draw_line(a,b,ink,width,true)

static func gem(c: Node2D,p: Vector2,axis: Vector2,ink: Color,scale: float) -> void:
	var v := axis*scale
	var w := v.orthogonal()*0.58
	c.draw_colored_polygon(PackedVector2Array([p-v,p+w,p+v,p-w]),Color(INK,ink.a))
	c.draw_colored_polygon(PackedVector2Array([p-v,p+w,p+v]),ink)
	c.draw_polyline(PackedVector2Array([p+v,p-w,p-v]),Color(SILVER,ink.a),1.8,true)

static func ticks(c: Node2D,p: Vector2,r: float,start: float,spacing: float,n: int,lit: int,tone: Color) -> void:
	for i in n:
		var dir := Vector2.from_angle(start+spacing*i)
		cut(c,p+dir*r,p+dir*(r+6),tone if i<lit else STEEL)

static func progress(c: Node2D,g: Growth,fx: Variant,p: Vector2) -> void:
	var s: Flight = g.lab.ship
	var gun := s.gun
	var side := gun.orthogonal()
	var a := gun.angle()
	var counter := g.r.progress
	if g.enabled(1) and counter.get("1:",0)>0:
		ticks(c,p+gun*35,15,a-PI/2,TAU/12,12,int(counter["1:"])*2,COPPER)
	if g.enabled(15):
		for i in floori(counter.get("15:",0)/5.0):
			var tip := p-gun*(28+8*i)
			c.draw_colored_polygon(PackedVector2Array([tip+gun*4,tip-gun*3+side*4,tip-gun*3-side*4]),SILVER)
	if g.enabled(30) and counter.get("30:",0)>0:
		ticks(c,p,46,-2.18,0.3,5,int(counter["30:"]),ICE if g.lab.duel.shield>0 else STEEL)
	if g.enabled(46) and g.heated:
		var to := p+gun*45+side*18
		var end := to-gun*42
		c.draw_dashed_line(to,end,STEEL,2.5,5,true,true)
		end = to.lerp(end,g.hot_ticks/120.0)
		if g.hot_hit: cut(c,to,end,COPPER)
		else: c.draw_dashed_line(to,end,AMBER,3.2,4,true,true)
	if g.enabled(6):
		for value: float in [0.8,0.9]:
			var v := U.rotated(value*PI)
			cut(c,p+v*52,p+v*63,ICE if fx.low<0.8 else STEEL)
	if g.enabled(67) and counter.get("67:",0)>0:
		var dir := U.rotated(-0.9*counter["67:"]/8.0)
		cut(c,p+dir*50,p+dir*56,ICE,3.2)
	if g.enabled(79) and fx.depleted:
		c.draw_arc(p,52,-PI-0.16,-PI+0.16,10,STEEL,2.6,true)
	if g.enabled(57) and g.lab.duel.shield<g.r.p.shield*0.5:
		c.draw_polyline(PackedVector2Array([p+Vector2(-13,49),p+Vector2(0,45),p+Vector2(13,49)]),AMBER,2.3,true)
	if g.enabled(31) or g.r.has(101):
		for fraction: float in [0.45,0.75]:
			var v := Vector2.from_angle(PI+HUD.HALF*(2*fraction-1))
			cut(c,p+v*63,p+v*74,SILVER if fx.cooling else STEEL)
	if g.enabled(68) and fx.hot_peak:
		cut(c,p+Vector2.LEFT*62,p+Vector2.LEFT*73,COPPER)
	if g.enabled(78) and s.fuel>=g.r.p.fuel*0.5:
		c.draw_arc(p+Vector2(76,0),5,-PI/2,PI/2,9,AMBER,2.4,true)
	if g.enabled(39) and fx.first_block:
		gem(c,p-s.heading*45,s.heading,Color("bb7148"),8)
	if g.enabled(53) and fx.now-fx.after_impact<=180:
		var axis := s.vel.normalized()
		if not axis.is_zero_approx(): gem(c,p+axis*74,axis,AMBER,7)
	if g.enabled(60) and fx.now-fx.wrapped<=120:
		var alpha := minf(1.0,(120.0-fx.now+fx.wrapped)/27.0)
		for sign_: int in [-1,1]:
			var q := g.entrance+Vector2.RIGHT*13*sign_
			cut(c,q+U*19,q-U*19,Color(AMBER,alpha))
	if g.enabled(38) and counter.get("38:",0)==4 and not g.r.has(76):
		cut(c,p-Vector2(0,63),p-Vector2(4,75),QUARTZ)
	if g.sample_at>=0:
		var u := 1.0-(g.sample_at-g.now)/60.0
		var dot := g.sample_origin.lerp(p+Vector2(0,51),smoothstep(0,1,u))
		gem(c,dot,U,ICE,6+3*u)
	if g.target:
		var loc := g.target.at(g.lab.fraction)
		var radius := g.target.radius+17-9*g.lock_ticks/120.0
		var span := (g.lock_end-g.now)/90.0
		var angle := loc.angle_to_point(p)+PI
		c.draw_arc(loc,radius,angle-0.88,angle+0.88,24,INK,6,true)
		c.draw_arc(loc,radius,angle-0.88,angle-0.88+1.76*span,24,ICE,3.2,true)
		gem(c,loc+Vector2.from_angle(angle)*radius,Vector2.from_angle(angle),SILVER,6)
	if fx.pulse_age and (g.enabled(33) or g.enabled(64)):
		var total := float(g.lab.duel.pulse+fx.pulse_age)
		for t: int in [180,240,360,540]:
			if (not g.enabled(33 if t==240 else 64)) or t>total: continue
			var v := U.rotated(1.66*(t/total-0.5))
			cut(c,p+v*73,p+v*(82 if t==240 else 78),QUARTZ if fx.pulse_age<t else SILVER)

static func receipt(c: Node2D,g: Growth,item: Dictionary,p: Vector2) -> void:
	var k: int = item.id
	var t := (g.now-int(item.tick)+1)/25.0
	var alpha := 1.0-smoothstep(0.36,1.0,t)
	var rise := smoothstep(0,0.56,t)
	var at: Vector2 = item.pos
	var axis: Vector2 = item.axis
	var s: Flight = g.lab.ship
	if not at.is_finite(): at = p
	if axis.is_zero_approx(): axis = s.gun
	var v := axis.normalized()
	var w := v.orthogonal()
	var icy := Color(ICE,alpha)
	var hot := Color(COPPER,alpha)
	var gold := Color(AMBER,alpha)
	var pale := Color(SILVER,alpha)
	var etch := Color(QUARTZ,alpha)
	match k:
		1,15,38,46:
			var tip := p+s.gun*(38+20*t)
			var heading := s.gun.angle()+rise
			c.draw_arc(tip,16,heading,heading+PI*1.56,18,hot if k in [1,46] else pale,2.8,true)
			gem(c,tip+Vector2.from_angle(heading)*16,s.gun,pale,5)
		2,6,18,29,30,45,67,79:
			var angle := 1.17 if k in [6,30,45,79] else 2.12
			var radius := 49.0+4.0*rise
			var col := gold if k==18 else icy
			c.draw_arc(at,radius,angle-0.36,angle+0.36,16,col,3.2,true)
			var normal := Vector2.from_angle(angle)
			gem(c,at+normal*(radius+(15*t if k==18 else 0)),normal.rotated(t*2.1),pale,7)
		5,44,54,57,60,69,78,80:
			var point := at-s.heading*(44+21*t)
			var angle := (-s.heading).angle()
			if k in [5,78,44]:
				c.draw_arc(point,14,angle-1.31,angle+1.31,16,pale,3.2,true)
				c.draw_arc(point+s.heading*6,18,angle-0.89,angle+0.89,15,gold,2.5,true)
			else:
				gem(c,point,s.heading,hot if k==80 else gold,14)
				cut(c,point+s.heading.orthogonal()*6,point-s.heading*22,pale)
		10,17,34,39,66:
			for i in 3:
				var q := at+w*(i-1)*10*(1.4-rise*0.4)
				cut(c,q-v*6,q+v*(12-absf(i-1)*6),icy if k==66 else gold)
		11,53,84,113:
			var q := at-v*(31-18*rise)
			for side: int in [-1,1]:
				cut(c,q,q+w*side*14-v*12,hot if k==113 else pale)
				cut(c,q+v*9,q+v*2+w*side*10,gold)
		19,31,68:
			var normal := Vector2.from_angle(PI+HUD.HALF*(1.0 if k==19 else (-0.1 if k==31 else 0.0)))
			gem(c,p+normal*(69+6*t),normal,hot if k==19 else icy,10)
		24,43,48,65,77:
			var count := 2 if k==77 else (roundi(axis.length()) if k==43 else 1)
			for j in count:
				var q := at+w*(j-0.5*(count-1))*(29-17*rise)-v*(28-12*rise)
				gem(c,q,v,pale if k==24 else etch,13)
				cut(c,q-w*8-v*3,q+w*8-v*3,pale,1.9)
		32,47:
			var width := 0.25+rise*0.18
			for j in 2:
				var angle := axis.angle()+j*PI
				c.draw_arc(p,64+t*15,angle-width,angle+width,16,gold,3,true)
		33,64:
			gem(c,p+U*(72+11*t),Vector2.RIGHT,etch,13)
		49:
			c.draw_arc(at,23-7*rise,-2.32,0.74,24,icy,2.7,true)
		117:
			var collected := int(g.r.uses.get(117,0))
			for j in collected: gem(c,p+Vector2((j-1.5)*11,77),U,[gold,icy,etch,pale][j],5)

static func draw(c: Node2D,fx: Variant) -> void:
	var g: Growth = fx.growth
	if g.r.endless or g.lab.sector.intro: return
	var p: Vector2 = g.lab.hull.position
	progress(c,g,fx,p)
	for item in g.seals: receipt(c,g,item,p)
