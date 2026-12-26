extends "res://src/render/VectorInk.gd"

const Sector := preload("res://src/combat/Sector.gd")
const AMBER := Color("ffb24a")
const ROSE := Color("ff506f")
const IVORY := Color("ffe9ba")
const INK := Color("100f20")
const X := Vector2.RIGHT
const Z := Vector2.ZERO
const TELL := 54
var bends := {}

# Repair beams suspend offensive fire. A lone tender uses its own clock
# and aims directly at the ship, independently of its old turret heading.
static func delay(d: Sector,u: Sector.Unit) -> int:
	if u.disruption>0 or u.hp<=0: return -1
	if u.k=="H":
		if u.link or not d: return -1
		var left := d.tender_delay(u) if d.voyage else u.cd
		return left if left>0 else -1
	return u.cd

static func shield_fan(load: int,wings: bool) -> PackedFloat32Array:
	if load<5: return PackedFloat32Array([-0.145,0,0.145])
	if wings: return PackedFloat32Array([-0.45,-0.225,0,0.225,0.45])
	return PackedFloat32Array([-0.90,-0.72,-0.54,-0.36,-0.18,0,0.18,0.36,0.54,0.72,0.90])

static func secondary(k: String,wings: bool) -> PackedFloat32Array:
	if k=="C": return PackedFloat32Array([-0.58,0.58])
	if k=="H": return PackedFloat32Array([-0.44,0.44])
	return PackedFloat32Array([-0.68,0,0.68]) if wings else PackedFloat32Array([-0.39,0.39])

# Match the bounded movement of Sector.move. A shallow approach to a
# wall can turn into a slide, so clamping only the end point is wrong.
static func rush(here: Vector2,face: Vector2,half: Vector2,radius: float,hunter: bool) -> PackedVector2Array:
	var bound := (half-Vector2.ONE*(radius+35)).max(Vector2.ONE*50)
	var step := face*(48 if hunter else 40)
	var speed := (1430.0 if hunter else 1170.0)/60.0
	var points := PackedVector2Array([here])
	var p := here
	for i in (34 if hunter else 49):
		var q := p.move_toward((p+step).clamp(-bound,bound),speed)
		if q.is_equal_approx(p): break
		p = q
		if i%3==2: points.append(p)
	if not points[-1].is_equal_approx(p): points.append(p)
	return points

# The paths are relative to the barrel. Reuse the game's exact turn
# function and cache only the small, fixed set of built-in profiles.
func bend(kind: int,speed: float,curve: float,ticks: int) -> PackedVector2Array:
	var key := Vector4(kind,speed,curve,ticks)
	if bends.has(key): return bends[key]
	var shot := Sector.Threat.new()
	shot.pattern = kind
	shot.curve = curve
	var velocity := X*speed
	var point := Z
	var result := PackedVector2Array([Z])
	for age in range(1,ticks+1):
		velocity = Sector.steered(shot,age,velocity)
		point += velocity/60.0
		if age%3==0: result.append(point)
	bends[key] = result
	return result

func _nose(p: Vector2,v: Vector2,ink: Color,size: float) -> void:
	var n := v.orthogonal()
	for j: int in [-1,1]:
		var tail := p-v*size+n*j*size*0.58
		edge(tail,p,Color(INK,0.73),5)
		edge(tail,p,ink,2.7)

func _salvo(p: Vector2,v: Vector2,span: float,ink: Color,heavy := false) -> void:
	var end := p+v*span
	if heavy: edge(p,end,Color(ink,0.086),10)
	dash(p,end,Color(ink,0.83 if heavy else 0.62),3.7 if heavy else 2.35,19)
	_nose(p+v*(137 if heavy else 106),v,ink,16 if heavy else 12)

func _trace(p: Vector2,v: Vector2,path: PackedVector2Array,ink: Color) -> void:
	var track := Transform2D(v.angle(),p)*path
	curved_stroke(track,Color(ink,0.71),2.5)
	_nose(track[4],track[3].direction_to(track[4]),ink,13)

func _lane(points: PackedVector2Array,r: float,progress: float,ink: Color) -> void:
	if points.size()<2: return
	curved_stroke(points,Color(INK,0.32),2*r+5)
	curved_stroke(points,Color(ink,0.072+0.055*progress),2*r)
	for side: int in [-1,1]:
		var border := PackedVector2Array()
		for i in points.size():
			var tangent := points[maxi(0,i-1)].direction_to(points[mini(i+1,points.size()-1)])
			border.append(points[i]+tangent.orthogonal()*side*r)
		curved_stroke(border,Color(ink,0.52),2.3)
		for i in range(1,border.size()):
			var part := clampf(progress*(border.size()-1)-i+1,0,1)
			if part>0: edge(border[i-1],border[i-1].lerp(border[i],part),Color(ink,0.95),3.6)
	for j in range(2,points.size()-1,3):
		var point := points[j].lerp(points[j+1],progress)
		_nose(point,points[j].direction_to(points[j+1]),Color(ink,0.85),20)
	var end := points[-1]
	var angle := points[-2].angle_to_point(end)
	arc(end,r,Color(ink,0.82),2.7,angle-PI*0.5,angle+PI*0.5)

