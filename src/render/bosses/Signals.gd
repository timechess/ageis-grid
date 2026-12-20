extends "Passages.gd"
const Kite := preload("res://src/enemies/bosses/SunKite.gd")
const Clock := preload("res://src/enemies/bosses/LastHour.gd")
const Wyrm := preload("res://src/enemies/bosses/SkyWyrm.gd")
const Jelly := preload("res://src/enemies/bosses/Lantern.gd")

var weight := 1.0
var steady := false

func draw(canvas: Node2D, d: Variant, top: bool, blend := 1.0) -> void:
	weight = blend
	c = canvas
	t = (d.time-1.0+weight)/60.0
	if d.intro or d.finished: return
	for z: Zone in d.zones:
		if z.expired() or z.age<z.visible_from: continue
		if z.tag=="solar" and z.age<z.windup: continue
		if z.shape==Zone.Shape.SHUTTER and not top and d.boss is Clock:
			escapement(z,d.boss.phase==3)
		elif not top and d.boss and z.tag=="phase_"+d.boss.core.k:
			passage(d.boss.core.k,d.boss.phase,z,weight,steady)
		if top and z.age<z.windup and z.shape in [Zone.Shape.LANE,Zone.Shape.BAND,Zone.Shape.SHELTERS]:
			safe_rim(z,d.half_size)
		if top!=z.active(): continue
		var fade := 1.0-smoothstep(0,15,z.age-z.duration-z.windup)
		if fade<0.01: continue
		var progress := z.ramp()
		var color := Color(CHERRY if top else AMBER.lerp(CHERRY,smoothstep(0.55,1.0,progress)),fade)
		if z.spent and not z.tag.begins_with("phase_"): color = Color(Color("c38290"),0.53*fade)
		match z.shape:
			Zone.Shape.RAIL: rail(z,top,color,progress)
			Zone.Shape.DISK: disk(z,top,color,progress)
			Zone.Shape.RIPPLE: pulse(z,top,color,progress)
			Zone.Shape.SHUTTER: shutter(z,top,color,progress)
			Zone.Shape.LANE, Zone.Shape.BAND, Zone.Shape.SHELTERS:
				phase_wash(z,d.half_size,top,color,progress)
	# An escort's slipstream survives a stagger or a phase change.
	if not top:
		for u: Unit in d.units:
			if u.k=="V" and u.alarm>0: slipstream(u.exit_point,u.alarm,0.74)
	if d.boss:
		var brain: Flight = d.boss
		if top and brain.field_live() and d.craft and brain.phase_field.age<brain.phase_field.windup:
			guide(brain.phase_field,d.craft.pos,d.half_size,d.HIT_RADIUS)
		if brain is Wyrm and brain.forming and not top and not brain.field_live(): coil_forecast(brain)
		if brain.transition>0 or brain.stun>0: return
		if brain is Kite and not top: sun(brain)
		elif brain is Wyrm and not top: wyrm(brain)
		elif brain is Clock:
			hour(brain,top)
			if top and (d.mirror or brain.mirror_in>0): boundary(brain.arena,brain.mirror_in)
		elif brain is Jelly and not top: tentacles(brain,d)

# Keep the locked edge legible over a moving dragon or a folded wing.
# The thin line follows the same boundary even when the boss obscures it.
func safe_rim(z: Zone, half: Vector2) -> void:
	for pass_id in 2:
		var ink := Color(BLACK,0.54) if pass_id==0 else Color(SEA,0.94)
		var width := 7.0 if pass_id==0 else 3.4
		if z.shape==Zone.Shape.LANE:
			var tangent := z.b.orthogonal()*(half.length()+z.a.length()+180)
			for sign_: int in [-1,1]:
				var q := z.a+z.b*z.reach*sign_
				edge(q-tangent,q+tangent,ink,width)
		elif z.shape==Zone.Shape.BAND:
			arc(z.a,z.reach-z.breach,ink,width)
			arc(z.a,z.reach+z.breach,ink,width)
		else:
			arc(z.a,z.reach,ink,width)
			arc(z.b,z.reach,ink,width)

# One open chevron follows the pilot, never the other way around. It goes
# away as soon as the whole collision disc fits, including on the clock.
func guide(z: Zone, ship: Vector2, half: Vector2, radius: float) -> void:
	if z.sheltered(ship,radius): return
	var n := ship.direction_to(z.refuge(ship,half,radius))
	var v := n.orthogonal()
	var tip := ship+n*(radius+51)
	var points := PackedVector2Array([tip-n*23-v*19,tip,tip-n*23+v*19])
	stroke(points,Color(BLACK,0.92),12)
	stroke(points,Color(SEA,0.95),5.8)

