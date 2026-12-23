extends "SecondFleet.gd"

const Kite := preload("res://src/enemies/bosses/SunKite.gd")
const Jelly := preload("res://src/enemies/bosses/Lantern.gd")
const Wyrm := preload("res://src/enemies/bosses/SkyWyrm.gd")
const Clock := preload("res://src/enemies/bosses/LastHour.gd")
const NAVY := Color("142a51")
const CYAN := Color("29d4ee")
const AZURE := Color("237bbd")
const PEARL := Color("dfebe2")
const SHALE := Color("304365")
const JADE := Color("61ffba")
const HOT := Color("ff6241")
const MAUVE := Color("763897")
const EMBER := Color("b93635")
const BRONZE := Color("9b522f")
const Rig := preload("Ink.gd")

# A repeated piece of armour stays in the same draw as the moving parts.
# Its indices follow the preceding vertices when a different joint uses it.
class Armour extends Rig:
	var offset := 0

	func paint(target: Rig) -> void:
		var delta := target.verts.size()-offset
		if delta:
			for i in idx.size(): idx[i] += delta
			offset += delta
		target.verts.append_array(verts)
		target.colors.append_array(colors)
		target.coords.append_array(coords)
		target.idx.append_array(idx)

var scales: Array[Armour] = [null,null,null,null]

func portrait(canvas: Node2D, id: String, clock: float) -> void:
	c = canvas
	t = clock
	match id:
		"K": manta(0.16,0.0,0.0,false)
		"J": medusa(0.45,0.0,0.0,false)
		"D": dragon_head(0.25,0.0,0.0)
		"O": orrery(0.45,0.0,0.0,t*0.06)
		"A": crab(0.26,0.4,0.0,true)
		"R": lyre(0.34,0.72,0.0)
		"Y": moth(0.10,0.55,0.0,false)

