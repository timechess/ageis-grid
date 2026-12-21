extends RefCounted

const Chart := preload("res://src/ui/StarChart.gd")
const Dial := preload("res://src/ui/DefenseDial.gd")
const Sortie := preload("res://src/ui/SortieArt.gd")
const Archive := preload("res://src/ui/archive/Bestiary.gd")
const Arrival := preload("res://src/ui/Arrival.gd")
const Module := preload("res://src/ui/ModuleArt.gd")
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
	_header(L.t("自律航程" if c.automatic else "联机航程"),tr_("局域网    /    2 至 4 人    /    困难难度","LAN    /    2–4 pilots    /    Hard"),"back")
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
		_text(1482,y+72,"%d / %d"%[room.count,Rules.CAPACITY],25,tone,96,CENTER)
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
	_button(Rect2(1388,241,330,70),tr_("复制 IP 和端口","Copy IP and port"),"copy")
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
			if id==s.host: _text(x+80,447,tr_("房主","Captain"),22,GOLD)
			if id==me: _text(x+width-127,447,tr_("我","You"),22,MINT,95,RIGHT)
			var badge := Vector2(x+width*0.5,534)
			if not c.flow.comms.sticker(c,id,badge,176): crest(c,badge,id,67,hue)
			_text(x+18,661,_name(id),32,WHITE,width-36,CENTER)
			_text(x+18,711,tr_("已准备","Ready") if ready else tr_("准备中","Not ready"),24,MINT if ready else DIM,width-36,CENTER)
		else:
			_text(x+18,656,tr_("等待好友加入","Open seat"),26,DIM,width-36,CENTER)
	var is_ready: bool = s.pilots[me].ready
	var host: bool = c.party.captain()
	var linked: bool = c.party.ready_links()
	var may_start: bool = s.order.size()>=2 and c.party.room.ready() and linked
	var note := tr_("至少两人组队，全员准备后由房主开始航程。","At least two pilots. The captain starts once everyone is ready.")
	if not linked: note = tr_("正在与队友建立直连，请稍候。","Connecting to all pilots…")
	_text(146,876,note,25,DIM,810)
	_button(Rect2(1050 if host else 1380,815,340 if host else 395,91),tr_("取消准备","Unready") if is_ready else tr_("准备","Ready"),"ready",not is_ready,MINT,linked)
	if host: _button(Rect2(1413,815,362,91),tr_("开始航程","Start voyage"),"start",may_start,MINT,may_start)

