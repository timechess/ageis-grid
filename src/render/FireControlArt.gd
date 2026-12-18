extends RefCounted

const Gun := preload("res://src/build/FireControl.gd")
const Cut := preload("GrowthArt.gd")
const Weapon := preload("WeaponArt.gd")
const ICE := Color("94dbef")
const WHITE := Color("f5faff")
const SILVER := Color("bbcde0")
const DARK := Color("102239")
const SILT := Color("52728b")
const GOLD := Color("eeb673")
const IRIS := Color("c6b3eb")

# Thin bright edge, dark bevel and a single white reflection give each
# mechanism a consistent engraved face at combat size.
static func plate(c: Node2D,a: Vector2,b: Vector2,w: float,ink: Color,elite := false) -> void:
	if a.distance_squared_to(b)<2: return
	var v := a.direction_to(b)
	var n := v.orthogonal()*w
	var h := a.lerp(b,0.35)
	c.draw_colored_polygon(PackedVector2Array([a,h+n,b,h-n]),Color(DARK,ink.a))
	c.draw_colored_polygon(PackedVector2Array([a,h+n,b]),Color(ink,ink.a*0.76))
	c.draw_polyline(PackedVector2Array([a,h-n,b,h+n,a]),ink,1.65,true)
	c.draw_line(h+n,b,Color(WHITE,ink.a),2.3,true)
	if elite: c.draw_line(a,h-n*0.58,Color(GOLD,ink.a),2.0,true)

static func cross(c: Node2D,g: Gun) -> void:
	if not g.r.where(12,0): return
	var p: Vector2 = g.lab.hull.position
	var v := g.ship.gun
	if g.p.prism>1:
		for side: int in [-1,1]:
			var a := p+v*21+v.orthogonal()*side*12
			plate(c,a,a+v*(25+g.ship.fire_cd*0.5),4,ICE,g.r.quality(12)==2)
		return
	if g.now<g.mirror_end:
		var size := minf(1.0,(g.mirror_end-g.now)/14.0)
		var front := g.mirror_dir
		var turn := front.orthogonal()
		var at := g.mirror
		var radius := 21*size
		c.draw_arc(at,radius,front.angle()+1.57,front.angle()+4.71,20,SILT,3,true)
		for side: int in [-1,1]:
			plate(c,at-turn*side*radius,at+front*12,7*size,ICE,g.r.quality(12)==2)
		Cut.gem(c,at+front*8,front,WHITE,5+6*g.crossing/15.0)
	elif g.subject and g.now<=g.aim_end:
		var at := g.subject.at(g.lab.fraction)
		var radius := g.subject.radius+20
		var angle := g.origin.angle()
		var span := clampf(g.bearing,-Gun.REQUIRED_ANGLE,Gun.REQUIRED_ANGLE)
		c.draw_arc(at,radius,angle-Gun.REQUIRED_ANGLE,angle+Gun.REQUIRED_ANGLE,21,Color(SILVER,0.52),2,true)
		if absf(span)>0.001: c.draw_arc(at,radius,angle,angle+span,12,ICE,4,true)
		for j: int in [-1,0,1]:
			var dir := g.origin.rotated(j*Gun.REQUIRED_ANGLE)
			Cut.cut(c,at+dir*(radius-8),at+dir*(radius+6),SILVER if j else ICE)
		Cut.gem(c,at+g.previous*radius,g.previous,WHITE,7)

