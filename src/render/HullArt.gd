extends RefCounted

const Hull := preload("res://src/build/HullControl.gd")
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const STEEL := Color("7894ac")
const PALE := Color("dee9ef")
const DARK := Color("102437")
const GOLD := Color("e4bd7b")
const ICE := Color("84cde4")
const MINT := Color("99d5b7")

static func marker(c: Node2D,at: Vector2,v: Vector2,ink: Color) -> void:
	var w := v.orthogonal()
	for side: int in [-1,1]:
		Face.plate(c,at+w*side*12-v*6,at+v*9,5.3,ink)

static func draw(c: Node2D,h: Hull) -> void:
	var s := h.ship
	var p := s.pos
	var now := h.now
	var n := s.heading
	if now<h.wedge_end or now<h.tangent_end:
		var wedge := now<h.wedge_end
		var v := h.wedge_dir if wedge else s.vel.normalized()
		for side: int in [-1,1]:
			var root := p+v*41+v.orthogonal()*side*59
			var tip := p+v*(86 if wedge else 81)+v.orthogonal()*side*(3 if wedge else 34)
			Face.plate(c,root,tip,8 if wedge else 4,PALE,wedge)
	if now<h.escape or now<h.token or now<h.gear_end:
		var count := 1 if now>=h.gear_end else 3
		var hue := MINT if now<h.escape else GOLD
		for i in count:
			var v := -n.rotated((i-(count-1)*0.5)*0.21)
			Face.plate(c,p+v*65,p+v*92,7,hue)
	if h.patch: marker(c,p-n*61,n,MINT)
	if now<h.plate_at+17:
		var f := (now-h.plate_at)/17.0
		for i in 3:
			var v := h.plate_dir.rotated(0.42*(i-1))
			Face.plate(c,p+v*52,p+v*(56+57*f),11,Color(MINT,1-f))
	if now<=h.fx.flight.rebound_until and h.fx.flight.rebound_until>h.extra_from:
		var style: Variant = h.lab.duel.style
		var mid: float = style.normal.angle()+PI
		for side: int in [-1,1]:
			for i in 5:
				var v := Vector2.from_angle(mid+side*(0.47+0.094*i))
				var ink := GOLD if now>h.extra_from else STEEL
				Mark.cut(c,p+v*85,p+v*(97 if i%2==0 else 93),ink,3.1)
	if now<h.anchor_until:
		var v := h.tether.direction_to(p)
		if v.is_zero_approx(): v = n
		c.draw_line(h.tether,p,Color(DARK,0.84),7.4,true)
		c.draw_line(h.tether,p,GOLD,2.6,true)
		c.draw_arc(h.tether,18,v.angle(),v.angle()+TAU,6,PALE,3.6,true)
		Mark.gem(c,h.tether,v,GOLD,14)
		if h.armed:
			for side: int in [-1,1]:
				var root := h.tether+v.orthogonal()*side*26
				Face.plate(c,root-v*19,root+v*20,6,GOLD)
				c.draw_line(root+v*19,root+v*9-v.orthogonal()*side*10,PALE,3,true)
	var ratio: float = h.lab.duel.shield/h.p.shield
	if h.fx.below_half and h.fx.ready(94):
		var t := clampf((ratio-0.50)/0.30,0,1)
		for side: int in [-1,1]:
			var root := p+Vector2.DOWN.rotated(side*0.33)*77
			var to := p+Vector2.DOWN.rotated(side*0.33*(1-t))*77
			Mark.cut(c,root,to,ICE,4.5)
		c.draw_arc(p+Vector2.DOWN*78,7,0,TAU,4,ICE,2.6,true)
	if h.fx.outer>0:
		var fill := clampf(h.fx.outer/maxf(1,h.scales_max),0,1)
		var life := clampf((h.fx.until-now)/float(maxi(1,h.scales_life)),0,1)
		for i in 6:
			if fill*6<=i: continue
			var a := PI/2+i*TAU/6
			var open := clampf((now-h.scales_at-i+4)/8.0,0,1)
			if open<=0: continue
			var b := Vector2.from_angle(a)
			var tip := p+b*(79+(1-open)*16)
			for side: int in [-1,1]:
				var foot := p+b.rotated(side*0.29)*69
				Face.plate(c,foot,tip,4.9,Color(ICE,0.8*open))
			if life*6>i: Mark.gem(c,tip,b,PALE,5.4)
	for drop: Dictionary in h.fx.flight.bubbles:
		var at: Vector2 = drop.pos
		var fuel: bool = drop.id==105
		var usable: bool = (s.fuel<h.p.fuel or s.fuel_debt>0) if fuel else h.lab.duel.shield<h.p.shield
		var life := clampf((drop.expires-now)/(240.0 if fuel else 300.0),0.0,1.0)
		var ink := (MINT if fuel else ICE) if usable else STEEL
		var v := at.direction_to(p)
		if v.is_zero_approx(): v = Vector2.UP
		var sides := 4 if fuel else 6
		var angle := v.angle()+PI/sides
		var gap := TAU/sides if usable else 0.0
		c.draw_circle(at,32,Color(DARK,0.9))
		c.draw_arc(at,32,angle,angle+TAU-gap,sides-int(usable),ink,4.2,true)
		c.draw_arc(at,41,-PI/2,-PI/2+TAU*maxf(0.001,life),40,Color(ink,0.8),2.8,true)
		if usable: marker(c,at+v*30,v,ink)
		if fuel:
			Face.plate(c,at-Vector2.DOWN*15,at+Vector2.DOWN*19,9,ink)
			c.draw_line(at+Vector2(-7,-12),at+Vector2(7,-12),PALE,3,true)
		else:
			for axis: Vector2 in [Vector2.RIGHT,Vector2.UP]: Mark.cut(c,at-axis*12,at+axis*12,PALE,4.8)