# Keep the safe edge stationary. Secondary lines converge on it at release.
func phase_wash(z: Zone, half: Vector2, hot: bool, tint: Color, r: float) -> void:
	var alpha := tint.a
	var reach := half.length()+z.a.length()+180
	var warning := Color(tint,alpha*(0.17 if hot else 0.042+0.054*r))
	var light := Color(SEA,0.96*alpha)
	var cold := Color(SEA,alpha*(0.14 if hot else 0.078))
	var offset := 0.0 if steady else 91.0*(1.0-smoothstep(0.12,1.0,r))
	var size := 7.0 if hot else 3.4
	var motion := 0.0 if steady else t
	var rim := Color(tint,alpha*(0.83 if hot else 0.39+0.42*r))
	var inset := 17.0+offset
	if z.shape==Zone.Shape.LANE:
		var axis := z.b.orthogonal()
		var left := z.a-axis*reach
		var right := z.a+axis*reach
		edge(left,right,cold,z.reach*2)
		dash(left,right,Color(SEA,0.48*alpha),2.5,40)
		for side: int in [-1,1]:
			var n := side*z.b
			var h := n*z.reach
			var far := h+n*reach
			tri(left+h,right+h,left+far,warning,warning,warning)
			tri(left+far,right+h,right+far,warning,warning,warning)
			edge(left+h,right+h,light,size)
			edge(left+h+n*inset,right+h+n*inset,rim,size)
			for i in range(-8,9):
				var center := z.a+h+axis*(i*218+fposmod(motion*62,218))+n*(inset+9)
				stroke(PackedVector2Array([center-axis*19+n*14,center,center+axis*19+n*14]),rim,3.0)
	elif z.shape==Zone.Shape.BAND:
		var inner := z.reach-z.breach
		var outer := z.reach+z.breach
		disc(z.a,inner,warning)
		for i in 96:
			var u := dir(i*TAU/96)
			var v := dir((i+1)*TAU/96)
			tri(z.a+u*outer,z.a+v*outer,z.a+u*reach,warning,warning,warning)
			tri(z.a+v*reach,z.a+u*reach,z.a+v*outer,warning,warning,warning)
		arc(z.a,z.reach,cold,2*z.breach)
		for side: int in [-1,1]:
			var border := z.reach+z.breach*side
			arc(z.a,border,light,size)
			arc(z.a,border+side*inset,rim,size)
		for i in 24:
			var a := i*TAU/24+motion*0.06
			arc(z.a,z.reach,Color(light,alpha*0.69),2.4,a,a+0.10)
	else:
		# Paint the pressure, then cut two blue scale-shaped refuges out of it.
		edge(-X*half.x,X*half.x,warning,half.y*2)
		for center: Vector2 in [z.a,z.b]:
			disc(center,z.reach,Color(BLACK,(0.31 if hot else 0.68)*alpha))
			disc(center,z.reach,cold)
			arc(center,z.reach,light,size)
			arc(center,z.reach+inset,rim,size)
			for i in 8:
				var a := i*TAU/8+motion*0.1
				arc(center,z.reach-Flight.Duel.HIT_RADIUS,Color(SEA,0.49*alpha),2.8,a,a+0.33)
			crest("Y" if z.tag=="phase_Y" else "D",center,33,Color(SEA,0.72*alpha))

# Hold the edges at the actual collision radius. The paired pointers march
# inwards, not along the beam. The gaps in the centre disappear on firing.
func forecast(a: Vector2,b: Vector2,radius: float,r: float) -> void:
	var length := a.distance_to(b)
	if length<0.1 or radius<0.1: return
	var u := (b-a)/length
	var n := u.orthogonal()
	var urgent := smoothstep(0.53,0.96,r)
	var tint := Color("ffa66b").lerp(Color("ff465b"),urgent)
	var light := tint.lerp(IVORY,0.28+0.11*urgent)
	edge(a,b,Color(BLACK,0.46),radius*2+10)
	edge(a,b,Color(tint,0.095+0.13*urgent),radius*2)
	var thickness := clampf(radius*0.155,3.3,4.7)
	for s: int in [-1,1]:
		var offset := n*radius*s
		edge(a+offset,b+offset,Color(tint,0.32+0.33*urgent),thickness)
		dash(a+offset,b+offset,Color(tint,0.70+0.22*r),thickness+0.6,37)
	# A crown line starts 3,200 units off centre. Spread the cues over
	# its whole length so the middle of the arena always has a countdown.
	var marks := clampi(roundi(length/274),1,36)
	var arrow := clampf(radius*0.44,6.0,13.0)
	var reach := (radius-arrow)*pow(1.0-r,0.72)
	for j in marks:
		var at := a+u*length*(j+0.5)/marks
		for s: int in [-1,1]:
			var tip := at+n*reach*s
			var tail := tip+n*arrow*s
			edge(tail-u*arrow,tip,Color(light,0.69+0.3*r),3.0+urgent)
			edge(tip,tail+u*arrow,Color(light,0.69+0.3*r),3.0+urgent)

