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
const S := preload("ModuleState.gd")

static func slots(c: Node2D,center: Vector2,radius: float,ink: P.Etching,blocked: bool,up := false,solid := false,growth := 0.0,reduced := false,extra := 0,advanced := false) -> void:
	var count := ink.stacks
	# The last tick and the expiry share a step. Leave the collapsing cuts
	# visible for that impact even though no live mark remains.
	if not count and ink.pulse: count = ink.last_stacks
	if not count: return
	# Many marks can pulse together. Group each bank of cuts behind
	# its own socket cap, retaining the overlap order between ships.
	var pen := Face.PlateInk.new()
	pen.c = c
	if not blocked and (growth>0 or ink.pulse):
		_fissures(pen,center,radius,ink,count,growth,reduced)
		pen.flush()
	var r := clampf(radius+3,34,260)
	var spacing := minf(0.39,16.0/r)
	var h := smoothstep(0,6,ink.pulse) if not blocked and not ink.vaulted else 0.0
	var base := Color("58685e") if blocked else JADE
	var shine := smoothstep(0,6,ink.fresh)
	# Each filled socket still has one flat-ended chisel. Extend its back
	# away from the reticle as the faction grows. Leave the extra sockets
	# on the perpendicular axis and the special peel stroke independent.
	var extension := lerpf(-4.,10.,clampf((growth-.25)/.75,0.,1.)) if growth>0 and not blocked else 0.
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
			if progress>0: c.draw_arc(center,rail+11+maxf(extension,0.),n.angle()-progress,n.angle()+progress,18,base,2.3,true)
		for i in teeth:
			var idx := side*5+i
			var v := n.rotated((i-2)*spacing)
			var g := v.orthogonal()
			var pressed := h if idx<ink.last_stacks else 0.0
			var peel := up and idx>=4
			var dist := r-6*pressed+(lift if peel else 0)
			var a := center+v*(dist-9)-g*3.3
			var reach := 0. if peel else extension*(1.-pressed*.57)
			var b := center+v*(dist+13+reach)+g*3.3
			var tone := Color("ffcf9e") if peel else base
			if idx==count-1: tone = tone.lerp(WHITE,shine)
			if peel and not solid:
				pen.bevel_outline(a,(a+b)*0.5+g*5,b,(a+b)*0.5-g*5,tone,2)
			else:
				var face := tone.lerp(WHITE,pressed)
				pen.edge(a,b,Color(Mark.INK,.9),9.2)
				pen.edge(a,b,face,5.6)
				if growth>0 and not blocked:
					var cross := a.direction_to(b).orthogonal()
					pen.edge(a+cross*1.35,b+cross*1.35,Color(DARK,.66*(1.-pressed)),2.1)
					pen.edge(b+cross*4.,b-cross*4.,face,3.3)
					pen.edge(a-cross*2.,a.lerp(b,.46)-cross*2.,Color(SILVER,.91),2.25)
				else:
					pen.edge(a,a.lerp(b,.37),Color(SILVER,.8),2.4)
				if advanced and not blocked:
					# Bevel the far face of the existing cut, never add a tooth.
					var lip := b-v*4
					var notch := lip-g*(7.+growth*2.)+v*(4+pressed*6)
					var toe := a.lerp(b,.41)
					pen.tri(toe,lip,notch,Color(DARK,.86),Color(SILVER,.87),Color(JADE,.54))
					pen.edge(lip,notch,Color(SILVER,.91),2.35)
					if not reduced and pressed>.05:
						pen.edge(notch,notch+v*(7.+11*pressed),Color(JADE,pressed),2.)
			if pressed>0.08 and i%2==0:
				var knee := a-v*6+g*3
				var end := a-v*minf(0.27*r,21)*pressed-g*3
				pen.stroke(PackedVector2Array([a,knee,end]),Color(WHITE if ink.pulse>4 else JADE,pressed),2.9)
		pen.flush()
		if count>=P.ETCH_LIMIT:
			var a := center+n*(r-15-h*3)
			var notch := a-n*5
			c.draw_circle(notch,11,DARK)
			c.draw_arc(notch,9,0,TAU,6,base.lerp(WHITE,h),3.2,true)
			if up and solid: Mark.gem(c,notch,n,WHITE,5.3)
	# Extra marks sit on the perpendicular axis, outside the original
	# two banks of five. Keep the ten-mark trigger legible.
	var capacity := maxi(count-P.ETCH_LIMIT,extra)
	for i in capacity:
		var side := 1 if i%2==0 else -1
		var axis := ink.axis.orthogonal().rotated(((i>>1)-.25*(capacity-2))*spacing)*side
		var pos := center+axis*(r+12)
		var n := axis.orthogonal()*5.9
		var cap := pos+axis*7
		var bottom := pos-axis*7
		var shell := PackedVector2Array([bottom,pos+n,cap,pos-n,bottom])
		c.draw_colored_polygon(shell.slice(0,4),DARK)
		c.draw_polyline(shell,Color(base,.51 if not blocked else .28),2,true)
		if i>=count-P.ETCH_LIMIT: continue
		Mark.cut(c,bottom,cap,base.lerp(WHITE,h),4.8)
		if i==count-P.ETCH_LIMIT-1: c.draw_line(pos-n,pos+n,Color(WHITE,shine),2.8,true)
	if not blocked and not reduced and shine>.02 and count<P.ETCH_LIMIT+extra:
		var n := ink.axis
		var origin := center+n*(r-4)
		for side: int in [-1,1]:
			var travel := n.rotated(.92*side)
			var chip := origin+travel*(1-shine)*(18+growth*18)
			Face.plate(c,chip,chip+travel*(5+10*shine),2.9,Color(JADE,shine))
	if ink.vaulted and ink.pulse:
		Mark.gem(c,center+ink.axis*(r+27-ink.pulse*2),ink.axis,SILVER,ink.pulse)

