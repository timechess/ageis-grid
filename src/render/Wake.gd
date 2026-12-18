extends Node2D

const Model := preload("res://src/flight/FlightModel.gd")
const MAX_POINTS := 74
const VENT_TICKS := 72
const LANES := 4
var paths: Array[PackedVector2Array] = []
var heat := PackedFloat32Array()
var flash := PackedFloat32Array()
var vents := PackedFloat32Array()
var vent_left := 0
var head := 0
var samples := 0
var power := 0.0
var plume := 0.0
var flank := Vector2.ZERO
var exhaust_dir := Vector2.LEFT
var engine := Vector2.RIGHT
var core := Vector2.ZERO
var shape := Vector2.ONE
var bank := 0.0
var gain := 1.0
var length_ticks := 36.0
var age := 0
var repeat_size := Vector2.ZERO:
	set(value):
		repeat_size = value
		# While a nozzle is still on the previous side the local mesh can
		# be entirely off-screen, even though a repeated tile is visible.
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),value!=Vector2.ZERO,Rect2(-value*0.5,value))
var mesh := ArrayMesh.new()
var vertices := PackedVector2Array()
var uv := PackedVector2Array()
var color := PackedColorArray()
var indices := PackedInt32Array()
var debris: Array[Vector2] = []
var drift: Array[Vector2] = []
var lifetime: Array[float] = []
var rand := RandomNumberGenerator.new()

func _init() -> void:
	var fx := ShaderMaterial.new()
	fx.shader = preload("res://assets/shaders/Exhaust.gdshader")
	material = fx
	for lane in LANES:
		var path := PackedVector2Array()
		path.resize(MAX_POINTS)
		paths.append(path)
	heat.resize(MAX_POINTS)
	flash.resize(MAX_POINTS)
	vents.resize(MAX_POINTS)
	clear()

func clear() -> void:
	head = 0
	samples = 0
	age = 0
	plume = 0
	flank = Vector2.ZERO
	power = 0
	heat.fill(0)
	flash.fill(0)
	vents.fill(0)
	vent_left = 0
	debris.clear()
	drift.clear()
	lifetime.clear()
	rand.seed = 33
	mesh.clear_surfaces()
	queue_redraw()

# Once the blocking ribbon breaks, cut the spent wing filaments while
# leaving the live nozzle jets and the current direction of travel intact.
func quench() -> void:
	vent_left = 0
	vents.fill(0)
	for k in samples:
		var j := posmod(head-k,MAX_POINTS)
		heat[j] *= 1.0-smoothstep(3,15,k)
	queue_redraw()

func _point(x: float, y: float) -> Vector2:
	var tilt := signf(x)*bank
	var outer := maxf(0,absf(x)-17)
	x -= signf(x)*outer*(0.18*absf(bank)+0.215*tilt)
	y += outer*0.18*tilt
	return core+engine.orthogonal()*x*shape.x-engine*y*shape.y

func record(ship: Model, size := Vector2.ONE, rapid := false, tilt := 0.0) -> void:
	shape = size
	bank = tilt
	(material as ShaderMaterial).set_shader_parameter("rapid",1.0 if rapid else 0.0)
	age += 1
	if gain!=ship.tune.glow:
		gain = ship.tune.glow
		(material as ShaderMaterial).set_shader_parameter("brightness",gain)
	length_ticks = ship.tune.trail*60.0
	engine = ship.heading
	core = ship.pos
	var moving := clampf(ship.vel.length()/ship.tune.boost_speed,0,1)
	var load_factor := ship.thrust.length()
	power = move_toward(power,load_factor,0.18 if load_factor>power else 0.075)
	plume = maxf(ship.burst,plume*0.78)
	if load_factor>0.01 or ship.drift_ready: exhaust_dir = ship.exhaust_dir
	elif power==0: exhaust_dir = -engine
	# Port/starboard attitude jets and twin reverse jets follow actual thrust.
	var target := Vector2(exhaust_dir.dot(engine.orthogonal()),maxf(0.0,exhaust_dir.dot(engine)))*load_factor
	flank = flank.lerp(target,0.48 if load_factor>0 else 0.35)
	head = (head+1)%MAX_POINTS
	samples = mini(MAX_POINTS,samples+1)
	heat[head] = moving*(0.30+power*0.55)+plume*0.75
	flash[head] = plume
	vents[head] = 1.0 if ship.drift_ready else 0.0
	vent_left = VENT_TICKS if ship.drift_ready else maxi(0,vent_left-1)
	for lane in LANES:
		var side := (-1 if lane%2==0 else 1)
		var p := _point(side*8.5,32) if lane<2 else _point(side*36.5,24.5)
		paths[lane][head] = p
	for i in range(debris.size()-1,-1,-1):
		lifetime[i] -= 0.045
		if lifetime[i]<=0:
			debris.remove_at(i)
			drift.remove_at(i)
			lifetime.remove_at(i)
		else: debris[i] += drift[i]*Model.DT
	if plume>0.18 or (power>0.55 and age%3==0):
		for i in (2 if plume>0.1 else 1):
			debris.append(core+exhaust_dir*30+exhaust_dir.orthogonal()*rand.randf_range(-15,15))
			drift.append(exhaust_dir.rotated(rand.randf_range(-0.34,0.34))*rand.randf_range(85,260))
			lifetime.append(rand.randf_range(0.5,1.0))
	queue_redraw()

func rebase(delta: Vector2) -> void:
	core -= delta
	for lane in LANES:
		for i in MAX_POINTS: paths[lane][i] -= delta
	for i in debris.size(): debris[i] -= delta

