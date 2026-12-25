extends "VectorInk.gd"

const Tool := preload("ImpactArt.gd")
const ICE := Color("92e6ff")
const MINT := Color("b7f67c")
const JADE := Color("6fe5ce")
const HEAT := Color("fa7042")
const BRASS := Color("ffce73")
const WHITE := Color("fff7dc")

static func counter(canvas: Node2D,p: Vector2,v: Vector2,hits: int) -> void:
	for j in 10:
		var axis := v.rotated(j*0.16-0.72)
		canvas.draw_line(p+axis*73,p+axis*85,BRASS if j<hits else Tool.STEEL,4,true)

static func gate(canvas: Node2D,pos: Vector2,t: float,ready: bool) -> void:
	for i in 3:
		var a := TAU*i/3.0+0.5
		var axis := Vector2.from_angle(a)
		Tool.slide(canvas,pos+axis*132,axis.orthogonal(),18,7,JADE,ready,1.0)
		canvas.draw_arc(pos,140,a,a+1.91,30,Color(JADE,0.37),2.5,true)
		if t>0: canvas.draw_arc(pos,140,a,a+1.91*t,30,JADE,3.6,true)

static func stores(canvas: Node2D,p: Vector2,v: Vector2,ice: int,fuel: int) -> void:
	for i in mini(2,ice):
		var pt := p+v.orthogonal()*(21 if i else -21)+v*36
		blade(canvas,pt-v*17,v,34,7,ICE)
	for i in mini(2,fuel):
		Tool.slide(canvas,p+v.orthogonal()*(35 if i else -35)-v*13,v,19,7,HEAT,false,0.94)

static func blade(canvas: Node2D,p: Vector2,d: Vector2,h: float,w: float,col: Color) -> void:
	if h<0.5 or w<0.1 or d.is_zero_approx(): return
	var n := d.orthogonal()*w
	var a := p+d*h*0.29
	var b := p+d*h
	canvas.draw_colored_polygon(PackedVector2Array([p,a+n,b,a-n]),col)
	canvas.draw_colored_polygon(PackedVector2Array([p,a+n,b]),Color(WHITE,0.37*col.a))

static func burst(canvas: Node2D,p: Vector2,r: float,col: Color,n: int,t: float) -> void:
	var push := 1-pow(1-t,3)
	var fade := 1-smoothstep(0.25,1,t)
	for j in n:
		var d := Vector2.from_angle(j*2.4)
		var a := p+d*r*push*(0.59+0.31*sin(73.18*j))
		blade(canvas,a,d,r*(0.08+0.19*absf(cos(j*43.1)))*fade,1.9,Color(col,fade))

static func chain(canvas: Node2D,a: Vector2,b: Vector2,elite: bool,fade: float) -> void:
	var v := a.direction_to(b)
	if v.is_zero_approx(): return
	var w := v.orthogonal()
	var count := clampi(roundi(a.distance_to(b)/29),1,72)
	var last := a
	for j in range(1,count+1):
		var q := a.lerp(b,float(j)/count)
		for s: int in [-1,1]:
			var n := w*s
			canvas.draw_line(last+n*7,q-n*7,Color(JADE,fade),3.3,true)
			canvas.draw_line(last+n*8,q+n*8,Color(BRASS if elite else ICE,fade),1.6,true)
		last = q
	for s: int in [-1,1]:
		var q := a+w*36*s
		Tool.slide(canvas,q,-v,21,8,JADE,elite,fade)
		blade(canvas,q-w*29*s,w*s,34,7,Color(BRASS,fade))

