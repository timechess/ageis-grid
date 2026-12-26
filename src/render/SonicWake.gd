extends "VectorInk.gd"

const P := preload("res://src/build/Pacts.gd")
const ICE := Color("77e9ff")
const WHITE := Color("effdff")

# Zero denotes an inactive drive. The layer count, recoil age and two
# flags are sampled together, even for a viewer joining midway through a ram.
const RUSH := 1 << 12
const MIXED := 1 << 13
const ADVANCED := 1 << 14

static func state(p: P, rushing: bool, age: int) -> int:
	if not p.active(P.RAM): return 0
	var code := 1+clampi(p.layers[P.RAM],0,240)
	code |= clampi(age,0,15)<<8
	if rushing: code |= RUSH
	if p.advanced(P.RAM): code |= ADVANCED
	for i in 6:
		if i!=P.RAM and p.active(i): return code | MIXED
	return code

func draw_wake(hull: Node2D, code: int, speed: float, time: float, elapsed: float, hurt: float, reduced: bool) -> void:
	if not (code&255) or not hull.visible or hurt>=10: return
	var intensity := (1.0-smoothstep(0,10,hurt))*(0.76 if code&MIXED else 1.0)
	var power := 1.0 if code&RUSH else smoothstep(230,930,speed)
	var age := ((code>>8)&15)+elapsed
	var recoil := smoothstep(0,2,age)*(1.0-smoothstep(2,11,age))
	var growth := clampf(((code&255)-1)/240.0,0.0,1.0)
	var p := hull.position
	# Heading and velocity diverge while drifting. Attach to the drawn pose.
	var axis := Vector2.from_angle(hull.rotation-PI/2)
	for sign_i: int in [-1,1]:
		var n := axis.orthogonal()*sign_i
		var sweep := 0. if reduced else power*(1-recoil)
		var root := p+n*(25-4*sweep)+axis*(13+5*sweep-7*recoil)
		var end := p+n*(38+7*sweep+11*recoil)-axis*(26+6*sweep)
		var lip := root.lerp(end,0.3)
		var dark := Color(Color("07101c"),intensity)
		var steel := Color(Color("59718c"),intensity)
		tri(root,lip+n*8,end,dark,steel,Color(WHITE,intensity))
		tri(root,lip-n*8,end,steel,dark,steel)
		edge(root,p+n*33-axis*11,Color(Color("ffad62"),intensity),3)
		for j in 3:
			var q := root.lerp(end,.36+j*.23)
			edge(q-n*4,q+n*5-axis*2,Color(Color("243244"),intensity),3.2)
			edge(q+n*2,q+n*6-axis*2,Color(WHITE,intensity*.8),1.9)
		# Deploy aft into the wake. Growth should change the silhouette
		# even while the pressure sheet is crossing a pale background.
		var open := power*(.54 if reduced else 1.-recoil)
		var throw_length := open*(17.+39.*growth)*(.56 if code&MIXED else 1.)
		var blade := end-axis*(17.+throw_length)+n*(2.+throw_length*.34)
		var hinge := end+axis*16+n*3
		var joint := end.lerp(blade,.45)
		var ridge := joint+n*(5.2+open*4.)
		tri(hinge,ridge,blade,steel,Color(ICE,intensity*.86),Color(WHITE,intensity))
		tri(hinge,joint-n*4,blade,dark,steel,Color(ICE,intensity*.76))
		edge(hinge,blade,Color(Color("0f2336"),intensity),3.1)
		if open>.1:
			edge(ridge,blade,Color(WHITE,intensity*open),2.1)
			edge(end,joint,Color(ICE,intensity*.87),2.0)
		if code&ADVANCED:
			var shoulder := ridge+n*(7.+8.*open+recoil*9.)
			var brace := hinge+n*11-axis*13
			tri(hinge,brace,shoulder,steel,Color(ICE,intensity),dark)
			tri(shoulder,ridge,blade,steel,dark,Color(WHITE,intensity))
			edge(hinge,brace,Color(WHITE,intensity),2.3)
			edge(brace,shoulder,Color(ICE,intensity*.88),2.6)
			edge(shoulder,blade,Color(Color("ffb369"),intensity),2.2)
		if power<0.02: continue
		var steps := 12 if economy else 22
		if not reduced and not economy:
			# The shock front peels away from the shoulder as the hull
			# recoils. The vapor sheet trails the front, never the nose.
			for i in steps+1:
				var u := .16+.84*i/steps
				var point := p+axis*(47-(63+growth*56)*u*u-recoil*20)+n*u*(42+power*39+recoil*32)
				var alpha := intensity*smoothstep(.16,.35,u)*(1-u*u)*power
				var wash := 13+growth*17+12*sin(PI*u)+20*recoil
				strip(point,point-axis*wash,Color(ICE,.31*alpha),Color(ICE,0),i==0)
			if recoil>.01:
				for j in 4:
					var u := (j+.35)/4.0
					var q := root.lerp(end,u)+n*(13+29*recoil)-axis*(u*42)
					_streak(q,axis,n,14+recoil*34,3,Color(WHITE,.85*recoil*intensity))
		for j in (3 if code&ADVANCED and not reduced and not economy else 2):
			var prev := p
			for i in steps+1:
				var u := 0.16+0.84*i/steps
				var q := p+axis*(47-j*23-(63+growth*56)*u*u-recoil*20)+n*u*(42+power*39+j*7+recoil*32)
				var alpha := intensity*smoothstep(0.16,0.35,u)*(1-u*u)*power*(1-j*0.28)
				if i and alpha>0.01:
					if not reduced: edge(prev,q,Color(ICE,alpha*0.20),12-j*3)
					edge(prev,q,Color(WHITE if j==0 else ICE,alpha),3.6-j*0.93)
					if not j and i%3==1: _streak(q,axis,n,(8+(13+i)*power),2.5,Color(ICE,alpha*0.7))
				prev = q
		if reduced: continue
		for j in (6 if economy else 12):
			var u := fposmod(time*2.7+j*0.618,1.0)
			var q := p+n*(29+j*2.7+u*24)-axis*(u*120-21)
			_streak(q,axis,n,14+power*32,1.6,Color(WHITE,sin(u*PI)*power*0.61*intensity))
	flush()

func _streak(q: Vector2, axis: Vector2, n: Vector2, length: float, width: float, tint: Color) -> void:
	tri(q-n*width,q-axis*length,q+n*width,Color(tint,tint.a*0.52),tint,Color(tint,0))