func draw(canvas: Node2D, d: Variant, weight := 1.0, steady := false) -> void:
	c = canvas
	t = (d.time-1.0+weight)/60.0
	var brain: Flight = d.boss
	var core := brain.core
	if core.hp<=0: return
	var enter := maxf(0.004,smoothstep(0,0.81,1-d.intro/72.0))
	var a := core.flash/6.0
	var lightness := brain.open
	var size := enter*(1-0.048*a*a)
	var p := core.at(weight)
	# Wind up the actual silhouette with the same clock as the field, then
	# release it over the recovery beat. Never change a gameplay hitbox.
	var charge := 0.0
	var accent := 0.0
	if brain.transition>0 and not steady:
		var duration := brain.transition_ticks()
		var age := duration-brain.transition-1.0+weight
		var wait := maxi(1,Flight.Stats.pickup(core.k,brain.phase))
		var f := clampf(age/wait,0,1)
		charge = smoothstep(0.02,0.89,f)*smoothstep(0,Flight.Stats.recovery(core.k),brain.transition)
		accent = sin(PI*f*(6 if brain.phase==3 else 4))
		accent *= accent*smoothstep(0,0.22,f)
	halo(p,core.radius*3.6,Color(brain.color,0.28*enter))
	if d.intro>0:
		sigil(p,core.radius*(3.8-2.1*enter),Color(brain.color,0.65),t)
		halo(p,95,Color(brain.color,1.0-enter*0.82),7)
	if brain is Kite:
		var k := brain as Kite
		if k.trail.size()>2 and k.transition==0:
			wake(k.trail,p,48+61*k.wing,SEA,ICE,0.57+0.43*k.wing)
			if k.wing>0.25:
				var last := p
				for i in range(3,k.trail.size(),5):
					var q := k.trail[i]
					if q.distance_squared_to(last)<145*145: continue
					var v := q.direction_to(last)
					var f := (1.0-i/32.0)*k.wing
					for side: int in [-1,1]:
						var tip := q+v*37+v.orthogonal()*side*28
						var fin := q-v*56+v.orthogonal()*side*78
						tri(tip,fin,fin+v*34,Color(ICE,0.34*f),Color(SEA,0.0),Color(BLUE,0.04*f))
					last = q
		stamp(p,k.orientation,size)
		manta(lightness,lerpf(k.wing,0.94,charge),a,k.phase==2)
	elif brain is Jelly:
		var j := brain as Jelly
		if j.deep:
			for point in j.schools:
				sigil(point,132-j.skill_tick*2.5,IRIS,-t)
				halo(point,109,Color(ROSE,0.50))
		for u: Unit in d.units:
			if u.k=="shade":
				stamp(u.at(weight),sin(t*1.87)*0.14,0.72*smoothstep(-1,20,u.age))
				medusa(sin(t*3.4),u.face.angle(),u.flash/6.0,true)
				stamp()
			elif u.k=="pearl" and u.hp>0: pearl(u,weight)
		stamp(p,sin(t*1.87)*0.14,size)
		medusa(lerpf(j.breath,1.83,charge)-0.47*accent,j.pupil,a,false)
	elif brain is Wyrm:
		var w := brain as Wyrm
		for i in range(w.joints.size()-1,-1,-1):
			var link := w.joints[i]
			if link.hp<=0: continue
			var here := link.at(weight)
			if not i or w.joints[i-1].hp>0:
				var root := p if i==0 else w.joints[i-1].at(weight)
				edge(here,root,BLACK,57)
				edge(here,root,Color("77504a"),42)
				edge(here,root,Color("662938"),21)
				edge(here,root,Color("e98155"),4)
				for h in 4:
					var q := here.lerp(root,0.33+0.11*h)
					var axis := link.face.orthogonal()*(23+4*sin(h*0.9))
					edge(q-axis,q+axis,BLACK,4)
			stamp(here,link.face.angle(),enter*link.radius/60)
			dragon_link(link,w.phase)
			stamp()
		stamp(p,w.orientation,size)
		dragon_head(lerpf(w.jaws,1.0,charge),a,maxf(w.surge,charge*0.75))
	elif brain is Clock:
		var o := brain as Clock
		for u: Unit in d.units:
			if u.k not in ["bell","pendulum"]: continue
			if u.k=="bell" and o.sealed:
				var pole := u.at(weight)
				var axis := p.direction_to(pole)
				var start := p+axis*core.radius
				var end := pole-axis*60
				var strength := minf(1.0,o.pending/float(maxi(1,core.hp)))
				edge(start,end,Color(IRIS,0.16),9)
				dash(start,end,Color(IRIS,0.58),2,10)
				for i in 4:
					var bead := start.lerp(end,fposmod(t*0.69+i*0.25,1.0))
					jewel(bead,axis.angle(),8+4*strength,4,IRIS,IVORY)
			stamp(u.at(weight),sin(t*2.1+u.flank)*0.17,1.0)
			if u.k=="bell": bell(u)
			else: pendulum(u)
			stamp()
		stamp(p,0,size)
		# Deferred damage is still held by the towers. Only paid health
		# loss can open the seams in the dial.
		var breach := 1.0-smoothstep(0,0.10,core.hp/float(core.cap))
		var lock := -1.0
		if o.transition>0 and not steady:
			lock = (o.transition_ticks()-o.transition-1.0+weight)/Clock.Stats.pickup("O",o.phase)
		orrery(o.open+o.shutters*0.68,a,o.eclipse,o.hand_time,breach,lock,o.phase==3)
		if o.sealed:
			for i in range(o.toll,12):
				var ang := -PI/2+TAU*i/12
				arc(Z,core.radius+41,Color(IRIS,0.85),3.4,ang+0.04,ang+0.49)
				star(dir(ang)*(core.radius+41),8+o.chime*0.55,IVORY,ang)
	else:
		newcomers(d,brain,weight,p,size,a,charge,accent)
	stamp()
	if brain.regalia.enabled:
		var lit := brain.regalia.left>0
		var radius := (core.radius+48)*enter
		for j in 3:
			var angle := t*0.46+j*TAU/3
			var tint := GOLD if lit else Color(GOLD,0.64)
			arc(p,radius,tint,2.2,angle,angle+0.52)
			jewel(p+dir(angle)*radius,angle,18 if lit else 12,7,BRASS,tint)
	if core.guard>0:
		sigil(p,core.radius+28,ICE,t*2)
		arc(p,core.radius+32,Color(ICE,0.24),9)
	elif core.exposed>0:
		var exposed := core.radius+23
		sigil(p,exposed,GOLD,-t*1.7)
		star(p+Y*(core.radius+19),15,GOLD)
		if brain.stun>0:
			for i in 4:
				var v := dir(PI*0.25+i*PI*0.5)
				var q := p+v*(exposed+6+11*cos(t*6))
				var base := q+v*28
				var wing := v.orthogonal()*13
				tri(q,base-wing,base+wing,IVORY,GOLD,BRASS)
				edge(base-wing,q,WHITE,2.8)
	elif brain.deflect>0:
		var center := brain.deflect_at.angle()
		var r := core.radius+17
		var alpha := smoothstep(0,28,brain.deflect)
		for i in 7:
			var angle := center-1.31+i*0.374
			arc(p,r,Color(BLUE,alpha*0.58),12,angle,angle+0.34)
			arc(p,r+6,Color(ICE,alpha),3.2,angle,angle+0.34)
	if brain.sequence==1 and brain.skill_tick<brain.windup and not brain.transition and not brain.stun and not core.guard:
		# Six closing vanes show the brief opening armor in each phase.
		var f := 1-brain.skill_tick/float(brain.windup)
		for i in 6:
			var angle := t+i*TAU/6
			arc(p,core.radius+35,Color(ICE,0.38+0.28*f),3+3*f,angle,angle+0.93*f)

# Pearl lacquer above a dark spar. All joins are interpolated on the
# moving wing so the reflection folds with the tips during a dive.
func leading_foil(tip: Vector2, n: Vector2, hinge: Vector2, glow: Color, tint: Color) -> void:
	var shoulder := X*30+n*112
	var heel := hinge-X*7
	var nose := X*73
	var shade := Color("48738c").lerp(tint,0.17)
	var crest := shoulder.lerp(heel,0.42)
	tri(nose,shoulder,crest,glow,WHITE,glow)
	tri(nose,crest,heel,glow,glow,shade)
	tri(crest,shoulder,tip,glow,WHITE,shade)
	tri(crest,heel,tip,glow,shade,PEARL)
	edge(nose,shoulder,WHITE,2.6)
	edge(shoulder,tip,glow,2.6)
	edge(heel,tip,NAVY,4.0)
	edge(crest,tip,Color(WHITE,0.77),2.0)
	if economy: return
	for i in 3:
		var f := 0.13+i*0.24
		var a := shoulder.lerp(tip,f)
		var b := heel.lerp(tip,f+0.10)
		var shine := 0.5+0.5*sin(t*1.7-i*1.5)
		tri(a,b,a.lerp(tip,0.19),Color(WHITE,0.84*shine),Color(tint,0.16),Color(WHITE,0.0))
		edge(a,b,Color(NAVY,0.54),2.4)
		edge(a+n*2,b+n*2,WHITE,1.4)

