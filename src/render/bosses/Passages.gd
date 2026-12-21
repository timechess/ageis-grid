extends "Heraldry.gd"

# Stage-specific scenery is drawn under the field. Its outer ornaments
# can move; the inside edge is always drawn by the collision shape itself.
func passage(key: String, phase: int, z: Zone, blend: float, reduced: bool) -> void:
	var age := maxf(0.0,z.age-1.0+blend)
	var strength := smoothstep(0.0,18.0,age)*(1.0-smoothstep(z.windup,z.windup+20,age))
	if strength<0.003: return
	var f := clampf(age/z.windup,0.0,1.0)
	var last := phase==3
	var pose := 0.82 if reduced else smoothstep(0,1,f)
	var beat := (6 if last else 4)*f
	var pulse := 0.0 if reduced else 0.5-0.5*cos(TAU*beat)
	match key:
		"J": deep_current(z,pose,strength,pulse)
		"D": scale_vault(z,pose,strength,last)
		"A": furnace(z,pose,strength,last)
		"R": soundboard(z,pose,strength,pulse,last)
		"Y": looking_glass(z,pose,strength,last)
	if age>=z.windup and not reduced:
		fragments(key,z,(age-z.windup)/20.0,strength)

# Particles are sampled from the contact clock, so pausing or observing a
# fight cannot leave a free-running emitter on the next shell.
func fragments(key: String, z: Zone, f: float, opacity: float) -> void:
	if key not in ["A","Y","D"]: return
	var fade := opacity*(1.0-f*f)
	var count := 18 if economy else 48
	for i in count:
		var side := 1 if i%2 else -1
		var seed_ := cos(i*24.177)
		var along := sin(i*9.371+3.3)
		if key=="Y":
			var v := z.b.normalized().rotated((i%6)*PI/3.0)
			var n := v.orthogonal()*side
			var p := v*(670+seed_*748+f*along*310)+n*(67+f*(236+357*along))
			var tip := v.rotated(1.71*seed_+f*6.0)*(56+along*36)
			var h := tip.orthogonal()*(0.14+0.1*seed_)
			tri(p-h,p+h,p+tip,Color(IRIS,fade),Color(ROSE,0.33*fade),Color(ICE,0.91*fade))
			edge(p-h,p+tip,Color(ICE,fade),2.6)
		else:
			var n := z.b*side
			var p := z.a+n*z.reach+n.orthogonal()*seed_*1458
			if key=="D":
				n = dir(TAU*i/(count-1))
				p = (z.a if side>0 else z.b)+n*(z.reach+18)
			var speed := n*(432+seed_*328)+n.orthogonal()*along*355
			var tip := p+speed*f+Vector2.DOWN*f*f*179
			edge(tip,tip-speed*.086,Color(GOLD,0.78*fade),3.9)
			disc(tip,4.5+2*seed_,Color(IVORY,fade))

func shelter_bubble(z: Zone, ship: Vector2, reduced: bool) -> void:
	var strength := (1.0-smoothstep(z.windup+3,z.windup+19,z.age))
	if strength<=0.0 or (not z.carried and z.age>=z.windup): return
	var ready := smoothstep(0,roundi(z.windup/4.0),z.age)
	var radius := 99.0 if z.carried else 97.0
	for side in (1 if z.carried else 2):
		var center := ship if z.carried else z.b*(1.0 if side else -1.0)
		var tint := Color(SEA,strength*(0.44+0.54*ready))
		var spin := 0.0 if reduced else t*0.67
		disc(center,radius,Color(SEA,0.12*strength))
		arc(center,radius,tint,4)
		arc(center,radius-7,Color(ICE,tint.a*0.78),4,-2.8,-1.35)
		arc(center,radius-21,Color(ICE,tint.a*0.9),6,-2.53,-2.05)
		for i in 6:
			var v := dir(spin+i*TAU/6)
			disc(center+v*radius,4,IVORY)
		if not z.carried:
			crest("J",center,36,tint)
			arc(center,radius-32,Color(ICE,0.9),4,-PI/2,-PI/2+TAU*ready)

# The bell contracts inwards while the smaller current pushes outwards.
func deep_current(z: Zone, f: float, a: float, pulse: float) -> void:
	var outer := z.reach+z.breach
	var inner := z.reach-z.breach
	for j in (2 if economy else 3):
		var curl := smoothstep(0.17*j,0.66+0.17*j,f)
		var wave := outer+36+49*j+(1-curl)*328
		var ink := Color(IRIS.lerp(ROSE,j*0.5),a*(0.42-0.08*j))
		arc(z.a,wave,Color(ink,ink.a*0.17),22)
		arc(z.a,wave,ink,2.8)
		arc(z.a,inner*(0.28+0.63*curl)-j*38,ink,2.6)
	for j in range(0,16,2 if economy else 1):
		var n := dir(j*TAU/16+f*0.34)
		var v := n.orthogonal()
		var root := z.a+n*(outer+44+(1-f)*237)
		var tail := root+n*(136+48*cos(j*1.6)+19*pulse)+v*43
		var path := curve(root,root+n*72-v*54,tail-n*51+v*43,tail,6 if economy else 11)
		curved_stroke(path,Color(IRIS,0.47*a),2.4)
		disc(root,8+3*pulse,Color(ROSE,0.81*a))
		disc(root,3.8,Color(IVORY,0.87*a))