func rail(z: Zone, hot: bool, color: Color, r: float) -> void:
	if z.spent or z.age>=z.windup+z.duration:
		edge(z.a,z.b,Color("a5849e",0.20*color.a),2*z.width)
		return
	if not hot:
		forecast(z.a,z.b,z.width,r)
		return
	var normal := z.a.direction_to(z.b).orthogonal()
	var w := 2*z.width
	var silk := z.tag=="silk"
	edge(z.a,z.b,Color(color,0.15),w+(10 if silk else 29))
	edge(z.a,z.b,Color(color,0.39 if silk else 0.56),w)
	edge(z.a,z.b,Color(color.lightened(0.62),0.9),w*(0.24 if silk else 0.51))
	rail_inlay(z,color)
	edge(z.a,z.b,WHITE,3)
	for s: int in [-1,1]:
		var delta := normal*s*z.width
		edge(z.a+delta,z.b+delta,color,2.8)
	star(z.a,36,color,t)

# Interior ornaments never shift the two collision edges. Shapes are
# resolved along the locked segment so they also follow moving jaws.
func rail_inlay(z: Zone,ink: Color) -> void:
	var length := z.a.distance_to(z.b)
	if length<16 or z.width<5: return
	var u := (z.b-z.a)/length
	var n := u.orthogonal()
	var w := maxf(4,z.width*0.83)
	var head := z.age-z.windup
	var phase := head/float(z.duration) if not steady else 0.41
	var light := Color(IVORY,0.88)
	var deep := Color("8d193c",0.68)
	var count := clampi(roundi(length/142),2,40)
	var pitch := length/count
	match z.tag:
		"string","silk":
			var silk := z.tag=="silk"
			var period := TAU*clampi(count>>1,2,14)
			var osc := (1.0-0.54*phase)*cos(phase*TAU*1.6)
			var a := z.a
			for i in range(1,6*count+1):
				var f := i/(6.0*count)
				var at := z.a.lerp(z.b,f)
				var delta := sin(period*f+phase*TAU*float(silk))*(0.79 if silk else osc)
				var b := at+n*delta*w
				edge(a,b,light,2.6 if silk else 3.6)
				edge(2*at-b,2*(at-u*pitch/6)-a,Color("ffc9ec",0.69),2.1)
				if i%12==6:
					if silk: lamp(b,4.5,ROSE)
					else:
						edge(at-n*w,at+n*w,Color(IVORY,0.63),3)
						disc(at,4.6,IVORY)
				a = b
		"looking":
			for i in count:
				var a := z.a+u*pitch*i
				var b := a+u*pitch
				var h := n*w*(1 if i%2==0 else -1)
				var o := a.lerp(b,0.50+0.21*sin(phase*TAU+i))
				tri(a,b,o+h,Color(IRIS,0.55),deep,light)
				tri(a,b,o-h,Color(ROSE,0.64),light,Color("67357d",0.51))
				edge(a+h,o-h,Color(IVORY,0.74),2.3)
				if i%2==0: star(o,9,Color("ffb8ee"),0.76)
		"forge","ram_rail":
			for i in count:
				var a := z.a+u*pitch*(i+0.5)
				for s: int in [-1,1]:
					var q := a+n*w*s
					var tip := a+n*w*s*(0.58-0.34*phase)
					var off := u*pitch*0.26
					tri(q-off,q+off,tip,deep,Color(FLARE,0.42),light)
					edge(q-off,tip,GOLD,4.4)
					edge(tip,q+off,Color(IVORY,0.8),2.7)
		"dial","second","chime":
			for i in range(1,count*3):
				var q := z.a+u*(i*pitch/3)
				var delta := n*w*(0.91 if i%3==0 else 0.51)
				edge(q-delta,q+delta,light,3.3 if i%3==0 else 1.8)
				if i%12==0: jewel(q,u.angle(),23,6.0,ink,IVORY)
		"fang","fire_gate","sun_echo":
			var sun := z.tag=="sun_echo"
			for i in count:
				var a := z.a+u*pitch*(i+0.37)
				var tip := a+u*pitch*0.55
				for s: int in [-1,1]:
					var h := n*w*s
					tri(a+h,a-u*pitch*0.31,tip,Color(GOLD,0.87 if sun else 0.47),deep,light)
					edge(a+h,tip,IVORY if sun else GOLD,2.6)
				if not steady: edge(a,tip,light,4+sin(phase*TAU+i)*2)

const DEVICE := {"intercept":"K","ink":"J","furnace":"D","heartbeat":"O","echo":"O","slag":"A","tremolo":"R","flare":"Y"}

