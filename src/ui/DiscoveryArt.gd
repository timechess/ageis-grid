extends "DeckArt.gd"

# One open recovery bay. All the offers share the same vanishing point,
# shelf edge and selector track. Nothing moves behind the descriptions.
func stage(view: Rect2,ink: Color,t: float,reward := false) -> void:
	var start := view.position.x
	var right := view.end.x
	var wide := view.size.x
	var open := smoothstep(0.0,0.42,t)
	film(view,Color("0c151c"),Color("080e13"))
	film(Rect2(start,117,wide,258),Color("07121c"),Color("203643"))
	halo(Vector2(960,356),303,Color("649cb433"),3.8)
	# Exterior lights through the observation slit, far behind the pickups.
	for i in 91:
		var x := fposmod(372.8*i,wide)+start
		var y := fposmod(i*119.027+i*i*2.371,238)+125
		var v := Vector2(x,y)
		disc(v,1.3 if i%7 else 2.0,Color(NICKEL,0.34 if i%7 else 0.7))
		if not i%7: halo(v,13,Color(COLD,0.4))
	# The two side housings retract to open the bay.
	for side: int in [-1,1]:
		var u := Vector2(side,0)
		var base := Vector2(960+side*(855-105*(1-open)),118)
		var heel := base+Vector2(134*side,247)
		var outer := right if side==1 else start
		sheet(base,Vector2(outer,118),heel,Vector2(outer,365),STEEL,BED)
		rib(base,heel,44,Color("34414a"),BED)
		edge(base-u*15,heel-u*15,RIM,2.2)
		for k in 6:
			var point := base.lerp(heel,0.09+k*0.1)
			edge(point-u*8,point+u*8,RIM if k>1 else ink,6)
		var track := base-u*30
		lamp(track+Vector2(18*side,34),track+Vector2(65*side,120),ICE,4.6)
		halo(track+Vector2(34*side,64),115,Color(COLD,0.22))
		var a := Vector2(960+789*side,112)
		rib(a,a+u*146,12,RIM,STEEL)
		screw(a+u*19)
	film(Rect2(start,99,wide,24),Color("384752"),BED)
	edge(Vector2(start,98),Vector2(right,98),RIM,1.7)
	edge(Vector2(start,122),Vector2(right,122),BED,3.3)
	# Cross rails and floor shadows run the entire width of the apparatus.
	film(Rect2(start,357,wide,50),Color("25343e"),Color("11191f"))
	for j in range(-11,12):
		var a := Vector2(960+j*104,357)
		edge(a,a+Vector2(13*j,49),Color("101920"),2.0)
	edge(Vector2(start,358),Vector2(right,358),RIM,1.5)
	rib(Vector2(start,402),Vector2(right,402),11,Color("65737e"),STEEL)
	edge(Vector2(start,408),Vector2(right,408),BED,4.6)
	film(Rect2(start,411,wide,90),Color("1c282f"),Color("0d151c"))
	var x := Vector2(960,863 if reward else 806)
	rib(Vector2(88,x.y),Vector2(1832,x.y),13,Color("4c5960"),BED)
	edge(Vector2(88,x.y-2),Vector2(1832,x.y-2),BED,3.3)
	for side: int in [-1,1]:
		var a := x+Vector2(856*side,0)
		screw(a,6.0)
		slashes(Vector2(a.x-22,x.y+39),4,Color("4c5861"),11,14)
	if reward:
		flush()
		return
	# Stacked chevrons fold together as the gantry opens.
	var core := Vector2(168,51)
	for k in 3:
		var crest := core+Vector2(0,(k-1)*(17.0+(1-open)*8)-11)
		var foot := crest+Vector2(0,12)
		for side: int in [-1,1]:
			var wing := Vector2(28*side,12)
			var tone := ink if side<0 else ink.darkened(0.28)
			sheet(crest,crest+wing,foot,foot+wing,tone.lightened(0.26),tone)
			edge(crest,crest+wing,ICE,1.6)
	halo(core,47,Color(ink,0.20))
	slashes(Vector2(146,1011),7,RIM,12,14)
	edge(Vector2(249,1005),Vector2(1774,1005),STEEL,2.1)
	flush()

func orbit(p: Vector2,w: float,h: float,ink: Color,weight: float,from := 0.0,to := TAU) -> void:
	var ring := PackedVector2Array()
	var count := ceili(64.0*(to-from)/TAU)
	for j in count+1:
		var angle := lerpf(from,to,float(j)/count)
		ring.append(p+Vector2(w*cos(angle),h*sin(angle)))
	curved_stroke(ring,ink,weight)

