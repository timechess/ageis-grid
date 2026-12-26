extends "res://src/render/bosses/Ink.gd"

const METAL := Color("37587d")
const JADE := Color("2fb795")
const LILAC := Color("9451dc")
const EMBER := Color("c84639")
const BRASS := Color("b37a40")
const FUCHSIA := Color("ac3b70")

# The snare and the rail commit to a predicted bearing, not the last
# position of the pilot. Keep those hulls aligned with the locked rails.
static func bearing(u: Unit) -> float:
	if u.k in ["p","s","v"] and u.cd<=74 and not u.disruption and not u.lock.is_zero_approx():
		return u.lock.angle()
	return u.face.angle()

func _axle(p: Vector2,r: float,ink: Color) -> void:
	disc(p,r+2,BLACK)
	arc(p,r,ink,2.1)
	disc(p,r*0.51,BRASS)
	edge(p+X*r*0.51,p-X*r*0.51,IVORY,1.5)

func _core(p: Vector2,tone: Color,trim: Color,wind: float) -> void:
	disc(p,16,BLACK)
	arc(p,14,GOLD,1.7)
	for j: int in [-1,1]:
		var n := Y*j
		tri(p+n*10-X*6,p+n*20,p+n*10+X*6,BRASS,trim,GOLD)
		edge(p+n*9-X*7,p+n*9+X*7,tone,2.2)
	lamp(p,5.2+1.2*wind,tone)
	edge(p-X*11,p+X*11,Color(trim,0.72),1.6)

func draw(canvas: CanvasItem, u: Unit, clock: float) -> void:
	c = canvas
	t = clock
	var wind := smoothstep(-40,-5,u.cd)*(1.0-smoothstep(0,74,u.cd)) if not u.disruption else 0.0
	var trim := WHITE if u.flash else IVORY
	match u.k:
		"p": _pincer(u,wind,trim)
		"c": _looking_glass(u,wind,trim)
		"v": _sail(u,wind,trim)
		"s": _lance(u,wind,trim)
		"r": _choir(u,wind,trim)
	flush()

# Jaws open onto the two lines of the vise and fold across the bow on
# approach. In the recovery pose the linkage is back behind the eye.
func _pincer(u: Unit,wind: float,trim: Color) -> void:
	var jaw := wind*smoothstep(-25,0,u.cd)
	var punch := 1.0 if u.ray>0 else 0.0
	var heat := GOLD.lerp(CHERRY,wind)
	for side: int in [-1,1]:
		var n := Y*side
		var heel := -X*45+n*14
		var lug := -X*17+n*(26+jaw*5)
		var brow := X*(8+jaw*12)+n*(39+jaw*13)
		var throat := X*(26+jaw*8)+n*(17+jaw*15)
		var tip := X*(53+5*jaw+7*punch)+n*(13+18*jaw-6*punch)
		tri(heel+n*5,heel-n*5,heel-X*(23+punch*66),heat,WHITE,Color(FLARE,0))
		plate(-X*57+n*31,lug+n*12,Z,heel-n*7,METAL,trim)
		plate(heel-X*4,lug+n*2,X*9,-X*9-n*6,EMBER,FLARE)
		edge(heel+n*10,throat,BLACK,8)
		edge(heel+n*10,throat,BRASS,4.4)
		edge(heel+n*10,lug,GOLD,2.5)
		plate(tip,brow,lug,throat,EMBER,trim)
		plate(tip-X*5+n*3,brow+n*3,lug+n*7,throat,BRASS,GOLD)
		plate(tip+X*3,tip-X*16+n*11,throat,tip-X*6-n*2,EMBER,trim)
		plate(brow+X*3,lug+n*15,lug-X*18,lug-n*8,EMBER,trim)
		edge(throat,tip,BLACK,4.6)
		edge(throat,tip,heat,2.9)
		for i in 3:
			var at := lug.lerp(tip,(i+1)*0.22)
			var tooth := at-n*(11+2*i)
			tri(at-X*6,tooth+X*6,at+X*6,EMBER,GOLD,trim)
			if not economy: edge(tooth+X*6,at+X*6,heat,1.7)
		_axle(lug,7,heat)
		if wind>0.25: lamp(tip,2.6+wind*1.4,heat)
	plate(X*(35-8*jaw),Y*19,-X*53,-Y*19,EMBER,trim)
	edge(X*14,X*(32-8*jaw),GOLD,2.3)
	_core(-X*11,WHITE if u.flash else heat,trim,wind)

