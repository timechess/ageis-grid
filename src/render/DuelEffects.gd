extends Node2D

const EtchArt := preload("EtchArt.gd")

const Duel := preload("res://src/combat/Duel.gd")
const ROSE := Color("ff517d")
const GOLD := Color("ffbc62")
const ICE := Color("79fbff")
const VIOLET := Color("ccabff")
const WHITE := Color("f2ffff")
var lab: Node2D
var heat := PackedFloat32Array()

func _init() -> void:
	heat.resize(12)

func cool() -> void:
	for i in heat.size(): heat[i] = maxf(0,heat[i]-0.012)

func scorch(point: Vector2, angle: float) -> void:
	var slot := posmod(roundi(((point-lab.duel.sentry).angle()-angle)*heat.size()/TAU),heat.size())
	heat[slot] = minf(1.0,heat[slot]+0.41)

func _fissures() -> void:
	for i in heat.size():
		var h := heat[i]
		if h<=0.18: continue
		var dir := Vector2.from_angle(i*TAU/heat.size())
		var side := dir.orthogonal()
		var p := dir*32
		var elbow := p-dir*7+side*3
		var path := PackedVector2Array([p+dir*7,elbow,elbow-side*6-dir*3,elbow-dir*14])
		draw_polyline(path,Color(ROSE,h*0.42),5,true)
		draw_polyline(path,Color(GOLD.lerp(WHITE,h),h),1.75,true)
		if h>0.65: draw_line(elbow,elbow+side*8-dir*4,Color(GOLD,h),1.5,true)

static func spread(d: Duel) -> float:
	return 2+8*(1-d.until_fire/float(Duel.WARNING)) if d.until_fire>=0 and d.until_fire<=Duel.WARNING else 2.0

static func wing_shape(s: int, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(42,10*s+h),Vector2(5,40*s+h),Vector2(-28,35*s+h),Vector2(-44,9*s+h),Vector2(-20,14*s+h),Vector2(4,26*s+h)])

static func core_shape() -> PackedVector2Array:
	return PackedVector2Array([Vector2(29,0),Vector2(0,22),Vector2(-30,0),Vector2(0,-22)])

func _draw() -> void:
	var d: Duel = lab.duel
	var player: Vector2 = lab.hull.position
	if d.until_fire>=0 and d.until_fire<=Duel.WARNING and not d.finished:
		_sight(d)
	if not lab.sector: _sentry(d)
	if lab.factions.flame>0 or d.pacts.active(Duel.Pacts.FLAME):
		if lab.sector:
			for u: Variant in lab.sector.units:
				if u.hp<=0 or u.scorch.times.is_empty(): continue
				var offset := 19.0 if u.etch.stacks or u.etch.pulse else 0.0
				_heat_marks(u.prev.lerp(u.p,lab.fraction),u.radius+offset,u.scorch,d.style.now)
		elif lab.lesson!=5: _heat_marks(d.sentry,Duel.BODY,d.scorch,d.style.now)
	_player_fx(d,player)

# Do not call HeatLoad.level from the renderer. It retires old hits.
static func active_marks(load_state: Duel.HeatLoad,now: int) -> int:
	var count := 0
	for at_tick in load_state.times:
		if now-at_tick<=Duel.HeatLoad.WINDOW: count += 1
	return count

func _heat_marks(p: Vector2, radius: float, heat: Duel.HeatLoad, now: int) -> void:
	var amount := active_marks(heat,now)
	if amount==0: return
	var age := now-heat.times[-1]
	var flash := 0.0 if lab.steady else 1.0-smoothstep(0,10,age)
	var slots := Duel.HeatLoad.HITS-1
	var urgent := amount==slots
	var pulse := 0.5+0.5*sin(age*0.42) if urgent and not lab.steady else 0.0
	var tint := Color("ff6429") if urgent else Color("ffb52e")
	var r := radius+17+flash*6+3*pulse
	var remaining := clampf(1.0-(now-heat.times[-amount])/float(Duel.HeatLoad.WINDOW),0,1)
	draw_arc(p,r,0,TAU,56,Color(tint,0.12+0.14*pulse),6+6*flash,true)
	draw_arc(p,r,-PI/2,-PI/2+TAU*remaining,60,Color(tint,0.76),2,true)
	if urgent:
		for j in 6:
			var angle := j*TAU/6-(0.0 if lab.steady else now*0.045)
			draw_arc(p,r+6,angle,angle+0.68,14,Color("ffda6a",0.46+0.5*pulse),3,true)
	for i in slots:
		var at := p+Vector2((i-(slots-1)*0.5)*23,-radius-30)
		var gem := PackedVector2Array([Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT])
		var size: float = 8.0+2*pulse+(4*flash if i==amount-1 else 0)
		for j in 4: gem[j] = at+gem[j]*size
		draw_circle(at,size+3,Color("100c19",0.88))
		draw_colored_polygon(gem,tint.lerp(WHITE,0.2+0.65*flash) if i<amount else Color("5a392d"))
		if i<amount: draw_circle(at,3.2,WHITE)