func _draft() -> void:
	var is_module: bool = s.stage=="module"
	var active: int = c.party.room.current_pick()
	var title := tr_("插件轮选","Module draft") if is_module else tr_("赏金轮选","Bounty draft")
	var tag := tr_("每人选一项    ·    每轮随机排序","One pick each    ·    Random order")
	_header(title,tag)
	var line := tr_("轮到你选择","Your turn") if active==me else tr_("等待 %s 选择","Waiting for %s")%_name(active)
	if not active: line = tr_("轮选完成","Picks locked")
	_text(97,219,line,34,WHITE,575)
	if active:
		var ms: int = c.party.room.remaining()
		var ink := ROSE if ms<=3000 else GOLD
		_text(680,219,"%02d s"%ceili(ms/1000.0),32,ink,87,RIGHT)
		c.draw_line(Vector2(98,238),Vector2(767,238),LINE,3)
		c.draw_line(Vector2(98,238),Vector2(98+669*clampf(float(ms)/Rules.TURN_MS,0,1),238),ink,4)
	var turns: Array = s.draft.turns
	var w := 1032.0/turns.size()
	for i in turns.size():
		var id: int = turns[i]
		var x := 809+i*w
		var hue: Color = COLORS[id-1]
		var text := "%d   %s"%[i+1,_name(id)]
		if i<s.draft.cursor: text += "   " + tr_("已选","Locked")
		_text(x,214,text,23,hue if active==id else DIM,w-20,CENTER)
		c.draw_line(Vector2(x,238),Vector2(x+w-20,238),hue if active==id else LINE,3.0,true)
	var subtitle := tr_("选择一件 %d 阶插件，下个休整港交付。","Choose one tier %d module for the next port.")%Rules.TIER[s.wave] if is_module else tr_("增援加入下一波第二批。击破组内最后一艘的人获得全部赏金。","Reinforcements arrive in the second group next wave. The last kill earns the whole bounty.")
	_text(99,287,subtitle,23,DIM,1710)
	for row in 2: deck.stations(Rect2(84,325+257*row,1752,234),3)
	for i in 6:
		var card: Dictionary = s.draft.cards[i]
		var x := 96.0+i%3*584
		var y := 325.0+floori(i/3.0)*257
		var box := Rect2(x,y,560,234)
		var taken: int = card.taken
		var pick := "pick %d"%i
		var hot: bool = i==c.preview
		var selectable: bool = not taken and active==me
		var hue: Color = COLORS[taken-1] if taken else (GOLD if selectable else MINT)
		deck.station(box,hue,hot,taken!=0)
		c.zones[pick if selectable else "inspect %d"%i] = box
		_text(x+22,y+43,"0%d"%(i+1),22,hue if hot else DIM)
		if is_module:
			var n: int = card.module
			var item: Dictionary = Rules.DATA[n]
			var tags: Array = c.lab.campaign.available_tags(n)
			module.paint(c,c.offset,n,Vector2(x+97,y+112),118,tags)
			_text(x+184,y+67,L.t(item.name),30,WHITE,351)
			var lines := L.brief(item).split("\n")
			for j in mini(lines.size(),3):
				_text(x+185,y+109+j*31,lines[j],22,DIM,346)
		else:
			var keys: String = card.ships
			_text(x+193,y+58,tr_("赏金  +%d","Bounty  +%d")%card.amount,30,GOLD,315)
			for j in keys.length():
				var icon: Node2D = c.previews[2*i+j]
				icon.preview = keys[j]
				icon.preview_clock = t
				var outline: Rect2 = Archive.FOOTPRINT[keys[j]]
				var size := Vector2(75,99) if keys.length()>1 else Vector2(140,118)
				var factor := minf(size.x/outline.size.x,size.y/outline.size.y)
				var at := Vector2(x+99+(j*84-42 if keys.length()>1 else 0),y+110)
				icon.position = c.offset+at-outline.get_center()*factor
				icon.scale = Vector2.ONE*factor
				icon.rotation = Archive.ROTATE.get(keys[j],-0.36)
				icon.show()
				icon.queue_redraw()
				_text(x+195,y+105+j*36,L.t(Rules.Stats.caption(keys[j])),22,WHITE,342)
		if taken:
			crest(c,Vector2(x+46,y+204),taken,18,hue)
			_text(x+82,y+212,_name(taken),21,hue,296)
			_text(x+339,y+212,tr_("已选定","Picked"),21,hue,123,RIGHT)
		else:
			var hint := tr_("选择","Select") if selectable else tr_("待选","Available")
			_text(x+24,y+212,hint,22,hue if hot and selectable else DIM,480,RIGHT)
	var chosen: Dictionary = s.draft.cards[c.preview]
	if is_module:
		var card_data: Dictionary = Rules.DATA[chosen.module]
		_text(106,898,L.t(card_data.name),26,GOLD,292)
		c.draw_multiline_string(Chart.FONT,Vector2(425,898),L.t(card_data.normal),HORIZONTAL_ALIGNMENT_LEFT,1376,22,4,WHITE)
	else:
		_text(102,900,tr_("赏金可在第 %d 波休整时使用。若目标进入联防，赏金归击破最后一艘的队友。","Clear the group to earn funds at port %d. Unfinished targets carry into joint defense.")%(s.wave+2),25,GOLD,1696)
	_text(104,1022,tr_("按 1 至 6 选择    ·    每人 10 秒，超时自动选择","Press 1–6 to pick    ·    Automatic pick after 10 seconds"),21,DIM,1400)

