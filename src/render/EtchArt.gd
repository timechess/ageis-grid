extends RefCounted

const P := preload("res://src/build/Pacts.gd")
const Etch := preload("res://src/build/EtchControl.gd")
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const DARK := Color("121329")
const VIOLET := Color("b2a5eb")
const SILVER := Color("d4dbf9")
const WHITE := Color("f4faff")
const COPPER := Color("cfa382")
const BRASS := Color("edbb7e")
const Unit := Etch.Unit

static func slots(c: Node2D,center: Vector2,radius: float,ink: P.Etching,blocked: bool,up := false,solid := false) -> void:
	var count := ink.stacks
	# The last tick and the expiry share a step. Leave the collapsing cuts
	# visible for that impact even though no live mark remains.
	if not count and ink.pulse: count = ink.last_stacks
	if not count: return
	var r := clampf(radius+3,34,260)
	var spacing := minf(0.39,16.0/r)
	var h := smoothstep(0,6,ink.pulse) if not blocked and not ink.vaulted else 0.0
	var base := Color("5c6079") if blocked else VIOLET
	var shine := smoothstep(0,6,ink.fresh)
	for side in (2 if count>5 else 1):
		var n := ink.axis if not side else -ink.axis
		var teeth := mini(5,count-side*5)
		var from := n.angle()-2.45*spacing
		var to := from+teeth*spacing
		var lift := 11 if up else 0
		var rail := r+5.0+lift
		if teeth>1:
			c.draw_arc(center,rail-2,from,to,16,Color(DARK,0.90),24,true)
			c.draw_arc(center,rail-10,from,to,16,Color(VIOLET,0.43),2,true)
		if teeth==5:
			c.draw_arc(center,rail,from,to,16,Color(base,0.57),3.3,true)
			var progress := (to-from)*0.5*clampf(ink.remaining/120.0,0,1)
			if progress>0: c.draw_arc(center,rail+11,n.angle()-progress,n.angle()+progress,18,base,2.3,true)
		for i in teeth:
			var idx := side*5+i
			var v := n.rotated((i-2)*spacing)
			var g := v.orthogonal()
			var pressed := h if idx<ink.last_stacks else 0.0
			var peel := up and idx>=4
			var dist := r-6*pressed+(lift if peel else 0)
			var a := center+v*(dist-9)-g*3.3
			var b := center+v*(dist+13)+g*3.3
			var tone := Color("ffcf9e") if peel else base
			if idx==count-1: tone = tone.lerp(WHITE,shine)
			if peel and not solid:
				c.draw_polyline(PackedVector2Array([a,(a+b)*0.5+g*5,b,(a+b)*0.5-g*5,a]),tone,2,true)
			else:
				Mark.cut(c,a,b,tone.lerp(WHITE,pressed),5.6)
				c.draw_line(a,a.lerp(b,0.37),Color(SILVER,0.8),2.4,true)
			if pressed>0.08 and i%2==0:
				var knee := a-v*6+g*3
				var end := a-v*minf(0.6*r,29)*pressed-g*3
				c.draw_polyline(PackedVector2Array([a,knee,end]),Color(WHITE if ink.pulse>4 else VIOLET,pressed),2.9,true)
		if count==10:
			var a := center+n*(r-15-h*3)
			var notch := a-n*5
			c.draw_circle(notch,11,DARK)
			c.draw_arc(notch,9,0,TAU,6,base.lerp(WHITE,h),3.2,true)
			if up and solid: Mark.gem(c,notch,n,WHITE,5.3)
	if ink.vaulted and ink.pulse:
		Mark.gem(c,center+ink.axis*(r+27-ink.pulse*2),ink.axis,SILVER,ink.pulse)

