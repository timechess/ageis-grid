extends Node2D

const L := preload("res://src/ui/FlightText.gd")

const Sector := preload("res://src/combat/Sector.gd")
const PhaseStrike := preload("res://src/render/bosses/PhaseStrike.gd")
const LIGHT_HULLS := {
	"rank":preload("res://assets/wing/Rank.svg"),
	"swarm":preload("res://assets/wing/Swarm.svg"),
	"orbit":preload("res://assets/wing/Orbit.svg")
}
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
const FONT := preload("res://assets/fonts/Dock.otf")
var lab: Node2D
var top := false
var preview := ""
var preview_clock := 0.0
var pen := preload("LineShips.gd").new()
const Sight := preload("AttackSight.gd")
const DrillField := preload("res://src/training/DrillField.gd")
var trial := preload("res://src/training/TrialArt.gd").new()
var diagram := preload("res://src/training/TrialSignals.gd").new()
var sights := Sight.new()
var rupture := preload("Rupture.gd").new()
const Elite := preload("EliteArt.gd")
const Foundries := preload("Foundries.gd")
var foundry := Foundries.new()
var wing := Elite.new()
var tells := preload("EliteTells.gd").new()
var portraits := preload("res://src/render/bosses/Portraits.gd").new()
var signals := preload("res://src/render/bosses/Signals.gd").new()
var contact_light: PhaseStrike

var reflections: ShaderMaterial
var lights := PackedVector4Array()

func set_economy(value: bool) -> void:
	pen.economy = value
	sights.economy = value
	trial.economy = value
	diagram.economy = value
	rupture.economy = value
	tells.economy = value
	foundry.economy = value
	wing.economy = value
	portraits.economy = value
	signals.economy = value
	if contact_light: contact_light.light.set_shader_parameter("economy",value)

func _ready() -> void:
	# Portraits, silhouettes and hostile telegraphs never flash.
	if top or not lab: return
	contact_light = PhaseStrike.new()
	contact_light.light.set_shader_parameter("economy",pen.economy)
	add_child(contact_light)
	reflections = ShaderMaterial.new()
	reflections.shader = preload("res://assets/shaders/ContactLight.gdshader")
	lights.resize(4)
	material = reflections

func _contacts() -> void:
	var n := 0
	var events: Array = lab.feedback.events
	for i in range(events.size()-1,-1,-1):
		var event: RefCounted = events[i]
		if event.age>=0.068 or event.kind not in ["hit","weak","slam","dash_hit"]: continue
		var radius := 112.0 if event.kind=="slam" else 83.0
		var peak := 1.0-smoothstep(0.024,0.068,event.age)
		var p: Vector2 = event.origin
		lights[n] = Vector4(p.x,p.y,1.0/(radius*radius),peak*(0.29 if lab.steady else 0.88))
		n += 1
		if n==lights.size(): break
	if n: reflections.set_shader_parameter("lights",lights)
	reflections.set_shader_parameter("count",n)

func ring(p: Vector2, r: float, ink: Color, w:=2.0, a:=0.0, b:=TAU) -> void:
	pen.arc(p,r,ink,w,a,b)

func hull(u: Sector.Unit, clock: float, _phase: int, arriving := false) -> void:
	var k := u.k
	pen.halo(Z,117,Color("030719dc"))
	if k in Sector.Stats.DRILLS:
		pen.flush()
		trial.c = self
		trial.pixel = pen.pixel
		trial.hull(u,clock)
		trial.flush()
		return
	if k in Sector.Wing.TYPES:
		pen.flush()
		wing.draw(self,u,clock)
		return
	if k.length()==1 and k in Sector.Stats.NORMAL:
		var delay: int = u.cd if not lab else Sight.delay(lab.sector,u)
		pen.build(u,clock,delay)
		return
	if k in ["g","N","E","pod"]:
		pen.flush()
		foundry.c = self
		foundry.pixel = pen.pixel
		var slots := 3 if k=="g" else 0
		if lab and lab.sector and k!="pod" and not arriving: slots = Foundries.sockets(u,lab.sector.units)
		foundry.build(u,clock,slots)
		foundry.flush()

