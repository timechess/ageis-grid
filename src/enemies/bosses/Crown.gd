extends RefCounted
# A second, deliberately slow clock for wave 15. Alternate a species-specific
# manoeuvre with three time-delayed afterimages of the pilot's route.
const Zone := preload("res://src/combat/ThreatZone.gd")
const LYRE_START := 58
const LYRE_INTERVAL := 21
const DURATION := 158
const ANSWERS := ["echo_pluck_b3","echo_pluck_e4","echo_pluck_g3","echo_pluck_e3"]
const MARKS := {"K":"双日落点","J":"重叠退潮","D":"逆鳞截流","O":"子午重合","A":"炉门闭合","R":"失谐回奏","Y":"镜面折返"}
const TIPS := {"K":"双翼交叉，穿出交点","J":"避开两层交错的触须","D":"沿斜向通道脱身","O":"两根时针先后扫过交点","A":"闸门向内压，沿中缝撤出","R":"按光弦亮起的顺序换位","Y":"避开两侧对称的镜片"}
var enabled := false
var next := 158
var left := 0
var casts := 0
var title := ""
var tip := ""
var mode := 0
var origin := Vector2.ZERO
var bearing := Vector2.RIGHT

func cancel() -> void:
	left = 0
	next = maxi(136,next)
	title = ""
	tip = ""

func line(d: Variant, core: Variant, p: Vector2, axis: Vector2, delay: int, radius := 20.0, cue := "") -> Zone:
	var run: float = d.half_size.length()+p.length()+65
	var z: Zone = d.zone("crown",core,Zone.Shape.RAIL,p-axis*run,p+axis*run,radius,delay,13)
	z.rail_cue = cue
	z.visible_from = maxi(0,delay-66)
	z.hurt_scale = 1.06
	z.voice_at = p
	return z

func step(d: Variant, brain: Variant, ship: Variant) -> void:
	if not enabled: return
	left = maxi(0,left-1)
	next -= 1
	if next<=0 and not left:
		mode = casts%2
		casts += 1
		left = DURATION
		next = 570-36*brain.phase
		if d.voyage: next = d.voyage.interval(next)
		origin = brain.predict(0.29)
		bearing = ship.vel.normalized() if ship.vel.length()>200 else ship.heading
		if bearing==Vector2.ZERO: bearing = Vector2.RIGHT
		title = MARKS[brain.core.k] if not mode else "残星追刻"
		tip = TIPS[brain.core.k] if not mode else "三次记下航迹，避免原路折返"
		brain.stats[title] = int(brain.stats.get(title,0))+1
		d.cue_at("storm",origin)
		if mode==0: signature(d,brain)
	if left and mode and left in [DURATION,DURATION-30,DURATION-60]:
		afterimage(d,brain,ship.pos)
		d.cue_at("pin",ship.pos)

# Three sightings on a common clock. Each boss leaves its own kind of trap.
func afterimage(d: Variant, brain: Variant, p: Vector2) -> void:
	var v := bearing.rotated(brain.turn*(DURATION-left)*0.021)
	var z: Zone = d.zone("afterstar",brain.core,Zone.Shape.RAIL,p-v*317,p+v*317,45,62,17)
	z.hurt_scale = 1.22
	z.voice_at = p
	match str(brain.core.k):
		"J":
			z.a -= v.orthogonal()*144
			z.b -= v.orthogonal()*144
			z.slide = v.orthogonal()*18
			z.rail_cue = "silk_pull"
		"O":
			z.pivot = p
			z.spin = brain.turn*0.049
			z.rail_cue = "escapement"
		"A":
			z.shape = Zone.Shape.PRESS
			z.a = p
			z.b = v
			z.width = 0
			z.reach = 209
			z.breach = 81
			z.rail_cue = "forge_hit"
		"R":
			z.rail_cue = ANSWERS[floori((DURATION-left)/30.0)]
		_:
			z.flight = true
			z.width = 62
			z.rail_cue = {"D":"dragon_spit","Y":"shatter"}.get(brain.core.k,"aftercut")

func string_point(index: int) -> Vector2:
	return origin+bearing*(index-1)*173

func signature(d: Variant, b: Variant) -> void:
	var axis := bearing.orthogonal()
	var u: Variant = b.core
	match str(u.k):
		"K":
			for i: int in [-1,1]:
				var z := line(d,u,origin,axis.rotated(i*0.72)*i,76+i*11,46,"feather")
				z.flight = true
				z.duration = 24
		"J":
			for side: int in [-1,1]:
				var p := origin+bearing*side*441
				var z: Zone = d.zone("silk",u,Zone.Shape.RAIL,p-axis*581,p+axis*581,24,72+side*11,54)
				z.slide = -bearing*side*11
				z.rail_cue = "silk_pull"
		"D":
			for i: int in [-1,1]:
				var v := Vector2(0.89,b.turn*0.48).normalized()
				var z := line(d,u,origin+v.orthogonal()*i*151,v*i,76,53,"dragon_spit" if i>0 else "")
				z.flight = true
				z.duration = 33
		"O":
			for i in 2:
				var z := line(d,u,origin,Vector2.from_angle(i*PI/2.0),68+37*i,28,"escapement")
				z.pivot = origin
				z.duration = 31
				z.spin = (1 if i else -1)*0.021
		"A":
			for i: int in [-1,1]:
				var z := line(d,u,origin+axis*615*i,bearing,65,47,"valve" if i>0 else "")
				z.duration = 33
				z.slide = -axis*i*13
				line(d,u,origin+axis*107*i,bearing,110,35,"forge_hit" if i>0 else "")
		"R":
			for j in ANSWERS.size(): line(d,u,string_point(j),axis,LYRE_START+j*LYRE_INTERVAL,19,ANSWERS[j])
		"Y":
			for j in (2 if origin.length()>=180 else 1):
				var p := origin if not j else -origin
				var v := axis*(541 if j else -541)
				var shard: Zone = d.zone("shard",u,Zone.Shape.RAIL,p-v,p+v,61,68,23)
				shard.flight = true
				if not j: shard.rail_cue = "shatter"
			line(d,u,Vector2.ZERO,b.axis(Vector2.ZERO,origin),110,22,"mirror_wake")
