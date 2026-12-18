extends "Ink.gd"

# A small engraved mark for each ship. The same profile identifies the
# arrival, the wind-up at a landing site and the enemy's dossier.
func crest(key: String,p: Vector2,r: float,ink: Color) -> void:
	var x := X*r
	var y := Y*r
	var w := maxf(1.6,r*0.077)
	var pale := ink.lerp(Color(IVORY,ink.a),0.54)
	var dark := ink.darkened(0.50)
	match key:
		"K":
			for s: int in [-1,1]:
				var a := x*s
				var tip := p+a-y*0.55
				var heel := p+a*0.49+y*0.41
				tri(p-y*0.17,tip,heel,ink,pale,dark)
				edge(p-y*0.17,tip,pale,w)
				edge(p+a*0.12+y*0.33,heel,ink,w)
			edge(p+y*0.38,p+y,pale,w)
		"J":
			arc(p+y*0.13,r*0.84,ink,w,PI,TAU)
			arc(p+y*0.13,r*0.59,pale,w*0.74,PI+0.34,TAU-0.34)
			for i: int in [-2,-1,1,2]:
				var q := p+x*0.34*i+y*0.18
				stroke(curve(q,q-X*w*i,q+y*0.31+X*w*i,q+y*(1.02-absf(i)*0.20),6),ink,w*0.86)
		"D":
			arc(p,0.81*r,ink,2*w,-1.2,PI*1.27)
			arc(p,0.58*r,pale,w,0.34,PI)
			for i in 6:
				var a := dir(PI*1.23-i*0.60)
				tri(p+a*r*0.76,p+a*r*1.02,p+a.rotated(-0.37)*r*0.72,pale,ink,dark)
			tri(p+x*0.63-y*0.59,p-x*0.14-y*0.26,p-x*0.43-y*1.01,dark,pale,ink)
			edge(p-x*0.42-y*0.55,p+x*0.63-y*0.81,ink,w)
		"O":
			arc(p,r*0.88,ink,w)
			for i in 12:
				var v := dir(i*PI/6)*r
				edge(p+v*(0.59 if i%3==0 else 0.75),p+v,pale,w)
			edge(p-y*0.91,p+y*0.28,pale,w)
			edge(p-x*0.21+y*0.17,p+x*0.52-y*0.41,pale,w*1.2)
		"A":
			for s: int in [-1,1]:
				var u := x*s
				var arm := p+u*0.91-y*0.22
				var wrist := p+u*0.55+y*0.16
				tri(arm,wrist,p+u*0.62-y*0.82,ink,dark,pale)
				tri(arm,wrist,p+u*0.19-y*0.55,ink,dark,pale)
				stroke([arm,wrist,p+y*0.66],ink,w)
				edge(p+u*0.49+y*0.38,p+u*0.72+y*0.71,pale,w)
		"R":
			for s: int in [-1,1]:
				var v := x*s
				stroke(curve(p+v*0.61-y*0.82,p+v*1.26+y*0.56,p+v*0.19+y*0.36,p+y*0.72,9),ink,w*1.7)
				edge(p+v*0.31-y*0.45,p+v*0.31+y*0.39,pale,w*0.76)
			edge(p-y*0.74,p+y*0.87,pale,w)
			edge(p-x*0.57-y*0.44,p+x*0.57-y*0.44,pale,w)
		"Y":
			for s: int in [-1,1]:
				var v := x*s
				var a := p+v*0.47
				var b := p+v*0.91-y*0.68
				var q := p+v*0.66+y*0.77
				tri(p,b,a,ink,pale,dark)
				tri(p,a,q,pale,dark,ink)
				edge(p,b,pale,w)
				edge(a,q,ink,w)
				edge(p-y*0.30,p-y*0.71+v*0.26,ink,w*0.84)
	var h := r*0.24
	tri(p-X*h*0.70,p-Y*h,p+Y*h,ink,pale,dark)
	tri(p+X*h*0.70,p-Y*h,p+Y*h,dark,ink,pale)
	disc(p,r*0.079,Color(WHITE,ink.a))

func cartouche(key: String,p: Vector2,r: float,ink: Color,turn: float) -> void:
	halo(p,r*1.68,Color(ink,ink.a*0.36))
	arc(p,r,Color(ink,ink.a*0.45),1.8)
	for side: int in [-1,1]:
		var a := turn+PI*0.5*side
		arc(p,r*0.91,ink,2.1,a,a+2.44)
		disc(p+dir(a)*r*0.91,r*0.065,ink)
	crest(key,p,r*0.72,ink)
