extends "res://src/ui/DeckArt.gd"

# Same history and damage sources as the meter. All grouping and formatting
# is display-only, including when practice is paused or the clock is reset.
const L := preload("res://src/ui/FlightText.gd")
const Chart := preload("res://src/ui/StarChart.gd")
const Text := preload("res://src/ui/EffectText.gd")
const Meter := preload("res://src/rules/ShipStats.gd").Meter
const Field := preload("res://src/training/DrillField.gd")
const Book := Field.Book
const Hull := preload("res://src/training/TrialArt.gd")
const SOURCE := ["主炮","副弹","护盾附伤","尾迹","持续伤害","撞击"]
const PALETTE := ["81eaff","a7a9ff","41e6c6","ffb05b","b2e38b","f88999"]
const FONT := Chart.FONT
const LABEL := Color("adc2d5")
const GOLD := Color("ffca79")
const U := Vector2.UP
const R := Vector2.RIGHT
const D := Vector2.DOWN
var craft := Hull.new()

func _text(p: Vector2,s: String,pt: int,ink: Color,width: float,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	s=L.t(s)
	pt=L.fitted(FONT,s,width,pt)
	c.draw_string(FONT,p,s,align,width,pt,ink)

func _source(m: Meter,i: int,p: Vector2,w: float,alpha: float,verbose: bool) -> void:
	var amount := m.sources[i]
	var fit := clampf(amount/m.total,0,1) if m.total>0 else 0.0
	var tonal := Color(PALETTE[i])
	var ink := Color(tonal if amount>0 else RIM,alpha)
	var accent := Color(ICE if amount>0 else LABEL,alpha)
	var x := p+R*12-D*7
	match i:
		0:
			tick(x,7,10,ink)
			tick(x,2.5,4.5,Color(VOID,alpha))
		1:
			for j: int in [-1,1]:
				edge(x+Vector2(4*j-3,6),x+Vector2(4*j+3,-7),ink,3.4)
		2:
			arc(x,8.3,ink,2.4)
			arc(x,4.0,ink,2.0,-2.7,-0.24)
		3:
			edge(x-R*9+D*4,x+R*9-D*4,ink,3.7)
			edge(x-R*6+D*9,x+R*8+D*3,ink,2.3)
		4:
			for j in 3:
				disc(x+Vector2.from_angle(-PI*0.5+j*TAU/3)*6.4,3.2,ink)
		5:
			for j: int in [-1,1]:
				var root := x+R*j*10
				edge(root-D*7,x+R*(2*j),ink,3.1)
				edge(root+D*7,x+R*(2*j),ink,3.1)
	var from := p+D*11
	var to := from+R*w
	edge(from,to,Color(BLUE,alpha*0.49),3.2)
	if fit>0:
		var at := from.lerp(to,fit)
		edge(from,at,ink,4.6)
		edge(at-D*3,at+D*3,Color(ICE,alpha),1.8)
	flush()
	_text(p+R*33,SOURCE[i],22 if verbose else 20,accent,144 if verbose else 108)
	var right := w-(95 if verbose else 0)
	_text(p+R*154,"%.1f"%amount,23 if verbose else 21,ink if amount>0 else Color(LABEL,alpha*0.69),right-154,HORIZONTAL_ALIGNMENT_RIGHT)
	if verbose: _text(p+R*(w-88),"%.1f%%"%(fit*100),21,LABEL,88,HORIZONTAL_ALIGNMENT_RIGHT)

func live(canvas: Control,m: Meter,hits: int,center: float,top: float,side: float) -> void:
	c=canvas
	# Bridge the same sloped upper corners as the hull and speed plates.
	var mid := Vector2(center,0)
	var p := mid-R*334
	var q := mid+R*334
	var a := p+Vector2(39,110)
	var b := q+Vector2(-39,110)
	sheet(p,q,a,b,Color(SHELL,0.84*top),Color(VOID,0.46*top))
	edge(a,b,Color(COLD,0.39*top),1.55)
	edge(mid+D*12,mid+D*56,Color(COLD,0.31*top),1.4)
	for j: int in [-1,1]:
		var start := mid+R*(j*334)
		var end := start+Vector2(-39*j,110)
		edge(start,end,Color(COLD,0.44*top),1.6)
		edge(end,end-R*j*69,Color(GLASS,0.84*top),2.8)
		edge(end-R*j*6,end.lerp(start,0.31)-R*j*6,Color(COLD,0.35*top),3.4)
	var pad := Rect2(28,126,333,337)
	film(pad,Color(SHELL,0.78*side),Color(VOID,0.53*side))
	edge(pad.position,pad.position+R*333,Color(COLD,0.39*side),1.8)
	edge(pad.position,pad.position+R*64,Color(GLASS,side),3.2)
	flush()
	for i in 2:
		var tone := Color(GLASS if i==0 else GOLD,top)
		var left := mid+R*(-278+i*303)
		_text(left+D*43,"平均秒伤" if not i else "近 3 秒",22,Color(LABEL,top),119)
		_text(left+Vector2(119,47),"%.1f"%(m.average() if not i else m.recent()),33,tone,140,HORIZONTAL_ALIGNMENT_RIGHT)
	if m.events:
		var brief := L.t("累计伤害   %.1f     /     %.2f 秒     /     主炮命中   %d")%[m.total,m.elapsed/60.0,hits]
		_text(mid+Vector2(-279,88),brief,21,Color(ICE,top),558,HORIZONTAL_ALIGNMENT_CENTER)
	else: _text(mid+Vector2(-279,88),"首次命中开始计时",21,Color(ICE,top),558,HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(47,164),"伤害来源",23,Color(GOLD,side),170)
	for j in 3:
		var start := Vector2(303+j*10,160)
		edge(start,start+Vector2(6,-13),Color(GLASS,side*(0.3+0.3*j)),4)
	for i in 6: _source(m,i,Vector2(47,204+i*46),292,side,false)

# 180 samples at 60 Hz. Read the circular buffer in chronological order,
# right-aligned even if the first hit happened less than three seconds ago.
static func samples(m: Meter) -> PackedFloat64Array:
	var bins := PackedFloat64Array()
	bins.resize(30)
	for i in mini(m.elapsed,180):
		var idx := posmod(m.elapsed-i,180)
		bins[29-floori(i/6.0)]+=m.samples[idx]
	return bins

func _graph(m: Meter) -> void:
	var values := samples(m)
	var peak := 0.0
	for sample in values: peak=maxf(peak,sample)
	var upper := maxf(peak,1.0)
	var box := Rect2(543,276,447,112)
	film(box,Color(VOID,0.79),Color(VOID,0.34))
	for i in 4:
		var p := box.position+D*(i*box.size.y/3)
		edge(p,p+R*box.size.x,Color(COLD,0.24),1.2)
	for i in 30:
		var x := box.position.x+9+i*14.8
		var p := Vector2(x,box.end.y)
		var q := values[i]/upper
		if q>0:
			var v := p-D*(q*105)
			var tint := GLASS.lerp(GOLD,smoothstep(0.69,1.0,q))
			sheet(v-R*5,v+R*5,p-R*5,p+R*5,tint,Color(tint,0.21))
			edge(v-R*5,v+R*5,ICE,2)
		else: edge(p-R*4,p+R*4,BLUE,3)
	flush()
	_text(Vector2(542,251),"每格 0.1 秒",21,LABEL,209)
	_text(Vector2(752,251),L.t("峰值   %.1f")%peak,21,GOLD,240,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(542,419),"3 秒前" if m.elapsed>=180 else "",19,LABEL,120)
	_text(Vector2(847,419),"现在",19,LABEL,145,HORIZONTAL_ALIGNMENT_RIGHT)

func meter(canvas: Control,m: Meter,hits: int) -> void:
	c=canvas
	_text(Vector2(164,209),"伤害分析",26,ICE,320)
	_text(Vector2(597,209),L.t("累计   %.1f     /     %.2f 秒")%[m.total,m.elapsed/60.0],22,GLASS,397,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		var p := Vector2(164,280+i*69)
		_text(p,"近 3 秒" if i else "平均秒伤",23,LABEL,146)
		_text(p+Vector2(129,5),"%.1f"%(m.recent() if i else m.average()),38,GOLD if i else GLASS,204,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(164,414),L.t("主炮命中   %d")%hits if m.events else "首次命中开始计时",22,ICE,338)
	_graph(m)
	rule(164,445,834,Color(COLD,0.41))
	for i in 6: _source(m,i,Vector2(164+447*(i%2),489+floori(i/2.0)*57),386,1.0,true)

static func state_label(d: Field,u: Field.Unit) -> String:
	if not u or u.hp<=0: return "已击破"
	if d.intro>0: return "入场"
	if u.k=="I" and u.alarm:
		if u.alarm<=Book.BURST_STEP*2: return "三连射"
		return "锁定"
	for z in d.zones:
		if z.owner!=u or z.expired() or z.spent or not z.active(): continue
		if z.tag=="stamp": return "落锤"
		if z.tag=="gate": return "闸墙推进"
		return "飞出" if z.age-z.windup<Book.RETURN_TIME/2.0 else "收回"
	if u.k=="I" and u.cd<=Book.SCAN: return "扫描"
	if u.k=="U" and u.cd<=Field.TRACK: return "记录位置" if u.cd>=Book.DISK_DELAY else "等待落锤"
	if u.k=="F" and u.cd<=Book.READY: return "预告轨迹"
	if u.k=="W" and u.cd<=Book.READY: return "开启通道"
	if u.exposed: return "弱点暴露"
	return "巡航"

func _contact(d: Field,k: String,y: float,duo: bool,origin: Vector2) -> void:
	var id := Book.ROSTER.find(k)
	var tone := Color(Book.TONES[id])
	var u: Field.Unit
	for ship in d.units:
		if ship.k==k: u=ship
	var up := u!=null and u.hp>0
	var aim := Vector2(275 if duo else 322,y)
	var r := 83.0 if duo else 119.0
	var x := 405.0 if duo else 513.0
	var w := 994-x
	disc(aim,r,Color(VOID,0.63))
	halo(aim,r*1.57,Color(tone,0.23 if up else 0.07))
	arc(aim,r,tone if up else RIM,1.8)
	for i in 32:
		var dir := Vector2.from_angle(i*TAU/32)
		edge(aim+dir*r*1.03,aim+dir*r*(1.13 if i%4==0 else 1.07),Color(tone if up else RIM,0.64),1.9)
	flush()
	if up:
		var scale_ := 1.46 if duo else 2.16
		c.draw_set_transform(origin+aim,-0.29,Vector2.ONE*scale_)
		craft.c=c
		craft.pixel=1.0/scale_
		craft.hull(u,d.time/60.0)
		craft.flush()
		c.draw_set_transform(origin)
	else:
		# Leave an empty mounting ring and a checked metal seal.
		for j in 4:
			var a := j*PI/2
			arc(aim,r*0.70,Color(COLD,0.43),2.5,a+0.17,a+1.39)
		for j: int in [-1,1]:
			var hinge := aim+R*j*39
			for i in 3:
				var v := hinge+Vector2(-j*i*5,(i-1)*8)
				edge(v,v+Vector2(j*(25-4*i),-5),Color(COLD,0.63),3.1)
		var mid := aim+Vector2(-6,15)
		edge(aim+Vector2(-24,-2),mid,LABEL,5.8)
		edge(mid,aim+Vector2(24,-17),LABEL,5.8)
		flush()
	var p := Vector2(x,y-(51 if duo else 118))
	_text(p,Book.NAMES[id],30 if duo else 35,ICE if up else LABEL,w-173)
	_text(p+R*(w-165),state_label(d,u),22,tone if up else LABEL,165,HORIZONTAL_ALIGNMENT_RIGHT)
	var h := p+D*36
	var cap := d.voyage.hp(k)
	var hp := maxi(0,u.hp) if up else 0
	var tip := h+R*((w-152)*hp/float(cap))
	edge(h,h+R*(w-152),BED,12)
	edge(h,h+R*(w-152),STEEL,7)
	if up:
		edge(h,tip,tone,7)
		edge(tip-U*6,tip+U*6,ICE,2.4)
	flush()
	_text(h+Vector2(w-144,7),"%d  /  %d"%[hp,cap],21,ICE if up else LABEL,144,HORIZONTAL_ALIGNMENT_RIGHT)
	if not duo:
		var move := Text.effect_lines(Book.MOVE[id],w,23)
		for j in move.size(): _text(p+D*(96+j*30),move[j],23,LABEL,w)
	var tip_text := Text.effect_lines(Book.COUNTER[id],w,22)
	for j in tip_text.size():
		_text(p+D*((83 if duo else 188)+30*j),tip_text[j],22,GOLD if up else LABEL,w)

func paused(canvas: Control,d: Field,origin: Vector2,hits: int) -> void:
	c=canvas
	var team := d.waves[d.wave]
	_text(Vector2(164,209),"交战目标",26,ICE,309)
	var header := L.t("命中 %d 次      受击 %d 次")%[hits,d.taken]
	if d.waves.size()>1:
		header=L.t("第一组" if d.wave==0 else "第二组")+"     /     "+header
	_text(Vector2(493,209),header,22,GLASS,501,HORIZONTAL_ALIGNMENT_RIGHT)
	if team.length()==1:
		_contact(d,team,441,false,origin)
	else:
		rule(164,438,834,Color(COLD,0.38))
		_contact(d,team[0],332,true,origin)
		_contact(d,team[1],548,true,origin)