# Two folding fans with a dark gap at the centre. The lit edge travels
# across each reflector as its hinge tilts.
func _looking_glass(u: Unit,wind: float,trim: Color) -> void:
	var heat := IRIS.lerp(CHERRY,wind)
	var open := wind*(1.0-u.recoil*0.26)
	for j: int in [-1,1]:
		var n := Y*j
		var leg := -X*29+n*22
		plate(-X*54+n*17,-X*20+n*42,X*5,leg-n*18,METAL,IRIS)
		edge(leg,X*15+n*28,BLACK,8)
		edge(leg,X*15+n*28,GOLD,3)
		for i in 3:
			var a := j*(0.36+0.63*i+open*(0.31+0.05*i))
			var axis := dir(a)
			var v := axis.rotated(j*(0.52-open*0.48))
			var s := v.orthogonal()
			var pivot := axis*(22+open*8)
			var point := pivot+v*(35-i*1.7)
			edge(axis*12,pivot,BLACK,6)
			edge(axis*12,pivot,trim,2.4)
			plate(point,pivot+v*8+s*14,pivot-v*10,pivot+v*14-s*12,LILAC,ICE)
			var streak := pivot.lerp(point,0.34+0.17*sin(t*3+i))
			tri(streak+s*7,point-v*2,streak-s*7,Color(ICE,0.76),ICE,Color(ICE,0))
			edge(point,pivot+v*14-s*12,IRIS,1.7)
			_axle(pivot,3.4,heat)
	plate(X*38,Y*11,-X*41,-Y*11,METAL,trim)
	jewel(X*28,0,18,8,LILAC,ICE)
	_core(-X*6,WHITE if u.flash else heat,trim,open)

# Separate leading spars and translucent battens leave sky between the
# five sails. The folds flatten into their brass roots on the downstroke.
func _sail(u: Unit,wind: float,trim: Color) -> void:
	var fill := wind*(1.0-0.48*u.recoil)
	var spin := t*0.61+fill*0.4
	for i in 5:
		var a := i*TAU/5.0+spin
		var v := dir(a)
		var n := v.orthogonal()
		var root := v*17-n*7
		var hook := v*(31+fill*2)-n*(39+fill*9)
		var head := v*(78+fill*13)+n*6
		var foot := v*39+n*(27+fill*3)
		var back := curve(root,v*25-n*10,v*40-n*6,hook,12)
		var front := curve(root,foot,head,hook,12)
		var pleat := front[7].lerp(back[7],0.53)
		for j in range(1,13):
			var p := (j-1)/12.0
			var q := j/12.0
			var col := Color("153858").lerp(JADE,p)
			tri(back[j-1],front[j-1],front[j],col,JADE.lerp(SEA,p),JADE.lerp(SEA,q))
			tri(back[j-1],front[j],back[j],col,JADE.lerp(SEA,q),Color("153858").lerp(JADE,q))
		curved_stroke(front,BLACK,5.3)
		curved_stroke(front,trim if u.flash else ICE,2.4)
		curved_stroke(back,Color(ICE,0.69),1.9)
		var spar := curve(root,root+v*12+n*17,pleat+v*18,hook,9)
		curved_stroke(spar,BLACK,3.6)
		curved_stroke(spar,GOLD,1.6)
		if not economy:
			edge(front[5],back[5],Color(METAL,0.71),1.6)
			edge(front[8],back[8],Color(METAL,0.65),1.1)
		jewel(root,a-0.31,13,6,METAL,GOLD)
		lamp(hook,2.6+fill*0.84,ICE)
	disc(Z,19,BLACK)
	for i in 5:
		var a := i*TAU/5+spin
		arc(Z,17,trim if u.flash else GOLD,2.6,a-0.48,a+0.48)
	var heat := SEA.lerp(FLARE,wind)
	arc(Z,11,heat,2.7)
	lamp(Z,5.7,WHITE if u.flash else heat)

