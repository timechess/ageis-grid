extends RefCounted

const Gun := preload("res://src/build/FireControl.gd")
const Cut := preload("GrowthArt.gd")
const S := preload("ModuleState.gd")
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

static func magazine(c: Node2D,m: PackedByteArray,p: Vector2,v: Vector2,w: Vector2) -> void:
	for j in 3:
		var pos := p-v*(83.0-6*absi(j-1))+w*(j-1)*29
		var fraction := clampf(m[S.STAR]/48.0-j,0,1)
		var lit := (j+1)*48<=m[S.STAR]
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
	var m: PackedByteArray = g.fx.panel
	var left := ceili(m[S.WING_LEFT]/60.0)
	if not left:
		if m[S.STAR]: magazine(c,m,p,v,w)
		return
	var lift := 1.0 if g.lab.steady else 0.48+0.52*smoothstep(0,9,m[S.WING_AGE])*smoothstep(0,9,m[S.WING_LEFT])
	var throw := (0.48 if g.lab.steady else 1.0)*(1.0-smoothstep(0,9,m[S.WING_SHOT]))
	for side: int in [-1,1]:
		var port := w*side
		var hinge := p-v*39+port*24
		# One folded plate per remaining second.
		# The actual shots always emerge at the two inner breeches.
		var previous := hinge
		for j in left:
			var knee := hinge+port*(30+j*20)*lift-v*(19-j*6)
			var tip := knee+v*(36-j*4+throw*11)+port*12*lift
			var back := knee-port*4-v*8
			var panel := PackedVector2Array([previous,back,tip,tip-port*11,previous])
			c.draw_colored_polygon(panel.slice(0,4),DARK)
			c.draw_polyline(panel,DARK,5.0,true)
			if m[S.WING]==2:
				# Fold the outboard shield back over the hinge. Only the
				# inside breeches light, even with three seconds stored.
				var elbow := knee-v*(17+9*lift)+port*(7+5*throw)
				var front := tip-v*7+port*3
				c.draw_polygon(PackedVector2Array([elbow,knee,front]),PackedColorArray([SILT,DARK,GOLD]))
				plate(c,elbow,front,5.2,GOLD)
				c.draw_line(elbow+v*7,knee,SILVER,2.6,true)
			plate(c,previous,knee,7.4,GOLD)
			plate(c,knee,tip,8.3,SILVER,m[S.WING]==2)
			c.draw_line(knee-port*3,tip-port*6,Color(GOLD,0.85),2.6,true)
			Cut.gem(c,knee,v,GOLD,6.8)
			c.draw_circle(tip,2.5+throw*2.5,WHITE,true,-1,true)
			previous = knee
		c.draw_arc(hinge,9,0,TAU,6,DARK,6,true)
		c.draw_arc(hinge,9,0,TAU,6,GOLD,2.3,true)
		var muzzle := p-v*13+port*(17+left*3)
		Cut.cut(c,hinge,muzzle,GOLD)
		Cut.gem(c,muzzle,v,WHITE,6+throw*6)
		if throw>0.15: c.draw_line(muzzle,muzzle+v*throw*(30+m[S.TURBINE]*.17),Color(GOLD,throw),4.0,true)