static func ray(c: Node2D,h: Hull,f: Dictionary,alpha: float) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	if v.is_zero_approx(): v = h.ship.heading
	var w := v.orthogonal()
	var front := a.lerp(b,1-alpha)
	var ink := Color(f.color,alpha)
	match int(f.kind):
		20,114:
			for side: int in [-1,1]:
				var root := front+w*side*23
				Face.plate(c,root,front+v*41,5,ink)
				if f.kind==114 and f.damage>0:
					Mark.cut(c,root-v*23,root,Color(ICE,alpha),3.4)
		25:
			if a==b:
				for i in 5:
					var angle := i*TAU/5
					c.draw_arc(a,f.radius*(1-0.68*alpha*alpha),angle,angle+1,17,ink,4.1,true)
			else: marker(c,front,v,ink)
		63:
			var a0 := v.angle()
			c.draw_arc(a,76*(1-alpha*0.6),a0-2.2,a0+2.2,38,ink,4,true)
			for i in 3:
				var axis := v.rotated(0.4*(i-1))
				var tip := a+axis*(83+19*i)*(1-alpha)
				Face.plate(c,tip-axis*44,tip,5,ink)
			if f.radius>0: Mark.gem(c,a.lerp(h.ship.pos,1-alpha),v,Color(MINT,alpha),11)
		91:
			for side: int in [-1,1]:
				var tip := front+v*68
				var edge := front+w*side*67+v*12
				Face.plate(c,edge,tip,13,ink,true)
			c.draw_arc(front,68,v.angle()-1.3,v.angle()+1.3,24,Color(PALE,alpha),3,true)
		94:
			for i in 6:
				var axis := Vector2.from_angle(i*TAU/6)
				var tip := a+axis*(82+(1-alpha)*36)
				Face.plate(c,tip,tip+axis.orthogonal()*21,5.8,ink)
		100: reflection(c,h,f,v,alpha)
		105,110,112,119:
			if f.kind==119 and f.radius>0:
				for side: int in [-1,1]:
					var tip := a+Vector2(side*42*(1-alpha),86)
					Face.plate(c,tip,tip+Vector2(side*20,-9),6,ink)
			elif f.kind==105:
				Mark.cut(c,front-v*33,front,ink,4.2)
			else: marker(c,front,v,ink)
		108:
			for side: int in [-1,1]:
				var base := front+w*side*23
				Face.plate(c,base-v*27,base+v*9,6,ink)
				c.draw_line(base+v*9,front,ink,3,true)


