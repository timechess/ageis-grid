extends RefCounted

const Chart := preload("res://src/ui/StarChart.gd")
const Dial := preload("res://src/ui/DefenseDial.gd")
const Table := preload("res://src/ui/StackTable.gd")
const Sortie := preload("res://src/ui/SortieArt.gd")
const Archive := preload("res://src/ui/archive/Bestiary.gd")
const Arrival := preload("res://src/ui/Arrival.gd")
const Module := preload("res://src/ui/ModuleArt.gd")
const Effect := preload("res://src/ui/EffectText.gd")
const Badges := preload("res://src/render/FactionBadges.gd").BADGES
const Files := preload("res://src/enemies/EnemyFiles.gd")
const L := preload("res://src/ui/FlightText.gd")
const Room := preload("Room.gd")
const Rules := Room.Rules
const FIELDS := [Rect2(204,304,620,72),Rect2(204,442,194,72),
	Rect2(204,630,406,72),Rect2(630,630,194,72)]
const MINT := Chart.MINT
const WHITE := Chart.WHITE
const GOLD := Chart.GOLD
const DIM := Chart.DIM
const LINE := Chart.LINE
const ROSE := Color("ff968a")
const BLUE := Color("76d5fc")
const PANEL := Color("101b22")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const COLORS := [MINT,Color("88baff"),GOLD,Color("ff9c77")]
var c: Variant
var module := Module.new()
var deck := preload("CrewDeck.gd").new()
var s := {}
var me := 0
var t := 0.0
var embedded := false

func tr_(cn: String, en: String) -> String:
	return en if L.english else cn