func display(center: Vector2, forward: Vector2) -> void:
	core = center
	engine = forward
	queue_redraw()

# One indexed mesh for the two nozzle wakes, wing traces, live flame and sparks.
func _pair(p: Vector2, radius: Vector2, t: float, tint: Color, connect: bool) -> void:
	var n := vertices.size()
	vertices.append(p-radius)
	vertices.append(p+radius)
	uv.append(Vector2(0,t))
	uv.append(Vector2(1,t))
	color.append(tint)
	color.append(tint)
	if connect:
		indices.append(n-2)
		indices.append(n-1)
		indices.append(n)
		indices.append(n)
		indices.append(n-1)
		indices.append(n+1)

func _ribbon(lane: int, thermal := false) -> void:
	var path := paths[lane]
	var span := float(VENT_TICKS) if thermal else length_ticks
	var n := mini(samples,ceili(span)+1)
	var side_sign := -1 if lane%2==0 else 1
	var nozzle := _point(side_sign*8.5,32) if lane<2 else _point(side_sign*36.5,24.5)
	var prev := nozzle
	var normal := Vector2.ZERO
	for k in n:
		var j := posmod(head-k,MAX_POINTS)
		var t := minf(1,k/span)
		var p := nozzle if k==0 else path[j]
		var next := path[posmod(j-1,MAX_POINTS)] if k+1<n else p
		var tangent := prev-next
		if tangent.length_squared()>0.0001:
			var side := tangent.orthogonal().normalized()
			if side.dot(normal)<0: side = -side
			normal = side
		# Narrow a bank where a nozzle reverses across its own path.
		# Limiting the projection avoids inverted triangles near a U-turn.
		var radius := 40.0
		if k>0 and k+1<n:
			var before := p-prev
			var after := next-p
			var bend := maxf(absf(normal.dot(before.normalized())),absf(normal.dot(after.normalized())))
			if bend>0.001: radius = 0.46*minf(before.length(),after.length())/bend
		if thermal:
			_pair(p,normal*minf(radius,10.0-7.0*t),t,Color(vents[j]*0.95,0,0,0),k>0)
			prev = p
			continue
		var h := heat[j]
		var width := (17.0+flash[j]*13.0)*(1.0-t*0.65)
		if lane>=2:
			width *= 0.34
			h *= (0.33+flash[j]*0.26)*(1.0-t)
		_pair(p,normal*minf(radius,width),t,Color(minf(1,h),flash[j],0,1),k>0)
		prev = p

func _jet(origin: Vector2, dir: Vector2, reach: float, radius: float, brightness: float) -> void:
	var c := Color(minf(1,brightness),plume,1,1)
	for i in 7:
		var t := i/6.0
		var spread := (1.0-t*0.98)*(0.75+0.32*sin(t*PI*2.0))
		_pair(origin+dir*reach*t,dir.orthogonal()*radius*spread,t,c,i>0)

func _draw() -> void:
	mesh.clear_surfaces()
	if samples==0: return
	vertices.clear()
	uv.clear()
	color.clear()
	indices.clear()
	if samples>=2:
		for lane in LANES: _ribbon(lane)
		if vent_left>0:
			_ribbon(2,true)
			_ribbon(3,true)
	var axial := -engine.dot(exhaust_dir)
	var flicker := 1.0+0.055*sin(age*1.7)+0.07*sin(age*0.6)
	var burn := power*maxf(0.0,axial)
	for s: float in [-1.0,1.0]:
		var p := _point(8.5*s,32)
		_jet(p,-engine,(9+72*burn+85*plume*maxf(axial,0))*flicker,14+13*burn+14*plume,0.28+burn+plume)
	var lateral := engine.orthogonal()
	if absf(flank.x)>0.04:
		var out := lateral*signf(flank.x)
		var level := absf(flank.x)
		for longitudinal: float in [9.0,-17.0]:
			var tip := _point(signf(flank.x)*(18 if longitudinal>0 else 36),-longitudinal)
			_jet(tip,out,(28+38*plume)*level*flicker,6+level*4,level)
	if flank.y>0.04:
		for s: float in [-1.0,1.0]:
			var tip := _point(s*17,-12)
			_jet(tip,(engine+lateral*s*0.26).normalized(),(26+50*plume)*flank.y*flicker,9,flank.y)
	for i in debris.size():
		var v := drift[i].normalized()
		var l := lifetime[i]
		var a := Color(0.78*l,0.5+plume*0.5,0.6,1)
		_pair(debris[i],v.orthogonal()*5*l,0.0,a,false)
		_pair(debris[i]-v*(7+10*plume)*l,v.orthogonal(),1.0,a,true)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = color
	data[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	draw_mesh(mesh,null)
	if repeat_size==Vector2.ZERO: return
	# Repeat only the tiles reached by the continuous ribbon, including corners.
	var bounds := mesh.get_aabb()
	var lo := Vector2(bounds.position.x,bounds.position.y)
	var hi := Vector2(bounds.end.x,bounds.end.y)
	var first := ((lo+repeat_size*0.5)/repeat_size).floor()
	var last := ((hi+repeat_size*0.5)/repeat_size).floor()
	for x in range(int(first.x),int(last.x)+1):
		for y in range(int(first.y),int(last.y)+1):
			if x==0 and y==0: continue
			draw_mesh(mesh,null,Transform2D(0.0,-Vector2(x,y)*repeat_size))
