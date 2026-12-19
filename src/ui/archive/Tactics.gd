extends "../DeckArt.gd"

# A schematic, deliberately independent of combat simulation. Motion only
# advances markers along permanently visible routes. The still view retains
# all warning lines, openings, priority targets and arrowheads.
const HOT := Color("ff916b")
const BRIGHT := Color("ffe090")
const COOL := Color("77e7ec")
const WHITE := Color("e4fafb")
const FIELD := Rect2(0,0,624,212)
var loop := 0.0

func arrow(at: Vector2,heading: Vector2,ink: Color,size := 11.0) -> void:
	var axis := heading.normalized()*size
	var wing := axis.orthogonal()*0.64
	tri(at,at-axis+wing,at-axis-wing,ink,ink,ink)

func route(a: Vector2,b: Vector2,rise := 0.0,ink := COOL) -> void:
	var points := PackedVector2Array()
	for j in 31:
		var t := j/30.0
		points.append(a.lerp(b,t)+Vector2(0,rise*4*t*(1-t)))
	for j in range(1,30,2): edge(points[j-1],points[j],Color(ink,0.82),2.9)
	arrow(b,b-points[-3],ink,15)
	var pos := a.lerp(b,loop)+Vector2(0,rise*4*loop*(1-loop))
	halo(pos,16,Color(ink,0.7))
	disc(pos,3.6,WHITE)

func pilot(p: Vector2,dir: Vector2) -> void:
	var axis := dir.normalized()
	var tip := p+axis*23
	var tail := p-axis*9
	halo(p,45,Color(COOL,0.39))
	for side: int in [-1,1]:
		var u := axis.orthogonal()*side
		var wing := p+u*17-axis*16
		tri(tip,tail,wing,WHITE,COOL,Color("247d98"))
		edge(wing,tip,COOL,2.2)
		edge(tail+u*5,tail+u*5-axis*14,COOL,2.2)
	edge(tip,tail,WHITE,2.0)

func contact(p: Vector2,r := 16.0) -> void:
	halo(p,r*2.6,Color(HOT,0.23))
	var rim := PackedVector2Array()
	for j in 7: rim.append(p+Vector2.from_angle(TAU*j/6)*r)
	stroke(rim,HOT,2.7)
	disc(p,r*0.87,BED)
	tick(p,r*0.31,r*0.58,HOT)
	for dy: int in [-1,1]:
		var q := p+Vector2(0,dy*r*1.3)
		edge(q,q-Vector2(0.85*r,0.31*dy*r),HOT,2.4)

func aim(p: Vector2,r := 19.0) -> void:
	for k in 4:
		var v := Vector2.from_angle(k*PI/2)
		edge(p+v*(r-5),p+v*(r+7),BRIGHT,2.7)
		arc(p,r,BRIGHT,2.0,k*PI/2+0.21,(k+1)*PI/2-0.21)
	halo(p,r*1.5,Color(BRIGHT,0.16))

func warning(a: Vector2,b: Vector2,strength := 1.0) -> void:
	edge(a,b,Color(HOT,0.074*strength),17)
	edge(a,b,Color(HOT,0.7*strength),2.5)
	var mark := a.lerp(b,loop)
	edge(mark,mark+mark.direction_to(b)*10,Color(WHITE,strength),3.8)

func shot(p: Vector2,r := 4.5) -> void:
	halo(p,r*2.9,Color(HOT,0.5))
	disc(p,r,HOT)
	disc(p,r*0.42,Color("ffebd9"))

func lock(p: Vector2) -> void:
	disc(p,10,BED)
	arc(p,10,HOT,3)
	shot(p,3.2)
	aim(p)

func flight(p: Vector2,q: Vector2) -> void:
	pilot(p,p.direction_to(q))
	route(p.lerp(q,0.12),q)