func _text(x: float, y: float, message: String, pt := 24, color := WHITE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Chart.FONT
	var actual := L.fitted(font,message,width,pt)
	c.draw_string(font,Vector2(x,y),message,align,width,actual,color)

func _mid(y: float, message: String, pt := 24, color := WHITE, w := 1350.0) -> void:
	_text(960-w/2,y,message,pt,color,w,CENTER)

func _button(b: Rect2, caption: String, key: String, primary := false, ink := MINT, enabled := true) -> void:
	if enabled: c.zones[key] = b
	var hot: bool = enabled and key==c.focus
	var tone := ink if enabled else Color(DIM,0.42)
	if primary and enabled:
		Chart.launch(c,b,t,false,hot)
	else: Chart.control(c,b,tone,hot,false)
	var pt := 27 if b.size.y>61 else 22
	_text(b.position.x+16,b.get_center().y+pt*0.34,caption,pt,Chart.INK if primary and enabled else tone,b.size.x-(96 if primary and enabled else 32),CENTER)

func _sky() -> void:
	c.draw_set_transform(Vector2.ZERO)
	Chart.sky(c,c.size)
	c.draw_set_transform(c.offset)

func _veil() -> void:
	c.draw_rect(Rect2(-c.offset,c.size),Color("050d19dc"))

func _header(title: String, kicker: String, back := "") -> void:
	_sky()
	Chart.header(c,Rect2(-c.offset,c.size),Vector2(74,96),138)
	_text(138,95,title,43,WHITE,610)
	_text(770,89,kicker,22,DIM,752,RIGHT)
	if back!="": _button(Rect2(1582,48,262,61),tr_("返回    Esc","Back    Esc"),back,false,DIM)

func _name(id: int) -> String:
	if s.pilots.has(id): return s.pilots[id].name
	return tr_("已离开","Left")

func _time() -> String:
	var sec := ceili((c.relay_left if c.tail_epoch>=0 else c.party.room.remaining())/1000.0)
	if s.stage in ["battle","boss"]:
		sec = mini(sec,(Rules.BOSS_MS if s.stage=="boss" else Rules.BATTLE_MS)/1000)
	return "%02d:%02d"%[sec/60,sec%60]

func _timer_ink() -> Color:
	var ms: int = c.relay_left if c.tail_epoch>=0 else c.party.room.remaining()
	return Dial.timer_ink(ms)

static func portrait(canvas: Control, p: Vector2, id: int, plan: int, radius: float, hue: Color, alpha := 1.0,frame := 0) -> void:
	if not Room.Plans.valid(plan):
		crest(canvas,p,id,radius,hue,alpha)
		return
	var mark := preload("res://src/ui/StrategyMarks.gd")
	var tint := Color.WHITE if hue!=DIM else Color("88939e")
	mark.paint(canvas,plan,p,radius*2.15,Color(tint,alpha),frame)
	# Keep the seat colour on the pennant rod, even for identical names.
	var top := p-Vector2(0,radius*0.9)
	canvas.draw_line(top-Vector2.RIGHT*radius,top+Vector2.RIGHT*radius,Color(hue,alpha),maxf(2.0,radius*0.13),true)

func _portrait(id: int,p: Vector2,radius: float,hue: Color,alpha := 1.0) -> void:
	var plan: int = s.pilots.get(id,{}).get("strategy",s.core.get("plans",{}).get(id,0))
	var frame: int = s.pilots.get(id,{}).get("frame",s.core.get("frames",{}).get(id,0))
	portrait(c,p,id,plan,radius,hue,alpha,frame)

static func crest(canvas: CanvasItem, p: Vector2, index: int, radius: float, hue: Color, alpha := 1.0) -> void:
	# Seat-specific flight badges, with the same cut metal and glass as the dock.
	var a := p+Vector2.UP*radius*0.63
	var b := p+Vector2(-0.54,0.40)*radius
	var d := p+Vector2(0.54,0.40)*radius
	var mid := p+Vector2.DOWN*radius*0.165
	canvas.draw_circle(p,radius,Color(Color("091219"),alpha))
	canvas.draw_arc(p,radius-1,-1.32,4.45,54,Color(hue,0.88*alpha),2.1,true)
	canvas.draw_arc(p,radius-6,0.24,2.90,40,Color(hue,0.41*alpha),1.3,true)
	canvas.draw_colored_polygon(PackedVector2Array([a,b,mid]),Color(hue,alpha))
	canvas.draw_colored_polygon(PackedVector2Array([a,mid,d]),Color(hue.darkened(0.48),alpha))
	for j in index:
		Chart.flare(canvas,p+Vector2((j-(index-1)*0.5)*radius*0.29,-radius*0.95),radius*0.13,Color(WHITE,alpha))

static func compass(canvas: CanvasItem, p: Vector2, time: float, crew := true) -> void:
	Chart.glow(canvas,p,Vector2(454,403),Color("256f8a48"))
	for i in 3:
		var radius := 114.0+68*i
		var tick := time*(0.16 if i%2 else -0.11)
		canvas.draw_arc(p,radius,0,TAU,100,Color(BLUE,0.24),1.6,true)
		for j in 4:
			var angle := tick+j*PI/2
			canvas.draw_arc(p,radius-6,angle,angle+0.62,32,Color(BLUE,0.48),2,true)
			Chart.flare(canvas,p+Vector2.from_angle(angle)*radius,6,WHITE)
	for i in 72:
		var v := Vector2.from_angle(TAU*i/72)
		canvas.draw_line(p+v*264,p+v*(281 if i%6==0 else 270),Color(BLUE,0.58),1.7,true)
	Sortie.insignia(canvas,p,MINT,false)
	if not crew: return
	var axis := Vector2.from_angle(time*0.09-0.62)
	for side: int in [-1,1]:
		var point := p+axis*182*side
		canvas.draw_line(p+axis*73*side,point,Color(MINT,0.48),1.7,true)
		crest(canvas,point,1 if side<0 else 2,45,MINT if side<0 else BLUE)

func _entry() -> void:
	_header(L.t("自律航程" if c.automatic else "联机航程"),tr_("局域网    /    2 至 4 人","LAN    /    2–4 pilots")+"    /    "+(L.t("困难难度") if c.automatic else tr_("房主选择难度","Captain selects difficulty")),"back")
	deck.terminal()
	_text(204,273,tr_("舰长呼号","Callsign"),29)
	var inputs := [c.input_name,c.host_port,c.input_ip,c.join_port]
	for i in FIELDS.size(): deck.field(FIELDS[i],inputs[i].has_focus())
	_text(204,420,tr_("开放端口","Host port"),23,BLUE)
	_text(418,420,tr_("公开房间    /    无密码","Public room    /    No password"),22,DIM,406,HORIZONTAL_ALIGNMENT_RIGHT)
	_button(Rect2(418,442,406,72),tr_("对局域网开放","Open to LAN"),"host",true)
	_text(204,607,tr_("房主 IP 地址","Host IPv4 address"),24,BLUE)
	_text(630,607,tr_("端口","Port"),24,BLUE)
	_button(Rect2(204,724,620,72),tr_("通过 IP 加入","Join by IP"),"join")
	_directory()

func _directory() -> void:
	var keys: Array = c.directory.rooms.keys()
	var listening: bool = c.directory.listener!=null
	_text(994,228,tr_("局域网房间","LAN games"),31,WHITE)
	if listening:
		var light := Color(MINT,0.76+sin(t*3.6)*0.24)
		Chart.flare(c,Vector2(1622,219),8,light)
		_text(1645,226,tr_("自动查找","Listening"),21,light,139)
	c.draw_line(Vector2(991,259),Vector2(1780,259),LINE,2)
	if keys.is_empty():
		compass(c,Vector2(1386,560),t)
		var hint := tr_("正在查找同一网络中的房间","Looking for games on your network")
		if not listening: hint = tr_("自动查找不可用","LAN discovery unavailable")
		_text(966,900,hint,28,WHITE,840,CENTER)
		return
	var first: int = c.room_page*c.PAGE_SIZE
	for i in range(first,mini(keys.size(),first+c.PAGE_SIZE)):
		var room: Dictionary = c.directory.rooms[keys[i]]
		var key: String = "room "+keys[i]
		var full: bool = room.count>=Rules.CAPACITY
		var hot: bool = not full and c.focus==key
		var tone := DIM if full else MINT
		var y := 279+(i-first)*136
		var box := Rect2(990,y,790,125)
		if not full: c.zones[key] = box
		Chart.row(c,box,tone,hot,hot)
		crest(c,Vector2(1056,y+63),room.count,39,tone)
		_text(1127,y+55,room.name,30,DIM if full else WHITE,345)
		_text(1127,y+94,"%s:%d"%[room.ip,room.port],22,DIM,343)
		_text(1458,y+54,L.t(Room.Voyage.LEVELS[room.difficulty]),22,GOLD if not full else DIM,130,CENTER)
		_text(1458,y+94,"%d / %d"%[room.count,Rules.CAPACITY],22,tone,130,CENTER)
		if full:
			_text(1595,y+72,tr_("已满","Full"),24,DIM,166,CENTER)
		else:
			var button := Rect2(1595,y+32,166,62)
			Chart.control(c,button,tone,hot,false)
			_text(1595,y+72,tr_("加入","Join"),25,WHITE if hot else MINT,166,CENTER)
	if c.last_page()>0:
		_button(Rect2(990,853,169,58),tr_("上一页","Previous"),"earlier",false,MINT,c.room_page>0)
		_text(1160,889,"%d  /  %d"%[c.room_page+1,c.last_page()+1],24,WHITE,450,CENTER)
		_button(Rect2(1611,853,169,58),tr_("下一页","Next"),"later",false,MINT,c.room_page<c.last_page())

func _lobby() -> void:
	embedded = true
	_header(L.t("自律航程") if c.automatic else tr_("组队大厅","Crew lobby"),tr_("已对局域网开放","Open to LAN"),"exit")
	deck.film(Rect2(145,200,1630,153),Color("1b2931"),Color("101a21"),true)
	deck.lamp(Vector2(145,201),Vector2(145,353),MINT,3.6)
	deck.flush()
	var radio: Variant = c.party.radio
	_text(196,255,tr_("房主 IP 地址与端口","Host IP and port"),22,BLUE)
	_text(196,316,radio.invite,35,WHITE,620)
	if radio.invite.begins_with("127."):
		_text(776,299,tr_("仅限本机连接","Local connections only"),22,GOLD,580)
	elif radio.candidates.size()>1:
		var extra := PackedStringArray()
		for ip: String in radio.candidates:
			if ip!=radio.invite.get_slice(":",0): extra.append(ip)
		_text(764,255,tr_("其他网卡 IP    /    端口相同","Other interfaces    /    Same port"),20,DIM,603)
		_text(764,308,"    ".join(extra.slice(0,3)),20,BLUE,598)
	_button(Rect2(1598,241,120,70),"","copy")
	c.draw_rect(Rect2(1644,260,21,25),MINT,false,2)
	c.draw_rect(Rect2(1651,267,21,25),PANEL)
	c.draw_rect(Rect2(1651,267,21,25),MINT,false,2)
	if c.focus=="copy": _text(1450,340,tr_("复制 IP 和端口","Copy IP and port"),19,MINT,291,RIGHT)
	var n := Rules.CAPACITY
	var width := 1630.0/n
	deck.stations(Rect2(145,399,1630,358),n)
	for i in n:
		var x := 145+i*width
		var id: int = s.order[i] if i<s.order.size() else 0
		var box := Rect2(x,399,width,358)
		var hue: Color = COLORS[id-1] if id else DIM
		var ready: bool = id!=0 and s.pilots[id].ready
		deck.berth(box,hue,id!=0,ready)
		_text(x+27,448,"0%d"%(i+1),24,hue)
		if id:
			if id==s.host:
				var p := Vector2(x+96,439)
				c.draw_colored_polygon(PackedVector2Array([p+Vector2(-17,-9),p+Vector2(-8,-2),p+Vector2(0,-13),p+Vector2(8,-2),p+Vector2(17,-9),p+Vector2(13,8),p+Vector2(-13,8)]),GOLD)
				c.draw_line(p+Vector2(-13,12),p+Vector2(13,12),GOLD,2)
			if id==me:
				c.draw_rect(box.grow(-6),Color(MINT,0.78),false,2)
				Chart.chevron(c,Vector2(x+width-42,441),9,MINT)
			var badge := Vector2(x+width*0.5,534)
			if not c.flow.comms.sticker(c,id,badge,176): crest(c,badge,id,67,hue)
			_text(x+18,661,_name(id),32,WHITE,width-36,CENTER)
			var point := Vector2(x+width/2,705)
			c.draw_circle(point,16,MINT if ready else DIM,false,2,true)
			if ready: Chart.check_mark(c,point,MINT)
	var is_ready: bool = s.pilots[me].ready
	var host: bool = c.party.captain()
	var linked: bool = c.party.ready_links()
	var may_start: bool = s.order.size()>=2 and c.party.room.ready() and linked
	var note := tr_("至少两人组队，全员准备后由房主开始航程。","At least two pilots. The captain starts once everyone is ready.")
	if not linked: note = tr_("正在与队友建立直连，请稍候。","Connecting to all pilots…")
	if host and not c.automatic:
		for i in 3:
			var level := Room.Voyage.HARD+i
			var b := Rect2(146+i*240,789,224,60)
			var selected: bool = s.difficulty==level
			_button(b,L.t(Room.Voyage.LEVELS[level]),"difficulty %d"%level,false,GOLD if selected else DIM)
			if selected: c.draw_rect(Rect2(b.position+Vector2(18,56),Vector2(188,3)),GOLD)
	else:
		_text(146,835,L.t(Room.Voyage.LEVELS[s.difficulty]),28,GOLD,420)
	_text(146,895,note,23,DIM,850)
	_button(Rect2(1050 if host else 1380,815,340 if host else 395,91),tr_("取消准备","Unready") if is_ready else tr_("准备","Ready"),"ready",not is_ready,MINT,linked)
	if host: _button(Rect2(1413,815,362,91),tr_("开始航程","Start voyage"),"start",may_start,MINT,may_start)

func _draft() -> void:
	var is_module: bool = s.stage=="module"
	var active: int = c.party.room.current_pick()
	var title := tr_("插件轮选","Module draft") if is_module else tr_("赏金轮选","Bounty draft")
	var order_hover := Rect2(809,163,1032,93).has_point(c.cursor-c.offset)
	_header(title,tr_("每人选一项    ·    每轮随机排序","One pick each    ·    Random order") if order_hover else "")
	var detail: int = c.preview
	if not c.pick_sent and (c.focus.begins_with("pick ") or c.focus.begins_with("inspect ")):
		detail = c.focus.get_slice(" ",1).to_int()
	if detail<0:
		detail = 0
		for j: int in s.draft.cards.size():
			if not s.draft.cards[j].taken:
				detail = j
				break
	var line := tr_("轮到你选择","Your turn") if active==me else tr_("等待 %s 选择","Waiting for %s")%_name(active)
	if not active: line = tr_("轮选完成","Picks locked")
	if active==me:
		Chart.turn_signal(c,Vector2(95,206),669,c.clock-c.since,c.lab.steady)
	_text(97,219,line,34,MINT if active==me else WHITE,575)
	if active:
		var ms: int = c.party.room.remaining()
		var ink := ROSE if ms<=3000 else GOLD
		_text(680,219,"%02d s"%ceili(ms/1000.0),32,ink,87,RIGHT)
		c.draw_line(Vector2(98,238),Vector2(767,238),LINE,3)
		c.draw_line(Vector2(98,238),Vector2(98+669*clampf(float(ms)/Rules.TURN_MS[s.stage],0,1),238),ink,4)
	var turns: Array = s.draft.turns
	var w := 1032.0/turns.size()
	for i in turns.size():
		var id: int = turns[i]
		var x := 809+i*w
		var hue: Color = COLORS[id-1]
		var text := "%d   %s"%[i+1,_name(id)]
		if i<s.draft.cursor: Chart.check_mark(c,Vector2(x+20,207),hue)
		_text(x+37,214,text,23,hue if active==id else DIM,w-94,CENTER)
		c.draw_line(Vector2(x,238),Vector2(x+w-20,238),hue if active==id else LINE,3.0,true)
	var subtitle := tr_("所选插件将在下个休整港交付。","Your module arrives at the next port.") if is_module else tr_("增援加入下一波第二批。击破组内最后一艘的人获得全部赏金。","Reinforcements arrive in the second group next wave. The last kill earns the whole bounty.")
	_text(99,287,subtitle,23,DIM,1710)
	for row in 2: deck.stations(Rect2(84,325+257*row,1752,234),3)
	for i in 6:
		var card: Dictionary = s.draft.cards[i]
		var x := 96.0+i%3*584
		var y := 325.0+floori(i/3.0)*257
		var box := Rect2(x,y,560,234)
		var taken: int = card.taken
		var pick := "pick %d"%i
		var selected: bool = i==c.preview
		var hot := i==detail
		var selectable: bool = not taken and active==me
		var hue: Color = COLORS[taken-1] if taken else (GOLD if selected and selectable else MINT)
		deck.station(box,hue,hot,taken!=0,selected and selectable)
		c.zones[pick if selectable else "inspect %d"%i] = box
		var keycap := Rect2(x+19,y+23,38,34)
		Chart.plate(c,keycap,Chart.INK,hue if hot else LINE,5)
		_text(keycap.position.x,y+48,str(i+1),21,hue if hot else DIM,38,CENTER)
		if is_module:
			var n: int = card.module
			var item: Dictionary = Rules.DATA[n]
			Module.Marks.rank(c,item.tier,Vector2(x+513,y+42),28)
			if item.cargo: Module.cargo_mark(c,Vector2(x+38,y+81))
			var tags: Array = item.tags
			var cy := y+106
			module.paint(c,c.offset,n,Vector2(x+146,cy),128,tags)
			_text(x+252,cy-10,L.t(item.name),32,WHITE,284)
			for j in tags.size():
				var faction: int = tags[j]
				c.draw_texture_rect(Badges[faction],Rect2(x+252+j*56,cy+12,43,43),false,Color(Effect.ACCENT[faction]))
			if tags.is_empty(): _text(x+252,cy+45,tr_("无阵营","Unaffiliated"),21,DIM,280)
		else:
			var keys: String = card.ships
			Chart.coin(c,Vector2(x+251,y+63),GOLD)
			_text(x+278,y+74,"+%d"%card.amount,30,GOLD,244)
			for j in keys.length():
				var icon: Node2D = c.previews[2*i+j]
				icon.preview = keys[j]
				icon.preview_clock = t
				var outline: Rect2 = Archive.FOOTPRINT[keys[j]]
				var size := Vector2(75,99) if keys.length()>1 else Vector2(140,118)
				var factor := minf(size.x/outline.size.x,size.y/outline.size.y)
				var at := Vector2(x+142+(j*84-42 if keys.length()>1 else 0),y+110)
				icon.position = c.offset+at-outline.get_center()*factor
				icon.scale = Vector2.ONE*factor
				icon.rotation = Archive.ROTATE.get(keys[j],-0.36)
				icon.show()
				icon.queue_redraw()
				_text(x+240,y+119+j*36,L.t(Rules.Stats.caption(keys[j])),22,WHITE,301)
		if taken:
			_portrait(taken,Vector2(x+46,y+204),18,hue)
			_text(x+82,y+212,_name(taken),21,hue,296)
			Chart.check_mark(c,Vector2(x+453,y+205),hue)
		elif selected and selectable:
			var hint := tr_("已确认","Confirmed") if c.pick_sent else tr_("再次点击确认","Select again to confirm")
			_text(x+24,y+212,hint,22,GOLD,497,RIGHT)
	_draft_detail(is_module,detail)
	_text(1320,1031,tr_("超时自动选择","Auto-pick on timeout"),21,DIM,500,RIGHT)

func _draft_detail(is_module: bool,index: int) -> void:
	var panel := Rect2(96,844,1728,146)
	Chart.plate(c,panel,Color("101e27"),LINE,13)
	var card: Dictionary = s.draft.cards[index]
	c.draw_line(Vector2(451,869),Vector2(451,965),LINE,2)
	if is_module:
		var data: Dictionary = Rules.DATA[card.module]
		var limit := Effect.limits(data)
		_text(130,925 if limit=="" else 906,L.t(data.name),27,GOLD,289)
		if limit!="": _text(130,947,limit,21,DIM,289)
		var tags := PackedStringArray()
		for tag: int in data.tags: tags.append(L.t(Effect.P.NAMES[tag]))
		_text(100,1031,L.list(tags),21,MINT,1100)
		var lines := Effect.effect_lines(L.effect(card.module),1290,25)
		for i in lines.size():
			_text(487,926+(i-(lines.size()-1)*0.5)*36,lines[i],25,WHITE,1296)
	else:
		_text(130,906,tr_("赏金  +%d","Bounty  +%d")%card.amount,27,GOLD,288)
		_text(130,947,tr_("第 %d 波休整时到账","Paid at port %d")%(s.wave+2),21,DIM,290)
		var ships: String = card.ships
		for j in ships.length():
			var key := ships[j]
			var y := 925+(j-(ships.length()-1)*0.5)*54
			_text(487,y,L.t(Rules.Stats.caption(key)),23,WHITE,278)
			_text(790,y,L.t(Files.SKILLS[key][0][0]),22,MINT,241)
			_text(1050,y,L.t(Files.cue(key)),22,WHITE,733)

# The relay announcement precedes live control. A real settlement instead
# leaves both columns visible, without a second full-screen dial or tabs.
func _relay_intro() -> void:
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("050e1af2"))
	c.draw_set_transform(c.size/2)
	var reveal := Arrival.dial(c,c.clock-c.since,not c.lab.steady,MINT)
	_text(-220,-97,tr_("第 %d 波    /    15","Wave %d    /    15")%s.wave,27,MINT,440,CENTER)
	_text(-231,21+17*(1-reveal),tr_("联防阶段","Joint defense"),72,WHITE,462,CENTER)
	_text(-210,105,tr_("接手    %s","Pilot    %s")%_name(s.pilot),32,MINT,420,CENTER)
	_text(-208,157,tr_("联防期间不叠层","No stacks during joint defense"),25,GOLD,416,CENTER)
	c.draw_set_transform(c.offset)
	_mid(904,tr_("首批 %d 艘逐一进场    ·    后备 %d 艘","%d approaching in turn    ·    %d in reserve")%[mini(Rules.LIMIT,s.field.size()),maxi(0,s.field.size()-Rules.LIMIT)],24,DIM)

