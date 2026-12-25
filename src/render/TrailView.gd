extends "res://src/combat/DriftTrail.gd"

# The simulation keeps every cloud. Only this visual spine is resampled.
var pen := preload("VectorInk.gd").new()
var economy := false
var reduced := false
var heat_level := -1
var coil := -1.0
var ribbon := Node2D.new()
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()
var centers := PackedVector2Array()
var distances := PackedFloat64Array()
var radii := PackedFloat32Array()
var strengths := PackedFloat32Array()
var phases := PackedFloat32Array()
var guided := PackedByteArray()
var normals := PackedVector2Array()
var exits := PackedVector2Array()
var spans := PackedVector2Array()
signal exhausted
var fragments := PackedVector2Array()
var fragment_age := 0

func clear() -> void:
	super.clear()
	fragments.clear()

func rebase(delta: Vector2) -> void:
	super.rebase(delta)
	for i in fragments.size(): fragments[i] -= delta

func set_heat_level(level: int,advanced := false) -> void:
	var current := (.42 if reduced else (.67 if economy else 1.)) if advanced else .0
	if current!=coil:
		coil = current
		ribbon.material.set_shader_parameter("coil",current)
	level = clampi(level,0,240)
	if heat_level!=level:
		heat_level = level
		ribbon.material.set_shader_parameter("heat_level",level/240.0)

func advance(ship: Model, duel: Duel, tick: int) -> void:
	set_heat_level(ship.pacts.active_layers(Model.Pacts.FLAME),ship.pacts.advanced(Model.Pacts.FLAME))
	if not fragments.is_empty():
		fragment_age += 1
		if fragment_age>=FLASH_TICKS: fragments.clear()
		queue_redraw()
	super.advance(ship,duel,tick)

# Keep the last positions only for a short visual fracture. Contacts,
# durability and removal are still handled by DriftTrail on the same step.
func _spend(segment: Segment, cost: int) -> void:
	var terminal := segment.durability>0 and segment.durability<=cost and segment.id==last_drift
	if terminal:
		fragments.clear()
		fragment_age = 0
		for cloud in clouds:
			if cloud.segment!=segment: continue
			if not fragments.is_empty() and fragments[-1].distance_squared_to(cloud.center)<2500: continue
			fragments.append(cloud.center)
			if fragments.size()>=20: break
	super._spend(segment,cost)
	if terminal: exhausted.emit()

func _init() -> void:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://assets/shaders/Ribbon.gdshader")
	ribbon.material = skin
	ribbon.show_behind_parent = true
	add_child(ribbon)

func _draw() -> void:
	pen.c = self
	vertices.clear()
	colors.clear()
	uv.clear()
	indices.clear()
	var first := 0
	while first<clouds.size():
		var last := first
		while last+1<clouds.size():
			var a := clouds[last]
			var b := clouds[last+1]
			if a.segment!=b.segment or a.center.distance_to(b.center)>a.radius+b.radius: break
			last += 1
		_trail(first,last)
		first = last+1
	var canvas := ribbon.get_canvas_item()
	RenderingServer.canvas_item_clear(canvas)
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas,indices,vertices,colors,uv)

	if flame and not reduced: _jet_embers()
	if not clouds.is_empty(): _seams()
	for i in fragments.size():
		var u := fragment_age/float(FLASH_TICKS)
		var n := Vector2.from_angle(i*2.4+0.34)
		var p := fragments[i]+n*(3+31*u)
		var edge := n.orthogonal()*(1.0-u)*3.6
		var hue := Color("ebc584") if flame else Color("89dced")
		pen.tri(p-edge,p+edge,p+n*14,Color(hue,1.0-u),Color(hue,1.0-u),Color(Color.WHITE,0))
	for i in flashes.size():
		var t := ages[i]/float(FLASH_TICKS)
		var p := flashes[i]
		pen.arc(p,6+22*t,Color("ffad58",1-t) if flame else Color(0.45,1,1,1-t),2.5)
		for j in 6:
			var axis := Vector2.from_angle(j*TAU/6+0.35)
			pen.edge(p+axis*(3+28*t),p+axis*(17+20*t),Color(1,1,1,1-t),2)
	pen.flush()

