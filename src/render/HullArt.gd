extends RefCounted

const Hull := preload("res://src/build/HullControl.gd")
const S := preload("ModuleState.gd")
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const STEEL := Color("7894ac")
const PALE := Color("dee9ef")
const DARK := Color("102437")
const GOLD := Color("e4bd7b")
const ICE := Color("84cde4")
const MINT := Color("99d5b7")
const VALVE := Vector2(72,-44)

static func marker(c: Node2D,at: Vector2,v: Vector2,ink: Color) -> void:
	var w := v.orthogonal()
	for side: int in [-1,1]:
		Face.plate(c,at+w*side*12-v*6,at+v*9,5.3,ink)

static func draw(c: Node2D,h: Hull) -> void:
	var s := h.ship
	var p := s.pos
	var now := h.now
	var n := s.heading
	var m: PackedByteArray = h.fx.panel
	if now<h.wedge_end and h.blocks>0 and h.lab.duel.shield>0:
		var fade := smoothstep(0,5,h.wedge_end-now)
		var open := 1.0-smoothstep(13,18,h.wedge_end-now)
		for i in 4:
			var d := s.heading.rotated(i*PI*.5)
			var a := d.angle()
			var r := 54.0+open*9
			c.draw_arc(p,r,a-.66,a+.66,15,Color(DARK,.86*fade),8,true)
			c.draw_arc(p,r,a-.66,a+.66,15,Color(PALE,.9*fade),3.0,true)
			if h.blocks==2: c.draw_arc(p,r+7,a-.49,a+.49,15,Color(GOLD,fade),2.8,true)
			var edge := p+d*r
			Face.plate(c,edge-d.orthogonal()*14,edge+d.orthogonal()*14,5.3,Color(GOLD,fade))
	if m[S.FLOAT_VALVE]:
		var base := p+VALVE
		var level := m[S.FLOAT_VALVE]-1
		c.draw_line(base+Vector2.DOWN*4,base+Vector2.UP*41,DARK,12,true)
		for j in 6:
			var tip := base+Vector2.UP*(j*6.5)
			c.draw_line(tip-Vector2(4,0),tip+Vector2(4,0),ICE if j<level else STEEL,3.0,true)
		var at := base+Vector2.UP*(level*6.5)
		Face.plate(c,at-Vector2(9,0),at+Vector2(9,0),4.9,PALE)

	if now<h.anchor_until:
		preload("HeavyArt.gd").chain(c,h.tether,p,h.r.quality(108)==2,smoothstep(0,15,h.anchor_until-now))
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
		var usable: bool = h.lab.duel.shield<h.p.shield
		var life := clampf((drop.expires-now)/300.0,0.0,1.0)
		var ink := ICE if usable else STEEL
		var v := at.direction_to(p)
		if v.is_zero_approx(): v = Vector2.UP
		const SIDES := 6
		var angle := v.angle()+PI/SIDES
		var gap := TAU/SIDES if usable else 0.0
		c.draw_circle(at,32,Color(DARK,0.9))
		c.draw_arc(at,32,angle,angle+TAU-gap,SIDES-int(usable),ink,4.2,true)
		c.draw_arc(at,41,-PI/2,-PI/2+TAU*maxf(0.001,life),40,Color(ink,0.8),2.8,true)
		if usable:
			marker(c,at+v*30,v,ink)
			var glance := .18+.70*maxf(1-smoothstep(78,210,p.distance_to(at)),smoothstep(.92,1,life))
			for j in 3:
				var arc := v.angle()+j*TAU/3
				c.draw_arc(at,92,arc-.31,arc+.31,11,Color(ICE,glance),2.2,true)
		if m[S.BUOY]==2: c.draw_arc(at,26,angle,angle+TAU-gap,SIDES-int(usable),Color(ICE,.68),2.4,true)
		for axis: Vector2 in [Vector2.RIGHT,Vector2.UP]: Mark.cut(c,at-axis*12,at+axis*12,PALE,4.8)

