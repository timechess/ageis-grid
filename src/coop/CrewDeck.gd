extends "../ui/DeckArt.gd"

# A continuous equipment rail ties adjacent seats and draft slots together.
func rail(x: float,y: float,w: float) -> void:
	var p := Vector2(x,y)
	var q := p+Vector2(w,0)
	rib(p,q,10,Color("4a5964"),BED)
	edge(p-Vector2(0,5),q-Vector2(0,5),RIM,1.4)
	screw(p+Vector2(9,0))
	screw(q-Vector2(9,0))

func terminal() -> void:
	film(Rect2(0,145,907,916),Color("19242b"),Color("090f15"))
	spine(907,145,1061,-1)
	for y: int in [269,600]:
		slashes(Vector2(147,y),2,RIM,12,27)
	edge(Vector2(145,554),Vector2(850,554),Color("405059"),1.5)
	rule(140,816,720,RIM)
	flush()

func field(b: Rect2,focused: bool) -> void:
	film(b,BED,Color("111d25"))
	edge(b.position,Vector2(b.end.x,b.position.y),Color("05090c"),4.5)
	var p := Vector2(b.position.x,b.end.y)
	edge(p,b.end,SIGNAL if focused else RIM,2.4 if focused else 1.6)
	if focused: lamp(b.position,p,SIGNAL,3.3)
	flush()

func stations(b: Rect2,n: int) -> void:
	film(b,Color("1d2a31"),Color("0c131a"))
	rail(b.position.x,b.position.y,b.size.x)
	rail(b.position.x,b.end.y,b.size.x)
	for j in range(1,n):
		var x := b.position.x+b.size.x*j/n
		edge(Vector2(x,b.position.y+6),Vector2(x,b.end.y-6),BED,5)
		edge(Vector2(x+3,b.position.y+7),Vector2(x+3,b.end.y-7),Color("344149"),1.4)
	flush()

func berth(b: Rect2,ink: Color,occupied: bool,ready: bool) -> void:
	var center := b.get_center()
	var p := Vector2(center.x,b.position.y)
	var q := Vector2(center.x,b.end.y)
	var span := Vector2(59,0)
	if occupied:
		film(Rect2(p-span*1.7+Vector2(0,6),Vector2(span.x*3.4,202)),Color(ink,0.11),Color(ink,0.0))
		lamp(p-span,p+span,ink,4.2)
		if ready: lamp(q-span,q+span,SIGNAL,5)
	else:
		crosshair(center-Vector2(0,40),22,RIM)
		slashes(q-Vector2(26,20),5,STEEL,11,14)
	flush()

func station(b: Rect2,ink: Color,focus: bool,taken: bool) -> void:
	var p := b.position
	var q := b.end
	var base := Vector2(p.x,q.y)
	var extent := Vector2(b.size.x,0)
	if focus:
		film(b,Color(ink,0.13),Color(ink,0.03))
		lamp(p+Vector2(0,7),base-Vector2(0,7),ink,4)
		pointer(q-Vector2(16,29),8,ink)
	edge(base-Vector2(0,57),q-Vector2(0,57),Color("364751"),1.6)
	if taken:
		film(Rect2(base-Vector2(0,57),Vector2(b.size.x,55)),Color(ink,0.12),Color(ink,0.02),true)
		slashes(q-Vector2(72,21),3,Color(ink,0.7),11,16)
	else:
		var a := p+Vector2(17,12)
		edge(a,a+extent*0.074,ink if focus else RIM,3.3)
	flush()
