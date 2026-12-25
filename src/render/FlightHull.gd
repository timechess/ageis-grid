extends "Starfighter.gd"

const Model := preload("res://src/flight/FlightModel.gd")

var charge := 0.0
var release := 0.0
var golden := false
var muzzles := Node2D.new()
var _flash := 0.0
var servo := 0.0
var bank := 0.0
var strain := 0.0
var rate := 0.0
var skin := ShaderMaterial.new()
var bare := false
var vents := 0.0
var jammed := false
var output := 0.0
var overheat := false
var redline_growth := 0.0
var muted_vents := false
var vent_phase := 0

func _init() -> void:
	skin.shader = preload("res://assets/shaders/Bank.gdshader")
	material = skin
	# A short flash should not retessellate both wings at display refresh rate.
	muzzles.use_parent_material = true
	muzzles.draw.connect(_draw_muzzle_flashes)
	add_child(muzzles)

func flash_muzzles() -> void:
	_flash = 0.05
	muzzles.queue_redraw()

func _process(delta: float) -> void:
	if _flash<=0.0: return
	_flash = maxf(0.0,_flash-delta)
	muzzles.queue_redraw()

func pose(ship: Model) -> void:
	var old_sweep := sweep
	sweep = lerpf(sweep,1.0 if ship.burst>0 else smoothstep(480,1110,ship.vel.length()),0.29)
	drift_lights(ship.drift_phase(),ship.perfect_turn)
	if charge>0: sweep *= 0.46
	if absf(old_sweep-sweep)>0.004: queue_redraw()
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

func drift_lights(phase: int,perfect: bool) -> void:
	var lit := charge>0 or release>0
	charge = (Model.DRIFT_WINDUP+1-phase)/float(Model.DRIFT_WINDUP) if phase>0 and phase<=Model.DRIFT_WINDUP else 0.0
	release = maxf(0,phase-Model.DRIFT_WINDUP)/Model.DRIFT_FLASH
	golden = perfect
	if lit or phase>0: queue_redraw()

func clear_flash() -> void:
	charge = 0
	release = 0
	bare = false
	vents = 0.0
	jammed = false
	output = 0.0
	overheat = false
	_flash = 0
	muzzles.queue_redraw()
	sweep = 0
	glow = 0
	overdrive = false
	bank = 0
	strain = 0
	rate = 0
	skin.set_shader_parameter("bank",0.0)
	scale = Vector2.ONE
	queue_redraw()

# The engine grille follows physical heat. Wing rails follow cannon
# output, which can reach its ceiling much earlier with a fuse.
func integrity(shield: float,heat: float,locked: bool,tick: int,steady: bool,cap := 0.0,layers := 0,hurt := false) -> void:
	var growth := clampf(layers/240.0,0,1)
	var muted := steady or hurt
	if growth!=redline_growth or muted!=muted_vents: queue_redraw()
	redline_growth = growth
	muted_vents = muted
	var exposed := shield<=0
	var power := 0.0 if locked else Model.Pacts.heat_power(heat,cap)
	var phase := (tick>>1)%24 if not muted and power>=1.0 else 0
	if vent_phase!=phase:
		vent_phase = phase
		queue_redraw()
	var forced := power>=1.0 and heat>=1.0
	var warm := power if cap>0 else smoothstep(0.71,1.0,heat)
	var temperature := heat if cap>0 else smoothstep(0.68,0.93,heat)
	if locked:
		temperature = 0.78+0.22*heat
	elif heat>=1.0:
		temperature = 1.0 if steady else 0.89+0.11*cos(tick*0.20)
	if exposed!=bare or locked!=jammed or overheat!=forced or output!=power or absf(glow-warm)>0.005 or absf(vents-temperature)>0.005:
		queue_redraw()
	bare = exposed
	vents = temperature
	jammed = locked
	glow = warm
	output = power
	overheat = forced

# Rooted at the rear wing seam, under the hull warning rails.
func _radiator(s: int, tip: Vector2) -> void:
	var spread := smoothstep(0.18,1,output)
	var hot := Color("e76c39").lerp(Color("ffca67"),output)
	var lip := Color("ab674f").lerp(Color("fff5d0") if overheat else hot,output)
	var span := 8+spread*(8+8*redline_growth)
	for i in range(3,-1,-1):
		var root := tip.lerp(Vector2(17*s,0),i/3.5)
		# Fold along the spar when cold, then expose dark gaps between blades.
		var axis := Vector2(s*(0.66-spread*(1.18+0.085*i)),1).normalized()
		var n := axis.orthogonal()*s
		var vent := .5+.5*cos(vent_phase*TAU/24+s*1.24+i*1.26)
		var end := root+axis*(span-i*.90+(vent*2.8 if not muted_vents and output>=1 else 0.))
		ink.edge(root,end,NAVY,7.2)
		ink.tri(root-n*3.1,root+n*3.1,end,STEEL,CHROME,NAVY)
		ink.edge(root-n*2.3,end-n*2,lip,2.2)
		ink.edge(end-n*2.4,end+n*2.4,hot,2.2)
		if output>=1.0 and not muted_vents and not ink.economy:
			var reach := (9+redline_growth*13)*(1.44 if overheat else .93)*(.67+.69*vent)
			ink.tri(end-n*2,end+n*2,end+Vector2(axis.x*0.34,1)*reach,lip,hot,Color(hot,0))
			if i==0: ink.halo(end,33,Color("ff692b",.22+.21*vent))
			if i%2==0:
				var head := end+axis*3
				ink.tri(end-n*1.6,head,end+Vector2.DOWN*reach*.65,CHROME,lip,Color(hot,0))

