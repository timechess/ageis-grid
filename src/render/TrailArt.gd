extends RefCounted

const Exhaust := preload("res://src/build/TrailControl.gd")
const Unit := Exhaust.Unit
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const Weapon := preload("WeaponArt.gd")
const GOLD := Color("f4c285")
const BRONZE := Color("cd8457")
const SEA := Color("80c4bc")
const SILVER := Color("c5e1e8")
const DEEP := Color("0e2132")
const ICE := Color("def7ff")

static func clamp_mark(c: Node2D,at: Vector2,radius: float,tone: Color,phase: float,open := false) -> void:
	for side in 2:
		var a := phase+PI*side
		var v := Vector2.from_angle(a)
		var r := radius+(12 if open else 0)
		c.draw_arc(at,r,a-0.33,a+0.33,16,DEEP,6,true)
		c.draw_arc(at,r,a-0.33,a+0.33,16,tone,3.7,true)
		for dir: int in [-1,1]:
			var edge := v.rotated(0.33*dir)
			Face.plate(c,at+edge*(r+6),at+edge*(r-12),4.3,tone)

static func draw(c: Node2D,q: Exhaust) -> void:
	var now := q.now
	if now<q.guide_end:
		var v := -q.ship.heading
		for side: int in [-1,1]:
			var axis := v.rotated(0.44*side)
			var at := q.ship.pos+axis*74
			Face.plate(c,at-axis*29,at+axis*19,5.7,GOLD if now>=q.assign_at else BRONZE)
		if now>=q.assign_at: Mark.gem(c,q.ship.pos+v*74,v,ICE,6.8)
	if q.r.has(120):
		var marked: Unit
		for trail: Variant in q.lab.trail.clouds:
			var seg: Variant = trail.segment
			if seg.track<=0 or trail.through or seg.fade>=0 or not q.fx.valid(seg.target): continue
			if seg.target==marked: continue
			marked = seg.target
			clamp_mark(c,marked.p,marked.radius+24,GOLD,marked.p.angle_to_point(trail.center))
	if q.r.has(93):
		var stored := floori(q.r.progress.get("93:",0.0))
		for i in stored:
			var v := -q.ship.heading.rotated(0.33 if i else -0.33)
			Mark.gem(c,q.ship.pos+v*63,v,GOLD,9)
	for f in q.rings:
		var pos: Vector2 = f.pos
		var t: float = (f.end-now)/240.0
		for i in 3:
			var a := TAU*i/3.0+0.5
			c.draw_arc(pos,140,a,a+1.91,30,Color(SEA,0.37),2.5,true)
			if t>0: c.draw_arc(pos,140,a,a+1.91*t,30,SEA,3.6,true)
		if q.relock:
			clamp_mark(c,pos,140,SILVER,0.08,f.left>=0)
			if q.fx.valid(f.target):
				clamp_mark(c,f.target.p,f.target.radius+13,SEA,0.08)
		else:
			var nearest: Unit = q.fx.nearest(q.ship.pos)
			if nearest:
				var v := pos.direction_to(nearest.p)
				Face.plate(c,pos+v*121,pos+v*160,9,SEA)
	for f in q.charges:
		var at: Vector2 = f.pos
		var remaining := clampf((f.end-now)/36.0,0,1)
		for j in 3:
			var a := j*TAU/3-PI/2
			var v := Vector2.from_angle(a)
			var edge := at+v*165
			c.draw_arc(at,165,a-0.18,a+0.18,13,Color(GOLD,0.68),2.5,true)
			Mark.cut(c,edge-v*12,edge+v*6,GOLD,3.4)
			var k := clampf(remaining*3-j,0,1)
			var joint := v.rotated(k*0.56)
			Face.plate(c,at+v*17,at+joint*(47+48*k),11,BRONZE.lerp(GOLD,1-k))
		Mark.gem(c,at,Vector2.UP,GOLD,15-remaining*7)
	if now<q.sail_at+19:
		var t := clampf((now-q.sail_at)/19.0,0,1)
		var r: float = q.fx.flight.level(111,320,430)*(1-t*t*0.84)
		var a := q.sail_dir.angle()-PI/2
		for j in 6:
			var from := a+j*PI/6.0
			c.draw_arc(q.sail_origin,r,from,from+0.5,17,Color(ICE,1-t),3.3,true)
			var v := Vector2.from_angle(from+0.26)
			Face.plate(c,q.sail_origin+v*(r-48),q.sail_origin+v*r,5,Color(SILVER,1-t))

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var v := a.direction_to(b)
	var ink := Color(f.color,alpha)
	match int(f.kind):
		87,97:
			if not f.radius:
				Weapon.beam(c,a,b,ink,alpha,steady)
				return
			var weak: bool = f.get("weak",false)
			var r: float = f.radius*(1-alpha*alpha*0.65)
			for j in 3:
				var angle := TAU*j/3+0.12
				var from := Vector2.from_angle(angle)
				var to := from.rotated(0.49 if weak else 0.85)
				c.draw_arc(a,r,angle,angle+(0.92 if weak else 1.57),24,Color(ink,alpha*(0.45 if weak else 0.83)),4,true)
				Face.plate(c,a+from*r,a+to*r,7.2,ink)
				if f.get("linked",false):
					c.draw_arc(a,r+8,angle,angle+1.22,27,Color(SILVER,alpha),2.9,true)
		93:
			if f.life==13:
				Weapon.beam(c,a,b,ink,alpha,steady)
				Face.plate(c,a,a+v*minf(79,a.distance_to(b)),9,ink)
			else: Mark.gem(c,a.lerp(b,1-alpha),v,ink,11*alpha)
		111: Face.plate(c,a,b,6,ink)
		120: clamp_mark(c,a,f.radius+alpha*42,ink,0.65)