func _report() -> void:
	var incoming: bool = s.stage=="relay_intro"
	var verdict: String = s.report.get("result","") if not incoming else "relay"
	var hue := MINT
	var caption := tr_("本波肃清","Wave clear")
	var detail := tr_("全队安全","All pilots safe")
	match verdict:
		"relay":
			caption = tr_("联防阶段","Joint defense")
			detail = tr_("接手    %s","Pilot    %s")%_name(s.pilot)
		"perfect":
			caption = tr_("完美作战","Perfect defense")
			detail = tr_("全队防线未受损","Defense intact")
			hue = GOLD
		"breach":
			hue = ROSE
			caption = tr_("防线失守","Breach")
			var loss: int = s.report.loss.get(me,0)
			detail = tr_("防线强度  −%d","Defense  −%d")%loss if loss else tr_("防线未受损","Defense intact")
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("050e1af2"))
	c.draw_set_transform(c.size/2)
	var reveal := Arrival.dial(c,c.clock-c.since,not c.lab.steady,hue)
	_text(-220,-97,tr_("第 %d 波    /    15","Wave %d    /    15")%s.wave,27,hue,440,CENTER)
	_text(-231,21+17*(1-reveal),caption,72,WHITE,462,CENTER)
	if not incoming and c.combat_stacks>=0:
		_text(-215,90,tr_("本舰战斗叠层   +%d","Stacks gained   +%d")%c.combat_stacks,36,MINT,430,CENTER)
		_text(-196,146,detail,27,hue,392,CENTER)
	else:
		_text(-210,105,detail,32,hue,420,CENTER)
		if incoming: _text(-208,157,tr_("联防期间不叠层","No stacks during joint defense"),25,GOLD,416,CENTER)
	c.draw_set_transform(c.offset)
	if verdict=="relay":
		_mid(904,tr_("场上 %d 艘    ·    后备 %d 艘","%d in play    ·    %d in reserve")%[mini(5,s.field.size()),maxi(0,s.field.size()-5)],24,DIM)
	elif verdict=="breach":
		var w: float = 1600.0/s.order.size()
		for i: int in s.order.size():
			var id: int = s.order[i]
			var cost: int = s.report.loss.get(id,0)
			var message := tr_("%s    −%d    剩余 %d","%s    −%d    %d left")%[_name(id),cost,s.pilots[id].life]
			_text(160+w*i,918,message,23,ROSE if cost else MINT,w-16,CENTER)
	elif verdict=="perfect":
		for i: int in s.order.size():
			var id: int = s.order[i]
			var tone: Color = GOLD if c.lab.steady or c.clock-c.since>0.18+i*0.1 else DIM
			crest(c,Vector2(960+(i-(s.order.size()-1)/2.0)*93,855),id,29,tone)
		if s.report.earned.get(me,0): _mid(934,tr_("编队赏金    +%d","Bounty    +%d")%s.report.earned[me],24,GOLD)
	elif s.report.earned.get(me,0):
		_mid(904,tr_("编队赏金    +%d","Bounty    +%d")%s.report.earned[me],26,GOLD)

# One quiet chart per encounter. The same chart stays on the voyage result
# for the final boss. A seat stays identifiable after a departure.
func _ranking() -> void:
	var won: bool = s.report.result=="boss_won"
	var terminal: bool = s.stage=="end"
	var hue := GOLD if won else ROSE
	var title := tr_("首领击破","Boss defeated") if won else tr_("首领逃逸","Boss escaped")
	if terminal: title = tr_("航程完成","Voyage complete") if won else tr_("航程终止","Voyage ended")
	var rows: Array = c.party.room.ranking()
	var elapsed: float = c.clock-c.since-(Room.BREAK_MS*0.001 if won else 0.0)
	var boss := L.t(Rules.Stats.caption(s.core.key))
	var subtitle := tr_("第 %d 波    ·    %s","Wave %d    ·    %s")%[s.wave,boss]
	if terminal: subtitle += tr_("    ·    已击破","    ·    Defeated") if won else tr_("    ·    未击破","    ·    Boss escaped")
	if c.combat_stacks>=0: subtitle += tr_("    ·    本舰战斗叠层   +%d","    ·    Stacks gained   +%d")%c.combat_stacks
	_sky()
	Chart.glow(c,Vector2(960,203),Vector2(843,374),Color(hue,0.14))
	Sortie.insignia(c,Vector2(960,119),hue,not won)
	_mid(276,title,66,hue)
	_mid(337,subtitle,27,WHITE)
	var header := 405.0+39.0*(4-rows.size())
	_text(312,header,tr_("排名","Rank"),21,DIM,90,CENTER)
	_text(448,header,tr_("驾驶员","Pilot"),21,DIM,242)
	var tally := tr_("首领伤害占比","Share of boss HP")
	_text(781,header,tally,22,WHITE,414)
	_text(1160,header,"%d / %d"%[s.core.cap-s.core.hp,s.core.cap],21,DIM,211,RIGHT)
	_text(1384,header,tr_("防线强度","Defense"),21,DIM,180,RIGHT)
	c.draw_line(Vector2(304,header+18),Vector2(1616,header+18),LINE,1.5)
	for j in rows.size():
		var progress := 1.0 if c.lab.steady else smoothstep(0,0.40,maxf(0,elapsed-j*0.06))
		_rank_row(rows[j],header+76+j*90,progress)
	if terminal:
		_button(Rect2(715,903,490,88),tr_("离开房间","Leave room"),"exit",true)
	else:
		var note := tr_("即将轮选插件","Module draft next") if won else tr_("未击破首领，跳过奖励","No boss reward this wave")
		_mid(938,note+"    ·    "+_time(),26,hue)
		var remaining := clampf(c.party.room.remaining()/float(Room.RANK_MS),0,1)
		c.draw_line(Vector2(737,973),Vector2(1183,973),LINE,3)
		c.draw_line(Vector2(737,973),Vector2(737+446*remaining,973),hue,3)