func _player_fx(d: Duel, player: Vector2) -> void:
	if d.armor<35 and d.armor>0 and not d.finished:
		var rear := -Vector2.from_angle(lab.hull.rotation-PI/2)
		for i in 5:
			var f: float = ((lab.tick+7*i)%33)/33.0
			var dir := rear.rotated((i-2)*0.19)
			var tip := player+dir*(29+f*42)
			draw_line(tip-dir*7,tip,Color(ROSE,1.0-f),2,true)
	if d.armor>0 and (d.pulse>0 or (d.charge==100 and lab.ship.can_overdrive())):
		var k := 0.5+0.5*sin(lab.tick*0.18)
		draw_circle(player,12+4*k,Color(VIOLET,0.26))
		draw_circle(player,6+2*k,WHITE)
		# Keep the blue shield contour clear. Arcs charge inward, then
		# fold into a pair of luminous rails along the actual fire axis.
		if d.pulse>0:
			var axis: Vector2 = lab.ship.gun
			for side: int in [-1,1]:
				var edge := player+axis.orthogonal()*side*23
				var port := edge+axis*23
				var tail := edge-axis*(29+7*k)
				draw_line(tail,port,Color(VIOLET,0.28),9,true)
				draw_line(tail,port,VIOLET,3,true)
				draw_line(port-axis*(9+13*k),port,WHITE,2,true)
		else:
			for i in 4:
				var a: float = i*TAU/4.0+lab.tick*0.025
				draw_arc(player,41-8*k,a,a+0.76,14,Color(VIOLET,0.26),9,true)
				draw_arc(player,41-8*k,a,a+0.76,14,VIOLET,3,true)
				draw_circle(player+Vector2.from_angle(a+0.76)*(41-8*k),2.5,WHITE)

func _sight(d: Duel) -> void:
	var pinned := d.until_fire<=Duel.LOCK
	var color := GOLD if d.row else ROSE
	var f := 1.0-d.until_fire/float(Duel.WARNING)
	var side := d.aim.orthogonal()
	if d.row:
		draw_line(d.emitter(-6),d.emitter(6),Color(color,0.24),1.5,true)
	for lane in d.lanes():
		var p := d.emitter(lane)
		var alpha := 0.32 if d.row else 0.62
		draw_dashed_line(p,p+d.aim*maxf(1700,d.arena_size.length()),Color(color,alpha*f+0.10),1.6,27-16*f,true,true)
		var r := 18-10*f
		for s: int in [-1,1]:
			var a := p+side*s*r
			draw_line(a,a+d.aim*9-side*s*6,color,2,true)
		if pinned:
			draw_arc(p,7,0,TAU,20,color,1.6,true)
			draw_line(p-d.aim*11,p+d.aim*11,Color(color,0.85),1.8,true)