# The first hit fixes the seam to the impacted part. Only a real
# damage pulse can light the whole branch or cast splinters off its tip.
static func _fissures(pen: Face.PlateInk, p: Vector2, radius: float, ink: P.Etching, count: int, growth: float, reduced: bool) -> void:
	var r := clampf(radius,10,122)
	var pulse := 0.0 if ink.vaulted else smoothstep(0,6,ink.pulse)
	var tone := JADE.lerp(WHITE,pulse*0.8)
	var width := 1.2+growth*1.4+pulse
	# Each crack starts under a filled slot. Keep the nose light, the
	# warning reticle and the health bar clear, including on small hulls.
	var spacing := minf(.39,16./maxf(34.,r+3.))
	for side in (2 if count>5 else 1):
		var axis := ink.axis if not side else -ink.axis
		for i in mini(5,count-5*side):
			if i%2 and pulse<.12: continue
			var depth := .37+.115*growth+.042*cos(19.4*i)+.034*pulse
			var d := axis.rotated((i-2)*spacing)
			var n := d.orthogonal()
			var start := p+d*(r*.89)
			var turn := (-1. if i%2 else 1.)*(1. if side else -1.)
			var q := start
			for j in 3:
				var slip := .076*turn if j==0 else (-.053*turn if j==1 else .038*turn)
				var pos := start-d*depth*r*(j+1)/3.+n*r*slip
				var travel := pulse*smoothstep(j*.16,j*.16+.4,1.0-pulse+.32)
				var w := width*(1.-.14*j)*(.76 if i%2 else 1.)
				pen.edge(q,pos,Color(DARK,.93),w+1.9)
				pen.edge(q,pos,tone.lerp(WHITE,travel),w+travel*1.25)
				if j==1 and pulse>.24 and not reduced and i%2==0:
					var fork := q+(n*turn*.11-d*.13)*r
					pen.edge(q,fork,Color(JADE,pulse),1.94)
				q = pos
			if pulse>0 and not reduced and i%2==0:
				var tip := start+d*(r*.2+10.)
				pen.bevel(tip,tip+d*(5+growth*10*pulse)+n*turn*5,2.4,Color(JADE,pulse))
	if reduced: return
	for i in 3:
		var angle := ink.axis.angle()+i*TAU/3
		var ratio := clampf(1-ink.next/30.0,0,1)
		pen.arc(p,radius+20,Color(JADE,0.52+0.38*pulse),2,angle,angle+1.48*ratio)

