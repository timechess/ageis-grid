extends "InstrumentCase.gd"

# Common stock for the flight deck, the maintenance cradle and the archive.
# Opaque values belong to the structures. Light is reserved for live hardware.
const BED := Color("080e13")
const GRAPHITE := Color("11191f")
const STEEL := Color("29343d")
const RIM := Color("5d707a")
const NICKEL := Color("c5d2d6")
const SIGNAL := Color("80e5ee")
const SAFFRON := Color("ffb54f")

func sheet(a: Vector2,b: Vector2,d: Vector2,e: Vector2,top: Color,bottom: Color) -> void:
	strip(a,b,top,top,true)
	strip(d,e,bottom,bottom,false)

func rib(a: Vector2,b: Vector2,width: float,top: Color,bottom: Color) -> void:
	var n := a.direction_to(b).orthogonal()*width*0.5
	sheet(a+n,b+n,a-n,b-n,top,bottom)

func screw(at: Vector2,rad := 4.5) -> void:
	disc(at+Vector2.DOWN,rad+0.6,RIM)
	disc(at,rad+0.6,BED)
	disc(at,rad*0.74,STEEL)
	var d := Vector2(rad*0.52,-rad*0.26)
	edge(at-d,at+d,BED,1.6)

func lamp(a: Vector2,b: Vector2,ink: Color,width := 3.0) -> void:
	edge(a,b,BED,width+4)
	edge(a,b,ink,width)
	var span := a.distance_to(b)
	if absf(a.x-b.x)>=absf(a.y-b.y):
		halo(a.lerp(b,0.5),width*5,Color(ink,0.36),maxf(1.2,span/(width*3)))
	else:
		halo(a.lerp(b,0.5),span*0.81,Color(ink,0.34),0.32)

func slashes(start: Vector2,count: int,ink: Color,step := 14.0,height := 13.0) -> void:
	for i in count:
		var b := start+Vector2(i*step,0)
		var a := b+Vector2(height*0.58,-height)
		var thickness := Vector2(step*0.48,0)
		sheet(a,a+thickness,b,b+thickness,ink,ink.darkened(0.15))

# A numbered section begins at a break in the rail. The end carries the
# fastener instead of four borders around each subordinate instrument.
func spine(x: float,top: float,bottom: float,side: int) -> void:
	var s := Vector2(side,0)
	var p := Vector2(x,top)
	var q := Vector2(x,bottom)
	edge(p,q,BED,11)
	edge(p+s*4,q+s*4,Color("39444c"),1.4)
	for dy: int in [1,-1]:
		var base := p if dy==1 else q
		var up := Vector2(0,dy)
		var a := base+s*11
		var b := a+up*59
		sheet(base,a,base+up*73,b,Color("52606a"),STEEL)
		edge(a,b,RIM,1.6)
		edge(b,base+up*73,RIM,1.6)
		screw(base+s*5.5+up*17,3.6)
	edge(p+s*5+Vector2(0,94),p+s*5+Vector2(0,141),RIM,2)

func crosshair(at: Vector2,r: float,ink: Color) -> void:
	edge(at+Vector2.LEFT*r,at+Vector2.RIGHT*r,ink,1.5)
	edge(at+Vector2.UP*r,at+Vector2.DOWN*r,ink,1.5)

func pointer(at: Vector2,size: float,ink: Color) -> void:
	tri(at,at+Vector2(-size,-size),at+Vector2(-size,size),ink,ink,ink)
