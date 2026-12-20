extends RefCounted
# A second, deliberately slow clock for wave 15. Alternate a species-specific
# manoeuvre with three time-delayed afterimages of the pilot's route.
const Zone := preload("res://src/combat/ThreatZone.gd")
const LYRE_START := 58
const LYRE_INTERVAL := 21
const DURATION := 158
const ANSWERS := ["echo_pluck_b3","echo_pluck_e4","echo_pluck_g3","echo_pluck_e3"]
const MARKS := {"K":"双日落点","J":"重叠退潮","D":"逆鳞截流","O":"子午重合","A":"炉门闭合","R":"失谐回奏","Y":"镜面折返"}
const TIPS := {"K":"两束交叉，穿出交点","J":"沿缺口进入内圈","D":"沿斜向通道脱身","O":"十字时针分两次落下","A":"两道闸门先外后内","R":"按光弦亮起的顺序换位","Y":"避开两侧对称落点"}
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

func line(d: Variant, core: Variant, p: Vector2, axis: Vector2, delay: int, radius := 20.0) -> void:
	var z: Zone = d.zone("crown",core,Zone.Shape.RAIL,p-axis*3200,p+axis*3200,radius,delay,13)
	z.visible_from = maxi(0,delay-66)
	z.hurt_scale = 1.06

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
		tip = TIPS[brain.core.k] if not mode else "三个落点依次锁定，避免折返"
		brain.stats[title] = int(brain.stats.get(title,0))+1
		d.cue_at("storm",origin)
		if mode==0: signature(d,brain)
	if left and not mode and brain.core.k=="R":
		# A new rail reaches age one on the same frame that creates it.
		var beat := DURATION-left+1-LYRE_START
		if beat>=0 and beat%LYRE_INTERVAL==0:
			var index := floori(beat/float(LYRE_INTERVAL))
			if index<ANSWERS.size(): d.cue_at(ANSWERS[index],string_point(index))
	if left and mode and left in [DURATION,DURATION-30,DURATION-60]:
		var z: Zone = d.zone("afterstar",brain.core,Zone.Shape.DISK,ship.pos,Vector2.ZERO,155,62,15)
		z.hurt_scale = 1.22
		d.cue_at("pin",ship.pos)

func string_point(index: int) -> Vector2:
	return origin+bearing*(index-1)*173

func signature(d: Variant, b: Variant) -> void:
	var axis := bearing.orthogonal()
	var u: Variant = b.core
	match str(u.k):
		"K":
			for i: int in [-1,1]:
				line(d,u,origin,axis.rotated(i*0.72),76+i*11,29)
		"J":
			for i in 2:
				var z: Zone = d.zone("outflow",u,Zone.Shape.RIPPLE,Vector2.ZERO,b.axis(Vector2.ZERO,origin).rotated(0.35*i*b.turn),14,54+i*26,75)
				z.inward = true
				z.reach = 1390
				z.breach = 1.06
		"D":
			for i: int in [-1,1]:
				var v := Vector2(0.89,b.turn*0.48).normalized()
				line(d,u,origin+v.orthogonal()*i*151,v,76,53)
		"O":
			line(d,u,origin,Vector2.RIGHT,68,28)
			line(d,u,origin,Vector2.DOWN,105,28)
		"A":
			for i: int in [-1,1]:
				line(d,u,origin+axis*329*i,bearing,65,47)
				line(d,u,origin+axis*107*i,bearing,110,35)
		"R":
			for j in ANSWERS.size(): line(d,u,string_point(j),axis,LYRE_START+j*LYRE_INTERVAL,19)
		"Y":
			for j in (2 if origin.length()>=180 else 1):
				var p := origin if not j else -origin
				d.zone("afterstar",u,Zone.Shape.DISK,p,Vector2.ZERO,201,68,21)
			line(d,u,Vector2.ZERO,b.axis(Vector2.ZERO,origin),110,22)
