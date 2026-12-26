extends "res://src/render/VectorInk.gd"

const Z := Vector2.ZERO
const X := Vector2.RIGHT
const WHITE := Color("fff5da")
const HOT := Color("ff524c")
const AMBER := Color("ffb24a")
const ROSE := Color("ff506f")
const INK := Color("100f20")
const METAL := Color("544050")
const BONE := Color("dcbaa1")
const COPPER := Color("b76750")
const BRASS := Color("ffc37e")
const IRON := Color("272034")
const JADE := Color("ced7a6")

func glow(p: Vector2, r: float, ink: Color) -> void:
	halo(p,5.4*r,Color(ink,0.51*ink.a))
	disc(p,r,ink)
	disc(p,r*0.5,WHITE)

# A folded armour plate with a raised keel, dark bevel and fine engraved edge.
func plate(a: Vector2,b: Vector2,ridge: Vector2,d: Vector2,ink: Color) -> void:
	if not economy:
		bevel_outline(a,b,ridge,d,INK,4)
	var rim := ink.lerp(WHITE,0.46)
	tri(a,b,ridge,rim,ink,ink.darkened(0.24))
	tri(a,ridge,d,ink.darkened(0.18),ink.darkened(0.73),IRON.lerp(ink,0.31))
	edge(a,ridge,ink.lightened(0.25),1.3)
	edge(a,b,BONE,1.5)
	if economy: return
	edge(a,a.lerp(b,0.42),WHITE,1.75)
	edge(a.lerp(d,0.27),d,Color(BRASS,0.58),1.5)
	edge(a.lerp(b,0.2),ridge.lerp(b,0.2),INK,1.2)
	if a.distance_squared_to(ridge)>1400:
		edge(a.lerp(d,0.21),ridge.lerp(d,0.21),Color(INK,0.72),1.1)
		edge(a.lerp(b,0.32),b.lerp(ridge,0.68),Color(WHITE,0.44),0.9)
		disc(a.lerp(ridge,0.79),1.8,INK)
		disc(a.lerp(ridge,0.79),0.86,BRASS)

func lance(p: Vector2, angle: float, length: float, width: float, ink: Color) -> void:
	var axis := Vector2.from_angle(angle)
	var side := axis.orthogonal()*width
	plate(p+axis*length,p+side,p-axis*length*0.57,p-side,ink)

func iris(p: Vector2,r: float,ink: Color,turn: float) -> void:
	disc(p,r+3.4,INK)
	arc(p,r+1,BRASS,1.9)
	arc(p,r-2,ink,2.2)
	for i in 3:
		var a := turn+TAU*i/3
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		tri(p+v*r*1.22+n*4,p+v*r*1.22-n*4,p+v*r*0.63,WHITE,COPPER,BONE)
		arc(p,r*0.71,BONE,1.7,a+0.31,a+1.39)
	glow(p,r*0.47,ink)
	edge(p-X*r*0.93,p+X*r*0.93,Color(ink,0.55),2.3)
	disc(p,r*0.26,WHITE)

# Cold gaskets, warm edges and a narrow throat. Engine exhaust tapers
# to zero and has no bright free end that could read as a projectile.
func drive(p: Vector2,axis: Vector2,thrust: float,ink: Color,half := 4.0) -> void:
	var n := axis.orthogonal()*half
	var tip := p-axis*(11+thrust*44)
	var dim := Color(ink,0)
	tri(p+n,p-n,tip,Color(ink,0.54),Color(ink,0.54),dim)
	tri(p+n*0.44,p-n*0.44,p.lerp(tip,0.70),WHITE,ink,dim)
	edge(p-n,p+n,INK,5)
	edge(p-n,p+n,ink,2.9)
	if not economy: halo(p,15,Color(ink,0.54),1.45)

func hinge(p: Vector2,r: float,ink: Color) -> void:
	disc(p,r+1.5,INK)
	disc(p,r,ink)
	disc(p,r*0.59,IRON)
	if not economy: edge(p-Vector2(0.57,0.35)*r,p+Vector2(0.57,0.35)*r,BONE,1.3)

func conduit(a: Vector2,b: Vector2,amount: float,ink: Color,width:=3.5) -> void:
	edge(a,b,INK,width+3.2)
	edge(a,b,METAL,width)
	if amount>0.01:
		var cap := a.lerp(b,amount)
		edge(a,cap,ink,width)
		edge(a.lerp(cap,0.7),cap,WHITE,width*0.51)
		if not economy: halo(cap,width*5,Color(ink,0.8))