func _result_header(title: String,subtitle: String,hue: Color,compact := false) -> void:
	_sky()
	var origin := Vector2(960,77 if compact else 102)
	var elapsed: float = c.clock-c.since
	if s.stage in ["report","end"] and s.report.result=="boss_won": elapsed -= Room.BREAK_MS*0.001
	var reveal := 1.0 if c.lab.steady else smoothstep(0.0,0.54,elapsed)
	for side: int in [-1,1]:
		var a := origin+Vector2(164*side,0)
		var b := a+Vector2(305*side*reveal,0)
		c.draw_line(a,b,Color(hue,0.36),1.5,true)
		Chart.flare(c,b,5+8*sin(reveal*PI),hue)
	Chart.glow(c,origin+Vector2(0,83),Vector2(823,327),Color(hue,0.10+0.11*sin(reveal*PI)))
	c.draw_set_transform(c.offset+origin,0,Vector2.ONE*(0.64 if compact else 0.82))
	Sortie.insignia(c,Vector2.ZERO,hue,hue==ROSE)
	c.draw_set_transform(c.offset)
	_mid(178 if compact else 227,title,54 if compact else 62,hue)
	_mid(225 if compact else 283,subtitle,25 if compact else 27,WHITE)

func _advance_note(note: String,hue: Color,duration: int) -> void:
	_mid(988,note+"    ·    "+_time(),24,hue)
	var remaining := clampf(c.party.room.remaining()/float(duration),0,1)
	c.draw_line(Vector2(737,1016),Vector2(1183,1016),LINE,3)
	c.draw_line(Vector2(737,1016),Vector2(737+446*remaining,1016),hue,3)