static func draw(c: Node2D,e: Etch) -> void:
	var d: Variant = e.lab.duel
	if e.p.lens_rank and e.p.active(P.ETCH):
		var delay: float = 0 if d.lens_full else 1-d.afterglow/30.0
		for side: int in [-1,1]:
			if delay>=1 and side>0: continue
			var angle := PI/2+side*(0.17+delay*0.23)
			var a := e.ship.pos+Vector2.from_angle(angle)*72
			var b := e.ship.pos+Vector2.from_angle(angle+side*0.38)*66
			Face.plate(c,b,a,6,VIOLET if delay<1 else Color("657393"))
	for u: Unit in e.lab.sector.units:
		if u.hp<=0 or not (u.etch.stacks or u.etch.pulse): continue
		var at: Vector2 = u.prev.lerp(u.p,e.lab.fraction)
		var ready := e.subject==u
		slots(c,at,u.radius,u.etch,not e.fx.valid(u),ready,ready and e.aligned())
		if ready:
			var a := u.etch.axis.angle()+0.83
			var time := (e.deadline-e.now)/240.0
			if time>0:
				c.draw_arc(at,u.radius+32,a,a+time*1.34,20,DARK,7,true)
				c.draw_arc(at,u.radius+32,a,a+time*1.34,20,COPPER,3.6,true)
			if e.relaxed and e.aligned():
				var end := a+1.34*(1-e.relaxed/18.0)
				if end>a: c.draw_arc(at,u.radius+23,a,end,20,WHITE,4,true)
	if e.tremors:
		var at := e.hub.p if e.hub else e.origin
		var r := e.hub.radius+33 if e.hub else 67.0
		for i in 10:
			var a := i*TAU/10.0+PI/10.0
			var v := Vector2.from_angle(a)
			var g := v.orthogonal()
			var tip := at+v*r
			c.draw_polyline(PackedVector2Array([tip-g*9-v*4,tip-g*6,tip+g*7,tip+g*9-v*5]),Color(SILVER,0.8),2.8,true)
			if i<e.tremors: Mark.cut(c,tip+v*4,tip+v*12,BRASS,4.6)

static func ray(c: Node2D,f: Dictionary,alpha: float) -> void:
	var a: Vector2 = f.a
	var v := Vector2.RIGHT
	var radius: float = f.radius
	if f.has("target") and f.target.hp>0: a = f.target.p
	match int(f.kind):
		71:
			var spread := smoothstep(0,0.4,1-alpha)
			for j: int in f.slots:
				var w: Vector2 = f.axis.rotated((PI if j>4 else 0.0)+((j%5)-2)*minf(0.34,16.0/maxf(radius,34)))
				var root := a+w*(radius-8)
				var joint := root+w*17*spread
				Mark.cut(c,root,joint,Color(VIOLET,alpha),3.3)
				var g := w.orthogonal()
				for side: int in [-1,1]:
					c.draw_line(joint,joint+(w*10+g*10*side)*spread,Color(SILVER,alpha),2.6,true)
			var apex: Vector2 = a+f.axis*(radius+17)
			for j: int in f.petals:
				v = f.axis.rotated(TAU*j/f.petals)
				Face.plate(c,apex,apex+v*34*spread,5,Color(WHITE,alpha))
		90:
			for i in 6:
				var angle := i*TAU/6.0
				var r: float = radius*(1-0.34*alpha*alpha)
				c.draw_arc(a,r,angle,angle+0.82,19,Color(COPPER,alpha*0.72),3.5,true)
				c.draw_arc(a,r-8,angle,angle+0.39,12,Color(WHITE,alpha),1.9,true)
		116:
			if not radius:
				var front: Vector2 = f.a.lerp(a,1-alpha*alpha)
				c.draw_line(f.a,front,Color(VIOLET,0.69*alpha),3.4,true)
				for i: int in f.layers:
					var w: Vector2 = f.a.direction_to(a).rotated((i-0.5*(f.layers-1))*0.32)
					Mark.gem(c,front+w*19,w,Color(WHITE,alpha),7)
				return
			for i in 6:
				v = f.axis.rotated(i*TAU/6)
				var at := a+v*(radius*0.76+alpha*(37 if f.first else 15))
				var end := at+v*(25+18*alpha)
				Face.plate(c,end,at,10,Color(COPPER if i%2 else VIOLET,alpha),true)
				c.draw_arc(a,a.distance_to(at),v.angle()-0.41,v.angle()+0.41,2,Color(WHITE,alpha),3.3,true)