# The leading edge is rigid. Glass vanes fold into the slipstream independently.
func manta(load: float, wing: float, flash: float, twin: bool) -> void:
	var tint := SEA if not twin else GOLD
	var accent := CYAN if not twin else Color("ff9866")
	var rib := NAVY if not twin else Color("582763")
	var glow := PEARL.lerp(WHITE,flash)
	var beat := sin(t*4.7)*13*(1-wing)
	var tail := 324+wing*100
	var end := Vector2(-tail,31*sin(t*4.0))
	var whip := curve(-X*65,Vector2(-162,48*cos(t*3.5)),Vector2(-215,-45*sin(t*4.0)),end,22)
	ribbon(whip,18,accent,Color(IRIS,0),ICE)
	jewel(whip[18],(whip[17]-whip[19]).angle(),19,7,AZURE,tint)
	for side: int in [-1,1]:
		var n := Y*side
		var tip := n*(247+beat+load*18-118*wing)-X*(47+wing*137)
		var hinge := n*61-X*8
		var aft := -X*(104+wing*53)+n*78
		var film := curve(X*82,X*24+n*100,tip+X*48-n*45,tip)
		ribbon(film,23,Color(glow,0.93),Color(tint,0.5),WHITE)
		plate(tip,hinge+X*41,aft,hinge-X*69,rib,accent,2.8)
		var last_feather := tip
		var last_root := tip
		for i in range(5,-1,-1):
			var f := i/5.0
			var root := hinge.lerp(tip,0.74*f)+X*(11-17*f)
			var span := 153-51*f+wing*45+load*16
			var feather := root-X*span+n*(22+69*f+beat*0.38-41*wing)
			var inner := root-X*26-n*(14+i*1.6)
			var outer := root-X*40+n*7
			var sheen := 0.5+0.5*sin(f*4.8-t*2.7)
			if i<5:
				var a := root.lerp(feather,0.85)
				var b := last_root.lerp(last_feather,0.85)
				var fold := a.lerp(b,0.5)+X*16
				var mid := Color(accent,0.19+0.24*sheen)
				tri(root,last_root,fold,Color(rib,0.8),Color(rib,0.8),mid)
				tri(root,a,fold,Color(rib,0.78),Color(tint,0.12),mid)
				tri(last_root,fold,b,Color(rib,0.7),mid,Color(accent,0.06))
				if not economy:
					curved_stroke(curve(a,fold+X*3,fold+X*3,b,6),Color(tint,0.41),1.4)
			last_feather = feather
			last_root = root
			plate(feather,outer,root,inner,AZURE.lerp(rib,f),tint,1.6)
			edge(root-X*31,feather.lerp(root,0.33),Color(ICE,0.3+sheen*0.6),1.6)
			if i%2==0: lamp(root-X*26,3.4,accent)
		leading_foil(tip,n,hinge,glow,tint)
		plate(tip,hinge+X*18+n*23,hinge-X*36,hinge-X*61+n*30,AZURE,tint)
		var slot := hinge+n*22
		var notch := tip.lerp(hinge,0.19)
		edge(notch,slot,rib,7)
		edge(notch.lerp(slot,0.23),slot,accent,2)
		tri(slot,slot-X*16,notch,Color(tint,0.65),Color(accent,0),Color(ICE,0.25))
		jewel(n*82-X*16,0,49,16,rib,accent)
		jewel(n*82-X*12,0,31,8,AZURE,glow)
		halo(n*74-X*56,27,accent,2.5)
		var stream := curve(n*82-X*53,n*81-X*150,n*(141+beat)-X*223,n*(75+beat)-X*(286+wing*130),15)
		ribbon(stream,10,Color(ICE,0.95),Color(BLUE,0.0),Color(tint,0.63))
		plate(X*117+n*16,X*56+n*30,X*18+n*13,X*46+n*10,glow,IVORY)
		lamp(tip,4.0+load*2,tint)
		if twin:
			var hook := curve(tip,tip-X*95+n*25,tip-X*119-n*77,tip-X*74-n*97)
			ribbon(hook,14,GOLD,Color(ROSE,0.25),IVORY)
	jewel(-X*7,0,107,50,rib,ICE)
	jewel(X*11,0,80,34,glow,WHITE)
	jewel(X*4,0,59,23,AZURE,tint)
	jewel(-X*33,0,64,13,rib,IVORY)
	var eye := X*20
	jewel(eye,0,32,16,NAVY,tint)
	jewel(eye,0,21,10,accent,WHITE)
	lamp(eye,6+load*4,tint)
	star(eye,11+load*6,ICE)
	for side: int in [-1,1]:
		var n := Y*side
		edge(-X*60,-X*15+n*9,Color(tint,0.72),1.8)
		edge(X*5+n*26,-X*15+n*20,rib,3.4)
		edge(X*5+n*28,-X*15+n*22,glow,1.6)
	for s: int in [-1,1]: edge(X*77+Y*s*8,X*46+Y*s*13,BLACK,4.4)