func strike(z: Zone,key: String,ink: Color) -> void:
	var p := z.a
	var r := z.width
	var f := (z.age-z.windup)/float(z.duration) if not steady else 0.44
	var a := 1.0-smoothstep(0.21,1.0,f)
	var light := Color(IVORY,0.87*a)
	halo(p,r*1.64,Color(ink,0.68*a))
	crest(key,p,r*(0.41+0.11*f),Color(IVORY,0.92-0.39*f))
	match key:
		"K":
			for i in 8:
				var v := dir(i*PI/4)
				var h := v.orthogonal()*10.0
				var q := p+v*(0.42+0.16*f)*r
				tri(q-h,q+h,p+v*r,ink,light,Color(GOLD,0.6*a))
		"J","R":
			for j in 3:
				var pulse_r := r*fposmod(f*0.76+j/3.0,1.0)
				if key=="R": arc(p,pulse_r,light,2.8)
				else:
					for i in 5:
						var theta := i*TAU/5+f*0.49
						arc(p,pulse_r,light,2.8,theta,theta+0.89)
						disc(p+dir(theta)*pulse_r,4.1,light)
		"A","D":
			for i in 9:
				var v := dir(i*TAU/9)
				var h := v.orthogonal()*(11+7*sin(i*2.31))
				var root := p+v*0.38*r
				var mid := p+v*0.65*r+h
				var tip := p+v*(0.73+0.25*sqrt(f))*r
				if key=="A":
					stroke([root,mid,tip],Color("ffe4a1",0.94-0.57*f),4.8)
					edge(mid,mid+h+v*0.14*r,light,2.5)
				else:
					tri(root,mid,tip,ink,light,Color(GOLD,0.55))
					edge(mid,tip,light,3.1)
		"O":
			for i in 24:
				var v := dir(i*PI/12)*r
				edge(p+v*(0.74 if i%2==0 else 0.87),p+v,light,3)
			var hand := dir(TAU*f-PI/2)*r
			edge(p-hand*0.21,p+hand,light,4.2)
		"Y":
			for i in 10:
				var v := dir(i*PI/5+0.31*f)
				var mid := p+v*r*(0.47+0.26*sqrt(f))
				var h := v.orthogonal()*r*0.17
				var tip := p+v*r*0.96
				tri(mid-h,mid+h,tip,Color(IRIS,0.54),light,Color(ROSE,0.72))
				edge(mid-h,tip,light,2.7)

func disk(z: Zone, hot: bool, color: Color, r: float) -> void:
	var w := z.width
	var key: String = DEVICE.get(z.tag,"")
	if z.spent or z.age>=z.windup+z.duration:
		arc(z.a,w,Color("c79daf",0.33*color.a),2.2)
		return
	disc(z.a,w,Color(color,(0.24 if hot else 0.08)*color.a))
	arc(z.a,w,color,6 if hot else 2.4)
	for i in 6:
		var a := i*PI/3+(t*0.9 if not steady else 0.0)
		var q := (1-r)*38
		arc(z.a,w+q,Color(color,color.a*0.8),3.7,a,a+0.57)
		edge(z.a+dir(a)*w,z.a+dir(a)*(w-17),Color(WHITE,0.76*color.a),2.4)
	if hot and key:
		strike(z,key,color)
	elif hot:
		halo(z.a,w*1.82,color,1.1)
		star(z.a,w*0.70,GOLD)
	elif key:
		var gauge := w*0.47
		crest(key,z.a,gauge*0.76,Color(color,0.58+0.34*r))
		arc(z.a,gauge,Color(color,0.28),2.1)
		if r>0.001: arc(z.a,gauge,Color(IVORY,0.85),3,-PI/2,TAU*r-PI/2)
	else:
		arc(z.a,15+83*(1-r),Color(color,color.a*0.79),2.0)
		edge(z.a-X*12,z.a+X*12,color,2.6)
		edge(z.a-Y*12,z.a+Y*12,color,2.6)

func pulse(z: Zone, hot: bool, color: Color, r: float) -> void:
	var radius := z.radius()
	var a := z.b.angle()
	var b := z.breach
	var opacity := color.a
	if not hot: radius = (z.reach if z.inward else 140.0)
	for side: int in [-1,1]:
		var v := dir(a+b*side)
		var from := maxf(140,radius-250) if hot else 140.0
		var to := minf(radius+330,z.reach) if hot else z.reach
		dash(z.a+v*from,z.a+v*to,Color(SEA,0.51*opacity),2.1,19)
		lamp(z.a+v*radius,5.0,SEA)
	for i in 3:
		var gap := z.a+z.b*(radius+(-1 if z.inward else 1)*(i*51+26))
		var u := z.b*(-1 if z.inward else 1)
		stroke(PackedVector2Array([gap+u.orthogonal()*19,gap+u*17,gap-u.orthogonal()*19]),Color(SEA,(0.82-i*0.17)*opacity),3)
	if hot:
		arc(z.a,radius,Color(color,0.19),z.width*3.8,a+b,a+TAU-b)
		arc(z.a,radius,color,z.width*2,a+b,a+TAU-b)
		arc(z.a,radius,IVORY,4.2,a+b,a+TAU-b)
		arc(z.a,radius+(22.0 if z.inward else -22.0),Color(color,0.51),2,a+b,a+TAU-b)
	else:
		for i in 28:
			var angle := a+b+i*(TAU-2*b)/28
			var span := (TAU-2*b)/28*0.72
			arc(z.a,radius,Color(color,0.62*opacity),3,angle,angle+span)
			var front := lerpf(144,z.reach,1-r if z.inward else r)
			arc(z.a,front,Color(color,0.27*opacity),2,angle,angle+span)