func _rush(d: Sector,u: Sector.Unit,here: Vector2,p: Vector2,progress: float,ink: Color) -> void:
	var hunter := u.k=="V"
	var wings := d.stream!=null
	_lane(rush(here,u.face,d.half_size,u.radius,hunter),u.radius,progress,ink)
	if not d.inside_arena(p,-10 if hunter and wings else 0): return
	for a in secondary(u.k,wings):
		var v := u.face.rotated(a)
		if hunter and wings:
			# Seekers follow the pilot after ten ticks. Mark just the departure.
			var tip := p+v*61
			edge(p+v*9,tip,Color(INK,0.85),7)
			edge(p+v*9,tip,ink,3)
			_nose(tip,v,IVORY,16)
		elif hunter: _trace(p,v,bend(Sector.Path.RETURN,655,-signf(a)*0.028,69),ink)
		else: _trace(p,v,bend(Sector.Path.ARC,545,-signf(a)*0.017,60),ink)

func _orb(d: Sector,u: Sector.Unit,here: Vector2,ink: Color) -> void:
	var end := here+u.face*Sector.BEAM_REACH
	edge(here,end,Color(INK,0.56),7)
	edge(here,end,Color(ink,0.15),Sector.BEAM_RADIUS*2)
	dash(here,end,Color(ink,0.94),3.1,16)
	var lens := u.link as Sector.Unit
	if not lens or lens.k!="orb" or lens.hp<=0: return
	var p := lens.p+lens.v*u.cd/60.0
	if not d.inside_arena(p,0): return
	for i in 4:
		var v := u.face.rotated(i*PI*0.5)
		for j: int in [-1,0,1]:
			var ray := v.rotated(j*0.16)
			edge(p+ray*38,p+ray*128,Color(ink,0.69),2.4)

func _battery(d: Sector,u: Sector.Unit,p: Vector2,ink: Color) -> void:
	if u.seq%2:
		var hole := 1 if u.seq%4==1 else -2
		for i in range(-6,7):
			if i==hole or i==hole+1: continue
			var start := p+u.face.orthogonal()*64*i
			if d.inside_arena(start,0): dash(start,start+u.face*2000,Color(ink,0.41),2.1,20)
	elif u.seq%4==2:
		for i in range(-2,3):
			var start := p+u.face.orthogonal()*i*103
			if d.inside_arena(start,0):
				_trace(start,u.face,bend(Sector.Path.WEAVE,710,0.051*(-1 if i%2 else 1),60),ink)
	elif d.inside_arena(p,0):
		if u.seq>=4:
			for i in range(-2,3): _salvo(p,u.face.rotated(i*0.21),550,ink)
		else: _salvo(p,u.face,2300,ink)

func warn(d: Sector,u: Sector.Unit,ship: Vector2,fraction: float) -> void:
	var ticks := delay(d,u)
	if ticks<1 or ticks>TELL: return
	var ink := AMBER.lerp(ROSE,smoothstep(0,8,Sector.LOCK+5-ticks))
	var here := u.at(fraction)
	var progress := 1.0-ticks/float(TELL)
	var p := here+u.face*u.radius
	match u.k:
		"B":
			if not d.inside_arena(p,0): return
			var heavy := u.load>=5 and d.stream!=null
			for a in shield_fan(u.load,d.stream!=null):
				_salvo(p,u.face.rotated(a),590 if u.load>=5 else 800,ink,heavy and is_zero_approx(a))
		"C","V": _rush(d,u,here,p,progress,ink)
		"T":
			# The heavy orb advances slowly. The paired tangents describe
			# its width without placing a fake filled projectile in the arena.
			var n := u.face.orthogonal()*35
			for side: int in [-1,1]:
				var start := p+n*side
				dash(start,start+u.face*420,Color(ink,0.66),2.3,16)
			var a := u.face.angle()
			arc(p+u.face*(24+progress*36),35,ink,3.0,a-1.54,a+1.54)
			_nose(p+u.face*143,u.face,ink,14)
		"L": _orb(d,u,here,ink)
		"H":
			var dir := here.direction_to(ship)
			for a in secondary("H",false):
				_trace(here,dir.rotated(a),bend(Sector.Path.ARC,475,-signf(a)*0.0105,57),ink)
		"M","g":
			for part in d.units:
				if part.parent!=u or part.hp<=0 or part.k!="pod": continue
				var at := part.at(fraction)
				for j in 3:
					var a := j*TAU/3+progress*0.85
					arc(at,part.radius+7+15*(1.0-progress),ink,3.2,a,a+1.25)
		"S": _battery(d,u,p,ink)
		"N","E": arc(here,u.radius+ticks,ink,2.5)