# Use only the extant jet core. A spent or fading plume must not
# advertise another interception. No extra audio event is generated.
func _jet_embers() -> void:
	var level := clampf(heat_level/240.0,0,1)
	var last := Vector2.INF
	var left := 12 if economy else 32
	for i in range(clouds.size()-1,-1,-1):
		var cloud := clouds[i]
		if not cloud.segment.jet or cloud.segment.fade>=0 or cloud.segment.durability<=0: continue
		if cloud.center.distance_squared_to(last)<144: continue
		last = cloud.center
		var v := cloud.velocity.normalized()
		if v.is_zero_approx(): continue
		var r := minf(cloud.radius,84)
		var alpha := clampf(_visibility(cloud),0,1)
		pen.halo(last,r*1.5,Color("ff822e",alpha*(0.12+level*0.17)))
		for j in (1 if economy else 2+roundi(2*level)):
			var phase := cloud.phase*2.74+j*7.91+cloud.age*0.14
			var q := last+v.orthogonal()*r*0.68*sin(phase)
			var n := v.orthogonal()*1.8
			var tip := q+v*(8+level*13+6*cos(phase))
			pen.tri(q-n,q+n,tip,Color("ff862b",0),Color("ffb055",alpha),Color("fffbd8",alpha))
		left -= 1
		if left==0: break

func _flags(segment: Segment) -> float:
	return (int(segment.jet)+2*int(segment.perfect)+4*int(segment.durability==0))/7.0

func _visibility(c: Cloud) -> float:
	var strength := 0.22+0.78*c.segment.durability/float(durability)
	if c.segment.jet and c.segment.durability==0: strength = .96 if c.segment.residual>1 else .69
	if c.segment.fade>=0: strength *= c.segment.fade/float(FADE_TICKS)
	return strength if flame else strength*(1.0-smoothstep(0.0,1.0,c.age/float(life)))

func _sample(p: Vector2,a: Cloud,b: Cloud,t: float) -> void:
	if not centers.is_empty() and centers[-1].distance_squared_to(p)<2.25: return
	centers.append(p)
	guided.append(int(a.segment.track>0 and not a.through and not b.through))
	radii.append(lerpf(a.radius,b.radius,t))
	strengths.append(lerpf(_visibility(a),_visibility(b),t))
	phases.append(lerpf(a.phase+a.age*0.23,b.phase+b.age*0.23,t))

# A quadratic span between adjacent midpoints stays in the convex hull
# of the three samples. Endpoints are doubled, never extrapolated.
func _spine(first: int,last: int) -> void:
	var head := clouds[first]
	_sample(head.center,head,head,0)
	for i in range(first,last+1):
		var a := clouds[maxi(first,i-1)]
		var b := clouds[i]
		var c := clouds[mini(last,i+1)]
		var start := (a.center+b.center)*0.5
		var end := (b.center+c.center)*0.5
		var reach := start.distance_to(b.center)+b.center.distance_to(end)
		# Halfway along the quadratic its deviation from a chord is
		# (2*b-a-c)/8. Keep bends and reversals even in performance mode.
		var flat := (a.center+c.center).distance_squared_to(2*b.center)<(144.0 if economy else 23.04)
		var steps := clampi(ceili(reach/(27.0 if economy else 17.0)),2,9 if economy else 14)
		if flat and reach<=(27.0 if economy else 17.0) and i>first and i<last and (b.center-a.center).dot(c.center-b.center)>=0:
			_sample(end,b,c,0.5)
			continue
		for k in range(1,steps+1):
			var t := float(k)/steps
			var p := start.lerp(b.center,t).lerp(b.center.lerp(end,t),t)
			if t<0.5: _sample(p,a,b,t+0.5)
			else: _sample(p,b,c,t-0.5)