static func gunner(c: Node2D,g: Gun) -> void:
	var p: Vector2 = g.lab.hull.position
	var v := g.ship.gun
	var w := v.orthogonal()
	var m: PackedByteArray = g.fx.panel
	if m[S.WING]: wings(c,g,p,v,w)
	if m[S.ECHO]:
		var open := .38+.62*smoothstep(0,8,180-m[S.ECHO_LEFT])*smoothstep(0,12,m[S.ECHO_LEFT])
		for side: int in [-1,1]:
			var port := w*side
			var origin := p-v*9+port*19
			var root := origin+port*18*open
			Cut.cut(c,origin,root,SILT,4.6)
			for j in (m[S.ECHO]>>1):
				var slide := root+port*j*11*open-v*j*8
				var tip := slide+v*(23+27*open)
				c.draw_line(slide-v*8,tip,DARK,10,true)
				c.draw_line(slide-v*8,tip,SILT,5.8,true)
				c.draw_line(slide-port*2,tip-port*2,SILVER,2.4,true)
				plate(c,slide-v*10,slide+v*23,6.4,SILVER,j==1)
				c.draw_line(tip-port*4,tip+port*4,ICE,3.5,true)
	if m[S.COMET]:
		for i in ceili(m[S.COMET]/40.0):
			var flank := g.ship.heading.orthogonal()
			var a := p-g.ship.heading*(32+3*absf(i-2.5))+flank*(i-2.5)*8
			plate(c,a,a-g.ship.heading*14,3.5,GOLD,m[S.COMET_GRADE]==2)
	if m[S.MOON]:
		var at := p+v*42
		var span := 0.54+m[S.WELL]/515.0
		for side: int in [-1,1]:
			var origin := at+w*side*5
			var a := (w*side).angle()
			c.draw_arc(origin,16,a-span,a+span,18,DARK,8,true)
			c.draw_arc(origin,16,a-span,a+span,18,ICE,4.1,true)
			plate(c,origin+w*side*16-v*6,origin+w*side*11+v*(15+span*10),3.7,ICE,m[S.MOON]==2)
			if m[S.MOON]==2:
				var tangent := origin+w*side*22
				plate(c,tangent-v*21,tangent+v*13,5.2,Color("6bddc6"))
				c.draw_line(tangent-v*13,origin+w*side*15,WHITE,2.3,true)
	if m[S.ORGAN]:
		for i in m[S.ORGAN]:
			var port := w*(-1 if i%2 else 1)
			var rank := i>>1
			var tail := p+port*(23+9*rank)-v*22
			plate(c,tail,tail+v*(47-7*rank),5.2,ICE)
	if m[S.SIGHT] or m[S.ROCKET]:
		for side: int in [-1,1]:
			var paired := side>0
			var loaded := m[S.SIGHT if paired else S.ROCKET]-1
			if loaded<0: continue
			for j in (4 if paired else 10):
				var d := w*side
				var a := p+v*(22-j*(13 if paired else 6))+d*51
				c.draw_line(a,a+d*8,DARK,5.4,true)
				c.draw_line(a,a+d*8,(GOLD if paired else ICE) if j<loaded else SILT,3.3,true)

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool,ship: Vector2) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = ship if f.kind==81 else f.b
	var v := a.direction_to(b)
	if v.is_zero_approx(): v = f.get("axis",Vector2.RIGHT)
	if v.is_zero_approx(): v = Vector2.RIGHT
	var w := v.orthogonal()
	var fade := smoothstep(0,.66,alpha)
	var color := Color(f.color,fade)
	var white := Color(WHITE,fade)
	var moved := 1.0-alpha
	var grade: bool = f.get("petals",0)==2
	var power := clampf(f.get("layers",0)/120.0,0,1)
	match int(f.kind):
		35:
			_shell(c,f,v,moved,power,grade,steady)
		51:
			var slide := 1.0-pow(alpha,3)
			var span := .65+power*.78
			for side: int in [-1,1]:
				var n := w*side
				var center := a-n*(5+18*slide)-v*6*alpha
				var angle := n.angle()
				c.draw_arc(center,29,angle-span,angle+span,18,Color(DARK,fade),7,true)
				c.draw_arc(center,29,angle-span,angle+span,18,color,3.7,true)
				plate(c,center+n*29-v*13,center+n*26+v*18,5,white,grade)
				if grade:
					var moon := center-n*(7+11*slide)
					var r := 48+5.*slide
					var width := span*(.65+.18*slide)
					var crest := moon+n*r
					var hook := moon+Vector2.from_angle(angle+width)*r
					c.draw_arc(moon,r,angle-width,angle+width,18,Color(DARK,fade),7.,true)
					c.draw_arc(moon,r,angle-width,angle+width,18,Color("65f0cf",fade),3.5,true)
					plate(c,hook,hook+n*4-v*side*20,4.6,white)
					plate(c,crest+v*16,crest-v*21,4.5,color)
		81:
			var fill := clampf(f.radius/48.0,.08,1)
			var target := b-v*minf(38,a.distance_to(b)*.35)
			for side: int in [-1,1]:
				var n := w*side
				var tip := smoothstep(-.11,.71,moved)
				var tail := smoothstep(.21,.89,moved)
				var path := PackedVector2Array()
				for j in 12:
					var t := lerpf(tail,tip,j/11.)
					path.append(a.lerp(target,t)+n*(8+sin(t*PI)*(14+21*fill)))
				if not steady: c.draw_polyline(path,Color(ICE,fade*.36),11,true)
				c.draw_polyline(path,color,2.4+fill*1.8,true)
				plate(c,path[-1]-v*(7+fill*13),path[-1]+v*6,4+3*fill,white,grade)
				var center := path[-1]-v*8
				var sound := smoothstep(.0,.19,moved)*(1.-smoothstep(.54,.84,moved))
				if sound>.01:
					var angle := v.angle()-.45*side
					c.draw_arc(center,13.+5.*fill,angle-.89,angle+.89,14,Color(WHITE,sound),2.95,true)
					if grade:
						c.draw_arc(center-v*4,23.+6.*fill,angle-.71,angle+.71,14,Color(ICE,.94*sound),2.2,true)
			if moved>.51:
				var arc := .12+(.6+fill*.76)*smoothstep(.51,1,moved)
				c.draw_arc(b,43,(-v).angle()-arc,(-v).angle()+arc,28,color,4+fill*3,true)
		106:
			var gain := clampf(f.radius,0,1)
			var focus := 1.0-smoothstep(.02,.67,moved)
			var spine := a-v*(9+focus*(31+gain*52))
			for side: int in [-1,1]:
				var n := w*side
				var tip := spine+n*(6+focus*(9+gain*26))
				var base := tip-v*(12+gain*15)+n*12
				plate(c,base,tip,3.1+gain*2.4,color,grade)
				if grade:
					# The extra facet folds into the optical axis. Keep one
					# focal point, at the same sampled contact for both grades.
					var open := focus*(.52+.48*gain)
					var fold := tip+v*(9+27*open)+n*(5+14*open)
					var heel := fold+v*(9+13*open)-n*(7+25*open)
					var cut := Color("91cced",fade)
					c.draw_polygon(PackedVector2Array([tip,fold,heel]),
							PackedColorArray([Color(SILT,fade),white,Color(ICE,.16*fade)]))
					plate(c,tip,fold,5.8,white)
					plate(c,fold,heel,4.2,cut)
					c.draw_line(heel,a,Color(ICE,(.45 if steady else .77)*fade),2.0,true)
				if not steady: c.draw_line(tip,a,Color(GOLD,.56*fade),2.4,true)
			c.draw_line(a-v*(12+gain*28),a,white,2+gain*2,true)