func projector(b: Rect2,center: Vector2,hot: bool,held: bool,t: float,lift: float) -> void:
	var mid := center.x
	var rail := Vector2(mid,380)
	var span := minf(159,b.size.x*0.39)
	var power := smoothstep(0,0.32,t)
	var highlight := SAFFRON if hot else (SIGNAL if held else Color("9acddb"))
	var scale_x := span/150
	var x := Vector2(span,0)
	var y := Vector2.DOWN
	var angle := sin(PI*power)
	var halo_level := (0.21 if hot else 0.11)+angle*0.22
	halo(center,173,Color(highlight,halo_level),1.15)
	halo(rail,33,Color(BED,0.93),6.45*scale_x)
	# Stepped octagonal projector with an inset optical bed.
	var half := Vector2(span*0.73,0)
	var nose := rail+Vector2(0,18)
	var back := rail-Vector2(0,18)
	sheet(back-half,back+half,rail-x,rail+x,RIM,STEEL)
	sheet(rail-x,rail+x,nose-half,nose+half,Color("7a929c"),Color("283741"))
	sheet(nose-half,nose+half,nose-half+y*11,nose+half+y*11,STEEL,BED)
	for side: int in [-1,1]:
		var a := rail+x*side
		var q := nose+half*side
		sheet(a,q,a+y*10,q+y*10,Color("50616a"),BED)
		edge(a,q,Color("95a8b0"),1.6)
		edge(a-y*1.5,a-y*1.5-x*0.17*side,STEEL,3)
		edge(a-y*1.5-x*0.11*side,a-y*1.5-x*0.17*side,highlight,2)
		var jaw := a+x*0.046*side
		var end := jaw-x*0.06*side-y*(8.0+10.0*power)
		edge(jaw,end,Color("101b21"),11)
		edge(jaw,end,RIM,6)
		lamp(end,end-y*5,highlight)
	rib(nose-half,nose+half,3,NICKEL,STEEL)
	lamp(nose-half*0.39+y*5.6,nose+half*0.39+y*5.6,highlight,3.2)
	orbit(rail,span*0.76,13.8,Color("14232b"),9)
	orbit(rail,span*0.7,12.4,highlight,2.0)
	orbit(rail,span*0.56,8.3,Color(highlight,0.65),1.8)
	halo(rail,29,Color(highlight,0.34+0.28*angle),4.8*scale_x)
	var height := lerpf(76.0,241.0,power)
	var beam := Color(highlight,0.12+angle*0.2+lift*0.08)
	var dark := Color(highlight,0)
	sheet(rail-y*height-x*0.86,rail-y*height+x*0.86,rail-x*0.61,rail+x*0.61,dark,beam)
	for side: int in [-1,1]:
		var at := rail+x*0.61*side
		var tip := at+x*0.25*side-y*height
		sheet(tip,tip+x*0.113*side,at,at+x*0.052*side,dark,Color(highlight,0.24))
		for j in 4:
			var p := rail+x*(0.26+j*0.079)*side
			var d := Vector2(side*(8.0+j*2),-fposmod(41.231*j+side*15+t*76,133.0))
			disc(p+d,1.9,Color(highlight,0.75*power))
			halo(p+d,10,Color(highlight,0.57*power))
	if hot:
		var scan := Vector2(span*0.88,0)
		var tip := center-x*0.90-Vector2(0,28*lift)
		edge(tip,tip+y*56,highlight,3)
		edge(tip,tip+Vector2(17,0),highlight,2)
		edge(tip+scan*2,tip+scan*2+y*56,highlight,3)
		edge(tip+scan*2,tip+scan*2-Vector2(17,0),highlight,2)
	var cap := Vector2(mid,116)
	edge(cap-x*0.59,cap+x*0.59,BED,16)
	edge(cap-x*0.53,cap+x*0.53,RIM,6)
	lamp(cap-x*0.31,cap+x*0.31,highlight,4)
	flush()

func selector(b: Rect2,hot: bool,held: bool,level := 806.0) -> void:
	var p := Vector2(b.get_center().x,level)
	var x := Vector2(minf(b.size.x*0.42,204),0)
	var y := Vector2(0,31)
	if hot:
		var cut := Vector2(17,0)
		sheet(p-x+cut-y,p+x-y,p-x+y,p+x-cut+y,Color("ffce84"),SAFFRON)
		edge(p-x+cut-y,p+x-y,Color("ffeac7"),2.2)
		edge(p-x+y,p+x-cut+y,Color("c47c24"),2.5)
		slashes(p-x+Vector2(17,11),3,Color("805a2f"),9,22)
		pointer(p+x-Vector2(31,0),9,BED)
	else:
		var hue := SIGNAL if held else RIM
		lamp(p-x*0.23,p+x*0.23,hue,3.4)
		for side: int in [-1,1]:
			edge(p+x*side*0.74-y*0.25,p+x*side*0.74+y*0.25,hue,2.5)
	flush()