func _rank_row(row: Dictionary, y: float, progress: float) -> void:
	var id: int = row.seat
	var active: bool = s.pilots.has(id)
	var ink: Color = COLORS[id-1]
	var first: bool = row.rank==1 and row.amount>0
	var box := Rect2(304,y-39,1312,78)
	deck.film(box,Color("3d3324") if first else Color("1c2a33"),Color("10191f"),true)
	if first: deck.lamp(box.position,box.position+Vector2(0,box.size.y),GOLD,4)
	deck.flush()
	_text(310,y+10,"%02d"%row.rank,29,GOLD if first else DIM,94,CENTER)
	crest(c,Vector2(447,y),id,25,ink)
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
	if active:
		cost = str(s.pilots[id].life)
		if lost: cost = "−%d    →    %s"%[lost,cost]
	_text(1384,y+8,cost,23,ROSE if lost else (WHITE if active else DIM),180,RIGHT)

func _briefing() -> void:
	var won: bool = s.win
	var hue := GOLD if won else ROSE
	_sky()
	Chart.glow(c,Vector2(960,291),Vector2(911,422),Color(hue,0.16))
	Sortie.insignia(c,Vector2(960,169),hue,not won)
	_mid(337,tr_("航程完成","Voyage complete") if won else tr_("航程终止","Voyage ended"),76,hue)
	var result := tr_("第 15 波首领已击破","Wave 15 boss defeated") if won else tr_("第 %d 波    ·    舰队未能继续航行","Wave %d    ·    The fleet could not continue")%s.wave
	_mid(414,result,29,WHITE)
	_roster(520)
	_button(Rect2(715,881,490,93),tr_("离开房间","Leave room"),"exit",true)

func _leaks(id: int) -> int:
	if c.party.watching>0 and c.live.span and c.live.span.a.tally.size()==Rules.CAPACITY and Time.get_ticks_msec()-c.live.received<=850:
		return c.live.span.a.tally[id-1]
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

func _roster(y: float) -> void:
	embedded = true
	var n: int = s.order.size()
	var width := minf(385,1536.0/n)
	deck.stations(Rect2(960-width*n/2,y,width*n,235),n)
	for i in n:
		var id: int = s.order[i]
		var p: Dictionary = s.pilots[id]
		var h: Color = COLORS[id-1] if p.life>0 else DIM
		var x := 960-width*n/2+width*i
		var badge := Vector2(x+width/2,y+52)
		if not c.flow.comms.sticker(c,id,badge,95): crest(c,badge,id,33,h)
		_text(x+24,y+123,_name(id),26,h,width-48,CENTER)
		if s.stage!="boss" or s.wave!=15:
			_text(x+24,y+166,tr_("防线强度   %d","Defense   %d")%p.life,23,WHITE,width-48,CENTER)
		_text(x+24,y+208,_status(id),21,DIM,width-48,CENTER)