# Guided samples can slow sharply on entering a target. Fair the visible
# spine at equal distances to either side. Keep both ends fixed and stay
# within one third of the local contact radius, even on a tight reversal.
func _fair() -> void:
	var path := centers.duplicate()
	distances.resize(path.size())
	distances[0] = 0
	for i in range(1,path.size()):
		distances[i] = distances[i-1]+path[i-1].distance_to(path[i])
	for i in range(1,path.size()-1):
		var radius := minf(radii[i]*0.64,56.0)
		var reach := minf(radius,minf(path[i].distance_to(path[0]),path[i].distance_to(path[-1])))
		if reach<4: continue
		var a := _along(path,distances[i]-reach)
		var b := _along(path,distances[i]+reach)
		centers[i] += (((a+b)*0.5-path[i])*0.51).limit_length(radius*0.45)

func _along(path: PackedVector2Array, distance: float) -> Vector2:
	var i := clampi(distances.bsearch(distance),1,distances.size()-1)
	return path[i-1].lerp(path[i],inverse_lerp(distances[i-1],distances[i],distance))

func _trail(first: int,last: int) -> void:
	centers.clear()
	radii.clear()
	strengths.clear()
	phases.clear()
	guided.clear()
	var head := clouds[first]
	var segment := head.segment
	_spine(first,last)
	var count := centers.size()
	if count==1:
		_ember(head)
		return
	if count>3: _fair()
	var length := 0.0
	for i in range(1,count):
		var gap := centers[i-1].distance_to(centers[i])
		length += gap
		# Bunching at a target must not compress a whole wave into a pixel.
		phases[i] = move_toward(phases[i-1],phases[i],gap*0.034)
	var end_length := minf(length*0.39,124.0)
	normals.clear()
	exits.clear()
	for i in count:
		var a := centers[maxi(i-1,0)].direction_to(centers[i])
		var b := centers[i].direction_to(centers[mini(count-1,i+1)])
		# At a reversal the two tangents cancel. End each strip normal to
		# its own direction and fan out the exposed side of the bend.
		if a.dot(b)<0.0:
			normals.append(a.orthogonal())
			exits.append(b.orthogonal())
		else:
			normals.append((a+b).normalized().orthogonal())
			exits.append(normals[-1])
	_shape_rails(76.0 if segment.jet else 66.0)
	var flags := _flags(segment)
	var s := 0.0
	var rolled := segment.jet and segment.durability>0 and coil>0. and not reduced and not economy
	var seam := Vector2.INF
	var last_light := 0.
	for i in count:
		var p := centers[i]
		if i: s += p.distance_to(centers[i-1])
		var fade := clampf(minf(s,length-s)/end_length,0.0,1.0)
		if count==2: fade = 0.78
		# Limit the inner side only. Each cross section has its own center
		# vertex, so trimming the inside never shears the hot core.
		var axis := normals[i]
		var rails := spans[i]
		var tail := 0.18+0.82*sqrt(fade)
		var edge := smoothstep(0.52,1.0,minf(rails.x,rails.y)/radii[i])
		var data := Color(strengths[i]*tail,flags,edge,radii[i]*tail/96.0)
		_section(p,axis,rails.x,rails.y,phases[i],data,i!=0)
		if rolled:
			# The near lip catches light as it turns. Use the same phase
			# as the shader, breaking at pinches, reversals and spent spans.
			var twist := 1.39*phases[i]+.47*sin(.67*phases[i])
			var depth := .5+.5*cos(twist)
			var fold := sin(twist)*(.37+.16*heat_level/240.)
			var light := data.r*edge*fade*(.25+.74*depth)
			var at := p+axis*(fold*tail*radii[i])
			if seam.is_finite() and last_light>.08 and light>.08 and axis==exits[i]:
				var intensity := .5*(last_light+light)
				pen.edge(seam,at,Color("a73712",.81*intensity),8.3)
				pen.edge(seam,at,Color("fff3bc",intensity),2.7+2.3*depth)
			seam = at if axis==exits[i] else Vector2.INF
			last_light = light
		if i>0 and guided[i] and guided[i-1] and segment.target and segment.target.hp>0 and segment.target.guard<=0:
			pen.edge(centers[i-1],p,Color("513c26",data.r*.83),6.6)
			pen.edge(centers[i-1],p,Color("ffdfa1",data.r*.82),2.7)
		if axis!=exits[i]:
			_round_join(i,rails,data)
			continue
		if segment.durability>0 and i%3==1 and i<count-1 and edge>0.2:
			var along := -axis.orthogonal()
			var side := 1.0 if i%2 else -1.0
			var q := p+axis*(rails.x if side<0 else rails.y)*side*(0.73+0.19*sin(phases[i]*3))
			var light := Color("ffcc72") if segment.jet else Color("a6f5ff")
			pen.edge(q-along*(5+11*fade),q,Color(light,data.r*fade*edge*0.83),1.9)
			if segment.perfect and i%4==0:
				pen.edge(q-axis*5,q+axis*5,Color(light,data.r*fade*edge),1.8)