# Three parallel rails shoot centre, then flank, then the other flank.
# Fire and retract in that order; the wing timers run past cd == 0.
func _lance(u: Unit,wind: float,trim: Color) -> void:
	for j: int in [-1,1]:
		var n := Y*j
		var heel := -X*46+n*14
		var fin := -X*(51+wind*6)+n*(33+10*wind)
		var pivot := -X*11+n*19
		var order := 1 if j==-u.flank else 2
		var eta := u.cd+order*21
		var stroke_ := smoothstep(-9,1,eta)*(1.0-smoothstep(0,60,eta)) if not u.disruption else 0.0
		var gun := X*(27+stroke_*28)+n*(13+stroke_*14)
		var heat := GOLD.lerp(CHERRY,stroke_)
		plate(fin,pivot+n*6,X*17,heel,METAL,trim)
		plate(heel-X*11,fin,pivot,-X*24+n*8,BRASS,trim)
		edge(fin+X*9-n*6,pivot,BLACK,4.4)
		edge(fin+X*9-n*6,pivot,GOLD,1.7)
		plate(gun,pivot+n*9,pivot-X*12,pivot-n*8,METAL,trim)
		edge(pivot,gun,BLACK,7)
		edge(pivot,gun,heat,3.1)
		_axle(pivot,4,GOLD)
		if stroke_>0.05: lamp(gun,2.8+stroke_*2,heat)
	var main := X*(64+wind*15-u.recoil*16)
	plate(main,Y*11,-X*44,-Y*11,METAL,GOLD)
	for side: int in [-1,1]:
		var n := Y*side
		plate(main+n*3,n*9,-X*19,n*4,BRASS,trim)
	edge(X*12,main,BLACK,6)
	edge(X*12,main,GOLD.lerp(CHERRY,wind),2.8)
	lamp(main,2.5+wind*3,CHERRY if wind>0.87 else GOLD)
	plate(-X*50,-X*23+Y*14,X*3,-X*23-Y*14,METAL,trim)
	edge(-X*42,-X*22,GOLD,2.0)
	_core(-X*12,WHITE if u.flash else GOLD,trim,wind)

# A choir of three swinging forks. The relays use the same split tines.
func _choir(u: Unit,wind: float,trim: Color) -> void:
	var heat := ROSE.lerp(CHERRY,wind)
	var lift := 4.6*sin(t*3.4)+wind*7
	for i in 3:
		var a := -t*0.47+i*TAU/3.0
		var axis := dir(a)
		var across := axis.orthogonal()
		var base := axis*26
		plate(base+axis*7,across*17,-axis*13,-across*17,FUCHSIA,trim)
		for sign_: int in [-1,1]:
			var n := across*sign_
			var pivot := base+n*10
			var tip := axis*(49+lift-u.recoil*7)+n*(20+wind*5)
			plate(tip,pivot+n*10,axis*13+n*6,pivot-n*6,FUCHSIA,trim)
			edge(pivot-n*4,tip,GOLD,1.9)
			if wind>0.15: lamp(tip,2.2+wind,heat)
		jewel(base+axis*6,a,14,6,BRASS,GOLD)
		_axle(base,4,ROSE)
		var ring := 45+lift
		arc(Z,ring,Color(ROSE,0.32),6,a+0.58,a+1.51)
		arc(Z,ring+2,trim,1.8,a+0.58,a+1.51)
	disc(Z,21,BLACK)
	arc(Z,19,GOLD,2.1)
	for i in 6:
		var a := t*0.94+i*TAU/6
		jewel(dir(a)*13,a,5.2,3.6,FUCHSIA,ROSE)
	lamp(Z,6.7,WHITE if u.flash else heat)


func relay(canvas: CanvasItem, u: Unit, p: Vector2, blend: float) -> void:
	c = canvas
	var tint := ICE if u.k=="mirror" else ROSE
	var host := u.owner as Unit
	if host:
		edge(host.at(blend),p,Color(tint,0.42),2)
		if u.k=="buoy" and host.link and host.link.hp>0:
			var ally := host.link as Unit
			var connected := ally.p.distance_squared_to(u.p)<470*470
			if connected:
				edge(ally.at(blend),p,Color(tint,0.24),8)
				edge(ally.at(blend),p,tint,2)
			else: dash(ally.at(blend),p,Color(tint,0.39),2,13)
	var a := u.spin
	disc(p,23,BLACK)
	sigil(p,36,tint,-a)
	if u.k=="mirror":
		jewel(p,a,32,16,LILAC,ICE)
		edge(p-dir(a)*23,p+dir(a)*25,WHITE,3)
		for j: int in [-1,1]: edge(p-dir(a)*9+dir(a+PI/2)*10*j,p+dir(a)*23,IRIS,2.2)
	else:
		for i in 3:
			var theta := a+i*TAU/3.0
			var v := dir(theta)
			for j: int in [-1,1]:
				var n := v.orthogonal()*j
				plate(p+v*27+n*10,p+v*11+n*12,p+v*6,p+v*11+n*3,FUCHSIA,IVORY)
	lamp(p,8,WHITE if u.flash else tint)
	edge(p+Vector2(-23,42),p+Vector2(23,42),BLACK,6)
	edge(p+Vector2(-23,42),p+Vector2(-23+46.0*u.hp/u.cap,42),tint,3)
	flush()
