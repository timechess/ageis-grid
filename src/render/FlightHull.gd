extends "Starfighter.gd"

const Model := preload("res://src/flight/FlightModel.gd")

var servo := 0.0
var bank := 0.0
var strain := 0.0
var rate := 0.0
var skin := ShaderMaterial.new()
var bare := false
var vents := 0.0
var jammed := false

func _init() -> void:
	skin.shader = preload("res://assets/shaders/Bank.gdshader")
	material = skin

func pose(ship: Model) -> void:
	var old_sweep := sweep
	sweep = lerpf(sweep,1.0 if ship.burst>0 else smoothstep(480,1110,ship.vel.length()),0.29)
	var warm := smoothstep(0.71,1.0,ship.heat/ship.pacts.heat)
	if absf(old_sweep-sweep)>0.004 or absf(glow-warm)>0.01: queue_redraw()
	glow = warm
	var lateral := ship.heading.orthogonal()
	var target := ship.yaw/deg_to_rad(ship.tune.turn)+lateral.dot(ship.thrust)*0.66-lateral.dot(ship.vel)/1250.0
	bank = lerpf(bank,clampf(target,-1,1),0.24)
	skin.set_shader_parameter("bank",bank)
	# Damped axial spring. The shield and both targeting axes stay unscaled.
	if ship.boosted: rate += 3.2
	if ship.shot: rate -= 1.48
	rate = (rate-14.2*strain)*0.59
	strain = clampf(strain+rate*Model.DT,-0.04,0.067)
	scale = Vector2(1.0/(1+strain),1+strain)

func clear_flash() -> void:
	bare = false
	vents = 0.0
	jammed = false
	_flash = 0
	sweep = 0
	glow = 0
	overdrive = false
	bank = 0
	strain = 0
	rate = 0
	skin.set_shader_parameter("bank",0.0)
	scale = Vector2.ONE
	queue_redraw()

# Status lamps move with the wings. The hull retains its ice-white centre
# even when the shield fails during a heat lock.
func integrity(shield: float,heat: float,locked: bool,tick: int,steady: bool) -> void:
	var exposed := shield<=0
	var temperature := smoothstep(0.68,0.93,heat)
	if locked or heat>=1.0:
		temperature = 1.0 if steady else 0.89+0.11*cos(tick*0.20)
	if exposed!=bare or locked!=jammed or absf(vents-temperature)>0.005: queue_redraw()
	bare = exposed
	vents = temperature
	jammed = locked

func _draw_starship_body() -> void:
	super()
	if not bare and vents<=0.01: return
	for s: int in [-1,1]:
		var side := Vector2(s,0)
		if bare:
			var tip := Vector2(s*(38-7*sweep),22+8*sweep)
			var root := tip-Vector2(9*s,11)
			ink.edge(root,tip,NAVY,10)
			ink.edge(root,tip,Color("ff4554"),6)
			ink.disc(tip,3.6,Color("ff9375"))
		if vents>0.01:
			var port := NOZZLE*Vector2(s,1)
			var inlet := Vector2(14*s,6)
			var hot := Color("ff394a" if jammed else "ff591f",vents)
			ink.edge(inlet,port,Color(NAVY,vents),10)
			ink.edge(inlet,port,hot,7.4)
			ink.edge(inlet,port,Color("ffce88",vents),2.1)
			ink.edge(port-side*6,port+side*6,hot,5.7)
			if jammed:
				var gun := MUZZLE*Vector2(s,1)
				ink.edge(gun-side*5,gun+side*5,NAVY,8)
				ink.edge(gun-side*5,gun+side*5,hot,4.7)
	ink.flush()

func _draw_muzzle_flashes() -> void:
	var intensity := clampf(_flash*30,0,1)
	var hue := Color("cebaff") if overdrive else CYAN
	for s: float in [-1.0,1.0]:
		draw_set_transform(MUZZLE*Vector2(s,1),servo)
		var axis := Vector2.UP
		var side := Vector2.RIGHT*(4+3*intensity)
		var front := axis*(12+16*intensity)
		var hot := Color(Color.WHITE,intensity)
		var rim := Color(hue,intensity)
		draw_polygon(PackedVector2Array([front,-side,-axis*5,side]),PackedColorArray([Color(hue,0),rim,hot,rim]))
		draw_colored_polygon(PackedVector2Array([front*0.71,-side*0.48,-axis*3,side*0.48]),hot)
		draw_line(-side*1.75,side*1.75,hot,2.1,true)
	draw_set_transform(Vector2.ZERO)

# Only the visible fragments across an arena seam are replicated.
func display_edges(span: Vector2, wrap: bool, rings: Node2D, copies: PackedVector2Array,
		edge_hulls: Array, edge_rings: Array) -> void:
	copies.clear()
	if wrap and visible:
		var offset := Vector2.ZERO
		for axis in 2:
			var coord := position[axis]
			if absf(coord)+156>=span[axis]*0.5: offset[axis] = -signf(coord)*span[axis]
		if offset.x!=0: copies.append(Vector2(offset.x,0))
		if offset.y!=0: copies.append(Vector2(0,offset.y))
		if offset.x!=0 and offset.y!=0: copies.append(offset)
	for i in edge_hulls.size():
		var part: Node2D = edge_hulls[i]
		var gauges: Node2D = edge_rings[i]
		part.visible = i<copies.size()
		gauges.visible = part.visible
		if not part.visible: continue
		part.transform = transform
		part.position += copies[i]
		part.servo = servo
		part.sweep = sweep
		part.glow = glow
		part.bare = bare
		part.jammed = jammed
		part.vents = vents
		part.overdrive = overdrive
		part._flash = _flash
		part.queue_redraw()
		gauges.position = part.position
		gauges.mirror(rings)