func _sentry(d: Duel) -> void:
	var t: float = lab.tick*0.017
	var tint := GOLD if d.row else ROSE
	var charging := d.until_fire>=0 and d.until_fire<=Duel.WARNING
	var load_factor := 1-d.until_fire/float(Duel.WARNING) if charging else 0.0
	var p := d.old_sentry.lerp(d.sentry,lab.fraction)
	if d.health==0: return
	if d.dummy:
		var glow := float(d.strike_fx)/8.0
		var col := Color("ffae58").lerp(WHITE,glow)
		draw_circle(p,Duel.BODY,Color("371f28"))
		for radius: float in [12,27,42]:
			draw_arc(p,radius,0,TAU,64,col,3,true)
		for i in 4:
			var a := t+i*PI/2
			draw_arc(p,54+glow*6,a,a+0.98,20,col,4,true)
			draw_line(p+Vector2.from_angle(a)*48,p+Vector2.from_angle(a)*64,col,2,true)
		draw_circle(p,6,WHITE)
		EtchArt.slots(self,p,57,d.etch,false)
		return
	var angle := d.aim.angle()
	if d.chasing or (d.relocating and d.until_fire<0):
		for sign_y: int in [-1,1]:
			var nozzle := p-d.aim*29+d.aim.orthogonal()*sign_y*24
			draw_line(nozzle,nozzle-d.aim*65,Color(ROSE,0.24),9,true)
			draw_line(nozzle,nozzle-d.aim*48,ROSE,2,true)
	for i in 4:
		var a := i*PI/2+t
		draw_arc(p,56,a,a+1.19,18,Color(tint,0.33),1.6,true)
		draw_arc(p,60,a,a+0.12,5,tint,2.6,true)
	draw_set_transform(p,angle)
	for s: int in [-1,1]:
		var h := s*spread(d)
		var wing := wing_shape(s,h)
		draw_colored_polygon(wing,Color("fff4e6") if d.strike_fx>=7 else Color("391829"))
		wing.append(wing[0])
		draw_polyline(wing,tint,2,true)
		draw_line(Vector2(-21,30*s+h),Vector2(3,34*s+h),Color("fff0c9"),2.4,true)
		draw_line(Vector2(10,26*s+h),Vector2(34,9*s+h),tint,3,true)
	var gem := core_shape()
	draw_colored_polygon(gem,Color("401224"))
	gem.append(gem[0])
	draw_polyline(gem,tint.lerp(WHITE,d.strike_fx/8.0),2.3,true)
	_fissures()
	draw_set_transform(Vector2.ZERO)
	draw_circle(p,13+5*load_factor,Color(tint,0.4))
	draw_circle(p,7+5*load_factor,tint.lerp(WHITE,load_factor))
	if d.strike_fx>0: draw_circle(p,30,Color(WHITE,d.strike_fx*0.055))

# Enemy projectile cores always render above ship FX, including the final burst.
class Incoming extends MultiMeshInstance2D:
	var duel: Duel
	var buffer := PackedFloat32Array()
	var urgent: Array[Duel.Threat] = []
	const STRIDE := 16

	func _init() -> void:
		var fx := ShaderMaterial.new()
		fx.shader = preload("res://assets/shaders/Threat.gdshader")
		material = fx
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_2D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		var tile := QuadMesh.new()
		tile.size = Vector2(8,4)
		multimesh.mesh = tile
		multimesh.instance_count = 32
		multimesh.visible_instance_count = 0
		# The canvas can cache the empty batch at world origin. Keep the batch
		# visible over the arena and let sync() cull individual shots instead.
		const EDGE := preload("res://src/flight/FlightModel.gd").SECTOR*2
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),true,Rect2(-EDGE,-EDGE,2*EDGE,2*EDGE))

	func display(weight: float) -> void:
		(material as ShaderMaterial).set_shader_parameter("backstep",1.0-weight)

	func sync(center: Vector2, extent: Vector2) -> void:
		var n := 0
		var view := Rect2(center-extent*0.5,extent).grow(110)
		if duel.active.size()>multimesh.instance_count:
			multimesh.instance_count = nearest_po2(duel.active.size())
		# Two rows of a 2D transform, RGBA, then the visual motif and local clock.
		if not duel.active.is_empty() and buffer.size()!=multimesh.instance_count*STRIDE:
			buffer.resize(multimesh.instance_count*STRIDE)
		urgent.clear()
		for b in duel.active:
			if b.kind==Duel.Kind.FIELD or b.radius==35 or b.seeking: continue
			if not view.has_point(b.pos) and b.radius<=12: continue
			# Resolve overlaps in two passes without sorting or changing hit order.
			if b.kind==Duel.Kind.DIRECT:
				urgent.append(b)
			else:
				_pack(b,n)
				n += 1
		for b in urgent:
			_pack(b,n)
			n += 1
		if n>0: multimesh.buffer = buffer
		multimesh.visible_instance_count = n

	func _pack(b: Duel.Threat, n: int) -> void:
		var x := (Vector2.RIGHT if b.velocity.is_zero_approx() else b.velocity.normalized())*b.radius
		var k := n*STRIDE
		buffer[k] = x.x
		buffer[k+1] = -x.y
		buffer[k+3] = b.pos.x-2*x.x
		buffer[k+4] = x.y
		buffer[k+5] = x.x
		buffer[k+7] = b.pos.y-2*x.y
		var tint := GOLD if b.kind==Duel.Kind.ROW else ROSE
		buffer[k+8] = tint.r
		buffer[k+9] = tint.g
		buffer[k+10] = tint.b
		# Encode one step in local radii. The GPU interpolates the entire
		# batch between physics ticks with a single uniform update.
		buffer[k+11] = b.pos.distance_to(b.previous)/(8.0*b.radius)
		buffer[k+12] = b.motif
		buffer[k+13] = b.remaining*0.13
		buffer[k+14] = float(b.velocity.is_zero_approx())