func corridor(a: Vector2, b: Vector2, width: float, progress: float, tint: Color) -> void:
	var axis := a.direction_to(b)
	var n := axis.orthogonal()
	var ink := tint.lerp(CHERRY,0.47+0.51*smoothstep(0.48,1,progress))
	edge(a,b,Color(BLACK,0.39),width*2+7)
	edge(a,b,Color(ink,0.084+0.082*progress),width*2)
	for side: int in [-1,1]:
		var delta := n*side*width
		dash(a+delta,b+delta,Color(ink,0.92),4.0,32)
		edge(a+delta,a.lerp(b,progress)+delta,ink,4.2)
	for i in 5:
		var p := a.lerp(b,fposmod(progress+i*0.17,1.0))
		stroke(PackedVector2Array([p+n*22,p+axis*24,p-n*22]),Color(ink.lerp(IVORY,0.26),0.78),4)
	sigil(b,width+20*(1-progress),ink,t)

func slipstream(p: Vector2, left: int, scale: float, heading := 0.0) -> void:
	stamp(p,heading,scale)
	var r := 102+6*cos(t*7)
	var f := clampf(left/28.0,0.0,1)
	halo(Z,r*1.6,Color(GOLD,0.34*f))
	for j in 8:
		var a := j*TAU/8-t*1.35
		arc(Z,r,Color(BLACK,f),11,a,a+0.65)
		arc(Z,r,Color(GOLD,f),6,a,a+0.65)
		arc(Z,r-5,Color(IVORY,f),1.8,a,a+0.65)
		edge(dir(a)*(r+16),dir(a)*(r-13),Color(WHITE,f),2.5)
	for i in range(-1,2):
		var a := Vector2(i*26+7*sin(t*6),0)
		stroke(PackedVector2Array([a-X*12-Y*24,a+X*10,a-X*12+Y*24]),Color(GOLD,f),6)
	stamp()

func sun(k: Kite) -> void:
	if k.gate_ticks>0: slipstream(k.gate,k.gate_ticks,1.0,k.lane.angle())
	if k.skill_tick>=k.windup or not k.windup: return
	var progress := k.skill_tick/float(k.windup)
	if k.action=="dive": corridor(k.start_pos,k.finish,k.radius,progress,AMBER)
	if k.action=="bank":
		var path := curve(k.origin,k.apex,k.apex,k.finish,44)
		if k.ambush:
			sigil(k.finish,158-52*progress,CHERRY,-t*1.6)
			halo(k.finish,150,Color(AMBER,0.46))
		curved_stroke(path,Color(AMBER,0.20),17)
		for i in range(0,43,2): edge(path[i],path[i+1],Color(AMBER,0.60),3)
	if k.action=="molt":
		for side: int in [-1,1]:
			var point := k.core.at(weight)+k.lane.orthogonal()*116*side
			for i in 3:
				var v := k.lane.rotated((0.27+i*0.21)*side)
				dash(point,point+v*711,Color(AMBER,0.55),2,18)

func coil_forecast(w: Wyrm) -> void:
	for i in 29:
		var a := i*TAU/29+w.theta+t*0.54
		arc(w.halo,w.RING,Color(AMBER,0.68),3.2,a,a+0.133)
	sigil(w.halo,86,Color(AMBER,0.6),-t)
	if w.forming or w.lap_time<=0:
		dash(w.core.at(weight),w.destination,Color(FLARE,0.62),3,20)