func _result_body() -> void:
	if c.receipt:
		Table.paint(c,Rect2(182,328,1556,373),c.receipt)
		_roster(740,true)
	else:
		_roster(457)

func _report() -> void:
	var hue := MINT
	var caption := L.t("本波肃清")
	var detail := tr_("全队安全","All pilots safe")
	match s.report.result:
		"perfect":
			caption = tr_("完美作战","Perfect defense")
			detail = tr_("全队防线未受损","Defense intact")
			hue = GOLD
		"breach":
			hue = ROSE
			caption = tr_("联防失守","Joint defense failed") if s.pilot else tr_("防区失守","Breach")
			var loss: int = s.report.loss.get(me,0)
			detail = tr_("防线强度  −%d","Defense  −%d")%loss if loss else tr_("防线未受损","Defense intact")
	if s.report.earned.get(me,0): detail += tr_("    ·    编队赏金  +%d","    ·    Bounty  +%d")%s.report.earned[me]
	_result_header(caption,tr_("第 %d 波    ·    %s","Wave %d    ·    %s")%[s.wave,detail],hue)
	_result_body()
	_advance_note(tr_("返回休整港","Returning to port"),MINT,Room.REPORT_MS)

# One quiet chart per encounter. The same chart stays on the voyage result
# for the final boss. A seat stays identifiable after a departure.
func _ranking() -> void:
	var won: bool = s.report.result=="boss_won"
	var terminal: bool = s.stage=="end"
	var hue := GOLD if won else ROSE
	var title := L.t("首领击破") if won else tr_("首领逃逸","Boss escaped")
	if terminal: title = tr_("航程完成","Voyage complete") if won else tr_("航程失败","Voyage failed")
	var rows: Array = c.party.room.ranking()
	var elapsed: float = c.clock-c.since-(Room.BREAK_MS*0.001 if won else 0.0)
	var boss := L.t(Rules.Stats.caption(s.core.key))
	var subtitle := tr_("第 %d 波    ·    %s","Wave %d    ·    %s")%[s.wave,boss]
	if terminal:
		if won: subtitle += tr_("    ·    已击破","    ·    Defeated")
		elif s.wave<15: subtitle += tr_("    ·    防线耗尽","    ·    Defense depleted")
		elif s.report.get("strength",0)<=0: subtitle += tr_("    ·    加时耗尽","    ·    Overtime expired")
		else: subtitle += tr_("    ·    全员阵亡","    ·    All ships lost")
	_result_header(title,subtitle,hue,true)
	var header := (275.0 if c.receipt else 362.0)+32.0*(4-rows.size())
	_text(312,header,tr_("排名","Rank"),21,DIM,90,CENTER)
	_text(448,header,tr_("驾驶员","Pilot"),21,DIM,242)
	var tally := tr_("首领伤害占比","Share of boss HP")
	_text(781,header,tally,22,WHITE,414)
	_text(1160,header,"%d / %d"%[s.core.cap-s.core.hp,s.core.cap],21,DIM,211,RIGHT)
	_text(1384,header,tr_("本波扣减","Defense lost"),21,DIM,180,RIGHT)
	c.draw_line(Vector2(304,header+18),Vector2(1616,header+18),LINE,1.5)
	for j in rows.size():
		var progress := 1.0 if c.lab.steady else smoothstep(0,0.40,maxf(0,elapsed-j*0.06))
		_rank_row(rows[j],header+55+j*(68 if c.receipt else 91),progress)
	if c.receipt: Table.paint(c,Rect2(182,575,1556,343),c.receipt)
	if terminal:
		_button(Rect2(715,951,490,82),tr_("离开房间","Leave room"),"exit",true)
	else:
		var note := tr_("即将轮选插件","Module draft next") if won else tr_("未击破首领，跳过奖励","No boss reward this wave")
		_advance_note(note,hue,Room.RANK_MS)