func beam(a: Vector2,b: Vector2,ink:=HOT) -> void:
	pen.edge(a,b,Color(ink,0.16),45)
	pen.edge(a,b,ink,14)
	pen.edge(a,b,WHITE,4)

func light_hull(u: Sector.Unit, here: Vector2, intro: int) -> void:
	var size := 1.32*maxf(0.01,smoothstep(0,0.72,1.0-intro/72.0))
	pen.flush()
	draw_set_transform(here,u.face.angle(),Vector2.ONE*size)
	draw_texture_rect(LIGHT_HULLS[u.k],Rect2(-20,-20,40,40),false)
	if u.flash:
		var strength := u.flash/6.0
		pen.edge(Vector2(5,-5),Vector2(10,0),Color(WHITE,strength),2)
		pen.edge(Vector2(10,0),Vector2(5,5),Color(BRASS,strength),2)
		pen.flush()
	draw_set_transform(Z)

# Fade the drive with real speed. Turn into the same lead used by the
# helm on the first live tick, leaving the slow-turning shield intact.
func _bank(u: Sector.Unit, here: Vector2, elapsed: int) -> Vector2:
	var nose := u.face
	if u.k!="B" and u.k not in Sector.Wing.TYPES:
		var aim := Sector.heading_to_pilot(u.k,here,lab.ship,lab.sector.half_size)
		if not aim.is_zero_approx(): nose = nose.slerp(aim,smoothstep(34,53,elapsed))
	var motion := u.p-u.prev
	var burn := smoothstep(1.5,14.0,motion.length())
	if burn>0.01:
		var lateral := nose.orthogonal()
		var width := lateral*(3.0+burn*3.5)
		var exhaust := motion.normalized().lerp(nose,0.3)
		for side: int in [-1,1]:
			var root := here-nose*u.radius*0.78+lateral*side*u.radius*0.27
			var tip := root-exhaust*(u.radius*0.46+burn*64.0)
			pen.tri(root-width,root+width,tip,Color(BRASS,burn*0.95),Color(COPPER,burn*0.95),Color(COPPER,0))
			pen.edge(root,root.lerp(tip,0.60),Color(BONE,burn*0.82),2.1)
	return nose

func approach(entering: Array[Sector.Unit], axis: Vector2, marker: Vector2, elapsed: int, t: float) -> void:
	if entering.is_empty(): return
	var across := axis.orthogonal()
	var point := marker+axis*30
	var fade := 1.0-smoothstep(20,48,elapsed)
	for i in 3:
		var tip := point+axis*(i*14+elapsed*0.65)
		for side: int in [-1,1]:
			pen.edge(tip-axis*10+across*side*16,tip,Color(BRASS,fade*(1-i*0.24)),3)
	for u in entering:
		if u.parent:
			var center := (u.parent as Sector.Unit).at(lab.fraction)
			pen.edge(center,u.at(lab.fraction),IRON,12)
			pen.edge(center,u.at(lab.fraction),COPPER,3)
	for u in entering:
		var here := u.at(lab.fraction)
		var nose := u.face
		if u.fleet_id:
			nose = _bank(u,here,elapsed)
		else:
			var tail := here-u.face*u.radius
			var length := minf(u.p.distance_to(u.prev)*3.0,clampf(u.radius,18,48))
			if length>1.0: pen.edge(tail,tail-u.face*length,Color(COPPER,0.68),2.5)
		if u.k in Sector.Light.TYPES:
			light_hull(u,here,0)
		else:
			pen.flush()
			draw_set_transform(here,nose.angle(),Vector2.ONE*u.radius/50)
			hull(u,t,0,true)
			pen.flush()
			draw_set_transform(Z)

func _draw() -> void:
	if reflections: _contacts()
	pen.c = self
	sights.c = self
	tells.c = self
	rupture.c = self
	paint()
	pen.flush()