# Keep stored charges clear of the heat/fuel arcs. A full star has a
# light center and two polished facets even at the 720p viewport size.
static func magazine(c: Node2D,g: Gun,p: Vector2,v: Vector2,w: Vector2) -> void:
	for j in 3:
		var pos := p-v*(83.0-6*absi(j-1))+w*(j-1)*29
		var fraction := clampf(g.stars+g.star_ticks/48.0-j,0,1)
		var lit := j<g.stars
		var outline := PackedVector2Array([pos+v*16,pos-w*10,pos-v*16,pos+w*10,pos+v*16])
		c.draw_polyline(outline,DARK,5.8,true)
		c.draw_colored_polygon(outline.slice(0,4),DARK)
		c.draw_polyline(outline,GOLD if lit else SILT,2.5,true)
		if fraction<=0.03: continue
		var along := v*13*fraction
		var wide := w*8*fraction
		c.draw_polygon(PackedVector2Array([pos-along,pos+wide,pos+along,pos-wide]),
				PackedColorArray([GOLD,WHITE,WHITE,Color("bb7a39")]))
		if lit:
			c.draw_line(pos-along*0.75,pos+along,WHITE,3,true)
			c.draw_line(pos-wide*1.5,pos+wide*1.5,WHITE,2,true)

static func wings(c: Node2D,g: Gun,p: Vector2,v: Vector2,w: Vector2) -> void:
	var left := g.wings()
	if not left:
		var close := g.now-g.wing_end
		if g.wing_end>=0 and close>=0 and close<9 and not g.lab.steady:
			for side: int in [-1,1]:
				var hinge := p-v*39+w*(side*24)
				c.draw_arc(hinge,10-close*0.68,0,TAU,6,Color(GOLD,1-close/9.0),2.2,true)
		if g.stars or g.star_ticks: magazine(c,g,p,v,w)
		return
	var lift := 1.0 if g.lab.steady else 0.5+0.5*smoothstep(0,10,g.now-g.wing_start)
	var throw := 0.24 if g.lab.steady else 1.0-smoothstep(0,12,(g.now-g.wing_start)%15)
	for side: int in [-1,1]:
		var port := w*side
		var hinge := p-v*39+port*24
		# Hinged outriggers, one forward-facing barrel per remaining second.
		# The actual shots always emerge at the two inner breeches.
		var previous := hinge
		for j in left:
			var knee := hinge+port*(30+j*20)*lift-v*(19-j*6)
			var tip := knee+v*(36-j*4+throw*11)+port*12*lift
			var back := knee-port*4-v*8
			var panel := PackedVector2Array([previous,back,tip,tip-port*11,previous])
			c.draw_colored_polygon(panel.slice(0,4),DARK)
			c.draw_polyline(panel,DARK,5.0,true)
			plate(c,previous,knee,7.4,GOLD)
			plate(c,knee,tip,8.3,SILVER,g.r.quality(74)==2)
			c.draw_line(knee-port*3,tip-port*6,Color(GOLD,0.85),2.6,true)
			Cut.gem(c,knee,v,GOLD,6.8)
			c.draw_circle(tip,2.5+throw*2.5,WHITE,true,-1,true)
			previous = knee
		c.draw_arc(hinge,9,0,TAU,6,DARK,6,true)
		c.draw_arc(hinge,9,0,TAU,6,GOLD,2.3,true)
		var muzzle := p-v*13+port*(17+left*3)
		Cut.cut(c,hinge,muzzle,GOLD)
		Cut.gem(c,muzzle,v,WHITE,6+throw*6)
		if throw>0.15: c.draw_line(muzzle,muzzle+v*throw*38,Color(GOLD,throw),4.0,true)