# A line of short salvos denotes an attack. Only a dashed path with
# an arrowhead asks the pilot to move.
func attack(p: Vector2,q: Vector2,margin := 24.0) -> void:
	var axis := p.direction_to(q)
	pilot(p,axis)
	var origin := p+axis*29
	var end := q-axis*margin
	for j in 3:
		var head := origin.lerp(end,(j+loop)/3)
		edge(head-axis*10,head,BRIGHT,3.5)
		disc(head,2.2,WHITE)

func grid() -> void:
	film(FIELD,Color("0c181f"),Color("091016"))
	for j in range(1,13):
		var pt := Vector2(j*48,0)
		edge(pt,pt+Vector2(0,212),Color("20313a"),1.0)
	for k in range(1,5):
		var pt := Vector2(0,k*46-9)
		edge(pt,pt+Vector2(624,0),Color("20313a"),1.0)
	edge(Vector2(0,106),Vector2(624,106),Color("293b43"),1.4)
	for j in 2:
		for k in 2:
			var p := Vector2(5+j*614,5+k*202)
			edge(p,p+Vector2(0,12-24*k),RIM,2)
			edge(p,p+Vector2(18-36*j,0),RIM,2)

func shield() -> void:
	var base := Vector2(248,102)
	contact(base,24)
	arc(base,55,HOT,5.0,-1.04,1.04)
	arc(base,60,Color(HOT,0.4),3.0,-0.88,0.88)
	for j in 4:
		var hit := Vector2(463-j*39-loop*39,104)
		edge(hit,hit+Vector2(11,0),BRIGHT,3.3)
	pilot(Vector2(510,110),Vector2(-1,-0.5))
	route(Vector2(478,94),Vector2(151,91),-65)
	aim(Vector2(192,103),18)
	arrow(Vector2(225,108),Vector2.RIGHT,BRIGHT,10)

func minefield(gravity: bool) -> void:
	var base := Vector2(120,106)
	contact(base)
	for side: int in [-1,1]:
		var pod := base+Vector2(23,side*57)
		edge(base+Vector2(0,side*23),pod,Color(HOT,0.7),2)
		lock(pod)
		if not gravity:
			var end := pod+Vector2(193,side*6)
			dash(pod+Vector2(25,0),end,HOT,1.8,7)
			shot(end,6)
	if gravity:
		var p := Vector2(342,106)
		var radius := 88.0-loop*15
		arc(p,radius,Color(HOT,0.82),3,0.44,TAU-0.44)
		for side: int in [-1,1]:
			var d := Vector2.from_angle(side*0.44)
			edge(p+d*(radius-14),p+d*(radius+14),COOL,4)
		for k in range(1,12):
			var d := Vector2.from_angle(k*TAU/12)
			edge(p+d*(radius-10),p+d*(radius-2),HOT,2.4)
		flight(Vector2(550,106),Vector2(335,106))
	else:
		warning(Vector2(336,42),Vector2(401,172))
		lock(Vector2(336,42))
		lock(Vector2(401,172))
		attack(Vector2(528,121),Vector2(401,172))

func lens(mirror: bool) -> void:
	var p := Vector2(112,105)
	contact(p,20)
	for side: int in [-1,1]:
		var q := Vector2(329,105+side*61)
		if mirror:
			warning(p,q)
			warning(q,Vector2(548,105-side*67),1 if side>0 else 0.55)
			edge(q-Vector2(6,17),q+Vector2(6,17),WHITE,5)
			aim(q,24)
		else:
			warning(p,q)
			warning(q,Vector2(471,105))
			lock(q)
	attack(Vector2(552,105),Vector2(329,44),31)

func tide() -> void:
	contact(Vector2(118,106))
	for j in 3:
		var upper := j%2==0
		var x := 248+j*112
		var gate := 66 if upper else 150
		for k in 10:
			var y := k*18+24
			if abs(y-gate)<26: continue
			shot(Vector2(x+10*sin(k*0.36),y),4)
		for s: int in [-1,1]:
			edge(Vector2(x-9,gate+s*26),Vector2(x+15,gate+s*26),COOL,2.7)
	route(Vector2(445,68),Vector2(259,67),83)
	flight(Vector2(547,67),Vector2(455,67))