# The same folding plate seen on the weapon, packed into one submit
# across simultaneous ricochets. Keep bevels behind their reflected light.
class PlateInk extends "VectorInk.gd":
	func bevel(a: Vector2,b: Vector2,w: float,tone: Color,elite := false) -> void:
		var normal := a.direction_to(b).orthogonal()*w
		var center := a.lerp(b,.35)
		var top := center+normal
		var low := center-normal
		var dark := Color(DARK,tone.a)
		var light := Color(tone,tone.a*.76)
		tri(a,top,b,dark,dark,dark)
		tri(a,b,low,dark,dark,dark)
		tri(a,top,b,light,light,light)
		bevel_outline(a,low,b,top,tone,1.65)
		edge(top,b,Color(WHITE,tone.a),2.3)
		if elite: edge(a,center-normal*.58,Color(GOLD,tone.a),2.0)

	func reflect(f: Dictionary,alpha: float,steady: bool) -> void:
		var a: Vector2 = f.a
		var b: Vector2 = f.b
		var v := a.direction_to(b)
		if v.is_zero_approx(): v = f.get("axis",Vector2.RIGHT)
		if v.is_zero_approx(): v = Vector2.RIGHT
		var w := v.orthogonal()
		var fade := smoothstep(0,.66,alpha)
		var color := Color(f.color,fade)
		var white := Color(WHITE,fade)
		var moved := 1.-alpha
		var grade: bool = f.get("petals",0)==2
		var normal := w.rotated(-.58+smoothstep(0,.53,moved)*.89)
		var tilt := normal.orthogonal()
		var facet := a+tilt*(11.+6.*alpha)
		tri(a-normal*29,facet,a+normal*23,Color(SILT,.67*fade),white,Color(ICE,.4*fade))
		bevel(a-normal*24,a+normal*24,8,color,grade)
		if grade:
			var back := a-tilt*(13.+8.*alpha)
			bevel(a-normal*24,back,4.8,white,true)
			bevel(back,a+normal*24,4.4,color,true)
		var t := 1-smoothstep(.05,.70,moved)
		if t>0:
			edge(a,b,Color(ICE,.28*t),8)
			edge(a,b,Color(WHITE,t),2.7)
			if not steady:
				var sheen := a.lerp(b,1.-t)
				bevel(sheen-v*11,sheen+v*9,3.3,Color(ICE,t))
				edge(a+w*4,b,Color(IRIS,.60*t),1.7)
			if grade:
				edge(b-w*15,b+w*15,Color(WHITE,t),2.7)
				edge(b-v*12,b-v*12+w*14,Color(ICE,t),2.2)
		for side: int in [-1,1]:
			var chip := b-v*(16+25*moved)+w*side*(10+19*moved)
			bevel(chip,chip+v*17-w*side*11,4.1,color,grade)