static func ray(c: Node2D,h: Hull,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	if v.is_zero_approx(): v = h.ship.heading
	var w := v.orthogonal()
	var front := a.lerp(b,1-alpha)
	var ink := Color(f.color,alpha)
	var t := 1-alpha
	var slide := 1-pow(alpha,3.)
	var lit := Color(PALE,smoothstep(0,.47,alpha))
	var pos := h.ship.pos
	var elite: bool = f.get("petals",0)==2
	var power := clampf(f.get("layers",0)/120.,0,1)
	match int(f.kind):
		20:
			# Catch at the projectile, open outwards along its contact normal.
			var hinge := a+v*(slide*11)
			for side: int in [-1,1]:
				var root := hinge+w*side*(28+10*slide)-v*(8+12*slide)
				Face.plate(c,root,hinge,8,lit,elite)
				c.draw_line(hinge,root,ink,3.2,true)
			if steady: return
			for j in 5:
				var d := v.rotated((j-2)*.44)
				var tip := a+d*slide*(37+12*cos(j*3.11))
				c.draw_line(tip,tip+d*(6+17*alpha),ink,2.7,true)
		63:
			# Peel the shield skin toward the stern. Both folded lips
			# originate on the contact face and move away from the target.
			var shift := (22+55*power)*slide
			var split := smoothstep(.03,.28,t)*(1.-smoothstep(.54,.98,t))
			var copper := Color(ink,smoothstep(0,.63,alpha))
			for side: int in [-1,1]:
				var port := w*side
				var pivot := a+port*(12+shift*.41)+v*shift*.33
				var elbow := pivot+v*(22+shift*.68)+port*(15+26*slide)
				Face.plate(c,pivot,elbow,4.2+2.5*power,copper)
				if elite:
					var heel := elbow+v*(10+33*split)-port*(4+14*split)
					Face.plate(c,elbow,heel,3.7+5.8*split,lit,true)
					c.draw_line(elbow,heel,copper,3.6,true)
				for i in (2 if steady else 2+roundi(power*2)):
					var d := v.rotated(side*(.42+.21*i))
					var at := a+d*slide*(35+16*i+power*61)
					var normal := d.rotated(side*(.2+.67*t))
					Face.plate(c,at-normal*13,at+normal*(11+10*power),6-i*.46,ink,elite)
		94:
			for i in 6:
				var axis := Vector2.from_angle(i*TAU/6)
				var tip := a+axis*(82+(1-alpha)*36)
				Face.plate(c,tip,tip+axis.orthogonal()*21,5.8,ink)
		100: reflection(c,h,f,v,alpha)
		105:
			# Stay on the landing side, including when the ship crosses
			# another seam before the last strands have faded.
			var destination := pos if pos.distance_squared_to(b)<210*210 else b
			var income := clampf(f.radius/27.,0,1)
			for side: int in [-1,1]:
				var port := w*side
				var path := PackedVector2Array()
				var start := a+port*(44+32*income)
				var end := destination+v*42+port*14
				for i in 11:
					var u := lerpf(t*t,slide,i*.1)
					path.append(start.lerp(end,u)+port*sin(u*PI)*(18+income*14))
				if not steady: c.draw_polyline(path,Color(MINT,.21*alpha),10,true)
				c.draw_polyline(path,ink,2.4+1.7*income,true)
				Mark.gem(c,path[-1],v,lit,6.8)
		110:
			var axis := h.ship.heading
			var level := clampf(f.radius/14.,0,1)
			for side: int in [-1,1]:
				var port := axis.orthogonal()*side
				var start := pos-axis*96+port*46
				var end := pos-axis*14+port*(9+level*4)
				var attach := smoothstep(.12,.85,t)
				var reach := level*(1.-attach)
				var point := start.lerp(end,attach)+port*reach*17
				var d := axis.rotated(-side*(1.-attach)*.57)
				var joint := point-d*(14+9*reach)
				var tip := point+d*(15+8*level)
				if elite:
					# The hinged backing folds under the leading plate as
					# the seam closes. The hull receives one repair.
					var tab := joint+axis*(9-28*reach)-port*(4+24*reach)
					Face.plate(c,tab,joint,4.7+6.4*reach,Color(MINT,lit.a),true)
					c.draw_line(tab,point,Color(STEEL,lit.a*.82),2.4,true)
				Face.plate(c,joint,tip,6.1+3.5*level,lit,elite)
				c.draw_line(joint,point+d*5,ink,3.6,true)
			if t>.52: c.draw_line(pos-axis*32,pos+axis*19,Color(MINT,alpha),4.8,true)
		112:
			var amount := clampf(f.radius/17.,0,1)
			var destination := pos if a.distance_squared_to(pos)<210*210 else b
			var heart := a.lerp(destination,slide)
			for i in 3:
				var axis := v.rotated(TAU*i/3+.5*slide)
				var tip := heart+axis*(8+25*alpha)
				var n := axis.orthogonal()
				Face.plate(c,tip+n*13,tip-axis*9,4.7,ink,elite)
				c.draw_line(tip,tip+n*14,lit,2.3,true)
			if t>.27: c.draw_arc(destination,52,v.angle()+PI-amount,v.angle()+PI+amount,20,ink,5,true)
		114:
			if f.radius<=0: return
			var drop := clampf(f.radius/16.,0,1)
			# Let the bow collision lead, then feed the recovered fuel aft.
			var feed := smoothstep(.12,.92,t)
			var visible := smoothstep(.06,.22,t)*smoothstep(0,.32,alpha)
			if visible<=0: return
			var ratchet := pos+v*(46-115*feed)
			var angle := v.angle()
			for side: int in [-1,1]:
				var port := w*side
				var center := ratchet+port*(51+21*sin(PI*feed)-23*feed)
				var edge := Color(GOLD,visible)
				c.draw_arc(center,13,0,TAU,14,Color(DARK,visible),8,true)
				c.draw_arc(center,13,0,TAU,14,edge,3.1,true)
				for j in 5:
					var d := Vector2.from_angle(angle+side*feed*2.33+j*TAU/5)
					c.draw_line(center+d*10,center+d*19,Color(PALE,visible),4,true)
				# Counter-rotating pinions draw the fuel racks inboard.
				var rack := center+port*21+v*(13-21*feed)
				var length := 21.+drop*44
				var tail := rack-v*(.38*length)
				var tip := tail+v*length
				Face.plate(c,tail,tip,5.9,edge,elite)
				for j in (3 if steady else roundi(length/11.)):
					var tooth := tail+v*(6+10*j)
					c.draw_line(tooth,tooth-port*7-v*2,Color(PALE,visible),3.3,true)
				if elite:
					var back := center-port*19+v*(feed*18-13)
					Face.plate(c,back-v*(13+drop*11),back+v*17,4.7,Color(STEEL,visible),true)
		119:
			if not f.get("first",false) or h.fx.flight.owed>0: _receipt(c,f,pos,alpha,ink)
		169:
			var level := clampf(f.radius/8.,0,1)
			# Extend from the top of the six-point counter. A capped
			# refund shortens the valve travel even on the elite hull.
			var seat := pos+VALVE+Vector2.UP*38
			var lift := smoothstep(0,.18,t)*(1.-smoothstep(.34,.79,t))
			var peak := seat+Vector2.UP*(4+level*32*lift)
			var entry := pos+Vector2(37,-33)
			c.draw_line(seat,peak,Color(DARK,lit.a),11.2,true)
			c.draw_line(seat,peak,ink,4.9,true)
			Face.plate(c,seat-Vector2(10,0),seat+Vector2(10,0),4.1,Color(STEEL,lit.a))
			if elite:
				var flange := peak.lerp(seat,.42)
				Face.plate(c,flange-Vector2(11,0),flange+Vector2(11,0),4.2,lit)
			Face.plate(c,peak-Vector2(14,0),peak+Vector2(14,0),6.1,lit,elite)
			for i in 3:
				var u := clampf((t-i*.09)*1.71,0,1)
				var at := peak.lerp(entry,u)-Vector2(0,16+level*11)*sin(u*PI)
				c.draw_circle(at,2.6+level*1.7,ink)
			if t>.27: c.draw_arc(pos,52,-1.09-level*.3,-.48,12,ink,3+level*2,true)
		108:
			for side: int in [-1,1]:
				var base := front+w*side*23
				Face.plate(c,base-v*27,base+v*9,6,ink)
				c.draw_line(base+v*9,front,ink,3,true)

static func _receipt(c: Node2D,f: Dictionary,pos: Vector2,alpha: float,ink: Color) -> void:
	var slide := 1.0-pow(alpha,2.7)
	var center := pos+Vector2(0,85)
	if f.radius==0:
		var slot := center+Vector2((int(f.get("slots",1))-2)*24,0)
		var offset := Vector2(14,-14)
		var end := slot+offset.lerp(-offset,slide)
		c.draw_line(slot+offset,end,ink,4,true)
		return
	var billed: bool = f.get("weak",false)
	var after := int(f.get("slots",0)) if billed else 0
	for i in range(after,3):
		var root := center+Vector2((i-1)*24,0)
		var point := root+Vector2(0,33)*slide
		if f.get("first",false):
			var distance := 1.0-smoothstep(.12*i,.56+.12*i,1.-alpha)
			point = root+Vector2((i-1)*24,26)*distance
		elif not billed:
			point = root+Vector2((i-1)*23,-26)*slide
		var d := Vector2.DOWN.rotated((i-1)*(alpha if f.get("first",false) else slide)*.51)
		Face.plate(c,point-d*12,point+d*10,6.7,ink)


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
		var seam: Variant = f.get("cuts",[])
		if seam.size()==2:
			Mark.cut(c,a,seam[1],Color(GOLD,0.65),2.6)
			Mark.cut(c,seam[0],b,Color(GOLD,0.65),2.6)
			b = seam[1]
			span = a.distance_to(b)
			v = a.direction_to(b)
			w = v.orthogonal()
		else:
			Mark.cut(c,a,b,Color(GOLD,0.50+t*0.25),2.6)
		# The mirror closes toward the muzzle. The sparse silver barbs
		# always point back, even when the ship has flown through a seam.
		for j in 4:
			var radial := Vector2.from_angle(j*PI/2)
			preload("ImpactArt.gd").slide(c,a+radial*(67-25*t),radial.orthogonal(),17,5,sun,f.get("petals",1)==2,1.0)
		var count := clampi(floori(span/128),0,11)
		for i in count:
			var point := a.lerp(b,(i+0.58+0.42*t)/(count+0.68))
			for sign_: int in [-1,1]:
				Mark.cut(c,point-v*10+w*sign_*10,point+v*7,Color(ivory,0.89),3.1)
		for side: int in [-1,1]:
			var lip := a-v*(7+28*t)+w*side*(40-15*t)
			Face.plate(c,lip,a+v*(18+11*t),9,sun,true)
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
	var growth := float(f.get("layers",0))/120
	var shaft := minf(102+57*growth,span*0.56)
	var teeth := mini(26,int(span/61))
	for j in teeth:
		var mark := a.lerp(b,(j+0.5)/teeth)
		for side: int in [-1,1]:
			c.draw_line(mark+v*11,mark+w*side*12-v*5,Color(sun,alpha*.53),2.2,true)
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
		if f.get("petals",0)==2 and shaft>38:
			var n := w*side
			var spread := smoothstep(.02,.23,t)
			for j in 3:
				var quill := head-v*minf(shaft*.78,22+j*16)
				var barb := quill-v*21+n*(13+growth*8)*spread
				Face.plate(c,quill,barb,4.3,Color(ivory,fade))
			Mark.cut(c,wing-v*9,inner-v*13,Color(ivory,fade),3.3)
		c.draw_colored_polygon(PackedVector2Array([tip,wing,inner]),Color(DARK,fade))
		var ridge := wing.lerp(inner,0.46)
		c.draw_polygon(PackedVector2Array([tip,wing,ridge]),PackedColorArray([Color(ivory,fade),Color(GOLD,fade),Color(sun,fade)]))
		c.draw_polygon(PackedVector2Array([wing,ridge,tail]),PackedColorArray([Color(sun,0.35*fade),Color(ivory,0.75*fade),Color(GOLD,0)]))
		c.draw_polygon(PackedVector2Array([tip,inner,tail]),PackedColorArray([Color(ivory,fade),Color(sun,fade),Color(GOLD,0)]))
		Mark.cut(c,wing,tip,Color(sun,fade),5.4*size)
		c.draw_line(wing,tip,Color(ivory,fade),2.2*size,true)
		c.draw_line(wing,inner,Color(sun,fade),2.3*size,true)
	Face.plate(c,head-v*47*size,tip,6.5*size,Color(ivory,fade),true)