func _wing_flare() -> void:
	var tint := GOLD if golden and release>0 else CYAN
	for s: int in [-1,1]:
		var tip := Vector2(s*(38-7*sweep),22+8*sweep)
		var axis := Vector2(s*0.84,0.54)
		if charge>0:
			var hinge := Vector2(13*s,6)
			var blade := tip+axis*(4+9*charge)
			ink.tri(hinge,blade,tip+Vector2(-6*s,4),NAVY,PALE,BLUE)
			ink.edge(hinge,blade,tint,2.1)
			for j in 3:
				var ray := axis.rotated(s*(j-1)*0.42)
				var at := blade+ray*(1-charge)*(24+j*6)
				ink.edge(at,at+ray*9,Color(tint,charge),2.4)
			ink.halo(blade,23+charge*19,Color(tint,charge*0.65))
			ink.lamp(blade,2+charge*2,tint)
		else:
			var jet := Vector2(s*0.32,1)
			var end := tip+jet*release*(55 if golden else 32)
			ink.halo(tip,52*release,Color(tint,release*0.8))
			ink.tri(tip-axis*6,tip+axis*6,end,Color(tint,release),Color(PALE,release),Color(tint,0))
			ink.edge(tip,end,Color(PALE,release),2.4)

func _draw() -> void:
	super()
	if charge>0 or release>0: _wing_flare()
	if not bare and vents<=0.01 and output<=0.01: return
	for s: int in [-1,1]:
		var side := Vector2(s,0)
		var tip := Vector2(s*(38-7*sweep),22+8*sweep)
		var gun := MUZZLE*Vector2(s,1)
		var joint := Vector2(14*s,6)
		if output>0.01:
			_radiator(s,tip)
			var rail := joint.lerp(gun,output)
			var ember := Color("ff682f" if not overheat else "ff3242",output)
			ink.edge(joint,rail,Color(NAVY,output),7.4)
			ink.edge(joint,rail,ember,5.2)
			ink.edge(joint,rail,Color("fff0a5",output),2.1)
			if output>=1.0:
				var blade := Vector2(7*s,-20)
				var hinge := blade.lerp(tip,0.47)
				ink.edge(hinge,tip,ember,5.3)
				ink.edge(hinge,tip,Color("ffe298"),2.0)
				ink.lamp(gun,3.5,Color("ffbc57"))
				if overheat:
					ink.halo(joint,34,Color("ff4823",0.84*vents))
					ink.edge(gun+side*3,gun+side*3+Vector2.UP*9*vents,Color("fff1ae"),2.8)
		if bare:
			var root := tip-Vector2(9*s,11)
			ink.edge(root,tip,NAVY,10)
			ink.edge(root,tip,Color("ff4554"),6)
			ink.disc(tip,3.6,Color("ff9375"))
		if vents>0.01:
			var port := NOZZLE*Vector2(s,1)
			var hot := Color("ff394a" if overheat else "ff591f",vents)
			if jammed: hot = Color("81d6ff",vents)
			ink.edge(joint,port,Color(NAVY,vents),10)
			ink.edge(joint,port,hot,7.4)
			ink.edge(joint,port,Color("d6fcff" if jammed else "ffce88",vents),2.1)
			for k in 3:
				var rib := joint.lerp(port,0.4+k*0.19)
				ink.edge(rib-side*3.8,rib+side*3.8,Color(NAVY,0.84*vents),1.5)
			ink.edge(port-side*5,port+side*5,hot,4.8)
			if jammed:
				ink.edge(gun-side*5,gun+side*5,NAVY,8)
				ink.edge(gun-side*5,gun+side*5,Color("ff4958"),4.7)
	ink.flush()

func _draw_muzzle_flashes() -> void:
	if _flash<=0: return
	var intensity := clampf(_flash*30,0,1)
	var hue := Color("cebaff") if overdrive else CYAN.lerp(Color("ff963e"),output)
	for s: float in [-1.0,1.0]:
		muzzles.draw_set_transform(MUZZLE*Vector2(s,1),servo)
		var axis := Vector2.UP
		var side := Vector2.RIGHT*(4+3*intensity)
		var front := axis*(12+16*intensity)
		var hot := Color(Color.WHITE,intensity)
		var rim := Color(hue,intensity)
		muzzles.draw_polygon(PackedVector2Array([front,-side,-axis*5,side]),PackedColorArray([Color(hue,0),rim,hot,rim]))
		muzzles.draw_colored_polygon(PackedVector2Array([front*0.71,-side*0.48,-axis*3,side*0.48]),hot)
		muzzles.draw_line(-side*1.75,side*1.75,hot,2.1,true)
	muzzles.draw_set_transform(Vector2.ZERO)
