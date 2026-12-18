extends "Ink.gd"

# A short, non-interactive coda. Sample positions copied on the winning tick,
# never the live controller: the fleet has already been released by this point.
func render(canvas: Node2D, key: String, p: Vector2, a: float, progress: float, trail: PackedVector2Array, reduced: bool) -> void:
	c = canvas
	var travel := 1.0-pow(1.0-progress,2)
	var span := 0.43 if reduced else 1.0
	var fade := 1.0-smoothstep(0.33,0.96,progress)
	if fade<=0.001: return
	match key:
		"K": sunlight(p,a,travel*span,fade)
		"J": drift(p,progress*span,fade)
		"D": embers(p,trail,progress,span,fade)
		"O": eclipse(p,progress,span,fade)
		"A": foundry(p,a,travel*span,fade)
		"R": resonance(p,travel*span,fade)
		"Y": scatter(p,a,travel*span,fade)
	flush()

# Part kills use just the material of the broken object. A real interrupt
# gets a separate stagger cue. Never fire these when a move simply expires.
func sever(canvas: Node2D, key: String, p: Vector2, angle: float, progress: float, reduced: bool, bell_link: Vector2) -> void:
	c = canvas
	var fade := 1.0-smoothstep(0.21,0.97,progress)
	if fade<0.005: return
	var x := 1.0-pow(1.0-progress,2.4)
	var flight := x*(0.54 if reduced else 1.0)
	var count := 5 if reduced else 9
	var tint := GOLD if key in ["A","D","O"] else (SEA if key=="R" else ICE)
	var dark := Color("935632") if key in ["A","D","O"] else Color("376d9a")
	if key=="Y": dark = Color("4451a2")
	halo(p,96-38*x,Color(BLACK,fade*0.76))
	if progress<0.30:
		var flash := 1.0-progress/0.30
		star(p,(26 if reduced else 46)*flash,tint,angle)
	# The two halves of a plucked string recoil outwards along its axis.
	if key=="R":
		# The peg has three tuning vanes. Separate them from the luminous
		# body of the lyre even if it has drifted across the socket.
		for i in 3:
			var a := -PI/2+i*TAU/3
			var q := p+dir(a)*(25+flight*101)
			jewel(q,a+flight*1.93,34*fade,12*fade,Color("154873",fade),Color(ICE,fade))
			arc(p,28+flight*74,Color(IVORY,fade),3.8*fade,a-0.79,a+0.79)
		for side: int in [-1,1]:
			var v := dir(angle)*side
			var n := v.orthogonal()
			var pivot := p+v*(8+flight*134)+n*sin(progress*PI*3)*fade*25
			var arc_points := curve(pivot,pivot+v*56+n*48*fade,p+v*174-n*37*fade,p+v*221,9)
			ribbon(arc_points,7*fade,Color(WHITE,fade),Color(SEA,0),Color(SEA,fade))
	elif key=="A":
		# The two blades turn away from their broken pivot, following the
		# actual attack axis. Keep the space between them open for the ship.
		for side: int in [-1,1]:
			var v := dir(angle+side*flight*1.32)
			var n := v.rotated(side*PI/2)
			var joint := p+dir(angle+side*1.31)*(27+flight*89)
			var tip := joint+v*(54*fade)-n*(14*fade)
			var root := joint-v*(40*fade)-n*(9*fade)
			plate(tip,joint+n*(26*fade),root,joint+n*(5*fade),Color("a24826",fade),Color(GOLD,fade),3)
			edge(tip,joint+n*(5*fade),Color(IVORY,fade),3.6*fade)
			jewel(joint,angle+side*flight*1.32,17*fade,10*fade,Color(BLACK,fade),Color(AMBER,fade))
			var rim := angle+side*1.31
			arc(p,24+flight*48,Color(GOLD,fade),4*fade,rim-0.88,rim+0.88)
	elif key=="O" and bell_link!=Z:
		broken_bell(p,bell_link,flight,fade,progress,reduced)
	elif key=="O" or key=="D":
		for side: int in [-1,1]:
			var a := angle+side*PI/2+flight*side
			var half := p+dir(a)*(13+flight*69)
			arc(half,32,Color(GOLD,fade),6,a-1.28,a+1.28)
			arc(half,39,Color(IVORY,fade),2,a-1.15,a+0.64)
	for i in count:
		var a := angle+i*TAU/count+0.09*sin(i*87.0)
		var v := dir(a)
		var q := p+v*(16+flight*(88+float(i*37%71)))
		var spin := a+progress*(2.8+i%3)*(-1 if i%2 else 1)
		var width := (12.0 if key=="Y" else 7.2)*fade
		var length := (38 if key=="Y" else 28)*fade
		var edge_tone := GOLD if i%4==0 else tint
		edge(q-v*34*fade,q,Color(edge_tone,0.53*fade),2.6)
		jewel(q,spin,length,width,Color(dark,fade),Color(edge_tone,fade))
		edge(q,q+dir(spin)*length,Color(WHITE,fade),2.5)
	flush()