func fire_gate(w: Wyrm) -> void:
	var g := w.gate[0]
	if g.spent or g.age>=g.windup+g.duration: return
	var v := w.sweep_axis
	var across := v.orthogonal()
	var opening := g.a.lerp(w.gate[1].a,0.5)
	var finish := v*w.gate_edge+across*w.gate_line
	var unit := 1.0 if g.active() else g.ramp()
	for side: int in [-1,1]:
		var edge_ := across*side*(w.gate_radius-g.width)
		dash(opening+edge_,finish+edge_,Color(SEA,0.39),2.3,32)
		var at := opening+across*side*w.gate_radius
		jewel(at,v.angle(),30,18,FLARE,WHITE)
		jewel(at-across*side*27,v.angle(),21,9,SEA,ICE)
		for j in 3:
			var off := 36+j*64+fposmod(250*t,64)
			var p := at+across*side*off
			var tip := p+v*(24+unit*20)
			stroke(PackedVector2Array([p+across*14,tip,p-across*14]),Color(AMBER,0.9-j*0.2),4)
	if not g.active():
		for i in 7:
			var p := opening.lerp(finish,(i+0.5)/7)
			stroke(PackedVector2Array([p+across*27,p+v*19,p-across*27]),Color(SEA,0.73-0.38*i/7),3)

func wyrm(w: Wyrm) -> void:
	if not w.gate.is_empty(): fire_gate(w)
	if w.action=="coil":
		if w.lap_time<w.LAP: coil_forecast(w)
		elif w.joints.back().hp>0:
			var tip: Unit = w.joints.back()
			edge(tip.at(weight),w.core.at(weight),Color(FLARE,0.4),34)
			edge(tip.at(weight),w.core.at(weight),GOLD,7)
		if w.seal and w.seal.age<w.seal.windup:
			var charge := smoothstep(w.LAP-34,w.FURNACE,w.lap_time)
			for i in 7:
				var a := w.theta+TAU*i/7.0-w.turn*t*1.35
				var p := w.halo+dir(a)*(134-97*charge)
				jewel(p,a,14+charge*6,6,FLARE,GOLD)
	if w.skill_tick<=w.windup and w.windup>0:
		var progress := w.skill_tick/float(w.windup)
		if w.action=="hunt": corridor(w.start_pos,w.destination,w.radius,progress,AMBER)
		if w.action=="cross":
			for u in w.joints:
				if u.hp<=0 or not u.weak: continue
				dash(u.at(weight),u.at(weight)+u.lock*1280,Color(AMBER,0.47),2,22)
				sigil(u.at(weight),u.radius+24*(1-progress),CHERRY,t)
	for i in range(0,w.joints.size(),2):
		if w.joints[i].hp>0: continue
		var p := w.spine[i+1].lerp(w.spine[i+2],0.5)
		if w.action=="coil" and w.lap_time>=w.LAP-7:
			var axis := w.halo.direction_to(p)
			var across := axis.orthogonal()
			for j in 3:
				var q := p+axis*(j*48-45)
				stroke(PackedVector2Array([q+across*24,q+axis*18,q-across*24]),Color(SEA,0.90-j*0.16),6)
			continue
		for side: int in [-1,1]:
			var n := (w.spine[i+1]-w.spine[i+2]).normalized()*side
			var q := p+n*100
			stroke(PackedVector2Array([q+n.orthogonal()*19,q-n*12,q-n.orthogonal()*19]),Color(SEA,0.57),3)

func tentacles(j: Jelly, d: Variant) -> void:
	for u: Unit in d.units:
		if u.k!="pearl" or u.hp<=0: continue
		var normal := j.core.at(weight).direction_to(u.at(weight)).orthogonal()*(38*sin(t*3+u.joint))
		var strand := curve(j.core.at(weight),j.core.at(weight).lerp(u.at(weight),0.26)+normal,j.core.at(weight).lerp(u.at(weight),0.77)-normal,u.at(weight))
		stroke(strand,Color(ROSE,0.23),2.8)