# Soft double wall, pooling light just inside the bell. The lower edge
# stays transparent so that the roots of the filaments remain visible.
func bell_glass(w: float, h: float, rim: Color, shade: bool) -> void:
	var center := Y*35
	var focus := 0.33+0.08*sin(t*1.7)
	var hue := ICE if shade else Color("ffdbeb")
	var points := 18 if shade else (24 if economy else 44)
	for i in points+1:
		var f := i/float(points)
		var a := PI+PI*f
		var radius := Vector2(w*cos(a),h*sin(a))
		var gloss := 1.0-smoothstep(0.0,0.17,absf(f-focus))
		var soft := sin(PI*f)
		strip(center+radius*0.97,center+radius*(0.56+0.19*soft),Color(hue,0.21+0.56*gloss),Color(rim,0),i==0)
	if economy or shade: return
	for side: int in [-1,1]:
		var x := X*side*w
		var start := x*0.4-Y*(h*0.33)
		var end := x*0.89+Y*31
		var vein := curve(start,x*0.54-Y*7,x*0.6+Y*29,end,13)
		ribbon(vein,10,Color(rim,0.66),Color(rim,0.04),Color(hue,0.66))
		var reflection := curve(x*0.31-Y*(h*0.59),x*0.55-Y*(h*0.55),x*0.74-Y*(h*0.30),x*0.82-Y*5)
		ribbon(reflection,7,Color(hue,0.88),Color(WHITE,0),Color(WHITE,0.52))

# Translucent comb jelly. Long fibres lag the bell's contracting cap.
func medusa(breath: float, gaze: float, flash: float, shade: bool) -> void:
	var rim := Color("9cace6") if shade else Color("ee9fc5")
	var body := Color("27294e") if shade else Color("48294d")
	var silver := Color("93aec8") if shade else Color("e7d6db")
	var amp := 1.0+breath*0.061
	var w := 134.0*amp
	var h := 119.0/amp
	halo(Z,230,Color(MAUVE,0.22 if shade else 0.39))
	for i in (7 if shade else 11):
		var f := i/float(6 if shade else 10)*2-1
		var q := t*3+i*0.8
		var root := Vector2(f*w*0.8,33)
		var dest := Vector2(f*(163+28*cos(t*4))+32*sin(q),249+77*cos(i*2.5)+38*breath)
		# Smaller decoys keep the same silhouette and gaze but use fewer
		# samples. Measure the light's travel as a fraction of each fibre.
		var segments := 12 if shade else 19
		var tentacle := curve(root,Vector2(f*112+48*sin(q+1.4),100),dest*0.76-Vector2(53*sin(q),28),dest,segments)
		ribbon(tentacle,7+6*absf(f),Color(rim,0.88),Color(BLUE,0.06),Color(ICE,0.65))
		var pulse := fposmod(t*0.42+i*0.37,1.0)
		var along := segments*(0.10+0.85*pulse)
		var bead := tentacle[int(along)].lerp(tentacle[int(along)+1],fmod(along,1.0))
		var strength := sin(PI*pulse)
		if not shade: halo(bead,19,Color(rim,0.72*strength))
		disc(bead,3.2*strength,silver)
		if i%2==0: lamp(dest,3.8,rim)
	for s: int in [-1,1]:
		var v := X*s
		var tendril := curve(v*w*0.74+Y*19,v*247+Y*104,v*131+Y*234,v*96+Y*(146+23*breath))
		ribbon(tendril,16,rim,Color(MAUVE,0.16),PEARL)
		jewel(v*152+Y*(61+breath*6),PI/2-s*0.48,23,11,MAUVE,ICE)
		lamp(v*180+Y*96,5.9,rim)
	for i in 40:
		var a := PI+PI*i/40.0
		var b := PI+PI*(i+1)/40.0
		var p := Vector2(w*cos(a),h*sin(a)+35)
		var q := Vector2(w*cos(b),h*sin(b)+35)
		# One glass facet per rib. Keep the reflection continuous across each panel.
		var a0 := rim.lerp(body,0.87-0.48*(i%5)*0.25)
		var a1 := rim.lerp(body,0.87-0.48*(i%5+1)*0.25)
		tri(Y*46,p,q,Color(body,0.82),Color(a0,0.92),Color(a1,0.92))
		edge(p,q,rim.lerp(silver,0.52+0.39*cos(t*3+i*0.38)),3.7)
	bell_glass(w,h,rim,shade)
	for j in range(-4,5):
		var x := j/4.0
		var root := Vector2(x*w,34)
		var arch := curve(root,Vector2(x*w*0.90,-40),Vector2(x*73,-h+29),-Y*(h-37),10 if shade else 14)
		ribbon(arch,15-absf(x)*5,Color(SHALE,0.92),Color(rim,0.44),Color(silver,0.93))
		if not shade and abs(j)>1:
			var pulse := 0.5+0.5*cos(t*2.2-abs(j)*1.3)
			halo(arch[6],30,Color(ROSE,0.26+0.4*pulse))
			disc(arch[6],1.9+1.3*pulse,silver)
		if j!=0 and j%2==0:
			for k in range(2,10,2):
				edge(arch[k],arch[k+1],Color(silver,0.87),2.6)
		var end := Vector2(x*w,35)
		var next := Vector2((j+1)*0.25*w,35)
		if j<4:
			var fringe := curve(end,end+Y*33,next+Y*33,next,6 if shade else 10)
			for k in fringe.size()-1:
				tri(end,fringe[k],fringe[k+1],Color(body,0.42),Color(rim,0.37),Color(rim,0.37))
			curved_stroke(fringe,silver,2.8)
			disc(fringe[fringe.size()>>1],3.6,rim)
			jewel(end,PI/2,10,5,SHALE,silver)
	var pivot := -Y*(h-34)
	for i in range(-2,3):
		var n := dir(-PI/2+i*0.53)
		jewel(pivot+n*26,n.angle(),29 if i==0 else 22,8,SHALE if shade else body,silver if shade or i%2 else GOLD)
		if not shade: jewel(pivot+n*28,n.angle(),14,3,ROSE,IVORY)
	star(pivot-X*23,10,silver)
	bezel(Z,55,5,-2.2,silver,WHITE)
	halo(-Y*12,61,Color(rim,0.33))
	arc(Z,42,Color(rim,0.5),2.3,-2.71,-1.79)
	arc(Z,42,Color(rim,0.32),1.8,0.5,1.28)
	for i in 8:
		var a := i*TAU/8+t*0.42
		arc(Z,48,Color(silver if shade else GOLD,0.80),2.6,a,a+0.47)
	var eye := dir(gaze)*8
	if shade:
		jewel(eye,PI/2,31,17,SHALE,ICE)
		lamp(eye,8.0+flash*4,ICE)
	else:
		for s: int in [-1,1]:
			var pupil := eye+X*s*19
			jewel(pupil,PI/2,30,12,Color("bd632e"),GOLD)
			halo(pupil,33,Color(AMBER,0.84))
			edge(pupil-Y*14,pupil+Y*14,GOLD,12+flash*3)
			disc(pupil-X*4-Y*10,3.6,WHITE)
			edge(pupil-Y*11,pupil+Y*11,IVORY,4)
	halo(-Y*19,41,Color(WHITE,0.08+0.5*flash),2.2)

