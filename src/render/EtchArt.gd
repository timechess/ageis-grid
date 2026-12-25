extends RefCounted

const P := preload("res://src/build/Pacts.gd")
const Etch := preload("res://src/build/EtchControl.gd")
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const DARK := Color("101e1a")
const JADE := Color("b5ec88")
const SILVER := Color("e2f6da")
const WHITE := Color("f4faff")
const COPPER := Color("cfa382")
const BRASS := Color("edbb7e")
const Unit := Etch.Unit

static func slots(c: Node2D,center: Vector2,radius: float,ink: P.Etching,blocked: bool,up := false,solid := false,growth := 0.0,reduced := false) -> void:
	var count := ink.stacks
	# The last tick and the expiry share a step. Leave the collapsing cuts
	# visible for that impact even though no live mark remains.
	if not count and ink.pulse: count = ink.last_stacks
	if not count: return
	if not blocked and growth>0:
		_fissures(c,center,radius,ink,count,growth,reduced)
	var r := clampf(radius+3,34,260)
	var spacing := minf(0.39,16.0/r)
	var h := smoothstep(0,6,ink.pulse) if not blocked and not ink.vaulted else 0.0
	var base := Color("58685e") if blocked else JADE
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
			c.draw_arc(center,rail-10,from,to,16,Color(base,0.43),2,true)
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
				c.draw_polyline(PackedVector2Array([a,knee,end]),Color(WHITE if ink.pulse>4 else JADE,pressed),2.9,true)
		if count>=P.ETCH_LIMIT:
			var a := center+n*(r-15-h*3)
			var notch := a-n*5
			c.draw_circle(notch,11,DARK)
			c.draw_arc(notch,9,0,TAU,6,base.lerp(WHITE,h),3.2,true)
			if up and solid: Mark.gem(c,notch,n,WHITE,5.3)
	# Extra marks sit on the perpendicular axis, outside the original
	# two banks of five. Keep the ten-mark trigger legible.
	for i in maxi(0,count-P.ETCH_LIMIT):
		var side := 1 if i%2==0 else -1
		var axis := ink.axis.orthogonal().rotated(((i>>1)-1)*spacing)*side
		var pos := center+axis*(r+3)
		Mark.gem(c,pos,axis,base if blocked else BRASS.lerp(WHITE,h),6)
	if ink.vaulted and ink.pulse:
		Mark.gem(c,center+ink.axis*(r+27-ink.pulse*2),ink.axis,SILVER,ink.pulse)

# The first hit fixes the seam to the impacted part. Only a real
# damage pulse can light the whole branch or cast splinters off its tip.
static func _fissures(c: Node2D, p: Vector2, radius: float, ink: P.Etching, count: int, growth: float, reduced: bool) -> void:
	var r := clampf(radius,10,122)
	var pulse := 0.0 if ink.vaulted else smoothstep(0,6,ink.pulse)
	var tone := JADE.lerp(WHITE,pulse*0.8)
	var width := 1.2+growth*1.4+pulse
	var branches := mini(6,count)
	for i in branches:
		var d := ink.axis.rotated(2.4*i)
		var q := p+d*r*0.15
		for j in 3:
			var end := q+d*r*0.26+d.orthogonal()*sin(j*4.2+i)*r*0.16
			c.draw_line(q,end,DARK,width+2.5,true)
			c.draw_line(q,end,tone,width,true)
			q = end
		if pulse>0 and not reduced:
			c.draw_line(q+d*3,q+d*(4+growth*23*pulse),Color(JADE,pulse),2.4,true)
	if reduced: return
	for i in 3:
		var angle := ink.axis.angle()+i*TAU/3
		var ratio := clampf(1-ink.next/30.0,0,1)
		c.draw_arc(p,radius+20,angle,angle+1.48*ratio,16,Color(JADE,0.52+0.38*pulse),2,true)

static func draw(c: Node2D,e: Etch) -> void:
	for u: Unit in e.lab.sector.units:
		if u.hp<=0 or not (u.etch.stacks or u.etch.pulse): continue
		var at: Vector2 = u.prev.lerp(u.p,e.lab.fraction)
		if e.fx.flight.charging_seal(u):
			preload("ImpactArt.gd").prime(c,at,u.radius,u.etch.stacks)
		var ready: bool = u.etch.stacks>=P.ETCH_LIMIT and e.fx.flight.eligible(116)
		slots(c,at,u.radius,u.etch,not e.fx.valid(u),ready,ready,e.lab.factions.etch,e.lab.steady)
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
		116:
			for i in 6:
				v = f.axis.rotated(i*TAU/6)
				var at := a+v*(radius*0.76+alpha*(37 if f.first else 15))
				var end := at+v*(25+18*alpha)
				Face.plate(c,end,at,10,Color(COPPER if i%2 else JADE,alpha),true)
				c.draw_arc(a,a.distance_to(at),v.angle()-0.41,v.angle()+0.41,2,Color(WHITE,alpha),3.3,true)