func _rank_row(row: Dictionary, y: float, progress: float) -> void:
	var id: int = row.seat
	var active: bool = s.pilots.has(id)
	var ink: Color = COLORS[id-1]
	var first: bool = row.rank==1 and row.amount>0
	var box := Rect2(304,y-31,1312,62)
	deck.film(box,Color("3d3324") if first else Color("1c2a33"),Color("10191f"),true)
	if first: deck.lamp(box.position,box.position+Vector2(0,box.size.y),GOLD,4)
	deck.flush()
	_text(310,y+10,"%02d"%row.rank,29,GOLD if first else DIM,94,CENTER)
	if active: _badge(id,Vector2(439,y-5),21)
	else: _portrait(id,Vector2(447,y),25,ink)
	_text(496,y+9,row.name,26,WHITE if active else DIM,228)
	if id==me: _text(720,y+7,tr_("我","You"),18,MINT,46,CENTER)
	var start := Vector2(783,y)
	var length := 421.0
	c.draw_rect(Rect2(start.x,y-6,length,12),Color(ink,0.14))
	var amount: float = length*progress*row.amount/float(s.core.cap)
	if amount>0:
		c.draw_rect(Rect2(start.x,y-6,amount,12),ink)
		c.draw_line(Vector2(start.x,y-5),Vector2(start.x+amount,y-5),Color(WHITE,0.45),2)
	for i in range(1,10):
		var x := start.x+length*i/10
		c.draw_line(Vector2(x,y-6),Vector2(x,y+6),Color(PANEL,0.84),2)
	_text(1221,y+10,"%.1f%%"%(row.share/10.0),30,ink,150,RIGHT)
	var lost: int = s.report.loss.get(id,0)
	var cost := tr_("已离队","Left")
	if active: cost = "−%d"%lost if lost else "—"
	_text(1384,y+8,cost,23,ROSE if lost else (WHITE if active else DIM),180,RIGHT)

func _briefing() -> void:
	var won: bool = s.win
	var hue := GOLD if won else ROSE
	var result := tr_("第 15 波首领已击破","Wave 15 boss defeated") if won else tr_("第 %d 波    ·    舰队未能继续航行","Wave %d    ·    The fleet could not continue")%s.wave
	if s.report.result=="breach" and s.pilot: result = tr_("第 %d 波    ·    联防失守","Wave %d    ·    Joint defense failed")%s.wave
	_result_header(tr_("航程完成","Voyage complete") if won else tr_("航程终止","Voyage ended"),result,hue)
	_result_body()
	_button(Rect2(715,957,490,82),tr_("离开房间","Leave room"),"exit",true)