# Face the two brass prongs across the thread. Even when the rail is
# hot, its full contact strip fits between the exposed tips.
func pearl(u: Unit,weight: float) -> void:
	stamp(u.at(weight),u.face.angle(),u.radius/39.0)
	disc(Z,39,BLACK)
	disc(Z,32,MAUVE.darkened(0.36))
	for s: int in [-1,1]:
		var v := Y*s
		plate(v*52,v*27-X*17,v*19,v*27+X*17,BRONZE,GOLD)
		jewel(v*32,v.angle(),13,6,GOLD,IVORY)
	arc(Z,29,Color(ROSE,0.81),2.8)
	jewel(Z,PI/2,21,15,AMBER,IVORY)
	lamp(Z,11.0+minf(3.0,u.flash*0.5),GOLD)
	if u.hp<u.cap:
		arc(Z,39,BLACK,8,-PI/2,-PI/2+TAU*u.hp/u.cap)
		arc(Z,39,GOLD,4,-PI/2,-PI/2+TAU*u.hp/u.cap)
	stamp()

func orb(u: Unit, tint: Color, size: float, weight := 1.0) -> void:
	stamp(u.at(weight),t,size)
	disc(Z,45,Color(BLACK,0.9))
	for i in 5:
		var n := dir(i*TAU/5)
		jewel(n*38,n.angle()+1.32,21,8,MAUVE,tint)
	arc(Z,32,IVORY,2)
	arc(Z,54,GOLD,4,-PI/2,-PI/2+TAU*u.hp/u.cap)
	lamp(Z,15,tint)
	stamp()

# Hinged brass scutes carry the crest of the previous vertebra.
func dragon_link(u: Unit, phase: int) -> void:
	var tip := u.joint==9
	var tint := GOLD if u.weak else HOT
	# Both halves can take damage. Reserve brass blades and a white gem for
	# the high-damage joint, keeping a recessed, lit vent on its steel mate.
	var base := Color("843538") if u.weak else Color("303650")
	var trim := GOLD if u.weak else Color("98a5ba")
	var edge_light := AMBER if u.weak else Color("8293b3")
	var pulse := maxf(u.flash/6.0,1.0-u.alarm/63.0 if u.alarm else 0.0)
	if tip:
		for j in range(-2,3):
			var n := dir(PI+j*0.34)
			plate(n*(148-abs(j)*18),n*66+n.orthogonal()*17,n*27,n*54-n.orthogonal()*19,EMBER,tint)
	for side: int in [-1,1]:
		var y := Y*side
		var horn := y*(86+phase*5+8*sin(t*3.6+u.joint))-X*60
		plate(horn,y*47+X*32,y*29-X*20,y*55-X*42,base,trim)
		if u.weak:
			var flame := curve(horn,horn-X*46,horn-X*77+y*24,horn-X*(109+13*sin(t*8+side))+y*6)
			ribbon(flame,13,Color(FLARE,0.85),Color(CHERRY,0),Color(GOLD,0.67))
	# The moving horns are separate from the rigid plates and vent.
	# The tail has extra blades, so it has a different index offset.
	var kind := int(u.weak)+2*int(tip)
	var shell := scales[kind]
	if not shell or shell.economy!=economy or shell.pixel!=pixel:
		shell = Armour.new()
		shell.pixel = pixel
		shell.economy = economy
		var patina := BRONZE if u.weak else Color("47516a")
		for side: int in [-1,1]:
			var y := Y*side
			for i in 3:
				var v := X*(40-i*30)+y*40
				shell.plate(v-X*53+y*12,v-X*6+y*21,v+X*17-y*9,v-X*28-y*16,base.lerp(patina,0.36*i),edge_light)
				var ridge := v-X*24+y*10
				shell.tri(v-X*53+y*12,ridge,v-X*6+y*21,edge_light,patina,BLACK)
				shell.edge(ridge,v+X*10-y*6,Color(trim,0.8),2.4)
		shell.jewel(Z,PI,68,47,base,edge_light)
		shell.jewel(X*9,PI,58,31,BLACK,tint if u.weak else SHALE)
		for s: int in [-1,1]:
			var cap := Y*s*34
			shell.edge(cap,-X*42+cap*0.35,patina,4.2)
			shell.edge(cap,cap*0.5+X*26,edge_light,2.0)
		scales[kind] = shell
	shell.paint(self)
	if u.weak:
		disc(Z,35,BLACK)
		arc(Z,32,GOLD,3)
		jewel(Z,0,29,19,AMBER,IVORY)
		lamp(Z,11+pulse*5,tint)
		sigil(Z,67,Color(tint,0.68),t*1.75+u.joint)
	else:
		for i in range(-1,2):
			var v := X*(i*12)
			edge(v+Y*11-X*5,v-Y*11+X*5,EMBER.lerp(HOT,0.30+0.70*pulse),4)
		if pulse>0: halo(Z,35,Color(HOT,pulse*0.86))
	if u.hp<u.cap and u.hp>0:
		arc(Z,58,BLACK,7,-1.24,1.24)
		arc(Z,58,tint,4,-1.24,-1.24+2.48*u.hp/u.cap)

