extends "InstrumentCase.gd"

# Instrument rails shared by the archive and training desk. A lit edge and
# a pointer identify selection even when two adjacent coats are identical.
func entry(b: Rect2, ink: Color, chosen: bool, over: bool, tier := 0) -> void:
	var a := b.position
	var q := b.end
	var w := b.size.x
	var h := b.size.y
	var y := b.get_center().y
	var value := ink if chosen else (COLD if over else BLUE)
	var foot := q.y-2
	var v := Vector2(0,h*0.5-10)
	var p := Vector2(a.x+2,y)
	film(b,Color(VOID,0.45),Color(VOID,0.16),true)
	film(b,Color(ink,0.24 if chosen else (0.15 if over else 0.056)),Color(ink,0),true)
	rule(a.x,foot,w,value if chosen else Color(value,0.66),0.26)
	if over or chosen:
		edge(p-v,p+v,value,2.9)
		edge(p-v,p-v+Vector2(19,-8),value,1.9)
		edge(p+v,p+v+Vector2(19,8),value,1.9)
		tick(p,5.5,9.0,ICE)
		halo(p,38,Color(ink,0.74))
		halo(Vector2(q.x-12,y),51,Color(ink,0.24),1.8)
		for dir: int in [-1,1]:
			var t := Vector2(q.x-9,y)
			edge(t,t+Vector2(-7,8*dir),ink,2.1)
	if tier>0:
		var tone := BRASS if tier>=5 else (ink if tier>2 else COLD)
		for k in tier:
			var t := Vector2(a.x+122+k*10.5,foot-14)
			edge(t-Vector2(2,-4),t+Vector2(2,-4),tone,3.7)
	elif b.size.x>300:
		var t := a+Vector2(42,0)
		edge(t,t+Vector2(63,0),Color(ink,0.39),1.6)
	flush()

func specimen(p: Vector2, r: float, ink: Color) -> void:
	halo(p,r*1.86,Color(ink,0.17),1.32)
	disc(p,r*1.03,Color("051120eb"))
	halo(p,r*1.46,Color(ink,0.31))
	arc(p,r,Color(ink,0.43),1.8)
	arc(p,r*0.84,Color(ink,0.27),1.4)
	for i in 64:
		var v := Vector2.from_angle(TAU*i/64)
		var major := i%4==0
		edge(p+v*r*0.90,p+v*r*(1.01 if major else 0.954),Color(BRASS if major else ink,0.76 if major else 0.45),2.2 if major else 1.5)
		if i%16==0:
			var a := i*TAU/64.0
			arc(p,r*1.05,Color(ink,0.69),1.9,a-0.4,a+0.4)
			var anchor := p+v*r*1.05
			tick(anchor,4.5,7.2,BRASS)
			halo(anchor,21,Color(BRASS,0.38))
	flush()

func page(b: Rect2, ink: Color) -> void:
	console(b,ink,true)
	var a := b.position
	var w := b.size.x
	rule(a.x+30,a.y+149,w-260,Color(ink,0.63))
	for k in 3:
		var t := a+Vector2(49+k*9,149)
		edge(t-Vector2(2,-5),t+Vector2(2,-5),ink,2.4)
	var p := Vector2(b.end.x-139,a.y+99)
	for j in 3:
		arc(p,127+33*j,Color(ink,0.15-j*0.027),1.4,2.8,3.73)
	halo(a+Vector2(166,69),146,Color(ink,0.14),1.98)
	flush()
	specimen(p,81,ink)

func level(p: Vector2, ink: Color, count: int, first: int, second: int) -> void:
	# Marks are counts, matching the eight sockets rather than the number
	# of unique designs. An exclusive one-piece pact has its own readout.
	for i in 8:
		var a := p+Vector2(i*13,0)
		var on := i<count
		var c1 := ink if on else BLUE
		if i+1==first or (second>0 and i+1==second):
			tick(a,4.5,5.4,(BRASS if i+1==second else ICE) if on else BLUE)
		else:
			edge(a-Vector2(4,0),a+Vector2(4,0),c1,3.7 if on else 2.2)
	flush()