func _leaks(id: int) -> int:
	if c.party.watching>0 and c.live.span and c.live.span.a.tally.size()==Rules.CAPACITY and Time.get_ticks_msec()-c.live.received<=850:
		return c.live.span.a.tally[id-1]
	if s.stage=="relay" and s.pilot==me and c.lab.sector and c.lab.sector.relay:
		return c.front.tally(c.lab.sector,s)[id-1]
	return c.party.room.count(id)

func _status(id: int) -> String:
	var p: Dictionary = s.pilots[id]
	if p.life==0: return tr_("已淘汰","Out")
	if s.stage=="dock": return tr_("已准备","Ready") if p.ready else tr_("休整中","At port")
	if s.stage=="relay" or c.tail_epoch>=0:
		if id==s.pilot: return tr_("联防中","Defending")
		if p.status=="down": return tr_("残敌 %d","%d left")%_leaks(id)
	match p.status:
		"fly": return tr_("作战中","In battle")
		"core": return tr_("攻坚中","Boss")
		"down","spent": return tr_("已阵亡","Down")
		"clear": return tr_("已清场","Clear")
	return tr_("等待中","Waiting")

func _badge(id: int, pos: Vector2, radius: float, alpha := 1.0) -> void:
	var pilot: Dictionary = s.pilots[id]
	var report: bool = s.stage in ["report","end"] and s.report.get("loss",{}).has(id) and not c.defeating
	var age: float = c.clock-c.since if report else c.clock-c.fallen_at.get(id,-100.0)
	if report and s.report.result=="boss_won": age -= Room.BREAK_MS*0.001
	var loss: int = s.report.loss[id] if report else 0
	var elapsed := 2.0 if c.lab.steady else maxf(0,age)
	var out: bool = pilot.life==0
	var fallen: bool = pilot.get("fallen",false)
	var burst := (loss>0 if out else fallen) and elapsed<0.8
	var hue: Color = DIM if out or fallen else COLORS[id-1]
	if out or fallen or not c.flow.comms.sticker(c,id,pos,radius*2.55,alpha):
		_portrait(id,pos,radius,hue,alpha)
	if burst:
		var u := elapsed/0.8
		var fade := (1-u)*alpha
		c.draw_circle(pos,radius,Color(ROSE,fade*0.65))
		c.draw_arc(pos,radius*(1+u*(1.2 if out else 0.65)),0,TAU,36,Color(ROSE,fade),3,true)
		for j in (14 if out else 8):
			var ray := Vector2.from_angle(j*2.4)
			var tip := pos+ray*radius*(0.5+sqrt(u)*(1.9 if out else 1.15)*(1+0.15*(j%3)))
			var base := tip-ray*radius*0.45
			c.draw_colored_polygon(PackedVector2Array([tip,base,base+ray.orthogonal()*radius*0.2]),Color(ROSE,fade))
	if fallen or out:
		for sign_: int in ([-1,1] if out else [-1]):
			var v := Vector2(0.6,sign_*0.6)*radius
			c.draw_line(pos-v,pos+v,Color(ROSE,alpha),4,true)
	var pulse := 1.0-smoothstep(0.55,1.3,elapsed) if loss and not c.lab.steady else 0.0
	var value := int(pilot.life)+roundi(loss*(1.0-smoothstep(0.12,0.68,elapsed)))
	var color := Color(WHITE.lerp(Color("ff5357"),1.0 if out or (loss and c.lab.steady) else pulse),alpha)
	var chip := pos+Vector2(0,radius)
	Chart.plate(c,Rect2(chip-Vector2(21,12),Vector2(42,25)),Color(PANEL,alpha),Color(color,0.65*alpha),7)
	_text(chip.x-20,chip.y+8,str(value),20+roundi(3*pulse),color,40,CENTER)
	if loss and (c.lab.steady or elapsed<1.75):
		var fade := 1.0 if c.lab.steady else 1.0-smoothstep(1.15,1.75,elapsed)
		var lift := 0.0 if c.lab.steady else 21*smoothstep(0,1.4,elapsed)
		_text(pos.x+radius+3,pos.y+8-lift,"−%d"%loss,21 if radius<30 else 29,Color(ROSE,fade),30 if radius<30 else 65)

func _roster(y: float,compact := false) -> void:
	embedded = true
	var n: int = s.order.size()
	var width := minf(385,1536.0/n)
	deck.stations(Rect2(960-width*n/2,y,width*n,190 if compact else 235),n)
	for i in n:
		var id: int = s.order[i]
		var p: Dictionary = s.pilots[id]
		var h: Color = COLORS[id-1] if p.life>0 else DIM
		var x := 960-width*n/2+width*i
		var badge := Vector2(x+width/2,y+(43 if compact else 52))
		_badge(id,badge,29 if compact else 33)
		_text(x+24,y+(125 if compact else 145),_name(id),25,h,width-48,CENTER)
		var status := _status(id)
		if s.stage in ["report","end"]:
			var loss: int = s.report.loss.get(id,0)
			if loss: status = tr_("防线强度  −%d","Defense  −%d")%loss if p.life else tr_("已淘汰","Out")
			elif p.life>0: status = tr_("防线未受损","Defense intact")
		_text(x+24,y+(164 if compact else 193),status,21,DIM,width-48,CENTER)

func _wait() -> void:
	var out: bool = s.pilots[me].life==0
	var lost: bool = s.pilots[me].status=="down"
	var title := tr_("防区告急","Lane breached") if lost else L.t("防区肃清")
	var detail := tr_("等待其他防区结束战斗","Waiting for the crew")
	if out:
		title = tr_("观战中","Spectating")
		if s.stage=="dock": detail = tr_("队友休整中","Crew at port")
	if s.stage=="battle" and not out:
		var left := 0
		for member: int in s.order:
			if c.party.room.playing(member): left += 1
		if lost: detail = tr_("我的防区    残敌 %d 艘    ·    等待联防","My lane    %d left    ·    Awaiting defense")%c.party.room.count(me)
		elif me in s.queue: detail = tr_("还有 %d 人在战斗    ·    我排第 %d 位接防","%d still flying    ·    Defense order %d")%[left,s.queue.find(me)+1]
	_result_header(title,detail+"    ·    "+_time(),ROSE if lost else MINT)
	_result_body()
	if s.stage=="boss" and s.wave==15:
		Dial.draw(c,Vector2(847,355),c.party.room.remaining(),c.party.room.reserve())
	if out: _button(Rect2(758,903,404,80),tr_("离开房间","Leave room"),"exit")

