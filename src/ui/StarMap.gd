extends "InstrumentCase.gd"
# The same celestial sphere sits under flight records, reward displays and
# flight school. Its chart is immutable; only rebuild on viewport changes.
var extent := Vector2.ZERO
var clearance := 0.0

func draw_chart(canvas: CanvasItem, size: Vector2, clear: float) -> void:
	if size!=extent or clearance!=clear:
		extent = size
		clearance = clear
		verts.clear()
		colors.clear()
		coords.clear()
		idx.clear()
		map()
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),idx,verts,colors,coords,PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())

func map() -> void:
	var size := extent
	var mid := size*0.5
	var unit := minf(size.x/1920.0,size.y/1080.0)
	if unit<=0: return
	strip(Vector2.ZERO,Vector2(size.x,0),Color("16252c"),Color("0f171e"),true)
	strip(Vector2(0,size.y),size,Color("060c10"),Color("0e181f"),false)
	halo(mid+Vector2(-687,116)*unit,680*unit,Color("33505a4a"),1.3)
	halo(mid+Vector2(368,271)*unit,622*unit,Color("41556258"),1.88)
	# Wide, counter-sloping dust lanes, away from the title baseline.
	for i in 42:
		var u := (i+0.5)/42.0
		var center := mid+Vector2(2160*u-1080,341-613*u+66*sin(i*2.5))*unit
		var ink := Color("7565591f") if i%5==0 else Color("50778a11")
		halo(center,unit*(235+132*cos(i*4.674)),ink,1.47)
	for i in 387:
		var p := Vector2(fposmod(0.75487766*i,1.0),fposmod(0.5698403*i,1.0))*size
		if p.y<maxf(clearance,74): continue
		var ink := Color(BRASS if i%9==0 else ICE,0.15+0.14*sin(i*2.39))
		if i%23==0:
			halo(p,23,Color(COLD,0.21))
			tick(p,2.9,4.8,Color(ICE,0.24))
		else: disc(p,1.3 if i%5 else 1.6,ink)
	var orbit := mid+Vector2(368,798)*unit
	for r: float in [1023.0,1044.0,1104.0,1110.0]:
		arc(orbit,r*unit,Color("aec7e010"),1.4,PI,TAU)
	for i in range(-112,94):
		var v := Vector2.from_angle(i*PI/258.0-PI/2)
		edge(orbit+v*(1044*unit),orbit+v*((1064 if i%8==0 else 1050)*unit),Color(BRASS,0.17),1.4)
		if i%24==0:
			var p := orbit+v*1107*unit
			tick(p,6,9,Color(BRASS,0.45))
			arc(p,12,Color(COLD,0.21),1.4)
	var pole := mid+Vector2(-841,905)*unit
	var r := unit*743
	for j in 3:
		for i in 81:
			var v := Vector2.from_angle(PI*lerpf(1.21,1.90,i/80.0))
			var limb := pole+v*r
			var a := 0.40+0.31*cos(0.103*i-2.6)
			if j==0: strip(limb,limb+v*91,Color(COLD,a*0.22),Color(BLUE,0),i==0)
			elif j==1: strip(limb,limb-v*32,Color(COLD,a*0.40),Color(BLUE,a*0.52),i==0)
			else: strip(limb-v*32,limb-v*288,Color(BLUE,a*0.52),Color(SHELL,0),i==0)
	arc(pole,r,Color(COLD,0.21),1.8,PI*1.21,PI*1.90)
	halo(mid+Vector2(-561,216)*unit,78*unit,Color("ffd69e2a"),2.5)