# Scales hinge towards the two real shelters. The radius already includes
# the benefit of any destroyed vertebrae.
func scale_vault(z: Zone, f: float, a: float, last: bool) -> void:
	var count := 6 if economy else (12 if last else 9)
	for side: int in [-1,1]:
		var p := z.a if side==1 else z.b
		for j in count:
			var delay := (j%3)*0.12
			var fold := smoothstep(delay,0.76+delay,f)
			var angle := (p.angle()+side*(j*TAU/count+(1-fold)*0.62))
			var n := dir(angle)
			var v := n.orthogonal()*side
			var base := p+n*(z.reach+39+(1-fold)*157)
			var w := (z.reach+76)*PI/count*0.82
			var point := base+n*(75+34*float(last))+v*(1-fold)*128
			var shade := Color(Color("9a4338").lerp(CHERRY,float(last)*0.53),0.46*a)
			var rim := Color(GOLD,0.72*a)
			tri(base-v*w,base+v*w,point,shade,Color(FLARE,a*0.23),Color(shade,0.05*a))
			stroke(PackedVector2Array([base-v*w,point,base+v*w]),rim,2.7)
			edge(base,point,Color(AMBER,0.33*a),2.0)

# Opposed pistons settle in pairs. The last shell brings the second pair
# down from farther away, leaving an incandescent seam behind.
func furnace(z: Zone, f: float, a: float, last: bool) -> void:
	for side: int in [-1,1]:
		var n := z.b*side
		var v := z.b.orthogonal()
		for j in range(-6,7):
			var delay := (0.14 if side<0 else 0.0)+absf(j)*0.044
			var load := smoothstep(delay,delay+0.46,f)
			var step := smoothstep(0.71,1,f)
			var gap := 34+(1.0-load)*269+(1-step)*(98 if last else 44)
			var p := z.a+v*(j*202)+n*(z.reach+gap)
			var edge_color := Color(AMBER.lerp(CHERRY,step*0.65 if last else 0.1),a*(0.34+0.45*load))
			var wall := p+n*1190
			var shade := Color(Color("371d31"),0.52*a)
			edge(p+n*32,wall,shade,156)
			if not economy:
				edge(p+n*28,wall,Color(edge_color,0.11*a),76)
				edge(p+n*119+v*29,wall+v*29,Color(AMBER,a*0.15),2.2)
			var shoulder := p+n*(131+float(j%2)*19)
			for sign_: int in [-1,1]:
				var side_v := v*sign_
				tri(p+side_v*47,p+n*38+side_v*79,shoulder+side_v*43,
					Color(edge_color,0.24*a),Color(FLARE,0.15*a),Color(shade,0.08*a))
				edge(shoulder+side_v*43,p+n*38+side_v*79,Color(AMBER,0.29*a),2.4)
			for line in (0 if economy else 3):
				var vent := shoulder+n*(26+line*16)
				edge(vent-v*23,vent+v*23,Color(BLACK,0.63*a),6)
				edge(vent-v*20,vent+v*20,Color(FLARE,0.37*a),1.6)
			var u := v*79
			var chamfer := n*38
			stroke(PackedVector2Array([p-u+chamfer,p-u*0.62,p+u*0.62,p+u+chamfer]),edge_color,4.1)
			edge(p+n*13-v*43,p+n*13+v*43,Color(IVORY,a*0.53*load),2.9)
			edge(p+n*67,p+n*(91+83*load),edge_color,3)

func soundboard(z: Zone, f: float, a: float, pulse: float, last: bool) -> void:
	var p := z.a.lerp(z.b,0.5)
	var u := z.a.direction_to(z.b)
	for layer in (2 if last else 1):
		var v := u.orthogonal()
		for side: int in [-1,1]:
			var origin := p+u*side*(558+93*(1-f))
			for j in range(-5,6,2 if economy else 1):
				var root := origin+v*j*103
				var amp := 0.5+0.5*cos(j*1.76+9.0*f)
				var tip := root+u*side*(68+amp*(118+218*pulse))
				var ink := Color(GOLD.lerp(IRIS,amp),a*0.36)
				tri(root-v*34,root+v*34,tip,ink,Color(ink,0.08),Color(WHITE,0.29*a))
				edge(root,tip,Color(ink,0.66*a),2.7)
				disc(tip,4.5,Color(IVORY,0.84*a))
		u = v

func looking_glass(z: Zone, f: float, a: float, last: bool) -> void:
	var count := 12 if last else 8
	for i in count:
		var angle := z.b.angle()+TAU*i/count
		var v := dir(angle)
		var h := v.orthogonal()*(1 if i%2 else -1)
		var root := v*(128+143*(1-f))
		var tip := v*(960+231*cos(i*1.8))+h*127
		var wing := root+v*416+h*(231+130*(1-f))
		var ink := Color(IRIS.lerp(ROSE,0.56+0.40*cos(i*3)),0.23*a)
		tri(root,wing,tip,Color(BLUE,0.11*a),ink,Color(ICE,0.025*a))
		edge(root,tip,Color(ICE,0.44*a),2.9)
		edge(wing,tip,Color(ink,0.52*a),2.1)
		disc(wing,5.3,Color(IVORY,0.6*a))