func _wait() -> void:
	_sky()
	var out: bool = s.pilots[me].life==0
	var lost: bool = s.pilots[me].status=="down"
	var title := tr_("防区告急","Lane breached") if lost else tr_("防区肃清","Lane clear")
	if out: title = tr_("观战中","Spectating")
	Sortie.insignia(c,Vector2(960,187),ROSE if lost else MINT,lost)
	_mid(332,title,61,WHITE)
	if s.stage=="boss" and s.wave==15:
		Dial.draw(c,Vector2(847,417),c.party.room.remaining(),c.party.room.reserve())
	elif out and s.stage=="dock": _mid(417,tr_("队友休整中","Crew at port")+"    "+_time(),30,DIM)
	else: _mid(417,tr_("等待其他防区结束战斗","Waiting for the crew")+"    "+_time(),30,DIM)
	_roster(490)
	if s.stage=="battle" and not out:
		var left := 0
		for member: int in s.order:
			if c.party.room.playing(member): left += 1
		if lost: _mid(831,tr_("我的防区    残敌 %d 艘    ·    等待联防","My lane    %d left    ·    Awaiting defense")%c.party.room.count(me),28,GOLD)
		elif me in s.queue: _mid(831,tr_("还有 %d 人在战斗    ·    我排第 %d 位接防","%d still flying    ·    Defense order %d")%[left,s.queue.find(me)+1],28,MINT)
	if out: _button(Rect2(758,883,404,80),tr_("离开房间","Leave room"),"exit")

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
	if boss and (finished or watching or not c.lab.sector or not c.lab.sector.boss):
		var fraction: float = c.party.published_hp()/float(s.core.cap)
		var y := 56.0 if watching or finished else 135.0
		Chart.plate(c,Rect2(668,y-31,584,61),Color(PANEL,0.94),LINE)
		_text(694,y+2,tr_("共享耐久","Shared HP")+"   %d%%"%ceili(fraction*100),21,GOLD,527,CENTER)
		c.draw_line(Vector2(697,y+15),Vector2(1223,y+15),LINE,6)
		if fraction>0: c.draw_line(Vector2(697,y+15),Vector2(697+526*fraction,y+15),GOLD,6)
	if finished:
		var fade := smoothstep(1.14,Room.BREAK_MS*0.001,c.clock-c.since)
		if fade>0: c.draw_rect(Rect2(-c.offset,c.size),Color("071424",fade))
		return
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
		var reaction: bool = c.flow.comms.sticker(c,id,Vector2(73,y+32),74,alpha)
		if not reaction: crest(c,Vector2(71,y+32),id,23,hue,alpha)
		var x := 119 if reaction else 107
		_text(x,y+28,_name(id),19,Color(hue,alpha),147)
		_text(x,y+53,_status(id),17,Color(DIM,alpha),140)
		if not pool: _text(239,y+29,"%d"%s.pilots[id].life,21,Color(WHITE,alpha),72,RIGHT)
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
		for id: int in s.order: total += _leaks(id)
		var panel := Rect2(1495,166,382,131)
		fade = _visibility(panel,watching)
		Chart.plate(c,panel,Color(PANEL,0.91*fade),Color(LINE,fade))
		_text(1516,204,tr_("场上 %d     后备 %d","Active %d     Reserve %d")%[mini(total,5),maxi(0,total-5)],22,Color(DIM,fade),336)
		var leaks := _leaks(me)
		_text(1516,246,tr_("我的防区    残敌 %d 艘","My lane    %d left")%leaks,27,Color(GOLD if leaks else MINT,fade),336)
		if not leaks: _text(1516,278,tr_("本波防线未受损","Defense intact"),19,Color(MINT,fade),336)
		else: _text(1516,278,tr_("若此刻失守，防线强度 −%d","Defense at risk    %d")%mini(s.pilots[me].life,mini(leaks,Rules.LOSS_CAP)),19,Color(ROSE,fade),336)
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
	return fade

func _port() -> void:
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
	elif c.defeating: _bar(true)
	elif s.stage in ["report","end"] and s.report.get("result","") in ["boss_won","boss_lost"]: _ranking()
	elif s.stage=="end": _briefing()
	elif c.tail_epoch>=0: _bar()
	elif s.stage in ["relay_intro","report"]: _report()
	elif s.pilots[me].life==0 and not c.observer:
		_sky()
		_modal(tr_("防线已崩溃","Defense breached"),tr_("队友仍在作战，可以留下观战或离开房间。","Your crew is still flying. You can stay and watch."),tr_("离开房间","Leave room"),"exit",tr_("继续观战","Spectate"),"watch")
	elif s.stage in ["module","bounty"]: _draft()
	elif s.stage=="dock" and s.pilots[me].life>0: _port()
	elif (c.party.room.playing(me) and not c.local_done) or c.party.watching>0: _bar()
	else: _wait()
	if c.party and c.party.paused:
		_modal(tr_("等待队友重新连接","Reconnecting"),tr_("倒计时已暂停    ·    %d 秒","Clock paused    ·    %d s")%ceili(c.party.rejoin_left/1000.0),tr_("离开房间","Leave room"),"exit")
	if c.confirm_leave:
		for node: Node2D in c.previews: node.hide()
		_modal(tr_("离开房间？","Leave room?"),tr_("离开后无法返回本局。倒计时仍在继续。","Leaving is final. The clock is still running."),tr_("离开房间","Leave room"),"exit",tr_("继续航行","Continue"),"cancel")
	if c.toast!="" and c.clock<c.toast_until:
		Chart.plate(c,Rect2(565,956,790,70),PANEL,MINT)
		_mid(1001,c.toast,24,MINT,736)