# Spread an inward pinch over the surrounding spine. An abrupt change
# in rail length would leave a black wedge at the apex of a tight curve.
func _shape_rails(max_width: float) -> void:
	var count := centers.size()
	spans.resize(count)
	for i in count:
		radii[i] = minf(radii[i]*0.9,max_width)
		var rails := Vector2.ONE*radii[i]
		if i:
			var delta := centers[i-1]-centers[i]
			rails = _trim(rails,normals[i],exits[i-1],delta)
			rails = rails.min(spans[i-1]+Vector2.ONE*delta.length()*0.73)
		if i<count-1:
			rails = _trim(rails,exits[i],normals[i+1],centers[i+1]-centers[i])
		spans[i] = rails
	for i in range(count-2,-1,-1):
		var spread := centers[i].distance_to(centers[i+1])*0.73
		spans[i] = spans[i].min(spans[i+1]+Vector2.ONE*spread)

# Clip only the rail on the inside of a bend at the intersection of the
# two normals. Collapse subpixel slivers before rounding to world coordinates.
func _trim(rails: Vector2,axis: Vector2,other: Vector2,delta: Vector2) -> Vector2:
	var divisor := axis.cross(other)
	if absf(divisor)<0.00001: return rails
	var limit := delta.cross(other)/divisor
	if limit<0: rails.x = minf(rails.x,-limit*0.94)
	else: rails.y = minf(rails.y,limit*0.94)
	if rails.x<0.01: rails.x = 0.0
	if rails.y<0.01: rails.y = 0.0
	return rails

func _round_join(i: int,span: Vector2,data: Color) -> void:
	var p := centers[i]
	var turn := normals[i].angle_to(exits[i])
	var anchor := vertices.size()-2
	# Both lanes meet the next strip. The shorter arc covers the outside,
	# the complementary arc maintains the inner lane's opacity on overlap.
	for side: int in [-1,1]:
		var angle := turn if side*turn>0 else turn+side*TAU
		var prior := anchor+side
		var steps := ceili(absf(angle)*16.0/PI)
		var r := span.y if side>0 else span.x
		for k in range(1,steps+1):
			var next := vertices.size()
			var t := float(k)/steps
			var axis := normals[i].rotated(angle*t) if k<steps else exits[i]
			vertices.append(p+axis*(side*r))
			colors.append(data)
			uv.append(Vector2(side*maxf(r,data.a*96),phases[i]))
			indices.append(anchor)
			indices.append(prior if side>0 else next)
			indices.append(next if side>0 else prior)
			prior = next
	_section(p,exits[i],span.x,span.y,phases[i],data,false)