static func gunner(c: Node2D,g: Gun) -> void:
	var p: Vector2 = g.lab.hull.position
	var v := g.ship.gun
	var w := v.orthogonal()
	var now := g.now
	cross(c,g)
	wings(c,g,p,v,w)
	if now<g.echo_end:
		for side: int in [-1,1]:
			var origin := p+v*4+w*side*18
			var tip := origin+v*29+w*side*(8+2*g.echo_power)
			Cut.cut(c,origin-v*8,origin+w*side*11,SILVER)
			plate(c,origin+w*side*11,tip,4,SILVER,g.r.quality(41)==2)
			if now<g.surcharge_end: Cut.cut(c,origin-v*17,origin-v*(17+30*(g.surcharge_end-now)/60.0),GOLD)
	if now<g.comet_end:
		var amount := (g.comet_end-now)/g.tier(35,180,240)
		for i in ceili(amount*6):
			var flank := g.ship.heading.orthogonal()
			var a := p-g.ship.heading*(32+3*absf(i-2.5))+flank*(i-2.5)*8
			plate(c,a,a-g.ship.heading*14,3.5,GOLD,g.r.quality(35)==2)
	if now<g.moon_end or g.moon.size()>0:
		var live := now<g.moon_end
		var at: Vector2 = p+v*(44 if live else 12+32*g.moon.size()/60.0)
		var tint := ICE if g.lab.duel.shield>0 else SILT
		var angle := v.angle()
		var span := 0.8+0.8*(g.moon_end-now)/240.0 if live else 0.69
		for side: int in [-1,1]:
			var origin: Vector2 = at+w*side*(4 if live else 24-g.moon.size()*0.25)
			var a := angle+side*PI/2
			c.draw_arc(origin,15,a-span*0.77,a+span*0.77,22,DARK,8,true)
			c.draw_arc(origin,15,a-span*0.77,a+span*0.77,22,tint,4.1,true)
			plate(c,origin+w*side*15-v*6,origin+w*side*11+v*19,3.7,tint,g.r.quality(51)==2)
	if now<g.pierce_end:
		for j in 5:
			var f := clampf((g.pierce_end-now)/42.0-j,0,1)
			var base := p+v*16+w*(j-2)*6
			if f>0: Cut.cut(c,base,base+v*(22+12*f-4*absf(j-2)),ICE if j%2 else WHITE)
	else:
		for u: Gun.Unit in g.first_hits:
			if now-g.first_hits[u]>180 or not g.fx.valid(u): continue
			var tip := u.at(g.lab.fraction)-Vector2.RIGHT*(u.radius+11)
			Cut.cut(c,tip-Vector2.UP*9,tip+Vector2.UP*9,ICE)
	if g.voices.size()>=12:
		for step: int in [11,23]:
			if step>=g.voices.size(): continue
			var a := g.voices[step]
			var left := 1.0 if step==11 else -1.0
			var pivot := p+v*16+w*left*16
			plate(c,pivot,pivot+a*26,3,IRIS)
	glass(c,g,p,v,w)