# Layer the cheek scales from the neck towards the brow. The recessed
# trailing edges catch the same heat that runs through the mane.
func cheek_scales(n: Vector2, heat: Color) -> void:
	for i in range(2,-1,-1):
		var x := 8-i*34
		var tip := X*(x-75)+n*(98-i*8)
		var edge_ := X*x+n*86
		var base := X*(x+24)+n*24
		var foot := X*(x-30)+n*30
		var ridge := tip.lerp(base,0.53)+n*9
		var lacquer := Color("ad2030").lerp(heat,0.12+0.13*(2-i))
		plate(tip-X*5,edge_,base,foot-X*5,BLACK,Color("3c1825"),4)
		tri(tip,edge_,ridge,Color("761323"),heat,lacquer)
		tri(edge_,base,ridge,AMBER,EMBER,lacquer)
		tri(tip,ridge,foot,EMBER,Color("711530"),BLACK)
		tri(foot,ridge,base,BLACK,Color("801729"),EMBER)
		edge(tip,edge_,AMBER,2.8)
		edge(foot,tip,Color("ff7540"),2.4)
		edge(tip,ridge,Color(GOLD,0.81),2.2)
		if not economy:
			var mark := tip.lerp(edge_,0.38)
			edge(mark,mark+X*16-n*13,Color("651328"),4.0)
			edge(mark+n*2,mark+X*16-n*11,GOLD,1.6)

func dragon_head(open: float, flash: float, rush: float) -> void:
	var heat := FLARE.lerp(IVORY,flash)
	halo(-X*26,195,Color(HOT,0.35))
	for s: int in [-1,1]:
		var n := Y*s
		# Long whiskers and branching antlers point away from the maw.
		for i in 5:
			var root := X*(39-25*i)+n*(58-i*3)
			var end := root-X*(135+52*rush+i*12)+n*(55+29*sin(i*1.6+t*4))
			var fire := curve(root,root+n*83-X*82,end-n*42+X*51,end)
			ribbon(fire,25-i*2,Color(heat,0.89),Color(EMBER,0),GOLD)
		var horn := -X*148+n*152
		plate(horn,-X*85+n*93,n*34+X*12,-X*35+n*93,BRONZE,IVORY,3.2)
		plate(n*174-X*70,n*104-X*70,n*80-X*53,n*103-X*43,BRONZE,IVORY)
		plate(n*113-X*164,n*117-X*107,n*100-X*87,n*87-X*102,BRONZE,GOLD)
		var fork := -X*74+n*99
		tri(horn,fork,-X*57+n*77,IVORY,GOLD,Color("703322"))
		edge(horn,fork,IVORY,2)
		for j in 3:
			var ring := fork.lerp(horn,0.14+j*0.15)
			var width := 9.0-j*1.7
			edge(ring-X*width,ring+n*width,Color("663526"),4.5)
			edge(ring-X*width+n*2,ring+n*(width+2),GOLD,1.9)
		cheek_scales(n,heat)
		var jaw := n*(20+open*28)
		plate(X*117+jaw,X*64+n*61,-X*52+n*38,X*62+jaw*0.46,SHALE.lerp(EMBER,0.6),GOLD,3.2)
		plate(X*88+n*48,X*26+n*59,-X*43+n*28,X*24+n*21,EMBER,IVORY)
		for i in 3:
			var gum := X*(66+19*i)+jaw
			tri(gum,gum+X*12,gum+X*4-n*(11+i*3),GOLD,IVORY,WHITE)
		var eye := X*32+n*42
		var axis := dir(s*0.44)
		jewel(eye,s*0.44,32,13,BLACK,IVORY)
		jewel(eye,s*0.44,22,8,Color("00c69c"),JADE)
		halo(eye,44,Color(JADE,0.51+0.34*open))
		edge(eye+axis*4,eye-axis*5,BLACK,3.7)
		disc(eye+axis*9,3.1,WHITE)
		var brow := eye+n*14
		plate(brow+axis*34,brow+n*8,brow-axis*29,brow-n*5,BRONZE,GOLD)
		var whisker := curve(X*99+jaw,X*202+n*(140+28*open),-X*46+n*191,-X*160+n*(173+21*cos(t*4)),28 if not economy else 14)
		ribbon(whisker,5.6,GOLD,Color(HOT,0.36),IVORY)
		star(whisker[4 if not economy else 2],5+open*4,IVORY)
	jewel(-X*38,0,108,40,BRONZE,IVORY)
	jewel(-X*10,0,78,27,EMBER,HOT)
	jewel(X*5,0,55,14,BRONZE,GOLD)
	var crest := -X*48
	bezel(crest,30,6,-0.85,BRONZE,GOLD)
	disc(crest,22,Color("6a1225"))
	for i in 6:
		var v := dir(i*TAU/6+t*0.58)
		tri(crest+v*22,crest+v.rotated(0.85)*19,crest,EMBER,AMBER,WHITE)
	lamp(crest,9+4*open,GOLD)
	for side: int in [-1,1]:
		var cheek := Y*side
		edge(crest+cheek*27,-X*84+cheek*10,AMBER,2.6)
		edge(X*21+cheek*14,-X*9+cheek*21,GOLD,2.3)
	tri(X*74,X*101+Y*(3+6*open),X*101-Y*(3+6*open),Color(heat,0),heat,AMBER)
	halo(X*84,54,Color(HOT,0.22+0.59*open))
	halo(X*117,45+42*open,Color(HOT,0.55+0.40*open))
	star(X*104,12+open*24,GOLD)

