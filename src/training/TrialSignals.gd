extends "res://src/render/ArmorInk.gd"

const Book := preload("res://src/training/DrillBook.gd")
const Zone := preload("res://src/training/DrillZone.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const GUIDE := Color("8be8d2")
const GOLD := Color("ffcd74")
const SHADE := Color("29192f")
const HEAT := Color("ff6436")

func arrow(p: Vector2,dir: Vector2,tint: Color,r:=13.0) -> void:
	var back := p-dir*r
	for j: int in [-1,1]:
		var from := back+dir.orthogonal()*j*r*0.62
		edge(from,p,Color(INK,0.6*tint.a),5.2)
		edge(from,p,tint,3.0)

# Echoes have no independent hitbox. Keep the fading trail hollow,
# the next section of travel dotted and the live head fully enclosed.
func _sickle(z: Zone,now: float,top: bool,ink: Color,steady: bool) -> void:
	var active := z.active()
	var fade := ink.a
	if not top:
		var first := clampf(now-z.windup,0,z.duration)
		for i in range(0,z.duration,4):
			if i<first: continue
			var a := z.point(z.windup-1+i)
			var b := z.point(z.windup+1+i)
			edge(a,b,Color(INK,0.52*fade),6)
			edge(a,b,Color(ink,(0.58 if active else 0.85)*fade),3.0)
		for i: int in [10,40,70,92]:
			if i<first: continue
			var p := z.point(z.windup+i)
			arrow(p,z.point(z.windup+i-2).direction_to(p),Color(ink,fade*0.92),15)
		if not active:
			var arc_len := z.ramp()*TAU*0.44
			if arc_len>0.001:
				arc(z.a,43,ink,3.1,-arc_len,arc_len)
		return
	if not active: return
	var p := z.point(now)
	var along := z.point(now-1).direction_to(z.point(now+1))
	var n := along.orthogonal()
	var r := z.width
	for i in (3 if economy else 7):
		var a := z.point(now-i*1.5)
		var b := z.point(now-(i+1)*1.5)
		var q := 1.0-i/7.0
		edge(a,b,Color(ROSE,0.19*q),r*q*0.9)
		edge(a+n*8,b+n*8,Color(AMBER,0.68*q),3.9*q)
		edge(a-n*8,b-n*8,Color(HOT,0.63*q),2.8*q)
	halo(p,r*2.2,Color(ROSE,0.36 if steady else 0.60))
	disc(p,r,Color(INK,0.82))
	arc(p,r,ROSE,3.0)
	var front := p+along*r
	for side: int in [-1,1]:
		var lip := p+n*r*side*0.86-along*r*0.46
		var pivot := p+n*r*side*0.65+along*r*0.69
		var inner := p+n*r*side*0.38+along*r*0.14
		tri(front,pivot,inner,WHITE,AMBER,ROSE)
		tri(lip,pivot,inner,COPPER,GOLD,HOT)
		edge(lip,pivot,WHITE,2.5)
		edge(pivot,front,WHITE,4.9)
	glow(p,6.1,HOT)

# Four corners of the die close on the same diamond engraved into
# the battery's breech. The inlay cools after the red hit boundary drops.
func _emboss(p: Vector2,r: float,tick: float,steady: bool) -> void:
	var q := clampf(tick/19,0.0,1.0)
	if q>=1: return
	var glow_ := 1.0-smoothstep(0,7,tick)
	var fade := 1.0-smoothstep(4,19,tick)
	var brass := Color(COPPER.lerp(WHITE,glow_),fade)
	var coal := Color(IRON,fade*0.68)
	var reach := r*(0.77+q*0.16)
	if not steady: reach-=glow_*r*0.11
	for i in 4:
		var v := Vector2.from_angle(PI*0.5*i)
		var n := v.orthogonal()
		var point := p+v*reach
		for j: int in [-1,1]:
			var outer := point+(n*j-v)*reach*0.39
			var inner := outer-v*12
			tri(point,outer,inner,brass,Color(HEAT,fade),coal)
			tri(point,inner,point-v*24,brass,coal,Color(BRASS,fade*0.57))
			edge(point,outer,brass,3.5)
			edge(point-v*12,inner,Color(HOT,fade*0.72),2.4)
	for j: int in [-1,0,1]:
		var middle := p+Vector2(0,15*j)
		var width := X*(31-13*absi(j))
		edge(middle-width,middle+width,coal,11)
		edge(middle-width,middle+width,brass,6.2)

func _seal(z: Zone,now: float,ink: Color,steady: bool) -> void:
	var r := z.width
	var p := z.a
	var q := z.ramp()
	var active := z.active()
	var fade := ink.a
	var impact := 1.0-smoothstep(0,11,now-z.windup)
	disc(p,r,Color(ink,fade*(0.20 if active else 0.054+0.049*q)))
	arc(p,r,Color(INK,fade*0.69),6.2)
	arc(p,r,ink,3.0 if not active else 5.6)
	if not active:
		# Three counters can coexist when the target does not move.
		var k := -PI*0.5+(z.stamp_index-1)*0.22
		var axis := Vector2.from_angle(k)
		var n := axis.orthogonal()
		var pip := p+axis*(r+14)
		edge(pip-n*10,pip+n*10,INK,13)
		edge(pip-n*8,pip+n*8,ink,8)
		if q>0.75: edge(pip-n*6,pip+n*6,WHITE,2.8)
	if active:
		_emboss(p,r,now-z.windup,steady)
		halo(p,r*1.45,Color(HEAT,impact*(0.31 if steady else 0.69)))
		arc(p,r*(1-impact*0.83),Color(WHITE,impact),3+7*impact)
	for i in 4:
		var a := i*PI*0.5+PI/4
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var outer := p+v*r
		if not active:
			var end := a+q*1.42
			arc(p,r-9,Color(ink,0.72*fade),4,a,end)
			edge(p+v*6,p+v*17,ink,2)
		var anvil := p+v*(r*(0.80-0.45*q) if not active else r*(0.54-0.39*impact))
		var root := outer-v*17
		edge(root,outer,ink,4)
		edge(root-n*8,outer-n*8,Color(ink,0.64*fade),1.8)
		edge(anvil-n*18,anvil+n*18,Color(INK,fade),7.0)
		edge(anvil-n*18,anvil+n*18,Color(WHITE if active else ink,fade),3.2)
		edge(anvil-n*17,anvil-n*17+v*10,ink,3)
		edge(anvil+n*17,anvil+n*17+v*10,ink,3)
		if active and not steady:
			var tip := p+v*(r*(1.0-impact))
			tri(tip-n*5,tip+n*5,tip+v*impact*r*0.5,Color(ink,0),ink,Color(WHITE,impact))

func _gate(z: Zone,ink: Color,fraction: float) -> void:
	var dir := z.slide.normalized()
	var n := z.a.direction_to(z.b)
	var r := z.width
	var active := z.active()
	var prior := z.displacement()*(1.0-fraction)
	var a := z.a-prior
	var b := z.b-prior
	var fade := ink.a
	if active:
		# A rigid, toothed face with a heated leading edge. The cutouts are
		# shallow and never break the line that marks the full collision span.
		edge(a,b,INK,r*2+4)
		edge(a,b,Color("8c3546"),r*2)
		edge(a+dir*(r-2),b+dir*(r-2),ROSE,4.6)
		edge(a-dir*(r-2),b-dir*(r-2),ROSE,3.4)
		edge(a,b,Color("ff7656"),r)
		edge(a,b,WHITE,3.4)
		var count := maxi(2,roundi(a.distance_to(b)/56.0))
		for i in count:
			var lug := a.lerp(b,(i+0.5)/count)
			var rear := lug-dir*(r-2)
			var tooth := lug+dir*(r-2)
			tri(rear-n*18,tooth,rear+n*17,COPPER,INK,METAL)
			edge(rear-n*17,tooth,BRASS,3.4)
			edge(tooth,rear+n*17,INK,3.3)
			edge(rear-n*9,rear+n*9,IRON,5)
			disc(lug-dir*7,3.7,INK)
			disc(lug-dir*7,1.8,AMBER)
			if not economy:
				tri(tooth+n*2,rear-dir*(31+((i*19)%34))+n*10,rear+n*16,Color(ROSE,0.58),Color(HOT,0),Color(INK,0.22))
	else:
		edge(a,b,Color(ink,0.13*fade),r*2)
		for side: int in [-1,1]:
			var off := dir*side*r
			dash(a+off,b+off,ink,2.7,16)
		edge(b,b.lerp(a,z.ramp()),ink,3.1)
		for i in 3:
			var spot := a.lerp(b,0.19+0.31*i)+dir*(46+44*z.ramp())
			arrow(spot,dir,ink,18)
		var approach := a-n*r
		dash(approach,approach+dir*minf(860.0,z.duration*Book.SLIDE),Color(GUIDE,0.52*fade),2.5,32)
	for spot: Vector2 in [a,b]:
		disc(spot,r,Color(INK,fade))
		arc(spot,r,ink,3.2)
		if active:
			arc(spot,r*0.64,BRASS,3,dir.angle()-1.29,dir.angle()+1.29)
			glow(spot,5.1,ROSE)
		else: edge(spot-dir*7,spot+dir*7,ink,4.8)
	arrow(a-n*(r+32),-n,Color(GUIDE,fade),17)

# This is the spent cast. No unbroken red border, forward arrows or
# simulated projectiles remain. Fragments recoil from the contact in place.
func _contact(z: Zone,tick: float,steady: bool) -> void:
	if tick>=17: return
	var p := z.contact_point
	var q := smoothstep(0,17,maxf(0,tick))
	var flash := 1.0-smoothstep(0,6,tick)
	var fade := 1.0-q
	var v := Vector2.RIGHT
	var radial := z.shape==Zone.Shape.DISK
	if z.flight:
		v=z.point(z.contact_tick-1).direction_to(z.point(z.contact_tick))
	elif radial:
		_emboss(p,z.width,tick,steady)
		for i in 4:
			var a := i*PI*0.5
			arc(p,z.width,Color(BRASS,fade*0.81),3,a+0.20+0.54*q,a+1.39-0.54*q)
			var axis := Vector2.from_angle(a+PI/4)
			var n := axis.orthogonal()
			var root := p+axis*lerpf(30,z.width,q)
			edge(root-n*22,root+n*22,Color(WHITE,fade),3.4)
			edge(root,root-axis*(12+48*q),Color(AMBER,fade*0.63),7.1)
	else:
		v=z.slide.normalized()
		for i in 13:
			var left := z.a.lerp(z.b,i/13.0)
			var right := z.a.lerp(z.b,(i+1.0)/13)
			var off := v*((i*17%29)*1.6+6)*q
			edge(left+off,right-off*0.08,Color(COPPER,fade*0.84),9*fade)
			edge(left+off,right-off*0.08,Color(BRASS,fade),2.5)
	var radius := z.width if radial else 49.0
	halo(p,radius*1.72,Color(HEAT,flash*(0.27 if steady else 0.69)))
	if not steady:
		var n := v.orthogonal()*(radius*flash)
		edge(p-n,p+n,Color(WHITE,flash),5.7*flash)
	var count := 6 if economy or steady else 13
	for j in count:
		var axis := Vector2.from_angle(j*2.398) if radial else (-v).rotated((j*37%17-8)*0.19)
		var travel := 1.0-pow(1.0-clampf(tick/17.0,0,1),2)
		var dist := 38+(j*37%83)
		var tip := p+axis*(radius*0.43+travel*dist)
		var heel := tip-axis*(6+dist*0.22)*fade
		var side := axis.orthogonal()*(3+2*(j%2))*fade
		tri(tip,heel+side,heel-side,Color(WHITE,fade),Color(BRASS,fade),Color(COPPER,fade*0.31))

func cast(z: Zone,top: bool,fraction: float,steady: bool) -> void:
	if z.expired(): return
	if z.spent:
		if not top and z.contact_tick>=0: _contact(z,z.age-z.contact_tick-1.0+fraction,steady)
		return
	var tail := z.age-z.windup-z.duration
	var fade := 1.0-smoothstep(0,12,tail)
	if fade<=0.01: return
	if tail>=0:
		if top or z.flight: return
		if z.shape==Zone.Shape.DISK:
			_emboss(z.a,z.width,z.duration+tail,steady)
			for i in 4:
				var a := i*PI*0.5
				arc(z.a,z.width*fade,Color(BRASS,0.43*fade),2.2,a,a+0.65*fade)
		else: edge(z.a,z.b,Color(BRASS,0.33*fade),6*fade)
		return
	var ink := AMBER.lerp(ROSE,smoothstep(0.40,0.89,z.ramp()))
	ink.a = fade
	var now := z.age-1.0+fraction
	if z.flight:
		_sickle(z,now,top,ink,steady)
		return
	if top!=z.active(): return
	if z.shape==Zone.Shape.DISK: _seal(z,now,ink,steady)
	else: _gate(z,ink,fraction)

func watch(u: Unit,fraction: float) -> void:
	if u.disruption>0 or u.hp<=0: return
	var here := u.at(fraction)
	var v := u.face
	var start := here+v*(u.radius*0.66)
	if u.alarm>0:
		var tip := here+v*2300
		edge(start,tip,Color(INK,0.46),8)
		dash(start,tip,ROSE,3.5,19)
		for i in 3:
			if u.alarm>i*Book.BURST_STEP: arrow(start+v*(49+26*i),v,ROSE,14)
		return
	if u.cd>Book.SCAN or u.cd<=0: return
	var q := u.load/float(Book.ACQUIRE)
	var ink := GOLD.lerp(AMBER,q)
	var end := here+v*Book.RANGE
	var a := v.angle()
	for side: int in [-1,1]:
		var n := v.rotated(Book.FOV*side)
		var corner := here+n*Book.RANGE
		tri(here,end,corner,Color(ink,0.21),Color(ink,0.04),Color(ink,0.13))
		dash(here+n*u.radius,corner,Color(ink,0.72),2.9,26)
		arc(here,113+85*q,ink,3,a+side*0.09,a+side*Book.FOV)
	arc(here,Book.RANGE,Color(ink,0.58),2.0,a-Book.FOV,a+Book.FOV)
	edge(start,end,Color(ink,0.31),2)

# Show the same acquisition on the incoming side of the pilot's hull.
# On lock the reticle stays at the *old* aim point. The pin never follows
# a pilot who dodges after the shot has been committed.
func lock_meter(u: Unit,ship: Vector2) -> void:
	if u.hp<=0 or u.disruption or u.load<=0: return
	var locked := u.alarm>0
	var p := u.exit_point if locked else ship
	var a := p.direction_to(u.p).angle()
	var tint := ROSE if locked else GOLD
	var radius := 77.0 if locked else 83.0
	for i in 4:
		var start := a+(i-2)*0.22+0.022
		var amount := clampf(u.load*4.0/Book.ACQUIRE-i,0,1)
		arc(p,radius,Color(INK,0.86),12,start,start+0.18)
		arc(p,radius,Color(tint,0.28),6,start,start+0.18)
		if amount>0.02: arc(p,radius,tint,6.1,start,start+0.18*amount)
	if not locked: return
	for j: int in [-1,1]:
		var n := u.face.orthogonal()*j
		var tip := p+n*39
		arrow(tip,-n,ROSE,15)
