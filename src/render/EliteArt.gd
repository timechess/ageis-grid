extends "res://src/render/bosses/Ink.gd"
const CombatInk := preload("res://src/ui/UiTokens.gd")

const METAL := Color("37587d")
const JADE := Color("2fb795")
const LILAC := Color("9451dc")
const EMBER := Color("c84639")

func draw(canvas: Node2D, u: Unit, clock: float) -> void:
	c = canvas
	t = clock
	var beat := 0.5+0.5*sin(t*6.4+u.flank)
	var open := 1.0-smoothstep(12,90,u.cd) if u.cd<=90 and u.disruption==0 else 0.0
	var outline := WHITE if u.flash>0 else IVORY
	var tone := AMBER
	match u.k:
		"p":
			tone = FLARE
			# Sawed shoulders and hinged forward mandibles.
			for side: int in [-1,1]:
				var n := Y*side
				var hinge := n*26-X*11
				plate(-X*55+n*16,hinge+n*13,X*14,Z,EMBER,AMBER)
				var tip := X*(59+open*17)+n*(20+open*22)
				plate(tip,hinge+n*21,hinge-X*21,hinge,Color("bd3f28"),outline)
				for i in 3:
					var at := hinge.lerp(tip,(i+1)*0.23)
					tri(at,at+X*10,at-n*10,AMBER,FLARE,CHERRY)
				lamp(hinge,6,GOLD)
			jewel(Z,0,48,20,EMBER,AMBER)
		"c":
			tone = IRIS
			for side: int in [-1,1]:
				for i in 3:
					var a := side*(0.64+0.67*i+0.2*open)
					var n := dir(a)
					var p := n*(35+5*sin(t*4.2+i))
					jewel(p,a+side*0.84,27-i*3,10,LILAC,ICE)
					edge(n*18,p,Color(IRIS,0.7),2)
			sigil(Z,28,IRIS,t*1.4)
			jewel(Z,0,32,21,BLUE,outline)
		"v":
			tone = SEA
			for i in 5:
				var a := TAU*i/5.0+t*0.85
				var n := dir(a)
				var side := n.orthogonal()
				var sail := curve(n*14,n*37-side*43,n*72-side*14,n*46+side*23)
				ribbon(sail,32+open*7,JADE,Color(SEA,0.4),ICE)
				jewel(n*20-side*7,a+1.1,14,6,METAL,SEA)
				lamp(sail[11],3,ICE)
			disc(Z,19,BLACK)
			arc(Z,20,outline,3)
		"s":
			tone = GOLD
			for sign_: int in [-1,1]:
				var n := Y*sign_
				plate(-X*62+n*35,-X*4+n*15,X*14,-X*36+n*8,METAL,outline)
				var gun := n*(8+open*6)
				plate(gun+X*(66+open*12),gun+n*6-X*4,gun-X*25,gun-n*4+X*2,Color("af8139"),GOLD)
				edge(gun,gun+X*63,CHERRY if open>0.7 else AMBER,2.7)
				lamp(gun+X*38,3+open*4,GOLD)
			jewel(-X*14,0,34,15,METAL,outline)
		"r":
			tone = ROSE
			for i in 3:
				var a := t*0.65+i*TAU/3.0
				arc(Z,37+4*beat,Color(ROSE,0.34),10,a,a+1.66)
				arc(Z,40+4*beat,outline,2,a,a+1.66)
				jewel(dir(a)*43,a-1.2,17,8,Color("ad3365"),GOLD)
			for i in 6:
				var a := -t*0.33+i*PI/3
				jewel(dir(a)*21,a,14+open*4,7,Color("ad3365"),ROSE)
			arc(Z,51+open*7,Color(ROSE,0.57),1.6)
	# Elite irises have a split gold mounting and two lateral highlights.
	disc(Z,18,BLACK)
	for i in 4:
		var a := PI*0.5*i+PI*0.25
		var v := dir(a)
		var tip := v*24
		tri(v*14+v.orthogonal()*4,v*14-v.orthogonal()*4,tip,IVORY,GOLD,METAL)
		arc(Z,16,GOLD,2.3,a+0.24,a+1.33)
	arc(Z,12,tone,2.8)
	lamp(Z,8+beat,WHITE if u.flash or u.disruption else tone)
	edge(-X*15,X*15,Color(tone,0.71),2.2)
	disc(Z,4.3,WHITE)
	if open>0.7: star(Z,12+open*6,CHERRY)
	flush()

func relay(canvas: Node2D, u: Unit, p: Vector2) -> void:
	c = canvas
	var tint := Color(CombatInk.ENEMY,0.78) if u.k=="mirror" else ROSE
	if u.owner:
		var host := u.owner as Unit
		edge(host.p,p,Color(tint,0.42),2)
		if u.k=="buoy" and host.link and host.link.hp>0:
			var ally := host.link as Unit
			edge(ally.p,p,Color(tint,0.24),8)
			edge(ally.p,p,tint,2)
	var a := u.spin
	sigil(p,36,tint,-a)
	if u.k=="mirror":
		jewel(p,a,32,16,Color(LILAC,0.6),tint)
		edge(p-dir(a)*23,p+dir(a)*25,WHITE,3)
	else:
		for i in 4:
			var theta := a+i*PI/2
			jewel(p+dir(theta)*15,theta,17,8,Color("bd4287"),ROSE)
	lamp(p,8,WHITE if u.flash else tint)
	edge(p+Vector2(-23,42),p+Vector2(23,42),BLACK,6)
	edge(p+Vector2(-23,42),p+Vector2(-23+46.0*u.hp/u.cap,42),tint,3)
	flush()