# Choreography lives below the ships. Only the real, locked danger field
# moves to the foreground for the seven live frames of the strike.
func escapement(z: Zone, midnight: bool) -> void:
	var age := maxf(0,z.age-1+weight)
	var f := clampf(age/z.windup,0,1)
	var arrive := smoothstep(0,23,age)
	var release := smoothstep(z.windup,z.windup+21,age)
	var alpha := arrive*(1.0-release)
	if alpha<0.002: return
	var p := z.a
	var tint := IRIS if midnight else GOLD
	var hour := TAU/12
	var rotation := 0.0 if steady else (1-smoothstep(0.0,1.0,f))*(hour if midnight else PI)
	var radius := 557.0 if steady else 557+122*(1-arrive)+160*release
	var dim := Color(BLACK,alpha*(0.70 if midnight else 0.39))
	disc(p,radius+39,dim)
	if midnight:
		# A dark sun rises under the twelve lamps, one every eighth note.
		var eclipse := 399.0 if steady else lerpf(154,414,smoothstep(0.0,0.93,f))
		halo(p,eclipse*1.6,Color(IRIS,alpha*0.33))
		disc(p,eclipse,Color(Color("08091c"),alpha*0.92))
		arc(p,eclipse+12,Color(IRIS,alpha*0.12),46)
		arc(p,eclipse+4,Color(IRIS,alpha*0.31),14)
		arc(p,eclipse,Color(IVORY,alpha*0.82),3.6)
	else:
		for j in 4:
			var a := j*PI/2+rotation
			arc(p,radius-84,Color(tint,alpha*0.37),3.2,a,a+1.31)
			var q := p+dir(a)*(radius-84)
			var tip := dir(a-PI/2)
			stroke(PackedVector2Array([q-tip*18+dir(a)*14,q+tip*10,q-tip*18-dir(a)*14]),Color(tint,alpha*0.86),4)
	arc(p,radius+37,Color(tint,alpha*0.34),2.6)
	arc(p,radius-35,Color(tint,alpha*0.61),2.2)
	arc(p,radius,Color(tint,alpha*0.08),66)
	for i in 60:
		var a := -PI/2+i*TAU/60+rotation
		var v := dir(a)
		if i%5:
			edge(p+v*(radius-12),p+v*(radius+10),Color(tint,alpha*0.52),3.1)
			continue
		var lit := smoothstep(-0.03,0.045,f-i/60.0) if midnight else 1.0
		var point := p+v*radius
		var light := Color(IVORY,alpha*(0.21+lit*0.78))
		var metal := Color(tint,alpha*(0.2+lit*0.7))
		edge(point+v*49,point+v*(145 if i%15==0 else 82),Color(tint,alpha*(0.22+lit*0.33)),2.8)
		halo(point,84,Color(tint,alpha*lit*0.56))
		jewel(point,a,34 if i%15 else 46,13,metal,light)
		if midnight:
			arc(point,24,light,2)
			edge(point-v*57,p+v*420,Color(tint,lit*alpha*0.5),2.4)
	# Two hands meet at twelve. They never steer or move the cyan opening.
	if not steady:
		for k in 2:
			var a := clock_hand(midnight,f,k)
			var axis := dir(a)
			var n := axis.orthogonal()
			var tip := p+axis*(radius-(67 if k==0 else 173))
			var at := p+axis*108
			tri(p,at+n*14,tip,Color(tint,0.07*alpha),Color(tint,0.60*alpha),Color(tint,alpha*0.86))
			tri(p,at-n*14,tip,Color(tint,0.12*alpha),Color(tint,0.2*alpha),Color(tint,alpha*0.8))
			edge(p,tip,Color(IVORY,alpha*0.74),2.7)
	disc(p,45,Color(BLACK,alpha))
	arc(p,45,Color(tint,alpha),3.5)
	arc(p,28,Color(tint,alpha*0.7),7.5)
	if release>0.0 and not steady:
		arc(p,radius+release*540,Color(tint,alpha*0.68),8)

func shutter(z: Zone, hot: bool, ink: Color, r: float) -> void:
	var start := z.b.angle()+z.breach
	var span := TAU-2*z.breach
	var center := z.a
	var radius := z.reach
	var opacity := (0.18 if hot else 0.049+0.080*r)*ink.a
	for i in 48:
		var a := start+span*i/48.0
		var v := dir(a)
		var n := dir(a+span/48)
		tri(center,center+v*radius,center+n*radius,Color(ink,opacity*0.25),Color(ink,opacity),Color(ink,opacity))
		if i%4==0:
			edge(center+v*183,center+v*radius,Color(ink,opacity*1.4),3)
	if not steady and not hot and r<1.0:
		var dial := 115+minf(921,radius-115)*(1-r)
		arc(center,dial,Color(ink,0.13*ink.a),24,start,start+span)
		arc(center,dial,Color(ink,0.72*ink.a),3.8,start,start+span)
	if z.age>=z.windup+z.duration: return
	var a := start-z.breach
	# Offset each side inward by one hit radius. The cyan interior is the
	# pilot-center region where the entire ship clears both shutter blades.
	var apex := center+z.b*(Flight.Duel.HIT_RADIUS/maxf(0.01,sin(z.breach)))
	var left := z.b.rotated(-z.breach)
	var right := z.b.rotated(z.breach)
	tri(apex,apex+left*radius,apex+right*radius,Color(SEA,0.25),Color(SEA,0.08),Color(SEA,0.08))
	for side: Vector2 in [left,right]:
		dash(center,center+side*radius,Color(ink,0.75),3.2,22)
		edge(apex,apex+side*radius,Color(SEA,0.13),19)
		edge(apex,apex+side*radius,Color(SEA,0.98),7 if hot else 3.8)
	var clearance := z.breach-asin(Flight.Duel.HIT_RADIUS/422.0)
	arc(center,422,Color(SEA,0.32),38,a-clearance,a+clearance)
	var goal := center+z.b*422
	sigil(goal,52-13*r,SEA,0.0 if steady else -t)
	star(goal,25,SEA,PI/2)

