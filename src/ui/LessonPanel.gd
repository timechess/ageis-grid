extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# Read only the demonstration's requested input. Held controls and the short
# impulse markers are separate so a tap never masquerades as sustained thrust.
const Chart := preload("res://src/ui/StarChart.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const AIR := Color("88e9ed")
const GOLD := Color("f6c780")
const DIM := Color("9cb6ce")
const LINE := Color("3d5b75")
const D := Vector2.DOWN
const R := Vector2.RIGHT
const LABELS := ["{move_up}","{dash}","{fire}","{overdrive}"]
const WIDTHS := [72,126,112,112]
var aim := R
var last_dash := -100
var last_pulse := -100
var thrust := false
var boost := false
var firing := false

func sample(frame: int,drive: Vector2,look: Vector2,fire: bool,push: Vector2,held: bool,pulse: bool) -> void:
	if not look.is_zero_approx(): aim = look.normalized()
	thrust = not drive.is_zero_approx()
	boost = held
	firing = fire
	if not push.is_zero_approx(): last_dash = frame
	if pulse: last_pulse = frame

func _key(c: CanvasItem,index: int,at: Vector2,down: bool,tap_age := 100) -> void:
	var h: float = 47 if down else 51
	var box := Rect2(at-D*h,Vector2(WIDTHS[index],h))
	var tapping := tap_age>=0 and tap_age<17
	var hue := GOLD if tapping else AIR
	var pressed := down or (tapping and tap_age<7)
	Chart.plate(c,box,hue if pressed else Color("0d1e32"),Chart.WHITE if pressed else (GOLD if tapping else LINE),8,1.8)
	var center := box.get_center()
	if tapping:
		Chart.glow(c,center,Vector2(108,50),Color(GOLD,0.22))
		c.draw_line(at,at+R*box.size.x*(1.0-tap_age/17.0),GOLD,4,true)
	elif down:
		c.draw_line(at,at+R*(box.size.x-8),hue,3.0,true)
	Chart.label(c,center+Vector2(-box.size.x*0.5,9),LABELS[index],25,Chart.INK if pressed else (GOLD if tapping else DIM),box.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _course(c: CanvasItem,p: Vector2) -> void:
	c.draw_arc(p,27,0,TAU,48,LINE,1.8,true)
	for i in 8:
		var u := Vector2.from_angle(TAU*i/8.0)
		c.draw_line(p+u*(21 if i%2==0 else 24),p+u*28,DIM,1.5,true)
	var n := aim.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([p+aim*23,p-aim*13+n*11,p-aim*6,p-aim*13-n*11]),AIR)
	c.draw_line(p+aim*25,p+aim*33,Chart.WHITE,3.2,true)

func draw(c: Control,stage: int,frame: int,total: int,copy: String) -> void:
	var middle := Vector2(c.size.x*0.5,c.size.y)
	var base := middle-D*164
	var half := minf(c.size.x*0.5-30,946.0)
	var low := Color("050e1c0a")
	var deep := Color("040e1afb")
	c.draw_polygon(PackedVector2Array([Vector2(0,base.y-50),Vector2(c.size.x,base.y-50),c.size,Vector2(0,c.size.y)]),PackedColorArray([low,low,deep,deep]))
	Chart.plate(c,Rect2(base-R*half,Vector2(half*2,147)),Color("091727ed"),Color("345470"),19)
	var cursor := base+R*lerpf(-half+24,half-24,frame/float(total))
	c.draw_line(base-R*(half-24),cursor,AIR,2.5,true)
	Chart.flare(c,cursor,6.5,Chart.WHITE)
	var at := base+D*66
	var first := 2 if stage==2 else 0
	var width: int = WIDTHS[first]+WIDTHS[first+1]+16
	if stage==2: width += WIDTHS[0]+16
	_course(c,at-Vector2(width*0.5+16,25))
	var left := at-R*(width*0.5-34)
	if stage==2:
		_key(c,0,left,thrust)
		left += R*(WIDTHS[0]+16)
	_key(c,first,left,firing if stage==2 else thrust)
	_key(c,first+1,left+R*(WIDTHS[first]+16),boost if stage!=2 else false,frame-(last_pulse if stage==2 else last_dash))
	Chart.label(c,base+Vector2(-half+39,56),"操作演示",23,AIR)
	copy = L.t(copy)
	var sz := 32
	while sz>25 and Chart.FONT.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>half*2-92: sz -= 1
	Chart.label(c,base+Vector2(-half,119),copy,sz,Chart.WHITE,half*2,HORIZONTAL_ALIGNMENT_CENTER)

# The lesson selector is only interactive in the demo, where clicks and
# number keys cannot steal a shot or a rebound from the pilot.
static func chapter_box(size: Vector2,stage: int) -> Rect2:
	return Rect2(size.x-683+(stage-1)*52,28,52,56)

static func chapter_at(size: Vector2,point: Vector2) -> int:
	for stage in range(1,8):
		if chapter_box(size,stage).has_point(point): return stage
	return 0

static func header(c: Control,titles: Array,stage: int,demo: bool) -> void:
	var p := Vector2(50,47)
	Chart.label(c,p+D*20,"%02d  /  07"%stage,23,DIM)
	c.draw_line(p+R*117-D*9,p+R*107+D*24,LINE,2.4,true)
	Chart.label(c,p+Vector2(140,21),titles[stage],31,Chart.WHITE)
	if not demo:
		for i in 7:
			var x := p+Vector2(i*13,38)
			c.draw_line(x,x+R*9,AIR if i<stage else LINE,3,true)
		return
	var hot := chapter_at(c.size,c.get_local_mouse_position())
	for i in range(1,titles.size()):
		var box := chapter_box(c.size,i)
		var ink := GOLD if hot==i else (AIR if i==stage else DIM)
		var lit := i==stage or hot==i
		if lit: Chart.plate(c,box.grow(-3),Color(ink,0.09),Color(ink,0.7),8)
		Chart.label(c,box.position+D*36,"%02d"%i,22,ink,box.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		if not lit: c.draw_line(box.position+Vector2(9,51),box.end-Vector2(9,5),LINE,2,true)
	var tip: String = titles[hot] if hot else "Enter    跳过演示"
	Chart.label(c,Vector2(c.size.x-308,64),tip,23,GOLD if hot else DIM,258,HORIZONTAL_ALIGNMENT_RIGHT)


# Before the turn, show the angle the mouse is about to traverse. This is
# demonstration notation only, never a targeting aid in pilot control.
static func bend(c: CanvasItem,p: Vector2,step: int,precise: bool) -> void:
	var until := (110 if precise else 123)-step
	if until>60 or until< -18: return
	var weight := smoothstep(-18,0,until)*(1.0-smoothstep(42,60,until))
	var goal := -PI*0.5 if precise else deg_to_rad(-66)
	var u := Vector2.from_angle(goal)
	var finish := p+u*147
	var steel := Color("b6dcef",weight*0.69)
	var accent := Color("ffe4af",weight)
	c.draw_arc(p,147,goal+0.09,-0.07,32,steel,2,true)
	for i in 5:
		var normal := Vector2.from_angle(goal*(i*0.16+0.14))
		c.draw_line(p+normal*140,p+normal*154,steel,1.6,true)
	for side: int in [-1,1]:
		c.draw_line(finish,finish+u.orthogonal()*17+u*10*side,accent,3,true)

static func next_target(c: CanvasItem,p: Vector2,pilot: Vector2) -> void:
	# The pilot starts partly on top of the future target. Keep the
	# intersecting strokes out of the hull and its fuel / heat gauges.
	var ink := Color(AIR,0.57)
	for i in 16:
		var a := i*PI/8
		var dir := Vector2.from_angle(a)
		if (p+dir*48).distance_to(pilot)<83: continue
		c.draw_arc(p,48,a-0.108,a+0.108,5,ink,2.3,true)
		if i%4==0: c.draw_line(p+dir*39,p+dir*55,ink,2.8,true)
	Chart.label(c,p+Vector2(-166,8),"下一靶",23,Color("a6dce1"),82,HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_line(p-R*73,p-R*56,ink,1.8,true)

static func strike_zone(c: CanvasItem,point: Vector2,pilot: Vector2,radius: float) -> void:
	var a := point.angle_to_point(pilot)
	var u := Vector2.from_angle(a)
	var v := u.orthogonal()
	var at := point+u*radius
	var close := point.distance_to(pilot)<=radius
	var ink := GOLD.lerp(Chart.WHITE,0.72) if close else GOLD
	var left := point.distance_to(pilot)-radius
	if left<157 and left> -28 and pilot.y>270:
		var cue := pilot-D*97+u*27
		var gap := clampf(left*0.25,0,38)+35
		Chart.label(c,cue-R*53,"{dash}",24,Chart.WHITE if close else DIM,106,HORIZONTAL_ALIGNMENT_CENTER)
		for s: int in [-1,1]:
			var tip := cue+Vector2(s*gap,-8)
			c.draw_polyline(PackedVector2Array([tip+Vector2(s*8,-8),tip,tip+Vector2(s*8,8)]),ink,2.5,true)
	c.draw_arc(point,radius,0,TAU,96,Color(GOLD,0.50),1.8,true)
	c.draw_arc(point,radius,a-0.49,a+0.49,36,ink,3.6,true)
	for i in 12:
		var dir := Vector2.from_angle(TAU*i/12.0)
		c.draw_line(point+dir*(radius+2),point+dir*(radius+(11 if i%3==0 else 6)),Color(GOLD,0.7),1.8,true)
	for side: int in [-1,1]:
		var anchor := at+v*side*51
		c.draw_polyline(PackedVector2Array([anchor+v*side*11-u*11,anchor,anchor+v*side*11+u*11]),ink,2.5,true)


# One arrow between the actors, with its tip at the receiving end.
static func target_arrow(c: CanvasItem,pilot: Vector2,point: Vector2,exhaust: bool) -> void:
	var u := pilot.direction_to(point)
	var n := u.orthogonal()
	var gap := pilot.distance_to(point)
	if gap<235: return
	var from := pilot+u*76
	var to := point-u*(87 if exhaust else 58)
	for side: int in [-1,1]:
		if exhaust:
			c.draw_dashed_line(from+n*12*side,to+n*30*side,Color(GOLD,0.62),2,9,true,true)
		else: c.draw_line(from+n*7*side,to+n*7*side,Color(AIR,0.47),1.6,true)
	for i in 2:
		var at := to-u*(14+i*19)
		c.draw_polyline(PackedVector2Array([at-u*11+n*11,at,at-u*11-n*11]),GOLD if exhaust else AIR,3,true)

static func ignition(c: CanvasItem,point: Vector2,count: int) -> void:
	const HITS := preload("res://src/combat/Duel.gd").HeatLoad.HITS
	for i in HITS:
		var a := -PI/2+i*TAU/HITS
		var b := a+TAU/HITS
		var lit := i<count
		var shade := (Chart.WHITE if count==HITS else GOLD) if lit else Color("997a56")
		c.draw_arc(point,78,a+0.09,b-0.09,24,Chart.INK,10,true)
		c.draw_arc(point,78,a+0.09,b-0.09,24,shade,5.0 if lit else 1.8,true)
		var pin := point+Vector2.from_angle((a+b)*0.5)*78
		if lit: Chart.flare(c,pin,8,Chart.WHITE)
		else: c.draw_circle(pin,3,shade)

# Speed is only the entry condition. Turning, ignition and the actual change
# in velocity are judged by FlightModel, never by this instrument.
static func maneuver(ship: Model,precise: bool) -> String:
	if ship.drift_ready: return "完美漂移" if ship.perfect_turn else "普通漂移"
	if ship.drift_windup>0: return "蓄势中，继续转向"
	if ship.sustaining: return L.t("松开 {dash} 再提速" if precise else "按住 {dash} 急转")
	if not ship.can_ignite(): return "等待点火"
	if ship.vel.length()<(Model.PERFECT_DRIFT_SPEED if precise else Model.DRIFT_SPEED):
		return L.t("按住 {move_up} 提速")
	return L.t("急转 70° 以上 + {dash}" if precise else "急转约 60° + {dash}")

static func turn_meter(c: Control,ship: Model,precise: bool,opacity: float) -> void:
	var speed := ship.vel.length()
	var threshold := Model.PERFECT_DRIFT_SPEED if precise else Model.DRIFT_SPEED
	var ratio := minf(1.0,speed/threshold)
	var ready := speed>=threshold and ship.can_ignite() and not ship.sustaining and not ship.drift_ready
	var accent := Color(GOLD if ready else AIR,opacity)
	var p := Vector2(c.size.x/2,119)
	# Truncate speed so 399.9 never displays as 400 before the cue.
	var label := L.t("速度  %d")%floori(speed)
	if speed<threshold: label += " / %d"%int(threshold)
	Chart.label(c,p-R*230,label,23,Color(DIM,opacity),204,HORIZONTAL_ALIGNMENT_RIGHT)
	Chart.label(c,p+R*4,maneuver(ship,precise),24,accent)
	var base := p+Vector2(-178,15)
	c.draw_line(base,base+R*356,Color(LINE,opacity),3.0,true)
	var mark := base+R*(356*ratio)
	if ratio>0.001: c.draw_line(base,mark,accent,3.0,true)
	for i in 5:
		var tick := base+R*i*89
		c.draw_line(tick-D*4,tick+D*4,accent if ratio*4>=i else Color(DIM,opacity),1.7,true)
	if ready: Chart.flare(c,mark,7,Color(Chart.WHITE,opacity))

# A lesson can be entered directly with PgUp/PgDn. Mark its position,
# never claim the player has cleared earlier lessons or earned a rank.
var stamped_at := 0.0

static func result(lab: Variant) -> String:
	var s: Variant = lab.duel.style
	match lab.lesson:
		1: return L.t("穿屏 %d 次    ·    通过 %d 枚航标    ·    停泊完成")%[lab.crossings,lab.gate-1]
		2: return L.t("主炮命中 %d 发    ·    其中超频弹 %d 发")%[lab.hits,lab.pulse_hits]
		3: return L.t("漂移 %d 次    ·    尾迹拦弹 %d 发")%[lab.ship.drift_count,lab.trail.blocks]
		4: return L.fmt("完美漂移 %d 次    ·    %s",[s.counts.get("完美漂移",0),"彗尾焰流" if lab.flow.flame_example else "双翼尾迹"])
		5: return L.t("尾迹聚爆 %d 次    ·    2 秒内命中 3 次")%s.counts.get("尾迹聚爆",0)
		6: return L.t("精准冲撞 %d 次    ·    点火后 0.15 秒内命中")%s.counts.get("精准冲撞",0)
		7: return L.t("定向弹射 %d 次    ·    最长连撞 %d 段")%[s.counts.get("定向弹射",0),s.peak_chain]
	return ""

func finish(c: Control,stage: int,title: String,record: String,age: float,shortcuts: String) -> void:
	var p := c.size*0.5
	var bounds := Rect2(p-Vector2(412,217),Vector2(824,476))
	Chart.plate(c,bounds,Color("08192a"),LINE,22)
	Chart.frame(c,bounds.grow(-7),Color(LINE,0.55),18)
	var center := p-D*217
	var progress := smoothstep(0.0,0.44,age)
	Chart.glow(c,center,Vector2(372,155),Color("6bcde128"))
	for side: int in [-1,1]:
		var axis := R*side
		c.draw_line(center+axis*58,center+axis*304,Color("bb9858"),1.7,true)
		c.draw_line(center+axis*58,center+axis*lerpf(58,304,progress),GOLD,2,true)
		for i in 3:
			var a := center+axis*(314+10*i)
			c.draw_line(a-axis*4-D*6,a+axis*4+D*6,Color(GOLD,0.76-i*0.19),2,true)
	# Seven stations on the rim, with a single pearl for this course.
	c.draw_circle(center,67,Chart.INK,true,-1,true)
	c.draw_arc(center,65,0,TAU,96,LINE,2,true)
	c.draw_arc(center,52,0,TAU,80,Color("957c53"),1.8,true)
	for i in 7:
		var a := -PI/2+(i-3)*PI/7
		var t := Vector2.from_angle(a)
		if i+1==stage:
			c.draw_arc(center,59,a-0.17,a+0.17,14,GOLD,3,true)
			Chart.flare(c,center+t*60,8,Chart.WHITE)
		else:
			c.draw_line(center+t*56,center+t*62,DIM,2.3,true)
	var nose := center-D*40
	var keel := center+D*16
	for side: int in [-1,1]:
		var wing := center+Vector2(31*side,30)
		var shoulder := center+Vector2(14*side,7)
		var frost := Color("bce1ef") if side<0 else Color("527d99")
		c.draw_colored_polygon(PackedVector2Array([nose,shoulder,center+D*5]),frost)
		c.draw_colored_polygon(PackedVector2Array([shoulder,wing,keel]),Color("385977") if side<0 else Color("8db8cf"))
		c.draw_polyline(PackedVector2Array([nose,wing,keel]),Chart.WHITE if side<0 else DIM,1.7,true)
	Chart.glow(c,center,Vector2.ONE*45,Color(AIR,0.18+0.35*sin(PI*progress)))
	Chart.flare(c,center,11,AIR)
	var left := p-R*360
	Chart.label(c,left-D*91,"训练完成",48,Chart.WHITE,720,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.label(c,left-D*21,L.fmt("%02d / 07    ·    %s",[stage,title]),30,GOLD,720,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.label(c,left+D*47,record,27,Chart.WHITE,720,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.label(c,left+D*224,shortcuts,22,DIM,720,HORIZONTAL_ALIGNMENT_CENTER)