static func glass(c: Node2D,g: Gun,p: Vector2,v: Vector2,w: Vector2) -> void:
	var age := g.now-g.glass_at
	var left := g.glass_end-g.now
	if age<8 and g.glass_point.is_finite():
		var normal := p.direction_to(g.glass_point)
		var dest := p+v*31 if left>0 else p+normal*58
		var t := smoothstep(0,7,age)
		var a := g.glass_point.lerp(dest,t)+normal*10*sin(t*PI)
		plate(c,a-w*7,a+w*9,5,ICE)
	if left>0:
		# The teeth are physical. Drain only the inlay for 150 steps, then
		# fold the two sides together during the remaining half second.
		var length := (0.54+0.46*smoothstep(0,6,age))*smoothstep(0,30,left)
		var charge := clampf((left-30)/150.0,0.0,1.0)
		for side: int in [-1,1]:
			var n := w*side
			var pt := p+v*8+n*(12+7*length)
			var end := pt+(v*42-n*4)*length
			plate(c,pt,end,5*length,SILT,g.r.quality(102)==2)
			if length<0.14: continue
			if charge>0:
				var light := end.lerp(pt,charge)
				c.draw_line(light,end,ICE,3.3,true)
				c.draw_line(light-n*4,light+n*4,WHITE,2.3,true)
			for j in 4:
				var a := pt.lerp(end,0.15+j*0.22)
				Cut.cut(c,a,a+(-v*4+n*7)*length,WHITE if charge>0.84-j*0.22 else SILT,2.3)
	var elapsed := g.now-g.chip_at
	if elapsed<14:
		var dir := g.glass_bearing
		var n := dir.orthogonal()
		var a := p+dir*58
		var f := 1-elapsed/14.0
		Cut.cut(c,a-n*8-dir*5,a+n*6+dir*4,Color(WHITE,f),3.2)
		plate(c,a+dir*elapsed-n*6,a+dir*(elapsed*2+5)+n*7,5,Color("ffba82",f))

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var w := v.orthogonal()
	var fade := clampf(alpha*1.7,0.0,1.0)
	var color := Color(f.color,fade)
	var white := Color(WHITE,fade)
	var moved := 1.0-alpha
	match int(f.kind):
		35:
			var span := 0.45+0.45*moved
			var r: float = f.radius*(0.24+0.76*(1.0-alpha*alpha*alpha))
			for j in 3:
				var angle := j*TAU/3+0.5*moved
				c.draw_arc(a,r,angle-span,angle+span*0.48,16,Color(GOLD,0.37*alpha),7,true)
				c.draw_arc(a,r,angle-span,angle,16,color,2.9,true)
				var direction := Vector2.from_angle(angle)
				plate(c,a+direction*(r-23),a+direction*(r+3),4.3,white)
		51:
			for side: int in [-1,1]:
				var angle := side*PI/2
				c.draw_arc(a,12+19*moved,angle-1.12,angle+1.12,14,color,3.5,true)
		81,106:
			var tip := a.lerp(b,smoothstep(0,0.8,moved))
			var tail := a.lerp(b,smoothstep(0.14,1.0,moved))
			for side: int in [-1,1]:
				var peak := w*side*(13 if f.kind==81 else 6)*sin(PI*moved)
				c.draw_line(tail,tip+peak,color,2.9,true)
				Cut.gem(c,tip+peak,v,white,10)
		85:
			Weapon.beam(c,a,b,color,alpha,steady)
			for j in 5:
				var at := a+v*(9+j*12)
				if at.distance_squared_to(a)>a.distance_squared_to(b): break
				Cut.cut(c,at-w*5,at+w*5,white,2.2)
		102:
			var offset := w*(3.2+2.7*alpha)
			c.draw_line(a,b,Color(ICE,0.19*fade),14,true)
			for side: int in [-1,1]:
				var root := a+side*offset
				var tip := b+side*offset*0.55
				Cut.cut(c,root,tip,Color(ICE,alpha),2.6)
				plate(c,root-v*5,root+v*18,4,white)
		89:
			if moved<0.71: Weapon.beam(c,a,b,color,alpha,steady)
			for side: int in [-1,1]:
				var root := a+side*w*(5+15*moved*moved)
				plate(c,root-v*9,root+v*13,6,color)
		99:
			Weapon.beam(c,a,b,color,alpha,steady)
			var parts := int(f.get("threads",1))
			var distance := a.distance_to(b)
			for j in parts:
				var offset := (j-0.5*(parts-1))*5
				var end := b+w*(offset*2)
				c.draw_line(end-v*9-w*3,end+v*5+w*3,white,3,true)
				if steady or parts<=1 or distance<32: continue
				var pts := PackedVector2Array()
				var count := clampi(ceili(distance/16.0),8,128)
				for i in count+1:
					var t := i/float(count)
					pts.append(a.lerp(b,t)+w*offset*sin(t*TAU*4+alpha*5)*sin(PI*t))
				c.draw_polyline(pts,Color(IRIS,alpha*0.79),2.2,true)
			plate(c,a-v*12,a+v*26,7,color)
		104:
			if a!=b:
				c.draw_line(a,b,Color(color,0.54*alpha),2.1,true)
				Cut.gem(c,a.lerp(b,moved),v,white,7)
			else:
				for side: int in [-1,1]:
					var angle := side*PI/2-0.68
					var dir := Vector2.from_angle(angle)
					var mark: Vector2 = a+dir*f.radius*(1.16-0.25*minf(1.0,moved*4.0))
					plate(c,mark-dir.orthogonal()*12,mark+dir.orthogonal()*12,6,color)
					Cut.cut(c,mark-dir*11,mark+dir*10,white)