func paint() -> void:
	if preview!="":
		# Keep the feather width in screen pixels in both the contact strip and
		# the enlarged dossier. Boss portraits use quarter-scale design units.
		var scale_px := maxf(0.01,get_screen_transform().x.length())
		pen.pixel = minf(2.4,1.0/scale_px)
		wing.pixel = pen.pixel
		if preview in Sector.BOSSES:
			portraits.pixel = minf(2.4,4.0/scale_px)
			draw_set_transform(Z,0,Vector2.ONE*0.25)
			portraits.portrait(self,preview,preview_clock)
			portraits.flush()
			draw_set_transform(Z)
			return
		var sample := Sector.Unit.new()
		sample.k = preview
		sample.cd = 90
		sample.radius = Sector.Stats.radius(preview)
		if preview in ["M","g"]:
			var pod := Sector.Unit.new()
			pod.k = "pod"
			pod.parent = sample
			var unit := 50.0/sample.radius
			var scale_ := Sector.Stats.radius("pod")/sample.radius
			for side: int in [-1,1]:
				var at := Vector2(-9,75*side)*unit
				pen.edge(Z,at,IRON,13)
				pen.edge(Z,at,COPPER,4)
				pen.flush()
				draw_set_transform(at,0,Vector2.ONE*scale_)
				hull(pod,preview_clock,1)
				draw_set_transform(Z)
		hull(sample,preview_clock,1)
		return
	var d: Sector = lab.sector
	if contact_light: contact_light.show_contact(d,lab.fraction,lab.steady)
	if not d: return
	signals.steady = lab.steady
	if d is DrillField:
		signals.c = self
		if not d.intro and not d.finished:
			diagram.c = self
			# The earliest of coincident marks owns the visible countdown.
			for i in range(d.zones.size()-1,-1,-1):
				diagram.cast(d.zones[i],top,lab.fraction,lab.steady)
			for u in d.units:
				if u.k!="I": continue
				if top: diagram.lock_meter(u,lab.ship.pos)
				else: diagram.watch(u,lab.fraction)
			diagram.flush()
	else:
		signals.draw(self,d,top,lab.fraction)
		signals.flush()
	if top:
		dangers(d)
		return
	var t: float = (d.time-1.0+lab.fraction)/60.0
	if d.stream: approach(d.stream.entering,d.stream.direction,d.stream.marker,d.stream.elapsed,t)
	if d.relief:
		for flight in d.relief.flights:
			approach(flight.entering,flight.direction,flight.marker,flight.elapsed,t)
	if d.boss:
		portraits.draw(self,d,lab.fraction,lab.steady)
		portraits.flush()
	for u in d.units:
		if u.k in Sector.BOSSES or (d.boss and u.owner==d.boss.core): continue
		var here := u.at(lab.fraction)
		if u.jump>0:
			var exit := u.exit_point
			pen.dash(here,exit,Color(ROSE,0.46),2,13)
			for i in 3:
				var a := t*3+TAU*i/3
				ring(exit,68+u.jump,ROSE,4,a,a+1.54)
			ring(exit,64,BRASS,2)
		if u.parent:
			var joint := here.lerp((u.parent as Sector.Unit).at(lab.fraction),0.67)
			var width := u.offset.normalized().orthogonal()*15
			pen.plate(here,joint+width,(u.parent as Sector.Unit).at(lab.fraction),joint-width,METAL)
			pen.edge(here,(u.parent as Sector.Unit).at(lab.fraction),COPPER,3)
		if u.k=="H" and u.link and u.link.hp>0 and not u.disruption and here.distance_to((u.link as Sector.Unit).at(lab.fraction))<365:
			var beam_color := Color("e6ef89") if not u.load else ROSE
			pen.edge(here,(u.link as Sector.Unit).at(lab.fraction),Color(beam_color,0.20),12)
			pen.edge(here,(u.link as Sector.Unit).at(lab.fraction),beam_color,2.1)
			pen.glow(here.lerp((u.link as Sector.Unit).at(lab.fraction),fmod(t*1.5,1)),5,beam_color)
			for i in 3:
				pen.disc(here+Vector2((i-1)*13,-64),4,ROSE if u.load>i else BONE)
		if not d.intro and not d.finished:
			tells.warn(d,u,here,lab.fraction)
			if u.k.length()==1 and (u.k in Sector.Stats.NORMAL or u.k=="g"):
				sights.warn(d,u,lab.ship.pos,lab.fraction)
	tells.flush()
	sights.flush()
	signals.flush()
	for u in d.units:
		if u.k in Sector.Light.TYPES:
			light_hull(u,u.at(lab.fraction),d.intro)
			continue
		if u.k in Sector.BOSSES or (not Sector.Stats.main_hull(u.k) and not u.parent): continue
		var r := u.radius
		var here := u.at(lab.fraction)
		var a := u.lock.angle() if u.k=="C" and u.ray>0 else Elite.bearing(u)
		var scale_in := 1.0-d.intro/72.0
		var squash := Vector2.ONE if u.k=="S" else Vector2(1-u.recoil*0.12,1+u.recoil*0.055)
		pen.flush()
		draw_set_transform(here,a,squash*r/50*maxf(0.01,smoothstep(0,0.82,scale_in)))
		hull(u,t,d.phase)
		pen.flush()
		draw_set_transform(Z)
		if u.k=="pod":
			var extent := 43+sin(t*6)*3
			for i in 4:
				var side := Vector2.from_angle(i*PI/2)
				var corner := here+(side+side.orthogonal())*extent
				var bracket := PackedVector2Array([corner-side*23,corner,corner-side.orthogonal()*23])
				pen.stroke(bracket,INK,7)
				pen.stroke(bracket,BRASS,4)
		if u.guard: ring(here,r+8,WHITE,5)
		if u.prize:
			# One gold diamond per bounty hull. Twin targets share the
			# same mark, without promising the full reward on both kills.
			var mark := here+Vector2(0,-r-20)
			var badge := PackedVector2Array([mark+Vector2.UP*12,mark+X*10,mark+Vector2.DOWN*12,mark-X*10,mark+Vector2.UP*12])
			pen.stroke(badge,INK,7)
			pen.stroke(badge,BRASS,3)
			pen.disc(mark,3.4,WHITE)
		if u.exposed>0:
			signals.sigil(here,r+12,Color("ffdf7a"),t*2.0)
			if u.disruption>0: signals.star(here-Vector2.DOWN*(r+19),12,BRASS,t)
		if d.intro:
			ring(here,r+10+d.intro,AMBER,2,0,TAU*scale_in+0.001)
			if not u.parent:
				pen.flush()
				L.draw(self,FONT,here+Vector2(-125,r+44),Sector.Stats.caption(u.k),HORIZONTAL_ALIGNMENT_CENTER,250,23,WHITE)
		else:
			var p := here+Vector2(-r*0.72,r+14)
			pen.edge(p,p+X*r*1.44,INK,7)
			pen.edge(p,p+X*r*1.44*u.hp/u.cap,WHITE if u.flash else AMBER,3)
	signals.flush()
	if d.finished: return
	for f in d.explosions:
		if f.has("etched"):
			var left: float = f.life/(18.0 if f.has("axis") else 31.0)
			var root: Vector2 = f.p
			for j in (3 if pen.economy else 6):
				var v: Vector2 = f.etched.rotated(j*2.4)
				var at := root+v*(minf(f.r,78)+(1-left)*(39+7*j))
				var shard := v.rotated(2.6*left)*left
				pen.tri(at,at+shard*18,at+shard.orthogonal()*5,Color("579c51",left),Color("d6ff97",left),Color(WHITE,left))
		if f.has("axis"):
			var fade: float = f.life/18.0
			for i in 5:
				var dir: Vector2 = f.axis.rotated(i*2.4)
				var at: Vector2 = f.p+dir*(1-fade)*(34+i*6)
				pen.tri(at,at+dir*10*fade,at+dir.orthogonal()*5*fade,Color(BONE,fade),Color(COPPER,fade),Color(METAL,fade))
			pen.disc(f.p,6*fade,Color(WHITE,fade*fade))
			continue
		rupture.scatter(f.p,f.r,f.life,lab.steady)
	rupture.flush()