# The clock tower splits at the lip. The four inlaid beads from its severed
# tether recoil to the clock rim. Only the last tower can stagger the boss.
func broken_bell(p: Vector2, link: Vector2, flight: float, fade: float, progress: float, reduced: bool) -> void:
	var shine := fade*(1-progress)
	if not reduced:
		halo(p,71,Color(GOLD,0.56*shine),2.7)
		star(p,73*shine,Color(IVORY,shine))
		var axis := link.normalized()
		for i in 4:
			var f := clampf((progress-i*0.047)*1.51,0,1)
			var q := p.lerp(p+link,smoothstep(0,1,f))
			var alpha := shine*sin(f*PI)
			if alpha<=0.003: continue
			edge(q-axis*56,q,Color(IRIS,alpha),4.7)
			jewel(q,axis.angle(),29,8,Color(IRIS,alpha),Color(IVORY,alpha))
	for side: int in [-1,1]:
		var n := X*side
		var root := p+n*(16+flight*108)+Y*(flight*flight*51)
		var stem := (-Y).rotated(-side*flight*1.46)
		var rim := n.rotated(-side*flight*1.46)
		plate(root+stem*76,root+rim*27,root+rim*20-stem*33,root-rim*6,
			Color("915225",fade),Color(GOLD,fade),3)
		edge(root-stem*33-rim*12,root-stem*33+rim*32,Color(IVORY,fade),5)
		arc(p,62+flight*100,Color(GOLD,fade),5*fade,n.angle()-0.52,n.angle()+0.52)

func sunlight(p: Vector2, angle: float, x: float, fade: float) -> void:
	# The two wings separate into swept, reflective pinions.
	for side: int in [-1,1]:
		for i in 11:
			var f := i/10.0
			var v := dir(angle+side*(0.21+1.8*f))
			var speed := 230+72*sin(i*1.78)
			var at := p+Y.rotated(angle)*side*(39+f*121)+v*x*speed-X.rotated(angle)*x*x*173
			var spin := angle+side*(0.54+f*1.5+x*(2+0.94*sin(i)))
			var length := (43-16*f)*fade
			edge(at-v*x*116,at,Color(SEA,0.37*fade),3)
			jewel(at,spin,length,(5+5*f)*fade,Color(BLUE,fade),Color(IVORY,fade))
			if i%2==0: star(at+dir(spin)*length,11*fade,GOLD,spin)
		var s := angle+side*1.20
		arc(p,84+232*x,Color(ICE,fade),3.2*fade,s-0.6,s+0.6)
	halo(p,106*fade,Color(GOLD,fade*0.54),5.5)

func drift(p: Vector2, x: float, fade: float) -> void:
	# Curl each tentacle up into a strand of floating glass bubbles.
	for k in 15:
		var a := k*2.39996
		var n := dir(a)
		var reach := (119+(k*71)%213)*x
		var tip := p+n*(38+reach)-Y*x*x*305
		for j in 4:
			var f := j/3.0
			var wave := sin(x*5.7+k+f*2.9)
			var at := tip-Y*(18+32*x)*f*3+X*(wave*47*f)
			var r := (6+(k*23)%17)*(1.0-0.57*f)*fade
			var tint := IRIS.lerp(ROSE,0.5+0.5*wave)
			halo(at,3.5*r,Color(tint,0.52*fade))
			arc(at,r,Color(tint,fade),2)
			arc(at,r*0.78,Color(WHITE,fade),1.9,3.47,4.76)
			if j==0 and k%3==0: star(at,r*0.86,tint,x*2.2)
	for i in 3:
		var radius := 160+183*x+i*27
		arc(p-Y*x*190,radius,Color(ROSE,0.58*fade),3,PI+0.14,TAU-0.14)

func embers(p: Vector2, points: PackedVector2Array, progress: float, span: float, fade: float) -> void:
	# The pulse travels along the actual remaining joints. Missing plates
	# never reappear, including when the skull is the only intact part.
	for index in range(-1,points.size()):
		var at := p if index<0 else points[index]
		var delay := (index+1)*0.032
		if progress<delay:
			# Retain the scale silhouette until the fracture wave reaches it.
			var facing := at.angle_to_point(p if index==0 else points[index-1])
			var heat := smoothstep(delay-0.09,delay,progress)
			var edge_color := CHERRY.lerp(GOLD,heat)
			jewel(at,facing,56,36,BLACK,edge_color)
			jewel(at,facing,28+12*heat,13+6*heat,edge_color,IVORY)
			star(at,12+14*heat,IVORY,facing)
			continue
		var age := clampf((progress-delay)/(0.91-delay),0,1)
		var alpha := fade*(1-age)
		var x := (1-pow(1-age,3))*span
		var ring := 55+137*x
		arc(at,ring,Color(GOLD,alpha),3.3)
		halo(at,224*alpha,Color(FLARE,alpha))
		for j in 6:
			var angle := j*TAU/6+index*1.7
			var axis := dir(angle)
			var pos := at+axis*(33+x*(97+(j*73+index*13)%124))-Y*(x*x*109)
			var ink := Color(CHERRY.lerp(GOLD,float(j%3)*0.45),alpha)
			jewel(pos,angle+index*0.12+age*3.7,34*alpha,14*alpha,ink,Color(IVORY,alpha))
			edge(pos-axis*63*x,pos,Color(GOLD,alpha*0.45),2.5)
		star(at,43*alpha,GOLD,age*3)

