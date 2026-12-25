extends "VectorInk.gd"

# Everything here is reconstructed from the same compact ray record used
# in spectator frames. Keep contacts visible through the translucent fill.
const PAPER := Color("efffff")

static func strategy(canvas: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	if alpha<=0: return
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var ink: Color = f.color
	var t := 1-alpha
	var k := int(f.kind)
	var light := Color(PAPER,alpha)
	var col := Color(ink,alpha)
	var dim := Color(ink,alpha*(0.12 if steady else 0.22))
	var axis := a.direction_to(b)
	var wing := axis.orthogonal()
	match k:
		177,184:
			var tip := a.lerp(b,minf(1,t*3+0.25))
			canvas.draw_line(a,tip,dim,10,true)
			canvas.draw_line(a,tip,light,2,true)
			for side: int in [-1,1]:
				canvas.draw_line(tip,tip-axis*24+wing*side*8,col,2.8,true)
			if k==184:
				for j in 3:
					var angle := TAU*j/3+t*0.5
					canvas.draw_arc(b,16+t*40,angle,angle+1.75,14,col,2.8,true)
		178,181,182:
			var center := b if k==182 else a
			var radius := maxf(1,float(f.radius)*(0.55+0.45*t))
			var count := 6 if k==178 else (2 if k==181 else 4)
			var pitch := TAU/count
			for j in count:
				var ang := pitch*j+(0.0 if steady else t*0.6)
				canvas.draw_arc(center,radius,ang,ang+pitch*0.78,20,col,3,true)
				var d := Vector2.from_angle(ang)
				canvas.draw_line(center+d*(radius-7),center+d*(radius+4),light,2,true)

# These paths are assembled in one triangle buffer. No global RNG,
# frame delta or persistent trail nodes participate in the animation.
const COPPER := Color("ff9950")
const HONEY := Color("ffda87")
const STEAM := Color("a3d5ef")
const BRINE := Color("49dad9")
const DARK := Color("071427")
const IRON := Color("66869a")
const WHITE := Color("fffbe4")

func project(f: Dictionary, age: float, reduced: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var dir := a.direction_to(b)
	if dir.is_zero_approx(): dir = f.get("axis",Vector2.RIGHT)
	if dir.is_zero_approx(): dir = Vector2.RIGHT
	var grade: bool = f.get("petals",1)==2
	var power := clampf(float(f.get("layers",0))/120.0,0,1)
	match int(f.kind):
		146: _slit(f,dir,power,grade,age,reduced)
		164: _steam(f,dir,power,grade,age,reduced)
		154: _spear(a,b,dir,power,grade,age,reduced)
		147,149: _homing(f,dir,power,grade,age,reduced)

# One opaque cross section, a moving specular edge and a short rear
# bevel. The contacts came from the near surface during the damage scan.
func _slit(f: Dictionary, dir: Vector2, power: float, elite: bool, age: float, reduced: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var n := dir.orthogonal()
	var span := a.distance_to(b)
	if span<0.01: return
	var pulse := 1.0-smoothstep(0.06,0.42,age)
	var cool := 1.0-smoothstep(0.28,1.0,age)
	var rim := maxf(1.0,f.radius)*lerpf(0.22,1.0,pulse)
	var ivory := Color(WHITE,cool)
	var outside := Color(HONEY,cool*0.86)
	edge(a,b,Color(DARK,cool*0.78),2*rim+4)
	edge(a,b,outside,2*rim)
	edge(a,b,ivory,1.1+rim*0.56)
	for side: int in [-1,1]:
		var w := n*side
		var root := a+w*(16-8*pulse)
		var nose := root+dir*minf(31+12*power,span*.35)
		tri(root-dir*13,root+w*7,nose,Color(DARK,cool),Color(IRON,cool),ivory)
		edge(root,nose,outside,2.4)
		if elite: edge(root+w*4,root+w*4+dir*9,ivory,2.6)
		if reduced: continue
		var offset := w*(rim+2+sin(age*PI)*6)
		var jaw := a.lerp(b,0.1+age*.45)
		edge(a+offset,jaw+offset,Color(COPPER,.78*cool),2.3)
		var glint := a.lerp(b,1-pow(1-age,2.6))
		var length := minf(span*.23,74+92*power)
		tri(glint+offset,glint+offset+w*3,glint+offset-dir*minf(glint.distance_to(a),length),
				ivory,Color(HONEY,.63*cool),Color(HONEY,0))
		var pieces := clampi(ceili(span/180.0)+roundi(power*5),1,15)
		for i in pieces:
			var t := fposmod(0.618*i+age*0.47+side*0.21,1.0)
			var q := a.lerp(b,t)+offset
			var flare := 0.5+0.5*sin(i*7.13+age*13)
			edge(q,q-dir*minf(span*t,7+flare*(13+26*power)),Color(HONEY,cool*(.23+.52*flare)),1.65)
	if not reduced: halo(a,78,Color(HONEY,.77*pulse))
	for at: Vector2 in f.get("contacts",[]):
		var stride := 42+38*power
		for side: int in [-1,1]:
			var w := n*side
			var tip := at+w*stride*(1+age*.8)-dir*9
			tri(at-dir*6,at+dir*8,tip,ivory,outside,Color(HONEY,0))
			edge(at,tip,Color(WHITE,cool*.83),2.8)
			if elite:
				var rivet := at+w*(16+14*pulse)-dir*(12+17*age)
				var fixture := at+dir*9
				edge(fixture,at.lerp(tip,.63)+dir*8,outside,2.1)
				tri(at+w*11,rivet,fixture,ivory,Color(COPPER,cool),Color(IRON,cool))
				edge(rivet,fixture,ivory,2.5)
				edge(rivet-dir*4,rivet-dir*14-w*6,Color(COPPER,cool),2.3)
				# The two severed faces slide across the same contact.
				var face := at+w*(13.+36.*smoothstep(0.,.4,age))
				var toe := face+w*26.+dir*(7.+16.*pulse)
				var lip := face+dir*18
				tri(face,lip,toe,Color(DARK,cool),Color(IRON,cool),ivory)
				edge(lip,toe,outside,3.5)
				edge(face,toe,ivory,2.1)
			if not reduced:
				var tail := at+w*(7+37*age)-dir*(19+power*45)*age
				edge(tail,tail+w*(5+12*cool)-dir*8,Color(HONEY,cool),2.2)
		if not reduced: halo(at,74+21*power,Color(HONEY,pulse*.86))

func _steam(f: Dictionary, dir: Vector2, power: float, elite: bool, age: float, reduced: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var span := a.distance_to(b)
	if span<0.01: return
	var n := dir.orthogonal()
	var core := 1-smoothstep(.06,.47,age)
	var mist := 1-smoothstep(.18,1,age)
	var phase := 1.0-pow(1.0-age,3)
	var r := maxf(f.radius,1.)
	var pale := Color(PAPER,mist)
	var pressure := Color(STEAM,core*.86)
	edge(a,b,pressure,2*r)
	edge(a,b,Color(PAPER,mist*.86),1.7+core*2)
	# One fast column, then curls of condensate rolling back in its wake.
	# The broad wash is translucent and never extends the striking edge.
	for side: int in [-1,1]:
		var w := n*side
		var port := a+w*(21-9*core)
		tri(port-dir*12,port+dir*23,port-dir*10+w*6,pale,pressure,Color(IRON,mist))
		if elite:
			edge(port,port+dir*14,pale,2.4)
			var valve := port+w*(4+5*phase)
			edge(valve-dir*7,valve+dir*10,Color(IRON,mist),4.6)
			edge(valve+dir*10,valve+dir*19-w*9,pale,2.6)
			var hinge := valve+dir*4
			var wing := hinge-dir*(11.+14.*core)+w*(12.+15.*phase)
			tri(hinge,valve-dir*12,wing,pale,Color(IRON,mist),Color(STEAM,mist))
			edge(hinge,wing,pale,2.5)
		if reduced: continue
		var count := clampi(ceili(span/167.),1,9)
		for i in count:
			var noise := sin(4.13*i+side*1.64)
			var t := clampf((i+.44+.16*noise+side*.19+.17*phase)/count,0,1)
			var size := (8+power*7+4*noise)*(.5+.8*phase)
			var length := minf(112.+noise*27,span/count)
			var q := a.lerp(b,t)+w*(1+phase*(6+4*noise))
			_vapour(q,dir,w,size,length,mist*(.41+.15*noise),age)
	for at: Vector2 in f.get("contacts",[]):
		for side: int in [-1,1]:
			var w := n*side
			var vent := at+w*(12+phase*(19+24*power))-dir*phase*18
			if elite:
				var radius := 15.+phase*18.+power*10.
				var start := dir.angle()+side*(.27+age*.53)
				arc(at-dir*(.47*radius),radius,Color(PAPER,.85*mist),2.2,start-.39,start+.39)
				var root := at+w*(8+18*phase)-dir*(7+12*phase)
				var elbow := root-dir*(16+15*core)+w*9
				tri(root+w*4,elbow,root-w*12,Color(STEAM,.78*mist),pale,Color(STEAM,0))
				if not reduced: _vapour(elbow,-dir,w,9+phase*7,43,.61*mist,age)
			tri(at-w*6-dir*3,at+dir*6,vent,pale,pressure,Color(STEAM,0))
			if not reduced:
				halo(vent,42,Color(STEAM,mist*.59))
				_vapour(vent,w,-dir,10+7*power,40,mist*.69,age)

# Long paired jets share the same poses. Build a roll once in local
# coordinates and move it to each outlet. Only the flat sheet stretches
# with the available distance. A close target must not stretch the lip.
class Roll extends "VectorInk.gd":
	var shape: Vector3
	var sheet: PackedVector2Array
	var lip: PackedVector2Array

	func build(key: Vector3) -> void:
		shape = key
		var r := key.x
		var fade := key.y
		for j in 7:
			var u := j/6.
			var q := Vector2(lerpf(-.56,.15,u),r*.27*sin(PI*u))
			strip(q+Vector2(0,r*(.32+.32*u)),q,Color(STEAM,0),Color(PAPER,.83*fade*u),j==0)
		var turn := 3.87+key.z*1.74
		var curl := PackedVector2Array([Vector2.ZERO])
		for j in range(1,17):
			var u := j/16.
			var wave := Vector2(sin(u*turn),-cos(u*turn))
			var q := Vector2(-.28*u*r,r)+wave*r*(1-.74*u*u)
			strip(q-wave*r*(.63-.49*u),q,Color(STEAM,0),Color(PAPER,.73*fade*(1.-u*.86)),false)
			curl.append(q)
		for i in 13: edge(curl[i],curl[i+1],Color(STEAM,fade*(.51-.035*i)),1.7)
		sheet = verts.slice(0,14)
		lip = verts.slice(14)
		idx.clear()
		verts.clear()

# Bounded even for a spectator interpolating at arbitrary fractional ages.
static var rolls: Array[Roll] = []
func _vapour(p: Vector2,v: Vector2,n: Vector2,r: float,length: float,fade: float,age: float) -> void:
	if rolls.is_empty(): rolls.resize(512)
	var key := Vector3(r,fade,age)
	var slot := hash(key)&511
	var roll := rolls[slot]
	if not roll or roll.shape!=key:
		roll = Roll.new()
		roll.build(key)
		rolls[slot] = roll
	var first := verts.size()
	_append_strip(first,22,2)
	# edge() drops a cap when its alpha falls below the feather threshold.
	var caps := (roll.lip.size()-32)>>2
	if caps>0: _append_strip(first+46,caps,4)
	verts.append_array(Transform2D(v*length,n,p)*roll.sheet)
	verts.append_array(Transform2D(v,n,p+v*(length*.15))*roll.lip)
	coords.append_array(roll.coords)
	colors.append_array(roll.colors)

func _spear(a: Vector2,b: Vector2,dir: Vector2,power: float,elite: bool,age: float,reduced: bool) -> void:
	var n := dir.orthogonal()
	var span := a.distance_to(b)
	var pulse := 1-smoothstep(.1,.48,age)
	var fade := 1-smoothstep(.21,.98,age)
	var surge := 1-pow(1-age,4)
	var bright := Color(PAPER,fade)
	var aqua := Color(BRINE,fade)
	if span>2:
		var root := a+dir*minf(36,span*.28)
		var knee := b-dir*minf(span*.39,47+power*38)
		var crest := (7+7*power)*pulse
		# Converging sheets give the lance its point. Use the sampled
		# impact as the very end, including at point-blank range.
		for side: int in [-1,1]:
			var w := n*side
			var port := root+w*(16-9*surge)
			var extent := minf(14.,span*.11)
			tri(port-dir*extent,port+w*7,port+dir*extent,Color(IRON,fade),aqua,bright)
			if elite: edge(port,port+dir*extent,bright,2.8)
			var path := PackedVector2Array()
			var steps := 14 if reduced else 30
			for i in steps+1:
				var u := float(i)/steps
				var shaft := root.lerp(b,u)
				var flow := sin(u*14.-age*21.+2.61*side)
				var wave := 1.-smoothstep(.72,1.,u)
				var peak := smoothstep(.28,.76,u)*wave
				var depth := (3.9+flow*1.96)*wave+crest*peak
				var plume := shaft+w*depth
				strip(shaft,plume,Color(PAPER,pulse*.82),Color(BRINE,fade*(.69+.27*flow)),i==0)
				path.append(plume)
			for i in steps:
				edge(path[i],path[i+1],Color(STEAM,fade*(.71+.29*sin(age*21.+i*.46))),1.9)
			if reduced: continue
			var previous := port
			for i in range(1,17):
				var u := i/16.
				var thickness := (11+sin(u*PI*3+side*.52-age*10)*4+7*(1-u)*(1-pulse))*(1-smoothstep(.57,1.,u))
				var q := root.lerp(knee,u)+w*thickness
				edge(previous,q,Color(BRINE,fade*(.47+.31*cos(i*.49-age*16))),2.3)
				previous = q
			if elite:
				var heel := root.lerp(knee,.43+.36*surge)
				var fold := knee+w*(3.+8.*pulse)
				tri(heel,fold,b,Color(BRINE,0),Color(PAPER,.54*fade),Color(BRINE,0))
				edge(heel,fold,Color(BRINE,.7*pulse),1.7)
		edge(root,b,bright,1.9+1.8*pulse)
	if not reduced: halo(b,78+power*38,Color(BRINE,pulse*.73))
	# Curved back-splash. Avoid equal spokes around a false circular hit.
	for side: int in [-1,1]:
		var axis := n*side
		var fall := surge*(37+24*power+7*side)
		var tip := b-dir*fall+axis*(22+31*power)*surge
		var elbow := b+axis*(48+26*power)*surge
		for i in 13:
			var u := i/12.
			var at := b.lerp(elbow,u).lerp(elbow.lerp(tip,u),u)
			var width := 1.+5.*sin(PI*u)
			strip(at-dir*width,at,Color(BRINE,0),Color(BRINE,fade*(1.-.39*u)),i==0)
		if elite:
			# A lifted rim rolls back into the same splash. Unlike a
			# second projectile this never extends through the hull.
			var crest := 11.+surge*(36.+15.*power)
			var center := b-dir*crest+axis*(4.+6.*pulse)
			var curl := PackedVector2Array()
			for j in 15:
				var u := j/14.
				var turn := (.67+1.73*surge)*u
				var wave := dir*cos(turn)+axis*sin(turn)
				var point := center+wave*crest
				var width := 2.+12.*sin(u*PI)
				strip(point-wave*width,point,Color(BRINE,.08*fade),Color(PAPER,fade*(.4+.55*u)),j==0)
				curl.append(point)
			for j in 14: edge(curl[j],curl[j+1],Color(BRINE,.9*fade),3.7)
			var lip := curl[-1]
			tri(lip,lip-dir*11-axis*3,lip-axis*9,bright,aqua,Color(BRINE,.21*fade))
	if reduced: return
	var count := 6+roundi(6*power)
	for i in count:
		var side := -1.0 if i%2 else 1.0
		var speed := .57+.36*cos(i*4.1)
		var d := (-dir).rotated(side*(.41+.93*speed))
		var front := b+d*surge*(26+51*speed+power*22)-dir*(age*age*31)
		var tail := front-d*minf(front.distance_to(b),3+10*pulse)
		tri(tail+n*1.7,tail-n*1.7,front,Color(BRINE,0),aqua,bright)
		disc(front,1.6+speed*1.6,Color(PAPER,fade*.86))

func _homing(f: Dictionary,dir: Vector2,power: float,elite: bool,age: float,reduced: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var n := dir.orthogonal()
	var coal: bool = f.kind==149
	var color := COPPER if coal else STEAM
	var fade := 1-smoothstep(.04,1,age)
	var tip := Color(WHITE if coal else PAPER,fade)
	if f.get("first",false):
		var q := b-dir*minf(float(f.radius),a.distance_to(b))
		var amount := 1.0-pow(1.0-age,2)
		var count := 3 if reduced else (9 if coal else 5)
		if not coal and elite:
			for side: int in [-1,1]:
				var root := q+n*side*(4.+17.*amount)-dir*(8.+21.*amount)
				var flick := root+n*side*13.-dir*(13+amount*14)
				tri(root,flick,root-dir*13,tip,Color(IRON,fade),Color(HONEY,fade))
		if not reduced: halo(q,76 if coal else 49,Color(color,fade*.82))
		if coal:
			var cooling := Color(COPPER,fade)
			disc(q,4+6*fade,tip)
			for side: int in [-1,1]:
				var turn := dir.angle()+PI+side*(.67+amount*.78)
				var width := .38+.35*fade
				arc(q,11+amount*25,cooling,3.4,turn-width,turn+width)
				if elite:
					var axis := Vector2.from_angle(turn)
					var chip := q+axis*(14+amount*42)
					tri(chip-axis*12,chip+axis*6,chip+n*6,cooling,tip,Color(IRON,fade))
					edge(chip,chip-dir*(6+21*age),Color(HONEY,fade),1.8)
		for j in count:
			var d := -dir.rotated(sin(j*4.28+.19)*1.39)
			var at := q+d*(4+amount*(24+power*16+19*cos(j*3.85)))
			var w := d.orthogonal()*fade*(3.4 if coal else 2.1)
			tri(at+w,at-w,at-d*(7+fade*22),tip,Color(color,fade),Color(color,0))
		return
	# Short history segments draw a continuous ribbon. Only the newest
	# segment has a nose. Never draw a stack of apparent missiles.
	if coal:
		var root := a+n*(2.8*sin(a.x*.17+a.y*.14))
		var end := b+n*(2.8*sin(b.x*.17+b.y*.14))
		var spread := (2.8+power*2.7)*fade
		tri(root, end+n*spread,end-n*spread,Color(COPPER,0),Color(COPPER,fade),tip)
		edge(root,end,Color(HONEY,.77*fade),1.4+2.4*fade)
		if age>=.25: return
		if not reduced: halo(b,52+power*30,Color(COPPER,.91))
		for side: int in [-1,1]:
			var lip := b+n*side*8-dir*10
			tri(b+dir*7,lip,b-dir*(38+power*26),tip,COPPER,Color(COPPER,0))
			if elite:
				var shell := b-dir*5+n*side*5
				var roll := dir.angle()+side*(1.79+.26*sin(.094*b.x+.066*b.y))
				arc(shell,10+3*power,HONEY,2.5,roll-.72,roll+.72)
				edge(lip+n*side*3,lip-dir*(12+17*power),COPPER,2.8)
				tri(lip,lip+n*side*6-dir*14,b-dir*(57+24*power),HONEY,COPPER,Color(COPPER,0))
		disc(b,5.6,WHITE)
	else:
		edge(a,b,Color(STEAM,.64*fade),1.6+fade)
		if age>=.25: return
		var tail := b-dir*(15+13*power)
		tri(b+dir*7,tail+n*4,tail-n*4,PAPER,STEAM,IRON)
		for side: int in [-1,1]:
			var fin := tail+(n*side-dir)*(6+power*3)
			tri(b-dir*6,tail,fin,PAPER,IRON,STEAM)
			if elite:
				# One swept control surface per flank and one nose.
				var rudder := fin-dir*(11.+11.*power)+n*side*(4.+7.*power)
				var pivot := b-dir*9+n*side*3
				tri(pivot,rudder,fin,PAPER,IRON,STEAM)
				edge(fin,rudder,HONEY,2.9)
				edge(pivot,rudder,PAPER,1.9)
				if not reduced:
					tri(fin,rudder,rudder-dir*29,Color(STEAM,.79),Color(STEAM,.51),Color(STEAM,0))
			if not reduced:
				var jet := tail+n*side*3
				tri(jet+n*1.9,jet-n*1.9,jet-dir*(13+power*15),PAPER,STEAM,Color(STEAM,0))
		if not reduced: halo(tail,24,Color(STEAM,.65))