func _ember(c: Cloud) -> void:
	# A detached particle still occupies space after a shock front. Give it
	# an oriented spindle instead of connecting it to a distant neighbour.
	var axis := c.velocity.normalized()
	if axis.is_zero_approx(): axis = Vector2.RIGHT
	var r := minf(c.radius,60.0)
	var flags := _flags(c.segment)
	var tint := Color(0.0,flags,1.0,0.06)
	var side := axis.orthogonal()
	_section(c.center-axis*r,side,r,r,c.phase,tint,false)
	tint.a = r*0.63/96.0
	tint.r = _visibility(c)
	_section(c.center,side,r,r,c.phase+0.2,tint,true)
	tint.a = 0.06
	tint.r = 0.0
	_section(c.center+axis*r,side,r,r,c.phase+0.4,tint,true)

func _section(center: Vector2,axis: Vector2,left: float,right: float,phase: float,data: Color,connect: bool) -> void:
	var n := vertices.size()
	vertices.append(center-axis*left)
	vertices.append(center)
	vertices.append(center+axis*right)
	# On a trimmed inner bend the shader still needs the full cross-section
	# gradient. Sampling just its bright centre leaves a hard triangular edge.
	uv.append(Vector2(-maxf(left,data.a*96),phase))
	uv.append(Vector2(0,phase))
	uv.append(Vector2(maxf(right,data.a*96),phase))
	for i in 3: colors.append(data)
	if connect:
		for j in range(n,n+2):
			indices.append(j-3)
			indices.append(j-2)
			indices.append(j)
			indices.append(j)
			indices.append(j-2)
			indices.append(j+1)

# A guide follows the velocity of each live cloud, not the order of
# points along a ribbon. These can differ by 180 degrees during a turn.
func _seams() -> void:
	var left := 12 if economy or reduced else 28
	var previous := Vector2.INF
	for i in range(clouds.size()-1,-1,-1):
		var cloud := clouds[i]
		var segment := cloud.segment
		if segment.fade>=0 or (segment.track<=0 and not segment.jet): continue
		var steering := segment.track>0 and not cloud.through and segment.target and segment.target.hp>0 and segment.target.guard<=0
		var bare := segment.durability<=0 and segment.residual>0
		var gap := 37 if steering else (56 if segment.jet else 72)
		var p := cloud.center
		if p.distance_squared_to(previous)<gap*gap: continue
		var v := cloud.velocity.normalized()
		if v.is_zero_approx(): continue
		previous = p
		var n := v.orthogonal()
		var opacity := clampf(_visibility(cloud),0,1)
		if steering:
			var lead := p+v*8
			for sign_i: int in [-1,1]:
				var joint := p+n*sign_i*10-v*4
				pen.edge(lead,joint,Color("30283b",opacity),5.8)
				pen.edge(lead,joint,Color("ffe1a3",opacity),2.9)
				if not reduced: pen.edge(joint,joint-v*8,Color("efac67",opacity*.76),2)
		elif segment.jet:
			var phase := cloud.phase*4.57+cloud.age*.12
			var r := minf(66,cloud.radius)
			var sign_i := 1 if left%2 else -1
			var port := n*sign_i
			if bare:
				# A narrow split filament replaces the continuous shell.
				var tip := p+port*(5+4*sin(phase))
				var copper := Color("f98a36",opacity*.87)
				pen.tri(tip-port*2,tip+port*2,tip-v*(18+11*segment.residual),Color("ffe3a6",opacity),copper,Color(copper,0))
				if segment.residual>1:
					pen.edge(p-port*6,p-v*14-port*9,Color("ffb565",opacity*.74),2.2)
			else:
				var at := p+port*r*(.55+.12*sin(phase))
				var tail := at-v*(21+12*heat_level/240.)
				var tip := at+v*11-port*5
				var hue := Color("e98f41",opacity*.82)
				pen.tri(tail,at+port*3,tip,Color("6f3424",0),hue,Color("ffe3a6",opacity*.8))
				pen.edge(at+port*2,tip,Color("ffe0a2",opacity*.9),1.9)
		left -= 1
		if left<=0: break