static func _shell(c: Node2D,f: Dictionary,v: Vector2,t: float,power: float,elite: bool,steady: bool) -> void:
	var a: Vector2 = f.a
	var reach: float = f.radius
	var fade := 1-smoothstep(.22,1,t)
	var slide := 1-pow(1-t,3.4)
	var copper := Color(GOLD,.82*fade)
	var lit := Color("ffebc2",fade)
	var flank := (.23+.48*slide)
	# The hairline stamps the full damage radius on the contact frame.
	# The three broken pieces of the casing expand inside it.
	for j in 3:
		var angle := v.angle()+j*TAU/3+.16*slide
		var axis := Vector2.from_angle(angle)
		var r := reach*(.18+.78*slide)
		var lip := a+axis*r
		var wing := axis.orthogonal()
		c.draw_arc(a,reach,angle-.82,angle+.82,30,Color(GOLD,.52*fade),2.2,true)
		c.draw_arc(a,r,angle-flank,angle+.48*flank,16,Color(GOLD,.22*fade),9,true)
		c.draw_arc(a,r,angle-.82*flank,angle+.38*flank,16,copper,3.3,true)
		plate(c,lip-wing*19-axis*12,lip+wing*16,7,lit,elite)
		if elite:
			var depth := minf(r*.45,14.+22*slide)
			var start := maxf(1.,r-depth)
			c.draw_arc(a,start,angle-.76*flank,angle+.32*flank,14,Color(DARK,.9*fade),5,true)
			c.draw_arc(a,start,angle-.76*flank,angle+.32*flank,14,lit,2.6,true)
			for i in 4:
				var d := axis.rotated(flank*(-.72+i*.34))
				var toe := a+d*start-d.orthogonal()*depth*.54
				plate(c,toe,a+d*(r-3),4.4+slide,lit if i==0 else copper)
		if steady: continue
		for i in 3+roundi(4*power):
			var n := Vector2.from_angle(angle+sin(2.7*i+1.2)*.78)
			var q := a+n*r*(.73+.22*cos(4.4*i))
			var tail := q-n*(9+23*(1-t)+power*16)
			c.draw_polygon(PackedVector2Array([q,q+n.orthogonal()*4,tail]),
					PackedColorArray([lit,copper,Color(GOLD,0)]))
	for q: Vector2 in f.get("contacts",[]):
		var n := a.direction_to(q)
		if n.is_zero_approx(): n = v
		for side: int in [-1,1]:
			var d := n.rotated(side*.65)
			var p := q+d*(15+power*21)*slide
			plate(c,p,p+d*(7+12*fade),3.6,lit)