func hand_forecast(pivot: Vector2, a: float, sense: int, angle: float) -> void:
	for j in 8:
		var v := dir(a+sense*j*angle/8)
		var pos := pivot+v*492
		var arrow := v.rotated(PI/2)*sense
		stroke(PackedVector2Array([pos+v*16,pos+arrow*16,pos-v*16]),Color(AMBER,0.87-j*0.09),3.6)

func inner_dial(pivot: Vector2) -> void:
	# At radius 302 the shield fits between the hub and either moving hand.
	# Keep the markers until the last damaging frame. The rest of the sky is live.
	var beat := 0.5+0.5*cos(t*6.0)
	arc(pivot,302,Color(BLACK,0.78),22)
	arc(pivot,302,Color(SEA,0.094+beat*0.074),31)
	for i in 12:
		var a := TAU*i/12+t*0.15
		arc(pivot,302,Color(SEA,0.79+beat*0.17),5,a-0.194,a+0.194)
		if i%3: continue
		var n := dir(a)
		var p := pivot+n*(324+beat*12)
		var wing := n.orthogonal()*19
		stroke(PackedVector2Array([p-wing,p-n*17,p+wing]),ICE,4.7)

func hour(o: Clock, top: bool) -> void:
	if not top and o.rewind_left:
		var progress := clampf((26.0-o.rewind_left+weight)/26.0,0,1)
		var hub := o.core.at(weight)
		for start in o.rewind_path:
			var delta := start-hub
			var head := hub+delta.rotated(-progress*0.80)*(1.0-progress*progress)
			var tail := maxf(progress-0.16,0.0)
			var end := hub+delta.rotated(-tail*0.80)*(1.0-tail*tail)
			stroke(PackedVector2Array([end,head]),Color(SEA,0.65*(1-progress)),3)
			jewel(head,head.angle_to_point(hub),11,4,SEA,IVORY)
	if not top:
		var hand := o.second_hand if o.hands.is_empty() else o.hands[0]
		if not hand and o.heart and o.heart.age<o.heart.windup+o.heart.duration: inner_dial(o.heart.a)
		if hand and hand.age<hand.windup+hand.duration:
			var hub := o.core.at(weight)
			inner_dial(hub)
			if hand.age<hand.windup:
				if hand==o.second_hand:
					hand_forecast(hub,o.hand_origin,o.hand_sign,o.CATCH_ARC)
				else:
					for i in 2:
						hand_forecast(hub,o.theta+i*PI,o.sweep_dir,o.sweep)
	if o.action=="echo" and not o.echo.is_empty():
		if not top:
			for i in range(1,o.echo.size()):
				var a := o.echo[i-1]
				var b := o.echo[i]
				if a.distance_to(b)>320 or a.distance_squared_to(b)<1: continue
				edge(a,b,Color(IRIS,0.20),29)
				if i%3: edge(a,b,Color(ROSE,0.78),2.9)
				if i%10==0: jewel(b,a.angle_to_point(b),11,7,IRIS,IVORY)
			sigil(o.echo[0],64,CHERRY,-t*1.85)
		elif o.ghost_active:
			stamp(o.ghost,o.ghost_dir.angle())
			halo(Z,109,CHERRY)
			plate(X*52,-X*32+Y*33,-X*16,-X*32-Y*33,CHERRY,WHITE)
			arc(Z,42,Color(IVORY,0.88),2)
			stamp()
	if o.action=="midnight" and o.toll>0 and not top:
		for j in 12:
			var n := dir(o.theta+o.turn*TAU*j/12)
			var lit := j<o.toll
			jewel(o.core.at(weight)+n*274,n.angle(),19,7,CHERRY if lit else BLACK,GOLD if lit else IRIS)

# The sky normally wraps. Inward-facing pointers appear well before the clock
# closes it. Keep the border visible even after the textual hint changes.
func boundary(half: Vector2, left: int) -> void:
	var sealed := left==0
	var extent := half-Vector2.ONE*9
	var color := CHERRY if sealed else GOLD
	var near := 1.0-smoothstep(0,88,left)
	for i in 4:
		var n := dir(i*PI*0.5)
		var tangent := n.orthogonal()
		var p := extent*n
		var reach := extent*tangent
		if sealed: edge(p-reach,p+reach,Color(CHERRY,0.7),5.0)
		else: dash(p-reach,p+reach,Color(GOLD,0.46+near*0.4),3.5,23)
		var marks := maxi(4,roundi(reach.length()/103))
		for j in marks:
			var center := p.lerp(p+reach,(j*2.0+1)/marks-1)
			var span := 11 if sealed else 14
			var tip := center-n*(17+12*near)
			edge(center-tangent*span,tip,Color(color,0.87),3)
			edge(tip,center+tangent*span,Color(color,0.87),3)
			if sealed: edge(tip,tip-n*6,IVORY,3.0)