func dangers(d: Sector) -> void:
	if d.intro or d.finished: return
	portraits.c = self
	portraits.t = d.time/60.0
	if d.incoming_at.size():
		for spot in d.incoming_at:
			var radius := 68+float(d.reinforcement)
			ring(spot,radius,AMBER,3)
			for i in 3:
				var a := i*TAU/3+d.time/30.0
				ring(spot,58,ROSE,5,a,a+1.38)
			pen.glow(spot,8,WHITE)
	for b in d.active:
		var pos := b.previous.lerp(b.pos,lab.fraction)
		if b.seeking:
			var tip := pos
			var red := Color("ff263e")
			# Viewers have sampled velocity and turn, pilots have the real path.
			var sampled := b.wake.is_empty()
			var count := mini(b.age,14) if sampled else b.wake.size()
			for i in range(count-1,0,-1):
				var offset := count-i-1
				var point := tip-b.velocity.rotated(-b.curve*offset)/60.0 if sampled else b.wake[i-1].lerp(b.wake[i],lab.fraction)
				var strength := 1.0-offset/13.0
				pen.edge(tip,point,Color(red,0.25*strength),15*strength)
				pen.edge(tip,point,Color(red,strength),6*strength)
				tip = point
			pen.halo(pos,44,Color(red,0.68))
			pen.disc(pos,b.radius,red)
			pen.disc(pos,4.5,WHITE)
			continue
		if b.pattern==Sector.Path.HOUR and b.age>=48 and b.age<94:
			var n := -b.departure.normalized()
			var live: bool = d.boss and d.boss.core.k=="O" and d.boss.can_reverse()
			var radius := 16.0+(94-b.age)*0.38
			ring(pos,radius,Color("061225",0.86),9.0)
			ring(pos,radius,Color("56f2d9") if live else BRASS,4.2)
			if live:
				var tilt := n.angle()-b.age*0.078
				for j in 2:
					var a := tilt+j*PI
					ring(pos,37,Color("bcfff4",0.95),4.6,a,a+0.94)
			pen.edge(pos+n*14,pos+n*54,Color(HOT,0.94),3.8)
		elif b.pattern==Sector.Path.RETURN:
			var n := b.velocity.normalized()
			var out := n.orthogonal()*signf(b.curve)
			pen.stroke(PackedVector2Array([pos-n*18+out*12,pos+n*7,pos-n*7-out*9]),AMBER,2.4)
		if b.pattern in [Sector.Path.ARC,Sector.Path.SPIRAL,Sector.Path.WEAVE]:
			var tail := pos
			for i in mini(5,b.age>>1):
				var turn := b.curve if b.pattern!=Sector.Path.WEAVE else b.curve*cos((b.age-i*2)*0.114)
				var prev := tail-b.velocity.rotated(-turn*i*2)/30
				pen.edge(tail,prev,Color(AMBER,0.32-i*0.055),3-i*0.42)
				tail = prev
		if b.pattern==Sector.Path.IGNITE and b.age<42:
			ring(pos,12+(42-b.age)*0.32,AMBER,2)
			pen.edge(pos,pos+b.velocity.normalized()*47,Color(AMBER,0.6),2)
		if b.pattern==Sector.Path.BLOOM and b.age<40:
			pen.edge(pos,pos+b.velocity.normalized().rotated(b.curve)*58,Color(ROSE,0.7),2)
		if b.kind==d.Kind.FIELD:
			if b.remaining>62: beam(pos,b.end)
			else:
				pen.edge(pos,b.end,Color(HOT,0.3),21)
				pen.dash(pos,b.end,AMBER,3,12)
		if b.radius==35:
			ring(pos,31,HOT,9)
			ring(pos,31,WHITE,2)
			ring(pos,22,AMBER,2)
	for u in d.units:
		var here := u.at(lab.fraction)
		if u.k in ["mote","knot","well"]:
			tells.attachment(d,u,here)
		if u.k in ["mirror","buoy"]:
			pen.flush()
			wing.relay(self,u,here,lab.fraction)
		if u.k=="orb":
			pen.glow(here,18,HOT)
			ring(here,25,WHITE,2)
		if u.k=="mine":
			if u.seq==1:
				var lens := 34.0+sin(d.time*0.13)*3.0
				for side in 3:
					var start := d.time*0.042+side*TAU/3
					ring(here,lens,WHITE,2,start,start+1.22)
				if u.age<54: ring(u.home,32,Color(AMBER,0.75),2)
			elif u.age>=36: ring(here,88,Color(HOT,0.48),2)
			for i in 6: pen.lance(here+Vector2.from_angle(i*PI/3)*16,i*PI/3,13,5,COPPER)
			pen.glow(here,9,HOT if u.age>=(89 if u.seq==1 else 72) else AMBER)
	tells.flush()