func diagram(canvas: CanvasItem,key: String,t: float) -> void:
	c = canvas
	loop = fposmod(t*0.48+0.35,1.0)
	grid()
	var target := Vector2(122,106)
	match key:
		"S":
			contact(target,22)
			for column in 3:
				for j in range(-4,5):
					if abs(j)<2: continue
					shot(Vector2(182+column*102+loop*65,106+j*20))
			flight(Vector2(554,158),Vector2(479,105))
			route(Vector2(456,105),Vector2(222,105))
		"C":
			var pos := Vector2(160+366*smoothstep(0.0,0.64,loop),143)
			warning(Vector2(72,143),Vector2(499,143))
			arrow(Vector2(490,143),Vector2.RIGHT,HOT,16)
			contact(pos,22)
			aim(Vector2(526,143),34)
			flight(Vector2(468,112),Vector2(451,27))
		"B": shield()
		"H","r":
			var other := Vector2(486,106)
			var center := Vector2(303,106)
			contact(target,20)
			contact(other,24)
			if key=="H":
				edge(Vector2(148,106),Vector2(455,106),Color(HOT,0.36),10)
				warning(Vector2(148,106),Vector2(455,106))
				aim(center)
				flight(Vector2(303,176),Vector2(303,26))
			else:
				dash(target+Vector2.RIGHT*26,center,HOT,2.0,6)
				dash(center,other-Vector2.RIGHT*30,HOT,2.0,6)
				arc(other,39,Color(HOT,0.7),3.4)
				lock(center)
				attack(Vector2(424,47),center)
		"T":
			contact(target,23)
			var site := Vector2(351,106)
			dash(target+Vector2.RIGHT*27,site-Vector2.RIGHT*38,HOT,2.5,8)
			arc(site,67,Color(COOL,0.5),2.1)
			arc(site,72,Color(COOL,0.3),2.1)
			aim(site,28)
			flight(Vector2(539,106),site+Vector2.RIGHT*39)
		"L":
			contact(target,20)
			var core := Vector2(274,106)
			warning(target+Vector2(25,0),core)
			shot(core,16)
			aim(core,31)
			edge(core+Vector2(31,0),Vector2(564,106),Color(HOT,0.13),9)
			dash(core+Vector2(31,0),Vector2(564,106),Color(HOT,0.6),1.6,6)
			attack(Vector2(446,50),core,39)
		"M","g": minefield(key=="g")
		"V":
			contact(Vector2(479,106))
			var gate := Vector2(267,106)
			arc(gate,41,SAFFRON,5)
			arc(gate,46,Color(SAFFRON,0.35),3)
			dash(Vector2(68,106),gate-Vector2(54,0),HOT,2,8)
			dash(gate+Vector2(54,0),Vector2(450,106),HOT,2,8)
			flight(Vector2(204,165),Vector2(349,30))
			arrow(Vector2(335,43),Vector2(1,-1),COOL,14)
		"E","c": lens(key=="c")
		"N":
			contact(Vector2(182,106),26)
			for j in 5:
				lock(Vector2(182,106)+Vector2.from_angle((j-2)*0.67)*78)
			for j in 4:
				shot(Vector2(355+j*33-loop*30,140+11*sin(j)),3.5)
			attack(Vector2(477,71),Vector2(260,106))
		"p":
			contact(target)
			for s: int in [-1,1]:
				var a := Vector2(179,106+s*72)
				var b := Vector2(519,106-s*72)
				warning(a,b)
				arrow(b,b-a,HOT)
			flight(Vector2(348,106),Vector2(354,25))
		"v": tide()
		"s":
			contact(target)
			for i in range(-1,2):
				var y := 106+47*i
				warning(Vector2(165,y),Vector2(558,y),1 if i==0 else 0.48)
			flight(Vector2(465,106),Vector2(448,20))
			aim(target,34)
	flush()