static func colony(canvas: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var p: Vector2 = f.a
	if f.has("target") and f.target.hp>0: p = f.target.p
	var grow := smoothstep(0,0.34,t)
	var fade := 1-smoothstep(0.55,1,t)
	var r := minf(92,f.radius)
	for j in 8:
		var d := Vector2.from_angle(f.axis.angle()+TAU*j/8)
		var root := p+d*(r-6)
		var joint := root+(d*(24+17*grow)+d.orthogonal()*11)*grow
		canvas.draw_line(root,joint,Color(MINT,fade),2.8,true)
		for i in (2 if f.petals==16 else 1):
			var end := joint+d.rotated(0.56-i*1.1)*(25*grow)
			canvas.draw_line(joint,end,Color(MINT,fade),2.6,true)
			blade(canvas,end,d,20*fade,8*grow,Color(BRASS.lerp(MINT,t),fade))
	if not steady: burst(canvas,p,r+65,MINT,19,t)

static func blackout(canvas: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var p: Vector2 = f.a
	var fade := 1-smoothstep(0.78,1,t)
	var r := float(f.radius)+18
	for j in 4:
		var d := Vector2.from_angle(PI/4+j*PI/2)
		var n := d.orthogonal()
		var q := p+d*(r+(0.0 if steady else 28*(1-smoothstep(0,0.09,t))))
		canvas.draw_polyline(PackedVector2Array([q-d*19-n*18,q,q-d*19+n*18]),Color(ICE,fade),3,true)
	for s: int in [-1,1]:
		var top := p+Vector2(s*5,-r-8)
		canvas.draw_line(top,top+Vector2.UP*17,Color(WHITE,fade),5,true)
	canvas.draw_arc(p,r,-PI/2,-PI/2+TAU*(1-t),54,Color(ICE,0.83*fade),2,true)

# Heavy impacts use one local triangle batch per viewport. The age and
# launch state are shared with LiveView. Never use render time or the RNG.
const STEEL := Color("65829a")
const BED := Color("122236")
const OXIDE := Color("67272a")
const WATER := Color("3da3c4")

func project(f: Dictionary,t: float,steady: bool) -> void:
	var level := clampf(f.get("layers",0)/120.,0,1)
	var elite: bool = f.get("petals",0)==2
	match int(f.kind):
		87: _orbit(f,t,level,elite,steady)
		90: _tremor(f,t,elite,steady)
		95: _silence(f,t,elite,steady)
		96: _rail(f,t,level,elite,steady)
		98: _lightning(f,t,elite,steady)
		101: _anneal(f,t,level,elite,steady)
		107: _furnace(f,t,elite,steady)
		150: _frost(f,t,level,elite,steady)
		151: _jet(f,t,level,elite,steady)

func _chip(a: Vector2,b: Vector2,r: float,tone: Color,shade: Color,light: Color) -> void:
	var d := b-a
	var w := d.normalized().orthogonal()*r
	var j := a+d*.43
	tri(a,j+w,b,shade,tone,light)
	tri(a,j-w,b,shade,shade,tone)
	edge(j+w,b,light,1.4)

# A single bright face on a dark shoulder. Width is independent from stroke.
func _jaw(q: Vector2,d: Vector2,w: float,depth: float,tone: Color,fade: float,inlay: bool) -> void:
	var n := d.orthogonal()
	var dark := Color(BED,fade)
	var metal := Color(STEEL,fade)
	var face := Color(tone,fade)
	var rim := Color(WHITE,.91*fade)
	var heel := q+d*depth
	for sign_: int in [-1,1]:
		var wing := n*w*sign_
		var cheek := q+wing
		var cap := cheek+d*depth*.34
		var back := heel+wing*.64
		tri(q,cheek,cap,face,rim,metal)
		tri(q,cap,back,dark,metal,dark)
		tri(q,back,heel,dark,dark,metal)
		edge(cheek,cap,rim,1.8)
		edge(cap,back,face,2)
		if inlay: edge(q+d*depth*.29+wing*.63,heel+wing*.25,face,2.9)
	edge(q-n*w,q+n*w,face,4.4)
	edge(q-n*w*.8,q+n*w*.8,rim,1.6)
	edge(q+d*depth*.3,heel,metal,2.5)

# On contact the rim and a short cross-cut indicate the full damage.
# Only the foundry's machinery continues to move. Leave a clear central
# aperture after the contact flash so the target and its reticle reappear.
func _furnace(f: Dictionary,t: float,elite: bool,steady: bool) -> void:
	var p: Vector2 = f.a
	var r: float = f.radius
	var full: bool = f.get("first",false)
	var hot := 1.-smoothstep(.10,.49,t)
	var strike := 1.-smoothstep(.018,.17,t)
	var close := smoothstep(-.08,.162,t)
	var release := smoothstep(.205,.83,t)
	var fade := 1.-smoothstep(.39,.915,t)
	var scale := .68 if steady else 1.
	var orange := Color(HEAT,fade)
	var copper := Color(BRASS,fade)
	var shoulder := r*(.76-.49*close+.39*release)
	var vents := smoothstep(.08,.21,t)*(1.-smoothstep(.22,.7,t))
	arc(p,r-1,Color(HEAT,(.35+.46*hot)*fade),2)
	if not steady:
		halo(p,150*strike+46,Color(HEAT,strike*.73))
		edge(p-Vector2(87,0)*strike,p+Vector2(87,0)*strike,Color(WHITE,strike),6)
	for j in 5:
		var angle := TAU*j/5-.38
		var d := Vector2.from_angle(angle)
		var n := d.orthogonal()
		var q := p+d*shoulder
		var side := 1 if j%2 else -1
		arc(p,r-7,Color(BRASS,.78*fade),3.4,angle-.16,angle+.16)
		if full:
			# The fixed rail and travelling piston are separate pieces.
			for k: int in [-1,1]:
				var foot := n*k*13
				var base := p+d*(r-12)+foot
				var tip := q+d*41+foot
				edge(base,tip,Color(BED,.72*fade),4.)
				edge(base,tip,Color(BRASS,fade*.54),1.8)
				edge(base,base-d*16,copper,3.5)
			for i in 3:
				var notch := q+d*(43+7*i)
				edge(notch-n*10,notch+n*10,Color(orange,.79*fade),3.)
		var width := (26. if elite else 21.) if full else (18. if elite else 14.)
		_jaw(q,d,width,38 if full else 27,BRASS,fade,elite)
		if steady: continue
		var vent := d.rotated(PI/5)
		var w := vent.orthogonal()
		if full and vents>.001:
			var length := r*(.28+.58*smoothstep(.09,.43,t))
			var base := p+vent*(31+release*52)
			var nozzle := base+vent*minf(length*.3,29.)
			var head := p+vent*length+w*side*(5+14*t)
			var rim := Color(BRASS,vents*.9)
			var beam := Color(WHITE,vents)
			tri(base,nozzle+w*15,head,beam,rim,Color(HEAT,0))
			tri(base,nozzle-w*10,head,rim,orange,Color(OXIDE,0))
			tri(base,nozzle+w*5,head,beam,beam,Color(BRASS,.18*vents))
			halo(nozzle,53,Color(HEAT,.58*vents))
		# Irregular flights retain the impulse direction, then cool separately.
		for i in (8 if full else 3):
			var k := i+j*29
			var age := clampf((t-.046-.04*sin(k*31.9))*1.25,0.,1.)
			var dir := vent.rotated(sin(1.72*k*k)*.33)
			var at := p+dir*r*(.22+(.56+.18*sin(5.13*k))*age*(2.-age))+w*sin(k*23.8)*age*age*40
			var lit := smoothstep(0.,.09,age)*(1.-smoothstep(.42+.12*sin(3*k),1.,age))
			var temper := Color(BRASS.lerp(HEAT,age),lit)
			if i%3:
				edge(at,at-dir*(6+28*(1.-age)),temper,1.5+absf(cos(k)))
			else:
				var spin := dir.rotated(age*(6+(.7*i)))
				_chip(at-spin*9,at+spin*11,4.6,temper,Color(OXIDE,lit),Color(BRASS,lit*(1.-age)))
	if strike>0.:
		disc(p,(10+18*strike)*scale,Color(WHITE,strike*scale))
	if full and not steady and vents>.001:
		arc(p,shoulder-8,Color(HEAT,.61*vents),4.6)

# A hot track cools from both ends and keeps its six-unit collision radius.
func _rail(f: Dictionary,t: float,k: float,elite: bool,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var w := v.orthogonal()
	var length := a.distance_to(b)
	if length<1: return
	var pressure := (1.-t)*(1.-t)
	var fade := 1.-smoothstep(.82,1.,t)
	var flank := Color(OXIDE.lerp(HEAT,.21+.56*pressure),fade)
	var n := clampi(ceili(length/18),2,92)
	edge(a,b,flank,12)
	for j in n+1:
		var u := float(j)/n
		var pt := a.lerp(b,u)
		var melt := (1.-smoothstep(.05,1.02,t+.11*cos(8.36*j)+.28*absf(2.*u-1.)))*fade
		var scale := 1.6+3.*melt
		var tip := pt+w*sin(j*24.87)*1.3
		strip(tip-w*scale,tip+w*scale,Color(BRASS,melt),Color(HEAT,.86*melt),j==0)
	edge(a,b,Color(WHITE,pressure*.82),2.)
	for i in n:
		var u := (i+.5)/n
		var pt := a.lerp(b,u)
		var cooldown := clampf(1.22-t+.21*sin(37.2*i)-absf(u-.5)*.43,0.,1.)*fade
		var d := w*(-1 if i%2 else 1)
		var creep := v*minf(7.,length/(2*n))
		var vein := Color(BRASS.lerp(WHITE,k*.47),cooldown)
		edge(pt-creep+d*4,pt+creep*.65+d*1.6,vein,2.5)
		if elite:
			edge(pt-creep*.56-d*4,pt+creep-d*3,vein,2.1)
			if i%3==0: edge(pt-creep+d*9,pt+creep+d*8,Color(HEAT,.66*cooldown),2.)
		if steady or i%3==1: continue
		var age := fposmod(t*1.49+i*.613,1.)
		var position := pt+d*age*(9+19*k+10*sin(i*3.173))-v*(age*age*18)
		var glitter := sin(age*PI)*cooldown
		edge(position,position+d*5.*(1.-age)-v*5,Color(HEAT,glitter),2.)
		if elite and i%4==0: halo(pt,27+13*k,Color(HEAT,pressure*.46))

# Keep the discharge anchored to the two physical contacts. The same
# channel is lit twice. Forks remain short and never target another hull.
func _lightning(f: Dictionary,t: float,elite: bool,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var w := v.orthogonal()
	var span := a.distance_to(b)
	var k := minf(1.,span/235.)
	var seed_ := (int(f.end)%73)*.933
	var lead := 1.-smoothstep(.035,.32,t)
	var flick := 0. if steady else .62*smoothstep(.22,.34,t)*(1.-smoothstep(.35,.57,t))
	var heat := lead+flick
	var fade := 1.-smoothstep(.18,.89,t)
	var height := k*(.54 if steady else 1.)*(.59+.41*fade)
	var charge := Color(ICE,.86*fade)
	var core := Color(WHITE,.44*fade+.56*heat)
	halo(b,55+49*heat,Color(ICE,heat*(.28 if steady else .65)))
	disc(b,4+7*heat,core)
	if span<2: return
	var steps := clampi(ceili(span/9.),16,57)
	var prev := a
	for j in range(1,steps+1):
		var f1 := float(j)/steps
		var f2 := f1+sin(8.781*j*j+seed_)*.39/steps
		var bend := 12*sin(seed_+15.93*f2)+9*sin(4.53*j+seed_)+10.5*sin(j*j*5.433+seed_)+3*sin(t*18.+j*13.41)
		var pos := a.lerp(b,f2)+w*bend*sin(f1*PI)*height if j!=steps else b
		var thick := 1.4+1.8*heat+absf(sin(seed_+j*3.739))*.95
		edge(prev,pos,Color(WATER,.18*fade+.22*heat),thick+6.)
		edge(prev,pos,charge,thick+2.)
		edge(prev,pos,core,thick)
		if not steady and j%3==1 and j<steps-1:
			var d := w*(1 if sin(j*.931+seed_)>0 else -1)
			var limb := (d+v*cos(5.41*j)*.94).normalized()
			var length := (24+12*sin(j*2.29)+17*int(elite))*height
			var opacity := fade*(.45+.46*heat)
			var tip := pos
			for i in 5:
				var dir := limb.rotated(sin(j*7.35+i*i*21.16)*.74)
				var next := tip+dir*(length*.25)
				edge(tip,next,Color(ICE,(1.-i*.126)*opacity),2.55-i*.29)
				if elite and i==2:
					var side := limb.rotated(.87)
					edge(tip,tip+side*17*height,Color(ICE,.54*opacity),1.6)
				tip = next
		prev = pos
	if steady: return
	for j in (11 if elite else 7):
		var d := -v.rotated(sin(19.37*j+seed_)*1.33)
		var at := b+d*(4+(21+42*absf(cos(1.37*j)))*t*(2.-t))
		edge(at,at+d*(4+14*heat),Color(BRASS if elite and j%3==1 else ICE,fade),1.9)
	if heat>.03: edge(b-w*heat*37,b+w*heat*37,core,2.6)

# One continuous pressure column with a tapered internal train of
# compression cells. Never let flame tongues cross the swept end cap.
func _jet(f: Dictionary,t: float,k: float,elite: bool,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var length := a.distance_to(b)
	if length<.1: return
	var v := a.direction_to(b)
	var w := v.orthogonal()
	var r: float = f.radius
	var fade := 1.-smoothstep(.31,.92,t)
	var hot := 1.-smoothstep(.12,.64,t)
	var peel := smoothstep(.08,.85,t)
	var core := length*(1.-.36*peel)
	var cap := v.angle()
	var speed := .73 if steady else 1.
	# Keep the translucent casing at the collision radius and close its
	# distal end with a graded fan. The flame can taper without a black slit.
	edge(a,b,Color(HEAT,.19*fade),r*2)
	arc(b,r,Color(BRASS,.81*fade),1.8,cap-PI/2,cap+PI/2)
	var prev := b+v.rotated(-PI/2)*r
	for j in range(1,15):
		var point := b+v.rotated(-PI/2+PI*j/14.)*r
		tri(b,prev,point,Color(BRASS,.79*fade),Color(HEAT,.22*fade),Color(HEAT,.22*fade))
		prev = point
	for side: int in [-1,1]:
		var n := w*side
		for j in 73:
			var u := j/72.
			var f1 := sin(u*PI)
			var travel := 25.*u-t*23.*speed
			var curl := sin(travel)+.56*sin(2.96*travel+side*.79)+.32*sin(7.71*travel+11*side)
			var outer := r*(.74+(.28+.075*k)*f1*curl)*(1.-.37*peel)
			var pos := a.lerp(b,u)
			var edge_ := pos+n*outer
			var swell := (1.-smoothstep(.76,1.,u))*(.59+.37*sin(travel*.42))
			strip(pos,edge_,Color(BRASS,(.49+.35*hot)*fade),Color(HEAT,(.15+.54*swell)*fade),j==0)
		# A transparent outer filament convects faster than the pressure cells.
		for j in 57:
			var u := j/56.
			var roll := sin(17.4*u-t*22*speed+side*3.7)
			var curl := cos(47.*u-t*31*speed+side)
			var h := (r*.61+7.8*roll+5.4*curl)*sin(u*PI)
			var foot := a.lerp(b,u)+n*(h+r*.41)
			var f2 := sin(u*PI)
			strip(foot,foot+n*(9+4*curl)*f2,Color(WHITE,f2*.39*hot),Color(HEAT,0),j==0)
		for j in 49:
			var u := j/48.
			var q := a+v*(u*core)
			var diamond := 1.-absf(fposmod((u*(4.25+1.5*int(elite))-t*1.74)*2.,2.)-1.)
			var fall := 1.-smoothstep(.77,1.,u)
			var spread := (2.8+13.*diamond+.91*sin(t*8+j))*fall
			var apex := q+n*spread
			strip(q,apex,Color(WHITE,hot),Color(BRASS,.69*hot),j==0)
		if not steady:
			for j in 13:
				var phase := fposmod(t*(.58+.23*sin(j))+.371*j+.29*side,1.)
				var root := a+v*phase*length
				var slip := sin(PI*phase)
				var drift := slip*(14+18*k+9*cos(j*1.87))
				var h := minf((1.-phase)*length,33+64*k+26*sin(j*34.1+side))
				var start := root+n*(r*.56)
				var base := start+v*(h*.36)+n*(drift*.58)
				var tip := start+v*h+n*drift*(.67+.45*sin(t*13.+4.6*j))
				var rim := Color(HEAT,fade*slip*.73)
				tri(start,base,tip,Color(BRASS,fade*slip),rim,Color(HEAT,0))
				edge(start,base,Color(BRASS,.54*slip*fade),1.6)
		for j in 3:
			var slot := a+n*(r+4)+v*(4+12*j)
			edge(slot,slot+v*6+n*6,Color(HEAT,fade),4.1)
			edge(slot,slot+v*5,Color(WHITE,fade),2.1)
	edge(a,a+v*core,Color(WHITE,hot*.91),4.6+2.8*k)
	if not steady:
		halo(b-v*11,53,Color(HEAT,.64*hot))
		edge(b-v*19,b+v*12,Color(BRASS,.55*fade),3.8)
	halo(a,71,Color(BRASS,.55*hot))
	for p: Vector2 in f.contacts:
		halo(p,64,Color(HEAT,.66*hot))
		for i in (4 if steady else 10):
			var d := -v.rotated(1.72*sin(i*7.832))
			var tip := p+d*(13+t*(50+25*sin(i*4.061)))
			edge(tip,tip+d*(7+11*hot),Color(BRASS,fade),1.9)

# Crystals nucleate on the cold beam and detach in asymmetric clusters.
func _anneal(f: Dictionary,t: float,k: float,elite: bool,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var n := v.orthogonal()
	var length := a.distance_to(b)
	var fade := 1.-smoothstep(.21,.96,t)
	var hot := 1.-smoothstep(.015,.35,t)
	var blue := Color(ICE,fade)
	var pearl := Color(WHITE,fade)
	edge(a,b,Color(WATER,.41*fade),12.)
	edge(a,b,blue,6.)
	edge(a,b,pearl,2.4)
	var total := clampi(ceili(length/96.),1,23)
	for j in total:
		var at := a.lerp(b,(j+.34+.18*sin(j*5.87))/total)
		var d := n*(-1 if j%2 else 1)
		var loose := smoothstep(.24+.13*cos(63.1*j),1.,t)
		var root := at+d*(3+loose*17)
		var tip := root+(d*.81-v*.58)*(13+19*k+6*cos(1.78*j))*(1.-loose*.45)
		var tint := Color(JADE.lerp(ICE,hot),.75*fade)
		_chip(root,tip,5.6,tint,Color(WATER,.51*fade),pearl)
		if elite:
			var split := root.lerp(tip,.43)
			_chip(split,split+d*7-v*18,3.8,blue,Color(WATER,.61*fade),pearl)
			edge(root+n,root+v*(11+11*k),tint,2.6)
		if not steady:
			var scale := k*5+3
			var pos := at+v*19-d*(6+28*t)
			_chip(pos,pos+v*scale+d*4,2.8,blue,Color(WATER,.53*fade),pearl)
	for p: Vector2 in f.contacts:
		halo(p,46+51*hot,Color(ICE,hot*.57))
		for side: int in [-1,1]:
			var axis := n*side
			var at := p+axis*(6+14*t)
			_chip(at,at+axis*(21+16*k)-v*9,5.9,blue,Color(WATER,.69*fade),pearl)
			if not steady: edge(at,at+axis*(17+18*t)+v*(8+14*t),blue,2.1)

func _tremor(f: Dictionary,t: float,elite: bool,steady: bool) -> void:
	var p: Vector2 = f.a
	var fade := 1.-smoothstep(.39,1.,t)
	var burst_ := 1.-pow(1.-t,3.)
	var jade := Color(MINT,fade)
	var r: float = f.radius
	arc(p,r-1,Color(JADE,fade*.51),2.)
	for j in 10:
		var a := j*TAU/10
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var root := p+v*(57+11*burst_)
		var on: bool = j<int(f.slots)
		var tone := jade if on else Color(STEEL,.8*fade)
		var lit := Color(WHITE,.93*fade) if on else tone
		edge(root,root+v*16,Color(BED,fade),7)
		edge(root,root+v*15,tone,3.8)
		edge(root-n*7,root+n*7,lit,2.4)
		for m in (2 if f.first else 1):
			var pos := (68+(r-73)*burst_)-m*26
			var center := p+v*pos
			var peak := fade*(.49 if m else .8)
			var radius := pos-6
			var spread := .225-.05*m
			arc(p,radius,Color(JADE,.43*peak),9.,a-spread,a+spread)
			arc(p,pos,Color(MINT,peak),3.7,a-spread,a+spread)
			for side: int in [-1,1]:
				var lip := p+v.rotated(side*spread)*pos
				var toe := lip-v*11
				edge(toe,lip,lit,2.)
				if elite:
					var cut := center-n*side*3.
					edge(cut,cut-v*9+n*side*9,tone,2.6)
					edge(toe,toe-n*side*5,tone,2.1)
		if elite and not steady:
			var chip := root+v*(22+56*burst_)+n*(8*sin(j*3.51))
			_chip(chip-v*9,chip+n*7,3.4,jade,Color(BED,.54*fade),lit)

# The two cooldowns read on a single- or double-sprung shutter. Cleared
# bullets fracture at their sampled position, with no travelling hit front.
func _silence(f: Dictionary,t: float,elite: bool,steady: bool) -> void:
	var p: Vector2 = f.a
	var fade := 1.-smoothstep(.33,1.,t)
	var close := smoothstep(0.,.31 if elite else .48,t)
	var cold := Color(ICE,fade)
	for j in 4:
		var a := j*PI/2.+.24+(.52*close if not steady else 0.)
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var r := 82.-23*close
		var q := p+v*r
		arc(p,r,Color(BED,fade),8.,a-.36,a+.36)
		arc(p,r,cold,2.8,a-.36,a+.23)
		_chip(q+n*17,q-n*23,6,cold,Color(STEEL,fade),Color(WHITE,fade))
		if elite:
			arc(p,r+12,Color(JADE,fade),2.8,a-.31,a+.32)
			edge(q+v*7+n*17,q+v*15+n*11,Color(WHITE,fade),2.8)
	var index := -1
	for q: Vector2 in f.contacts:
		index += 1
		var d := q.direction_to(p)
		var n := d.orthogonal()
		var jitter := sin(3.314*index)
		var travel := minf(24,q.distance_to(p)*.12)*(1.-pow(1.-t,3))
		var opacity := fade*(1.-smoothstep(.28,.91,t+.13*jitter))
		var face := Color(ICE,.85*opacity)
		# The two halves unzip sideways, then fade where they were cut.
		# Do not align them into a chevron resembling an incoming round.
		for side: int in [-1,1]:
			var tip := q+d*(travel*.41+jitter*3*side)+n*side*(4+(17+8*jitter)*t)
			var tear := n.rotated(jitter*1.94+side*3.4*t)
			var weight := 3.+2*cos(index*2.13+side)
			tri(tip-tear*weight,tip+tear*6.,tip+tear.orthogonal()*4.7,face,Color(WHITE,opacity),Color(WATER,opacity*.59))
			if not steady: edge(tip,tip-d*(5.+9.*t),Color(ICE,.46*opacity),1.5)
		if not steady:
			edge(q-d*5,q+d*(13+travel*.7),Color(WHITE,.61*opacity),1.62)

func _orbit(f: Dictionary,t: float,k: float,elite: bool,steady: bool) -> void:
	var fade := 1.-smoothstep(.43,1.,t)
	var p: Vector2 = f.a
	var green := Color(JADE,fade)
	var metal := Color(STEEL,fade)
	var sun := Color(BRASS,fade)
	if not f.radius:
		var w := p.direction_to(f.b).orthogonal()
		for side: int in [-1,1]:
			var prev := p
			for i in range(1,26):
				var u := i/25.
				var tip := p.lerp(f.b,u)+w*sin(PI*u)*side*(40+57*k)*(1-.6*t)
				edge(prev,tip,Color(JADE,fade*.66),2.4)
				if absf(u-t*1.5)<.08: edge(prev,tip,sun,3.)
				prev = tip
		return
	var push := smoothstep(-.04,.23,t)
	var release := smoothstep(.255,.9,t)
	arc(p,f.radius-1,Color(JADE,fade*.52),2)
	for j in 3:
		var a := TAU*j/3+.29+(.38*push-.22*release if not steady else 0.)
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var r := 172-105*push+95*release
		var q := p+v*r
		for i in 3:
			var shift := .29*i
			var radius := r+18*i+11
			var span := .49+.15*k-.083*i
			arc(p,radius,Color(BED,fade),7.,a-span-shift,a+span-shift)
			arc(p,radius,green if i==0 else metal,3.,a-span-shift,a+span-shift)
			arc(p,radius+1,sun,2.4,a+span-shift-.13,a+span-shift)
		# A tangential sliding collar, distinct from the furnace pistons.
		var sweep := .27+.17*k
		var weight := 8.5+3.2*k
		for i in 14:
			var u := i/13.
			var d := v.rotated((u*2.-1.)*sweep)
			var width := weight*(.29+.71*sin(PI*u))
			var bevel := Color(WHITE.lerp(JADE,u),fade*(.87+.12*sin(8.*u)))
			strip(p+d*(r-width),p+d*(r+width),Color(BED,fade),bevel,i==0)
		arc(p,r-weight*.7,green,2.,a-sweep*.63,a+sweep*.63)
		var pivot := q-n*(8-10*push)
		disc(pivot,10.8,Color(BED,fade))
		arc(pivot,8.6,sun,2.5)
		disc(pivot,4.2,green)
		edge(pivot+v*10,pivot+v*21,sun,2.7)
		if elite:
			for i in 6:
				var d := v.rotated((i-2.5)*.094)
				edge(p+d*(r+22),p+d*(r+27),sun,2.2)
			arc(p,r+29,green,2.5,a-.29,a+.29)
		for side: int in [-1,1]:
			var wing := v.rotated(sweep*side)
			var tip := p+wing*r
			var toe := p+v.rotated((sweep+.15)*side)*(r+21)
			_chip(tip,toe,6.5,green,metal,sun)
			if not steady:
				edge(tip,tip+n*side*(19+25*t),Color(JADE,.41*fade),2.)
		var angle := a+.19*release
		arc(p,f.radius-8,green,3.,angle-.36,angle+.36)
		if not steady:
			for i in 9:
				var d := v.rotated(sin(i*6.883+j)*.83)
				var at := p+d*(33+164*(1.-pow(1.-t,3))*(.6+.39*sin(8.23*i)))
				edge(at,at+d*(8+21*fade),sun if i%3==1 else green,1.8)
	var hit := 1.-smoothstep(.04,.31,t)
	halo(p,68+57*hit,Color(JADE,hit*.69))
	disc(p,15*hit,Color(WHITE,hit))

func _frost(f: Dictionary,t: float,k: float,elite: bool,steady: bool) -> void:
	var p: Vector2 = f.a
	var r: float = f.radius
	var ring := 1.-smoothstep(.47,1.,t)
	var hit := 1.-smoothstep(.02,.32,t)
	arc(p,r-1,Color(ICE,.67*ring),2.)
	halo(p,95+hit*82,Color(ICE,.43*hit))
	disc(p,12+hit*14,Color(WHITE,.78*hit))
	for j in 12:
		var seed_ := j*17.041
		var a := TAU*j/12+.08*sin(seed_)
		var v := Vector2.from_angle(a)
		var w := v.orthogonal()
		var rise := smoothstep(-.06,.19+.07*cos(seed_),t)
		var shear := smoothstep(.33+.14*cos(j*4.72),.84,t)
		var melt := 1.-smoothstep(.49+.14*sin(seed_),.965,t)
		var length := (56+55*k)*(1.-.27*cos(j*2.14))*(1.-.63*shear)
		var axis := v.rotated(.15*sin(seed_+3)+shear*.43*sin(7.13*j))
		var tip := p+v*(38+(r-53-15*sin(seed_))*rise)
		var base := tip-axis*minf(length*rise,p.distance_to(tip)-28)
		var width := (6.+8.*k+3.6*cos(j*26.148))*rise*melt
		var lit := Color(WHITE,melt)
		var glass := Color(ICE,.78*melt)
		var shadow := Color(WATER,.46*melt)
		var cut := base.lerp(tip,.4)+w*width
		_chip(base,tip,width,glass,shadow,lit)
		edge(base,cut,Color(ICE,.86*melt),2.)
		if elite:
			var plane := base.lerp(tip,.69)-w*width*.58
			tri(base,cut,plane,Color(BED,.5*melt),Color(ICE,.5*melt),Color(WHITE,.4*melt))
			edge(plane,cut,Color(WHITE,.9*melt),2.)
		if steady: continue
		var joint := base.lerp(tip,.31)-v*4+w*(shear*17)
		var side := axis.rotated((.54+shear*.45)*(-1 if j%2 else 1))
		_chip(joint,joint+side*(15+.23*length)*rise,width*.46,glass,shadow,lit)
		for i in 2:
			var b := tip-axis*(i*11+9)+w*((22+33*shear)*(1-i*2))
			edge(b,b-side.rotated(i)*melt*(7+6*k),glass,2.2)

# Trace a thin receding water sheet rather than drawing another set of
# point projectiles. The wave tapers before it reaches the pilot.
func undertow(f: Dictionary,t: float,steady: bool) -> void:
	var p: Vector2 = f.a
	var full: bool = f.get("first",false) and not steady
	var fade := 1.-smoothstep(.38,1.,t)
	for j in 7:
		var v := Vector2.from_angle(j*TAU/7+.21)
		var a := v.angle()+t*.56
		var r := 54+98*(1.-pow(1.-t,4))
		arc(p,r,Color(JADE,.7*fade),3.4,a,a+.52)
		if full: arc(p,r-6,Color(ICE,.83*fade),1.9,a+.16,a+.56)
	if not full: return
	var index := -1
	for q: Vector2 in f.contacts:
		index += 1
		var offset := q-p
		var span := offset.length()
		if span<66: continue
		var v := offset/span
		var n := v.orthogonal()
		var u := clampf((t-minf(.25,span*.00028))*1.48,0,1)
		var splash := 1.-smoothstep(.06,.37,u)
		var a := .65+.23*sin(index*8.81)
		if splash>0:
			for side: int in [-1,1]:
				var tail := q+n*side*(8+u*39)
				edge(q-v*9,tail+v*8,Color(JADE,splash*.9),2.6)
		var life := smoothstep(0,.15,u)*(1.-smoothstep(.39,.94,u))
		if life<.01: continue
		var first := u*(1.-.17*u)
		var s := 1.88+sin(index*1.83)*.33
		var tip := p+v.rotated(s*first*first)*(span-(span-65)*first)
		var tangent := (tip-p).normalized().orthogonal()
		var width := 5.+7.*a
		var head := Color(ICE,life*.93)
		var count := 7 if index<48 else 3
		for j in count+1:
			var ratio := j/float(count)
			var x := first*(1.-ratio*.69)
			var d := v.rotated(s*x*x)
			var at := p+d*(span-(span-65)*x)
			var side := d.orthogonal()*width*(1.-.73*ratio)*(.82+.27*sin(ratio*4.83+u))
			strip(at-side,at+side,Color(JADE,life*(1.-ratio)),Color(WATER,life*(1.-ratio)*.37),j==0)
		var normal := (tip-p).normalized()
		var front := normal.rotated(-.35-.41*u)
		var curl := tip+front*(width*.4)
		var angle := -front.angle_to(Vector2.RIGHT)
		arc(curl,width*.93,head,2.2,angle+1.23,angle+3.99)
		if index<48:
			arc(curl,width*.67,Color(JADE,life*.75),2.,angle+1.86,angle+3.74)
			var foam := curl-tangent*width
			edge(foam,foam+normal*9-tangent*3,Color(ICE,life*.64),1.65)
			var drop := curl-front*width+tangent*6
			edge(drop,drop+tangent*3+normal*3,head,1.7)