func _bar(finished := false) -> void:
	var relay: bool = s.stage=="relay" or c.tail_epoch>=0
	var boss: bool = s.stage=="boss" or finished
	var watching: bool = c.party.watching>0
	if finished and c.distant.visible:
		_sky()
		Chart.glow(c,Vector2(960,540),Vector2(718,504),Color(GOLD,0.15))
		_mid(969,L.t(Rules.Stats.caption(s.core.key)),32,GOLD)
	if watching and not c.live.visible:
		_sky()
		_mid(513,tr_("正在接入队友视角","Connecting to live view"),38,DIM)
	if watching:
		Chart.plate(c,Rect2(34,26,500,85),PANEL,LINE)
		var stalled: bool = c.live.visible and Time.get_ticks_msec()-c.live.received>850
		var tag := tr_("正在恢复画面    %s","Restoring feed    %s") if stalled else tr_("实时观战    %s","Live    %s")
		_text(57,62,tag%_name(c.party.watching),25,GOLD if stalled else MINT,450)
		_text(57,94,tr_("护甲  %d     护盾  %d","Hull  %d     Shield  %d")%[c.live.armor,c.live.shield],20,WHITE,450)
	if finished and c.clock-c.since>=1.25: return
	if boss and (finished or watching or not c.lab.sector or not c.lab.sector.boss):
		var fraction: float = c.party.published_hp()/float(s.core.cap)
		var y := 56.0 if watching or finished else 135.0
		var alpha := 1.0-smoothstep(0.81,1.25,c.clock-c.since) if finished else 1.0
		Chart.plate(c,Rect2(668,y-31,584,61),Color(PANEL,0.94*alpha),Color(LINE,alpha))
		_text(694,y+2,tr_("共享耐久","Shared HP")+"   %d%%"%ceili(fraction*100),21,Color(GOLD,alpha),527,CENTER)
		c.draw_line(Vector2(697,y+15),Vector2(1223,y+15),Color(LINE,alpha),6)
		if fraction>0: c.draw_line(Vector2(697,y+15),Vector2(697+526*fraction,y+15),GOLD,6)
	if finished: return
	embedded = true
	var pool: int = c.party.room.reserve() if boss else 0
	var top := 105 if not watching else 148
	for i: int in s.order.size():
		var id: int = s.order[i]
		var y: int = top+i*73
		var hue: Color = COLORS[id-1] if s.pilots[id].life>0 else DIM
		var box := Rect2(37,y,298,64)
		var alpha := _visibility(box,watching)
		Chart.plate(c,box,Color(PANEL,0.85*alpha),Color(hue,0.35*alpha),10)
		_badge(id,Vector2(73,y+24),22,alpha)
		_text(119,y+28,_name(id),19,Color(hue,alpha),198)
		_text(119,y+53,_status(id),17,Color(DIM,alpha),140)
		if not boss and s.pilots[id].earned:
			_text(224,y+53,"+%d"%s.pilots[id].earned,18,Color(GOLD,alpha),87,RIGHT)
		if watching and c.party.room.playing(id): c.zones["switch %d"%id] = box
	var box_time := Rect2(1601,82,276,61)
	var fade := _visibility(box_time,watching)
	Chart.plate(c,box_time,Color(PANEL,0.87*fade),Color(LINE,fade))
	if pool:
		Dial.draw(c,Vector2(1626,121),c.party.room.remaining(),pool,fade)
	else:
		_text(1620,122,tr_("联防","Defense") if relay else tr_("剩余","Time"),22,Color(DIM,fade),119)
		_text(1740,124,_time(),30,Color(_timer_ink(),fade),114,RIGHT)
	if relay:
		var total := 0
		var leaks := 0
		for id: int in s.order:
			var count := _leaks(id)
			total += count
			if watching and id==me and me!=s.pilot: leaks = count
		# A cleared pilot needs only the shared formation readout.
		var panel := Rect2(1495,166,382,131 if leaks else 53)
		fade = _visibility(panel,watching)
		Chart.plate(c,panel,Color(PANEL,0.91*fade),Color(LINE,fade))
		var field: Variant = c.live.sector if watching else c.lab.sector
		var engaged := mini(total,field.escorts()) if field else 0
		var inbound := mini(total-engaged,field.relief.flights.size()) if field and field.relief else 0
		var line := tr_("场上 %d    飞入 %d    后备 %d","Active %d   Inbound %d   Reserve %d")
		# A ship clipping the bottom edge should not erase the entire ledger.
		fade = _visibility(Rect2(1516,180,336,29),watching)
		_text(1516,204,line%[engaged,inbound,total-engaged-inbound],21,Color(WHITE,fade),336)
		if leaks:
			fade = _visibility(Rect2(1516,215,336,37),watching)
			_text(1516,246,tr_("我的防区    残敌 %d 艘","My lane    %d left")%leaks,27,Color(GOLD,fade),336)
			fade = _visibility(Rect2(1516,256,336,26),watching)
			_text(1516,278,tr_("若此刻失守，防线强度 −%d","Defense at risk    %d")%mini(s.pilots[me].life,mini(leaks,Rules.LOSS_CAP)),19,Color(ROSE,fade),336)
		if c.tail_epoch<0 and c.clock-c.since<1.05:
			_mid(179,tr_("%s 接手联防","%s on defense")%_name(s.pilot),29,GOLD,755)
	if watching:
		var available := 0
		for member: int in s.order:
			if c.party.room.playing(member): available += 1
		var hint := tr_("联防阶段    ·    实时观战","Joint defense    ·    Live") if relay else tr_("实时观战","Live")
		if available>1: hint = tr_("正在观战    ·    点击头像切换视角","Live    ·    Select a pilot to switch view")
		_mid(1015,hint,22,DIM)
		if c.observer: _button(Rect2(1615,956,254,68),tr_("离开房间","Leave room"),"exit",false,DIM)

func _visibility(rect: Rect2, watching: bool) -> float:
	rect.position += c.offset
	if not watching: return c.lab.instruments.visibility_for(rect,true)
	var view: Node2D = c.live
	var fade: float = c.lab.instruments.clearance(view.position+view.hull.position*view.scale,50*view.scale.x,rect)
	for unit: RefCounted in view.sector.units:
		var p: Vector2 = view.position+unit.p*view.scale
		var radius: float = unit.radius*view.scale.x
		fade = minf(fade,c.lab.instruments.clearance(p,radius,rect))
	if view.sector.relief:
		for flight: Rules.Relay.Arrival in view.sector.relief.flights:
			var p: Vector2 = view.position+flight.entering[0].p*view.scale
			fade = minf(fade,c.lab.instruments.clearance(p,100*view.scale.x,rect))
	return fade

