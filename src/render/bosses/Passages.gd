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
		"K": split_light(z,pose,strength)
		"J": deep_current(z,pose,strength,pulse)
		"D": scale_vault(z,pose,strength,last)
		"A": furnace(z,pose,strength,last)
		"R": harmonics(z,pose,strength,pulse,last)
		"Y": reflections(z,pose,strength,last)

# Two fans of refracted sunlight unfurl along the slanted flight corridor.
func split_light(z: Zone, f: float, a: float) -> void:
	for side: int in [-1,1]:
		var normal := z.b*side
		var tangent := normal.orthogonal()
		for j in 9:
			var k := j/8.0
			var close := smoothstep(k*0.24,0.7+k*0.28,f)
			var h := z.a+normal*(z.reach+28+174*(1-close))
			var root := h+tangent*(k*1660-830)
			var tip := root-normal.orthogonal()*(206+174*close)+normal*(113+238*k)
			var shade := Color(BLUE.lerp(IRIS,k),a*(0.12+0.16*close))
			var ray := Color(GOLD.lerp(IVORY,k),a*(0.31+0.37*close))
			tri(root,root+tangent*154,tip,shade,Color(ICE,0.06*a),Color(shade,0))
			edge(root,tip,ray,2.3)
			edge(root,root+tangent*117,Color(ICE,0.61*a),3.0)

# The bell contracts inwards while the smaller current pushes outwards.
func deep_current(z: Zone, f: float, a: float, pulse: float) -> void:
	var outer := z.reach+z.breach
	var inner := z.reach-z.breach
	for j in 3:
		var curl := smoothstep(0.17*j,0.66+0.17*j,f)
		var wave := outer+36+49*j+(1-curl)*328
		var ink := Color(IRIS.lerp(ROSE,j*0.5),a*(0.42-0.08*j))
		arc(z.a,wave,Color(ink,ink.a*0.17),22)
		arc(z.a,wave,ink,2.8)
		arc(z.a,inner*(0.28+0.63*curl)-j*38,ink,2.6)
	for j in 16:
		var n := dir(j*TAU/16+f*0.34)
		var v := n.orthogonal()
		var root := z.a+n*(outer+44+(1-f)*237)
		var tail := root+n*(136+48*cos(j*1.6)+19*pulse)+v*43
		var path := curve(root,root+n*72-v*54,tail-n*51+v*43,tail,11)
		curved_stroke(path,Color(IRIS,0.47*a),2.4)
		disc(root,8+3*pulse,Color(ROSE,0.81*a))
		disc(root,3.8,Color(IVORY,0.87*a))

# Scales hinge towards the two real shelters. The radius already includes
# the benefit of any destroyed vertebrae.
func scale_vault(z: Zone, f: float, a: float, last: bool) -> void:
	var count := 12 if last else 9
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
			edge(p+n*28,wall,Color(edge_color,0.11*a),76)
			edge(p+n*119+v*29,wall+v*29,Color(AMBER,a*0.15),2.2)
			var shoulder := p+n*(131+float(j%2)*19)
			for sign_: int in [-1,1]:
				var side_v := v*sign_
				tri(p+side_v*47,p+n*38+side_v*79,shoulder+side_v*43,
					Color(edge_color,0.24*a),Color(FLARE,0.15*a),Color(shade,0.08*a))
				edge(shoulder+side_v*43,p+n*38+side_v*79,Color(AMBER,0.29*a),2.4)
			for line in 3:
				var vent := shoulder+n*(26+line*16)
				edge(vent-v*23,vent+v*23,Color(BLACK,0.63*a),6)
				edge(vent-v*20,vent+v*20,Color(FLARE,0.37*a),1.6)
			var u := v*79
			var chamfer := n*38
			stroke(PackedVector2Array([p-u+chamfer,p-u*0.62,p+u*0.62,p+u+chamfer]),edge_color,4.1)
			edge(p+n*13-v*43,p+n*13+v*43,Color(IVORY,a*0.53*load),2.9)
			edge(p+n*67,p+n*(91+83*load),edge_color,3)

# Two banks of strings share motionless nodes. The envelope is plucked
# on the same beat that lights the corresponding mark in the HUD.
func harmonics(z: Zone, f: float, a: float, pulse: float, last: bool) -> void:
	var lobes := 6 if last else 4
	for side: int in [-1,1]:
		var border := z.reach+z.breach*side
		for row in 2:
			var radius := border+side*(43+38*row+42*(1-f))
			var trace := PackedVector2Array()
			for j in 97:
				var ang := TAU*j/96
				var shift := sin(ang*lobes)*(12+21*pulse)*(1.0-0.58*f)
				trace.append(z.a+dir(ang)*(radius+shift*(1 if row else -1)))
			var ink := Color(GOLD if row==0 else IRIS,a*(0.45+0.18*pulse))
			curved_stroke(trace,ink,2.8)
		for j in lobes*2:
			var n := dir(j*PI/lobes)
			var q := z.a+n*(border+side*(62+42*(1-f)))
			edge(q-n*29,q+n*29,Color(IVORY,0.6*a),2.3)
			disc(q,5+3*pulse,Color(GOLD,a*0.82))

# A pair of cold faceted wings counter-rotate; the two clear interiors
# remain exactly where they were when the field was locked.
func reflections(z: Zone, f: float, a: float, last: bool) -> void:
	var count := 12 if last else 8
	for side: int in [-1,1]:
		var p := z.a if side==1 else z.b
		for j in count:
			var twist := (1-f)*(1.13 if last else 0.74)
			var angle := p.angle()+side*(j*TAU/count+twist)
			var n := dir(angle)
			var v := n.orthogonal()*side
			var root := p+n*(z.reach+33+96*(1-f))
			var long := 0.5+0.5*cos(j*TAU*2/count)
			var tip := root+n*(71+132*long)+v*(75-149*f)
			var wing := root+n*34+v*(53+21*long)
			var ink := Color(IRIS.lerp(ROSE,long if last else 0.24),0.36*a)
			tri(root,wing,tip,Color(BLUE,0.22*a),ink,Color(ICE,0.054*a))
			edge(root,tip,Color(ICE,0.61*a),2.5)
			edge(wing,tip,Color(ink,0.42*a),2.1)
			disc(wing,4.3,Color(IVORY,0.6*a))