# The sweep resolves once across the whole segment. The returning dart
# follows that flash as a tracer, never a second damaging projectile.
static func reflection(c: Node2D,h: Hull,f: Dictionary,v: Vector2,alpha: float) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var w := v.orthogonal()
	var t := 1.0-alpha
	var ivory := Color("fff4d8")
	var sun := Color("ffca74")
	if f.has("receipt"):
		# The hull's dark backing occludes a small catch inside the shield.
		# Close the hexagon *outside* its rim and leave the firing axis open.
		var pos: Vector2 = h.ship.pos
		var ship := pos if pos.distance_squared_to(b)<210*210 else b
		var close := smoothstep(0,0.69,t)
		var strength := 1.0-smoothstep(0.38,1.0,t)
		var r := 91.0-24.0*close
		var face := Color("97eff2",strength)
		for i in 6:
			var axis := Vector2.from_angle(PI/6+TAU*i/6.0)
			var corner := ship+axis*r
			var slope := axis.rotated(PI/3)-axis
			Mark.cut(c,corner+slope*r*0.05,corner+slope*r*(0.47+0.46*close),face,3.7)
			Mark.gem(c,corner,axis,Color(ivory,strength),8.5-3.5*close)
			Mark.cut(c,corner+axis*6,corner+axis*(17-8*close),Color(PALE,strength),2.6)
		if a.distance_squared_to(ship)>55*55:
			Mark.gem(c,a,a.direction_to(ship),Color(PALE,strength),10)
		return
	var span := a.distance_to(b)
	if span<0.01:
		v = -v
		w = -w
	if f.damage>0:
		var foot := Geometry2D.get_closest_point_to_segment(h.ship.pos,a,b)
		var close := foot.distance_squared_to(h.ship.pos)<=Hull.CATCH_RADIUS*Hull.CATCH_RADIUS
		var guide := Color(MINT if close else STEEL,0.93)
		Mark.cut(c,a,b,Color(GOLD,0.50+t*0.25),2.6)
		# The mirror closes toward the muzzle. The sparse silver barbs
		# always point back, even when the ship has flown through a seam.
		var count := clampi(floori(span/128),0,11)
		for i in count:
			var point := a.lerp(b,(i+0.58+0.42*t)/(count+0.68))
			for sign_: int in [-1,1]:
				Mark.cut(c,point-v*10+w*sign_*10,point+v*7,Color(ivory,0.89),3.1)
		for side: int in [-1,1]:
			var lip := a-v*(7+28*t)+w*side*(40-15*t)
			Face.plate(c,lip,a+v*(18+11*t),9,sun,true)
			var edge := foot+w*side*Hull.CATCH_RADIUS
			Mark.cut(c,edge-v*12,edge+v*12,guide,3.1)
			Mark.cut(c,edge,edge-w*side*8,guide,3.1)
		for i in 4:
			var axis := v.rotated(PI*0.5*i)
			var tip := b+axis*(27-15*t)
			Mark.cut(c,tip,tip+(axis.orthogonal()-axis)*7,ivory)
		Mark.gem(c,a,v,ivory,14)
		return
	var fade := smoothstep(0,0.28,alpha)
	var bright := alpha*alpha
	var breadth := Hull.ARROW_RADIUS
	if not h.lab.steady: c.draw_line(a,b,Color(sun,0.20*bright),breadth*2,true)
	Mark.cut(c,a,b,Color(sun,0.82*alpha),4.0+5.0*bright)
	c.draw_line(a,b,Color(ivory,alpha),2.0+2.4*bright,true)
	for p: Vector2 in f.contacts:
		for side: int in [-1,1]:
			var axis := (w*side-v*0.22).normalized()
			Face.plate(c,p+axis*8,p+axis*(48+26*t),6.5,Color(ivory,alpha))
	var head := a.lerp(b,minf(1.0,t*1.12))
	var shaft := minf(121,span*0.43)
	var size := clampf(span/230.0,0.84,1.12)
	var tail := head-v*shaft
	var tip := head+v*22*size
	if not h.lab.steady: c.draw_circle(head,29*size,Color(sun,0.10*fade))
	if span<160:
		# A point-blank hit has little or no visible shaft. Fold the two
		# mirror plates into the dart without extending the damaging line.
		for side: int in [-1,1]:
			var lip := a+w*side*(58-30*t)-v*(35-12*t)
			var joint := lip-w*side*34+v*19
			Face.plate(c,lip,joint,8.5,Color(sun,fade),true)
			Mark.cut(c,joint,joint-w*side*11+v*13,Color(ivory,fade),3.2)
	for side: int in [-1,1]:
		var wing := head+(w*side*breadth*1.4-v*24)*size
		var inner := head+(w*side*breadth*0.43-v*13)*size
		c.draw_colored_polygon(PackedVector2Array([tip,wing,inner]),Color(DARK,fade))
		var ridge := wing.lerp(inner,0.46)
		c.draw_polygon(PackedVector2Array([tip,wing,ridge]),PackedColorArray([Color(ivory,fade),Color(GOLD,fade),Color(sun,fade)]))
		c.draw_polygon(PackedVector2Array([wing,ridge,tail]),PackedColorArray([Color(sun,0.35*fade),Color(ivory,0.75*fade),Color(GOLD,0)]))
		c.draw_polygon(PackedVector2Array([tip,inner,tail]),PackedColorArray([Color(ivory,fade),Color(sun,fade),Color(GOLD,0)]))
		Mark.cut(c,wing,tip,Color(sun,fade),5.4*size)
		c.draw_line(wing,tip,Color(ivory,fade),2.2*size,true)
		c.draw_line(wing,inner,Color(sun,fade),2.3*size,true)
	Face.plate(c,head-v*47*size,tip,6.5*size,Color(ivory,fade),true)