func _watch_port() -> void:
	_sky()
	_text(98,59,tr_("休整观战   ·   只读","Dock   ·   View only"),26,MINT,300)
	var x := 405
	for id: int in c.party.room.active():
		var key := "switch %d"%id
		var box := Rect2(x,12,326,78)
		var hot: bool = id==c.party.watching
		c.zones[key] = box
		Chart.control(c,box,COLORS[id-1],hot,c.focus==key)
		_badge(id,Vector2(x+42,43),24)
		_text(x+88,46,_name(id),23,WHITE,224)
		_text(x+88,73,_status(id),18,MINT if s.pilots[id].ready else DIM,224)
		x += 342
	_text(1445,62,_time(),32,_timer_ink(),135,CENTER)
	_button(Rect2(1600,22,222,59),tr_("离开房间","Leave room"),"confirm",false,DIM)
	if not c.port_view or not c.port_view.r: _mid(552,tr_("正在同步休整港","Syncing dock"),30,DIM)

func _port() -> void:
	if c.port_locked(): return
	var run: Variant = c.lab.campaign
	if s.pilots[me].ready:
		_veil()
		_mid(302,tr_("等待全队出击","Waiting for launch"),48,WHITE)
		_mid(393,_time(),47,_timer_ink())
		_roster(466)
		if not run.waiting.is_empty():
			_mid(939,tr_("出击将放弃 %d 件奖励","Launching forfeits %d rewards")%run.waiting.size(),26,Color("ff8272"))
		_button(Rect2(753,806,414,81),tr_("取消准备","Unready"),"ready")
	elif not run.pending.is_empty():
		_text(1334,66,_time(),32,_timer_ink(),165,CENTER)
	elif c.flow.bans.visible or c.flow.dock.modal_open():
		var x := 1084 if c.flow.bans.visible else 881
		Chart.plate(c,Rect2(x,9,158,46),PANEL,LINE)
		_text(x,42,_time(),26,_timer_ink(),158,CENTER)

func _modal(title: String, hint: String, back: String, key: String, accept := "", other := "") -> void:
	c.zones.clear()
	_veil()
	Chart.console(c,Rect2(475,316,970,446))
	_mid(436,title,42,WHITE,882)
	_mid(521,hint,24,DIM,877)
	if other=="":
		_button(Rect2(751,611,418,72),back,key)
	else:
		_button(Rect2(558,611,390,72),back,key,false,DIM)
		_button(Rect2(973,611,390,72),accept,other,true)

func _connection() -> void:
	_sky()
	if c.party.problem!="":
		var message := tr_("无法连接。请检查网络、房主 IP 和端口。","Check the LAN connection, host IP and port.")
		match c.party.problem:
			"unsupported": message = tr_("需要带有 WebRTC 扩展的桌面版本。","Use a desktop build with the WebRTC extension.")
			"version": message = tr_("版本或模式不同","Version or mode mismatch")
			"listen": message = tr_("无法开放该端口，可能已被占用。请换一个端口。","Port unavailable. Try a different port.")
			"missing","invalid": message = tr_("未找到房间，请确认房主 IP 和端口。","Room not found. Check the host IP and port.")
			"closed","in_use": message = tr_("房间已关闭、已满或已经出击。","The room is full, closed or already in flight.")
			"timeout": message = tr_("连接超时。请检查房主地址，确认房间仍然开放。","Timed out. Check the host address and make sure the room is open.")
		_modal(tr_("连接失败","Connection failed"),message,tr_("返回","Back"),"back")
	else:
		compass(c,Vector2(960,426),t)
		_mid(800,tr_("正在连接舰队","Connecting to crew"),36,MINT)
		_button(Rect2(796,877,328,73),tr_("取消","Cancel"),"back")

func draw() -> void:
	embedded = false
	deck.c = c
	s = c.state
	me = c.me
	t = 0.0 if c.lab.steady else c.clock
	for node: Node2D in c.previews: node.hide()
	c.draw_set_transform(c.offset)
	if not c.party: _entry()
	elif c.party.closing:
		_sky()
		_mid(535,tr_("正在离开房间","Leaving room"),38,MINT)
	elif c.party.problem!="" or not c.party.joined(): _connection()
	elif s.stage=="lobby": _lobby()
	elif s.stage=="strategy": pass # BanPanel underneath draws the shared selector.
	elif c.defeating: _bar(true)
	elif c.clearing and s.stage in ["battle","relay","relay_intro","report"]: pass
	elif s.stage in ["report","end"] and s.report.get("result","") in ["boss_won","boss_lost"]: _ranking()
	elif s.stage=="end": _briefing()
	elif c.tail_epoch>=0: _bar()
	elif s.stage=="relay_intro": _relay_intro()
	elif s.stage=="report": _report()
	elif s.pilots[me].life==0 and not c.observer:
		_sky()
		_modal(tr_("防线已崩溃","Defense breached"),tr_("队友仍在作战，可以留下观战或离开房间。","Your crew is still flying. You can stay and watch."),tr_("离开房间","Leave room"),"exit",tr_("继续观战","Spectate"),"watch")
	elif s.stage in ["module","bounty"]: _draft()
	elif s.stage=="dock" and s.pilots[me].life>0: _port()
	elif s.stage=="dock": _watch_port()
	elif (c.party.room.playing(me) and not c.local_done) or c.party.watching>0: _bar()
	else: _wait()
	if c.party and c.party.paused:
		_modal(tr_("等待队友重新连接","Reconnecting"),tr_("倒计时已暂停    ·    %d 秒","Clock paused    ·    %d s")%ceili(c.party.rejoin_left/1000.0),tr_("离开房间","Leave room"),"exit")
	if c.confirm_leave:
		for node: Node2D in c.previews: node.hide()
		_modal(tr_("离开房间？","Leave room?"),tr_("离开后无法返回本局。倒计时仍在继续。","Leaving is final. The clock is still running."),tr_("离开房间","Leave room"),"exit",tr_("继续航行","Continue"),"cancel")
	if c.toast!="" and c.clock<c.toast_until and s.get("stage","") not in ["report","end"]:
		Chart.plate(c,Rect2(565,956,790,70),PANEL,MINT)
		_mid(1001,c.toast,24,MINT,736)