func eclipse(p: Vector2, age: float, span: float, fade: float) -> void:
	# Fragments of the twelve sectors orbit backwards, then fall into the
	# aperture. The two hands run at different rates until they cross.
	var out := sin(PI*pow(age,0.69))*span
	for i in 12:
		var a := i*PI/6-age*(2.2+0.4*sin(i*1.25))*span
		var r := (174+out*(207+57*sin(i*3.4)))*fade
		var v := dir(a)
		var n := v.orthogonal()
		var at := p+v*r
		var accent := GOLD.lerp(IRIS,0.75 if i%2 else 0.06)
		arc(p,r,Color(accent,fade),5*fade,a-0.19,a+0.19)
		arc(p,r*0.92,Color(IVORY,fade*0.80),2.2,a-0.17,a+0.17)
		for j in 5:
			var arm := dir(a+(j-2)*0.078)
			edge(p+arm*r,p+arm*(r+fade*(16 if j==2 else 7)),Color(IVORY,fade*0.8),2)
		jewel(at-v*27*fade,a+age*4*(1 if i%2 else -1),21*fade,9*fade,Color(accent,fade),Color(IVORY,fade))
		edge(at-n*32*fade,at+n*32*fade,Color(accent,0.34*fade),3)
		if i%3==0: star(at,19*fade,IVORY,a)
	var iris := (108+61*out)*fade
	halo(p,iris*3.8,Color(IRIS,fade*0.72))
	disc(p,iris,Color(BLACK,fade))
	arc(p,iris,Color(GOLD,fade),4)
	for i in 2:
		var a := -PI/2-(1.0-age)*TAU*(1.0 if i else 1.9)*span
		jewel(p+dir(a)*iris*0.69,a,iris*(0.97 if i else 0.62),8*fade,Color(FLARE,fade),Color(IVORY,fade))
	star(p,42*fade,IVORY,age*3)

func foundry(p: Vector2, a: float, x: float, fade: float) -> void:
	halo(p,400,Color(FLARE,fade*0.69))
	for j in 26:
		var v := dir(a+j*TAU/26)
		var q := p+v*(42+x*(193+j%4*77))+Y*(x*x)*120
		edge(q-v*(42+53*x),q,Color(FLARE,fade),6 if j%3==0 else 2)
		if j%3==0: jewel(q,v.angle()+x*3,34-12*x,14,Color(FLARE,fade),Color(GOLD,fade))
		else: disc(q,5,Color(IVORY,fade))
	arc(p,85+x*290,Color(GOLD,fade),8-6*x)

func resonance(p: Vector2, x: float, fade: float) -> void:
	for j in 8:
		var a := p+X*(j-3.5)*(19+x*85)
		var q := a-Y*(188+112*sin(j*1.04)+127*x)
		var points := curve(q,a-X*72,a+X*82,a+Y*234)
		stroke(points,Color(SEA,fade*0.36),9)
		stroke(points,Color(IVORY,fade),2.5)
		jewel(q,PI*x,21,9,Color(SEA,fade),Color(GOLD,fade))
	for i in 4:
		var r := 35+x*(138+97*i)
		arc(p,r,Color(SEA,fade*0.72),2+i)

func scatter(p: Vector2, a: float, x: float, fade: float) -> void:
	for side: int in [-1,1]:
		for i in 18:
			var drift_angle := a+side*(0.55+0.102*i)
			var width := 12+8*cos(i*3.5)
			var q := p+dir(drift_angle)*(75+16*(i%4)+x*(285+123*sin(i*7.6)))
			var axis := dir(drift_angle+side*x*(3+i%3))
			var n := axis.orthogonal()*width
			tri(q+n,q-n,q+axis*width*3.5,Color(IVORY,fade),Color(IRIS,fade*0.86),Color(ROSE,fade*0.33))
			edge(q+n,q+axis*width*3.5,Color(IRIS,fade),3)
	arc(p,82+x*248,Color(ROSE,fade*0.65),4)