# Recess the gears beneath the hands. Only the meridian and main hour
# indices receive the white highlight used for the midnight cue.
func clock_gear(p: Vector2, angle: float, metal: Color, light: Color) -> void:
	disc(p,22,BLACK)
	for i in 10:
		var v := dir(angle+i*TAU/10)
		var n := v.orthogonal()
		var glint := metal.lerp(light,0.48*maxf(0.0,-v.y))
		edge(p+v*15,p+v*20,glint,5.5)
		if i%2==0: edge(p+v*4,p+v*14+n*2,metal,3.2)
	arc(p,15,metal,4)
	arc(p,16,Color(light,0.8),1.6,0.38,1.87)
	arc(p,13,Color(light,0.66),1.6,-2.9,-1.2)
	disc(p,6.2,metal)
	disc(p,3.8,BLACK)
	disc(p-Vector2.ONE,1.8,light)

func clock_face(metal: Color, shade: Color, light: Color, timepiece: float) -> void:
	var angle := -2.18+0.18*sin(timepiece*3)
	bezel(Z,169,12,angle,metal,IVORY)
	var dial := Color("102340").lerp(shade,0.29)
	for i in 48:
		var a := i*TAU/48
		var v := dir(a)
		var end := dir(a+TAU/48)
		var reflection := pow(cos(a-angle),4.0)
		var ink := dial.lerp(Color("555075"),reflection*0.39)
		tri(Z,v*156,end*156,BLACK,ink,ink)
	arc(Z,155,Color(light,0.68),1.7)
	arc(Z,129,Color(metal,0.64),2.0)
	arc(Z,111,metal,5)
	disc(Z,108,BLACK)