static func draw(c: Node2D,e: Etch) -> void:
	for u: Unit in e.lab.sector.units:
		if u.hp<=0 or not (u.etch.stacks or u.etch.pulse): continue
		var at: Vector2 = u.prev.lerp(u.p,e.lab.fraction)
		if e.fx.flight.charging_seal(u):
			preload("ImpactArt.gd").prime(c,at,u.radius,u.etch.stacks)
		var ready: bool = u.etch.stacks>=P.ETCH_LIMIT and e.fx.flight.eligible(116)
		slots(c,at,u.radius,u.etch,not e.fx.valid(u),ready,ready,e.lab.factions.etch,e.lab.steady,e.fx.panel[S.LENS],bool(e.lab.factions.advanced&(1<<P.ETCH)))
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

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	if f.has("target") and f.target.hp>0: a = f.target.p
	var v: Vector2 = f.axis
	if v.is_zero_approx(): v = Vector2.RIGHT
	var w := v.orthogonal()
	var fade := smoothstep(0,.58,alpha)
	var age := 1-alpha
	var radius := clampf(f.radius,14,200)
	var power := clampf(f.get("layers",0)/120.,0,1)
	var elite: bool = f.petals==2
	var ivory := Color(SILVER,fade)
	var jade := Color(JADE,fade)
	if f.kind==166:
		# Keep the two cuts local to the new entry normal. The etched
		# stack counter has its own orientation, set by the first shot.
		var t := smoothstep(0,.59,age)
		for i: int in clampi(f.slots,1,2):
			var at: Vector2 = a+v*radius+w*(i*13-(6.5 if f.slots>1 else 0))
			var tip := at-v*(6+power*12)*t+w*15*t
			var root := at+v*17-w*15
			Face.plate(c,root,tip,3.2+power*1.7,jade,elite)
			c.draw_line(tip-v*4,tip+v*4,ivory,2.4,true)
		return
	var per_jaw := 4 if elite else 2
	var approach := smoothstep(0,.22,age)
	var lift := smoothstep(.52,1,age)
	var gap := radius*.93+7+(1-approach)*29+lift*39
	var stride := clampf(radius*.41,14,21)
	for side: int in [-1,1]:
		var n := v*side
		var center := a+n*gap
		var end := w*(per_jaw*.5*stride+4)
		var head := center+n*23
		c.draw_line(head-end,head+end,Color(DARK,fade),11,true)
		c.draw_line(head-end,head+end,Color(COPPER,fade),5.5,true)
		for i in per_jaw:
			var at := center+w*stride*(i-(per_jaw-1)*.5)
			Face.plate(c,at+n*32,at,6.6,Color(BRASS,fade),elite)
			c.draw_line(at-w*5,at+w*5,Color(WHITE,fade),3.7,true)
			if not steady:
				var chip := at+n*(13+age*(27+power*20))+w*(i-1.5)*age*9
				c.draw_line(chip,chip+n*13,Color(JADE,.78*fade),2.7,true)
	if age<.65:
		for i in per_jaw:
			var mid := a+w*stride*(i-(per_jaw-1)*.5)
			var height := gap*(.4+.6*approach)
			c.draw_line(mid-v*height,mid+v*height,Color(JADE,(.65-age)*.69),2.8,true)