# Independent orbit, escapement and meridian. The outer wings open at midnight.
func orrery(open: float, flash: float, night: float, timepiece: float, breach:=0.0, lock:=-1.0, midnight:=false) -> void:
	var ivory := IVORY.lerp(WHITE,flash)
	var metal := Color("bc7942").lerp(Color("93628f"),night)
	var shade := Color("33293b").lerp(Color("2d1749"),night)
	var light_ink := GOLD.lerp(Color("ff7e54"),night)
	var width := 184+open*24
	halo(Z,388,Color(light_ink,0.31))
	for side: int in [-1,1]:
		var wing := X*side
		for i in range(5,-1,-1):
			var v := wing.rotated(side*(0.27-i*0.205-open*0.12))
			var root := v*(133+i*6)
			var tip := v*(317-i*11+open*(42+5*i))+Y*(47-i*6)
			var channel := v.orthogonal()*(side*(18+i*0.7))
			plate(tip,root-channel,root-v*38,root+channel,metal,ivory,2.5)
			var slit := tip.lerp(root,0.14)
			plate(slit,root+v*8-channel*0.63,root,root+v*8+channel*0.52,shade,light_ink,1.3)
			for j in 3:
				var along := root.lerp(tip,0.30+0.12*j)
				edge(along-channel*0.36,along+channel*0.42,Color(ivory,0.65),1.1)
			lamp(tip.lerp(root,0.18),2.9,light_ink)
		var p := wing*213+Y*44
		for j in range(5):
			var q := p+X*(j*3*side)+Y*(j*21)
			edge(q,q+Y*18,Color(GOLD,0.81),1.5)
			disc(q,3.4,metal)
		jewel(p+Y*118,PI/2,32,10,metal,ivory)
		var end := -Y*236+wing*33
		plate(end,wing*73-Y*131,-Y*76,wing*7-Y*141,metal,ivory)
	for j in 3:
		var w := width+35+j*13
		for i in 6:
			var a := i*TAU/6+timepiece*(1+j*0.72)
			arc(Z,w,Color(AMBER,0.32+0.08*j),1.6,a,a+0.74)
			if j==1: jewel(dir(a)*w,a+PI/2,16,5,shade,GOLD)
	clock_face(metal,shade,light_ink,timepiece)
	arc(Z,171,ivory,2)
	for i in 12:
		var a := i*PI/6-PI/2
		var n := dir(a)
		var adj := n.orthogonal()
		var r := 177+open*17+night*11
		var main := i%3==0
		var tip := n*(r+(44 if main else 17))
		plate(tip,n*(r-15)+adj*17,n*138,n*(r-16)-adj*17,metal,ivory)
		var socket := n*(r-6)
		tri(tip,socket-adj*10,socket+adj*10,Color(ivory,0.2),shade,metal)
		edge(tip,socket,Color(ivory,0.84),1.7)
		if main: jewel(socket,a,16,6,shade,light_ink)
		arc(Z,r-5,Color(AMBER,0.76),2,a+0.13,a+0.40)
		if main: star(tip,12+open*4,light_ink,a)
		jewel(n*139,a,21,6.2,light_ink,ivory)
		for j in range(1,5):
			var v := dir(a+j*PI/30)
			edge(v*144,v*153,Color(GOLD,0.67),2.1)
		disc(n*120,4.1 if main else 2.8,light_ink)
	arc(Z,113,metal,3)
	arc(Z,108,Color(ivory,0.55),1)
	for i in 16:
		var a := i*TAU/16+timepiece*1.7
		var v := dir(a)
		var n := v.orthogonal()
		var tip := v*101+n*14
		plate(tip,v*69+n*21,v*55,v*79-n*10,shade,metal,1.7)
		tri(tip,v*82+n*4,v*59,metal,shade,BLACK)
		edge(tip,v*81+n*4,Color(light_ink,0.56),1.7)
	if not economy:
		for i in 3:
			var orbit := i*TAU/3+timepiece*1.7+0.48
			clock_gear(dir(orbit)*81,-timepiece*6.8,metal,light_ink)
	var hole := 47+night*16+8*open
	bezel(Z,hole,7,-1.8,metal,light_ink)
	halo(Z,hole,Color(BLUE,0.24))
	arc(Z,hole-7,Color(ivory,0.74),1.8)
	for i in 6:
		var a := i*TAU/6-timepiece*5
		arc(Z,hole+5,Color(FLARE,0.79),2.6,a,a+0.63)
	for i in 2:
		var angle: float = timepiece*(2 if i else 0.5)+i*1.8-1.2
		if lock>=0:
			var hold := smoothstep(0.0,0.16,lock)*(1-smoothstep(1.02,1.16,lock))
			angle = lerp_angle(angle,clock_hand(midnight,minf(1,lock),1-i),hold)
		var v := dir(angle)
		var n := v.orthogonal()
		var tip := v*(121 if i else 96)
		var breadth := n*(6+3*i)
		bevel_outline(tip,breadth,-v*21,-breadth,BLACK,6.0)
		plate(tip,breadth,-v*21,-breadth,metal,ivory)
		edge(v*14,tip,ivory,2.8)
		edge(-v*13,-v*29,metal,5.6)
		disc(-v*26,5,light_ink)
		disc(-v*26,2.4,shade)
	bezel(Z,15,5,-2.0,metal,ivory)
	lamp(Z,7+flash*4,light_ink)
	if night>0.02:
		halo(Z,48,Color(IRIS,night*0.44),5.4)
		star(Z,17*night,ivory)
	if breach>0:
		# Let the same twelve sectors that fly apart in Finale.eclipse
		# separate at their joints, from the escapement out to the rim.
		var light := Color(IVORY,breach)
		for i in 12:
			var angle := (i+0.5)*PI/6
			var v := dir(angle)
			var root := v*(hole+4)
			var seam := v.orthogonal()*(2+2*breach)
			var tip := v*lerpf(hole+23,162,breach)
			tri(root-seam,root+seam,tip,light,Color(GOLD,breach),Color(FLARE,0.16*breach))
			edge(v*135,v*164,light,2.6*breach)
		halo(Z,157,Color(AMBER,breach*0.63))
		star(Z,(32+15*flash)*breach,IVORY,0)

func bell(u: Unit) -> void:
	halo(Z,105,Color(GOLD,0.54))
	for side: int in [-1,1]:
		var n := X*side
		plate(-Y*92,n*35-Y*18,n*26+Y*29,n*4+Y*17,BRONZE,GOLD)
		jewel(n*35,PI/2,55,10,SHALE,IVORY)
	jewel(Z,PI/2,49,25,BLACK,AMBER)
	lamp(Z,14,GOLD)
	edge(-X*41+Y*31,X*41+Y*31,IVORY,5)
	arc(Z,64,GOLD,3,-PI/2,-PI/2+TAU*u.hp/u.cap)

func pendulum(u: Unit) -> void:
	# A suspended lozenge remains distinct among round clock projectiles.
	plate(-Y*73,X*52,Y*70,-X*52,BLACK,AMBER)
	plate(-Y*58,X*39,Y*58,-X*39,BRONZE,IVORY)
	tri(-Y*57,Z,-X*38,GOLD,IVORY,AMBER)
	tri(X*38,Z,Y*57,BRONZE,GOLD,AMBER)
	for s: int in [-1,1]:
		var v := X*s
		edge(v*49,v*64,IVORY,3)
		jewel(v*64,v.angle(),7,5,BRONZE,GOLD)
	jewel(Z,PI/2,42,22,BLACK,GOLD)
	lamp(Z,14,GOLD)
	if u.hp<u.cap:
		arc(Z,57,BLACK,8,-PI/2,-PI/2+TAU*u.hp/u.cap)
		arc(Z,57,GOLD,4,-PI/2,-PI/2+TAU*u.hp/u.cap)
