extends Control

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Plate := preload("ModulePlate.gd")
const ModuleArt := preload("ModuleArt.gd")
var art := ModuleArt.new()
var index_art := preload("IndexArt.gd").new()
const EffectText := preload("res://src/ui/EffectText.gd")

const FONT := preload("res://assets/fonts/Dock.otf")
const P := preload("res://src/build/Pacts.gd")
const Effects := preload("PactEffects.gd")
const Modules := preload("res://src/build/Modules.gd")
const DATA := Modules.DATA
const BG := Color("08121f")
const CARD := Color("101f30")
const EDGE := Color("284055")
const TEXT := Color("eff7ff")
const DIM := Color("adc2d8")
const MINT := Color("88dddc")
const GOLD := Color("ffd382")
const BLUE := Color("80baff")
const COLORS := [MINT,GOLD,BLUE]
const PER_PAGE := 15
const Run := preload("res://src/campaign/DockRun.gd")
const Dock := preload("Dock.gd")
enum { OPEN, BUY, FIT, FULL, FROZEN, ORDERS }
var preview: SubViewport
var sample: Dock
var last_view := -1
# The guide draws the real controls at their native size, with a separate
# inventory and no input. No exported screenshots can drift out of date.
const LESSONS := [
	["战前情报",OPEN,[
		[Rect2(355,10,810,72),"波次与策略","查看敌舰批数。点策略旗帜查看效果、指定目标或发动策略。"],
		[Rect2(1073,622,111,62),"可用资金","用资金买插件、刷新或升阶。离港时，部分插件能利用余款。"],
		[Rect2(1496,536,374,275),"敌舰编队","右侧按出场顺序列出敌舰，重试时编队相同。"]]],
	["购买插件",BUY,[
		[Rect2(360,687,269,304),"选择商品","移到商品上查看效果，点选后再点购买。金光表示已持有，三枚金菱表示买下就能三连。"],
		[Rect2(1490,115,392,484),"阅读效果","右栏显示效果、冷却和可用次数。"],
		[Rect2(1501,782,365,64),"查看档案","右键打开档案，对照精锐效果或查术语。"]]],
	["管理市场",FROZEN,[
		[Rect2(580,619,188,68),"商店升阶","每港可升 1 阶，解锁更高阶插件。3 阶和 5 阶各多一个货位。"],
		[Rect2(1182,619,118,68),"冻结货架   {freeze}","冻结后把整排商品留到下一港。再按 {freeze} 或刷新即可解冻。"],
		[Rect2(1300,619,164,68),"刷新商品   {roll}","每次 1 点，优先使用免费次数。"]]],
	["舰体装配",FIT,[
		[Rect2(358,446,1105,156),"货舱","拖到装配位即可安装。\n左上角有箱形标记的插件在货舱内生效。\n幸运签、分红、共研在舱内也计件。"],
		[Rect2(1064,149,140,35),"部位与搭档","八个槽位均可安装插件。\n同一部位的不同型号互为搭档。\n金框表示精锐。"],
		[Rect2(1500,778,366,71),"出售与回收","点选插件查看售价。\n拖回货舱即可留作备用。"]]],
	["阵营羁绊",FULL,[
		[Rect2(31,105,300,314),"激活与进阶","集齐不同型号激活羁绊。点徽章查看本局货池，金星标出已持有的型号。"],
		[Rect2(35,424,294,344),"未激活阵营","提前存下的层数会在阵营激活时生效。"],
		[Rect2(354,160,407,276),"构筑与成长","换下插件仍保留层数。按 Esc 查看星舰配置。"]]],
	["调度与出击",ORDERS,[
		[Rect2(354,478,121,135),"货舱调度","转职凭证和复铸令可存放在货舱，跨港保留。"],
		[Rect2(1688,784,180,62),"指定目标","在货舱中选中凭证或复铸令，点「使用」，再选目标插件。"],
		[Rect2(1480,866,413,116),"出击","每波限时 2 分钟，首领战 3 分钟。守住防线，打完 15 波可进入无尽。"]]]
]

var flow: Control
var guide := false
var page := 0
const TOPICS := preload("FlightGlossary.gd").TOPICS
var glossary := false
var topic := 0
var modules := false
var faction := 0
var filter := -1
var choosing := false
var selected := 1
var show_terms := false
var layers := 0
var items: Array[int] = []
var zones := []
var pointer := Vector2.ZERO
var offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func open(lesson: bool) -> void:
	flow._start(-1,false)
	flow.hero.hide()
	glossary = false
	topic = 0
	guide = lesson
	if guide: show_example(OPEN)
	page = 0
	modules = false
	faction = 0
	layers = 0
	fill(-1)
	pointer = Vector2.ZERO
	show()
	queue_redraw()

func fill(t: int) -> void:
	show_terms = false
	choosing = false
	filter = t
	items.clear()
	for tier in range(1,7):
		for i: int in DATA:
			if i==Run.TRANSFER or DATA[i].tier!=tier: continue
			if t<0 or t in DATA[i].tags: items.append(i)
	if t<0: items.append(Run.TRANSFER)
	page = 0
	selected = items[0]

func module_pages() -> int:
	var chart := int(filter<0)
	return ceili((items.size()-chart)/float(PER_PAGE))+chart

func flip(step: int) -> void:
	if choosing: return
	show_terms = false
	if guide:
		if page+step>=LESSONS.size():
			flow.title()
			return
		page = maxi(0,page+step)
		show_example(LESSONS[page][1])
	elif glossary: topic = posmod(topic+step,TOPICS.size())
	elif modules:
		if items.size()<=PER_PAGE: return
		page = posmod(page+step,module_pages())
		selected = items[mini(page*PER_PAGE,items.size()-1)]
	else: faction = posmod(faction+step,18)
	if flow: flow.lab.audio.notify("ui_page",1.04 if step>0 else 0.92)
	queue_redraw()

func action(key: String) -> void:
	if key!="terms": show_terms = false
	if key!="choose": choosing = false
	if key in ["pacts","modules"]: glossary = false
	match key:
		"glossary":
			glossary = true
			modules = false
		"choose": choosing = not choosing
		"terms": show_terms = not show_terms
		"exit": flow.title()
		"prev": flip(-1)
		"next": flip(1)
		"pacts": modules = false
		"modules":
			modules = true
			fill(-1)
		"related":
			modules = true
			fill(faction)
		"less": layers = maxi(0,layers-25)
		"more": layers = mini(999,layers+25)
		"zero": layers = 0
		_:
			var i := key.get_slice(" ",1).to_int()
			if key.begins_with("topic "): topic = i
			elif key.begins_with("slide "):
				page = i
				show_example(LESSONS[page][1])
			elif key.begins_with("filter "): fill(i)
			elif key.begins_with("pick "): selected = i
			else:
				faction = i
				modules = false
	if flow and key not in ["prev","next"]:
		var adjust := key in ["less","more","zero"] or key.begins_with("pick ")
		flow.lab.audio.notify("ui_detent" if adjust else "ui_page",0.90 if key in ["exit","less"] else 1.0)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if choosing: action("choose")
				else: flow.title()
			KEY_F:
				if modules: action("choose")
			KEY_LEFT,KEY_PAGEUP: flip(-1)
			KEY_RIGHT,KEY_PAGEDOWN: flip(1)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if guide: flip(1)
			KEY_TAB:
				if not guide: action("pacts" if glossary else ("glossary" if modules else "modules"))
	if event is InputEventMouse:
		pointer = event.position-offset
		queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if choosing and event.button_index==MOUSE_BUTTON_RIGHT:
			action("choose")
		if event.button_index==MOUSE_BUTTON_LEFT:
			for z: Array in zones:
				if z[0].has_point(pointer):
					action(z[1])
					return
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			flip(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)

func label(x: float,y: float,s: String,sz := 24,c := TEXT,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,FONT,Vector2(x,y),s,align,w,sz,c)

func para(x: float,y: float,w: float,s: String,sz := 24,c := TEXT) -> void:
	draw_multiline_string(FONT,Vector2(x,y),L.t(s),HORIZONTAL_ALIGNMENT_LEFT,w,sz,-1,c,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)

func button(x: float,y: float,w: float,s: String,key: String,on := false) -> void:
	var rect := Rect2(x,y,w,60)
	zones.append([rect,key])
	if key in ["pacts","glossary"] or (key=="modules" and x<700):
		Chart.tab(self,rect,MINT,on,rect.has_point(pointer))
	else:
		Chart.control(self,rect,MINT,on,rect.has_point(pointer))
	label(x,y+39,s,23,MINT if on else TEXT,w,HORIZONTAL_ALIGNMENT_CENTER)

func badge(t: int,x: float,y: float,d: float) -> void:
	if t<0:
		var center := Vector2(x+d*0.5,y+d*0.5)
		for k in 6:
			var dir := Vector2.UP.rotated(k*PI/3)
			draw_line(center+dir*d*0.43,center+dir.rotated(PI/3)*d*0.43,GOLD,3,true)
		label(x,y+d*0.66,"+",roundi(d*0.55),GOLD,d,HORIZONTAL_ALIGNMENT_CENTER)
		return
	draw_texture_rect(preload("res://src/render/FactionBadges.gd").BADGES[t],Rect2(x,y,d,d),false,Color(EffectText.ACCENT[t]))

func _draw() -> void:
	if not visible: return
	offset = (size-Vector2(1920,1080))/2
	Chart.sky(self,size)
	draw_set_transform(offset)
	zones.clear()
	button(1640,47,213,"返回标题   Esc","exit")
	draw_line(Vector2(66,137),Vector2(1853,137),EDGE,2)
	if guide:
		lesson_page()
		return
	draw_line(Vector2(66,137),Vector2(214,137),MINT,2.3)
	label(66,94,"图鉴",46)
	button(253,47,208,"阵营    18","pacts",not modules and not glossary)
	var limited := modules and filter>=0
	var total := DATA.size()
	var count := "%d / %d"%[items.size(),total] if limited else str(total)
	button(478,47,208,L.t("插件    ")+count,"modules",modules)
	index_art.c = self
	button(703,47,200,"Glossary" if L.english else "术语","glossary",glossary)
	if glossary:
		glossary_page()
		return
	if modules:
		var title := L.t("按阵营筛选") if filter<0 else L.t(P.NAMES[filter])
		if choosing: title = L.t("收起筛选")
		button(930,47,240,title+"   F","choose",choosing or limited)
		if limited: button(1184,47,166,"显示全部  ×","modules")
		label(1370,87,"Tab   Glossary" if L.english else "Tab   查看术语",21,DIM,246)
	else:
		label(945,87,"←  →   切换阵营     ·     Tab   查看插件",21,DIM)
	var col := ModuleArt.fleet(DATA[selected].tags,ModuleArt.NEUTRAL) if modules else Color(EffectText.ACCENT[faction])
	index_art.page(Rect2(1074,175,779,837),col)
	if modules: module_page()
	else: pact_page()

func glossary_page() -> void:
	var lang := int(L.english)
	label(946,87,"←  →   Browse     ·     Tab   Factions" if L.english else "←  →   切换术语     ·     Tab   返回阵营",21,DIM)
	for i in TOPICS.size():
		var rect := Rect2(66,175+i*84,515,76)
		zones.append([rect,"topic "+str(i)])
		index_art.entry(rect,MINT,i==topic,rect.has_point(pointer))
		label(107,rect.position.y+49,"%02d"%(i+1),21,GOLD if topic==i else DIM)
		label(178,rect.position.y+50,TOPICS[i][lang][0],27,MINT if topic==i else TEXT,364)
	var entry: Array = TOPICS[topic][lang]
	index_art.page(Rect2(627,175,1226,837),MINT)
	label(698,278,entry[0],47,TEXT,827)
	label(1634,282,"%02d / %02d"%[topic+1,TOPICS.size()],24,GOLD,160,HORIZONTAL_ALIGNMENT_CENTER)
	for j in 2:
		var y := 398+j*292
		var ink := MINT if j==0 else GOLD
		draw_line(Vector2(699,y-24),Vector2(699,y+1),ink,4)
		label(719,y,(["Mechanics","In practice"] if L.english else ["机制","实战"])[j],25,ink)
		var lines := EffectText.effect_lines(entry[1+j],1060,28)
		for k in lines.size():
			EffectText.amounts(self,Vector2(699,y+59+k*42),lines[k],28,TEXT,ink)

func number(at: Vector2,n: int,c: Color) -> void:
	draw_circle(at,21,c,true,-1,true)
	label(at.x-21,at.y+8,str(n+1),22,BG,42,HORIZONTAL_ALIGNMENT_CENTER)

func show_example(state: int) -> void:
	if state==last_view: return
	last_view = state
	if not preview:
		preview = SubViewport.new()
		preview.size = Vector2i(1920,1080)
		preview.disable_3d = true
		preview.gui_disable_input = true
		add_child(preview)
		sample = Dock.new()
		preview.add_child(sample)
		sample.size = Vector2(1920,1080)
		sample.flow = flow
	var r := Run.new()
	r.fleet_rng.seed = 118
	r.set_bans([2,3,5,9,10,12,14] if state in [FULL,ORDERS] else [1,2,5,9,10,12,14])
	r.choose_strategy(Run.Strategy.TRAIN)
	r.wave = [1,3,3,9,1,12][state]
	r.tier = [1,1,2,4,1,6][state]
	r.cost = maxi(0,Run.COST[r.tier]-(r.wave-1 if state==BUY else 0))
	r.voyage = Run.Voyage.new(r.wave,r.fleet_rng)
	r.p.funds = [4,4,2,7,4,8][state]
	r.income["拨款"] = r.base_pay()
	r.spent = r.base_pay()-r.p.funds
	r.frozen = state==FROZEN
	if state==FIT: r.offers.assign([0,0,104,122])
	elif state==FULL: r.offers.assign([46,40,37,50,44])
	elif state==ORDERS: r.offers.assign([11,40,37,50,44,114])
	else: r.offers.assign([5,1,8,105])
	if state==BUY:
		r.slots[2] = r.card(5)
		r.slots[8] = r.card(5)
	elif state==FIT:
		r.slots[2] = r.card(5,true)
		r.slots[3] = r.card(105)
		r.slots[8] = r.card(1)
	elif state in [FULL,ORDERS]:
		var ids := [1,85,5,105,32,86,19,92,28 if state==ORDERS else 26,22]
		for j in ids.size(): r.slots[j] = r.card(ids[j],j==0)
		r.p.layers[0] = 68
		r.p.layers[10] = 31
	sample.open(r,true)
	if state==BUY:
		sample.offer = 0
		sample.armed_id = r.offers[0]
	if state==FIT: sample.selected = 2
	if state==ORDERS: sample.selected = 8
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(park_example):
		RenderingServer.frame_post_draw.connect(park_example,CONNECT_ONE_SHOT)

func park_example() -> void:
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED

func lesson_page() -> void:
	var data: Array = LESSONS[page]
	label(66,89,"休整港教程",25,MINT)
	label(483,98,data[0],43)
	label(1292,90,"操作示意",21,DIM)
	var base := Vector2(65,186)
	var scale_factor := 0.68
	var frame := Rect2(base,Vector2(1920,1080)*scale_factor)
	if preview:
		draw_texture_rect(preview.get_texture(),frame,false)
	draw_rect(frame,EDGE,false,2)
	for i: int in data[2].size():
		var note: Array = data[2][i]
		var rect: Rect2 = note[0]
		rect = Rect2(base+rect.position*scale_factor,rect.size*scale_factor)
		var c: Color = COLORS[i]
		draw_rect(rect,Color(c,0.06))
		draw_rect(rect,c,false,3)
		var direction := Vector2.DOWN if rect.get_center().y<550 else Vector2.UP
		if rect.size.x<320: direction = Vector2.RIGHT if rect.get_center().x<760 else Vector2.LEFT
		if page==2 and i>0: direction = Vector2.DOWN
		if page==4 and i==1: direction = Vector2.DOWN
		var tip := rect.get_center()+direction*(rect.size*0.5+Vector2.ONE*5)
		var dot := tip+direction*68
		draw_line(dot,tip,c,3,true)
		draw_colored_polygon(PackedVector2Array([tip,tip+direction*16+direction.orthogonal()*8,tip+direction*16-direction.orthogonal()*8]),c)
		number(dot,i,c)
		var y := 222+i*244
		number(Vector2(1435,y-8),i,c)
		label(1476,y,note[1],28,c)
		para(1415,y+60,432,note[2],23)
	for i in LESSONS.size():
		var box := Rect2(66+57*i,970,48,50)
		zones.append([box,"slide "+str(i)])
		draw_rect(Rect2(box.position+Vector2(0,20),Vector2(45,6)),MINT if i==page else EDGE)
	label(460,1005,"%02d  /  %02d"%[page+1,LESSONS.size()],23,DIM)
	label(682,1005,L.t("← →    翻页        Enter    ")+L.t("完成教程" if page==LESSONS.size()-1 else "下一页"),22,DIM)
	if page>0: button(1390,963,206,"上一页","prev")
	button(1615,963,238,"完成教程" if page==LESSONS.size()-1 else "下一页   →","next",true)

static func pact_font(body: String) -> int:
	for sz in range(24,20,-1):
		var lines: PackedStringArray = EffectText.effect_lines(body,681,sz)
		if ceili(FONT.get_height(sz))*lines.size()<=164: return sz
	return 20

func faction_grid(picking: bool) -> void:
	for t in 18:
		var x := 66+(t%3)*329
		var y := 175+floori(t/3.0)*142
		var rect := Rect2(x,y,311,126)
		var accent := Color(EffectText.ACCENT[t])
		zones.append([rect,("filter " if picking else "tag ")+str(t)])
		index_art.entry(rect,accent,(filter if picking else faction)==t,rect.has_point(pointer))
		if t<6: Chart.glow(self,Vector2(x+57,y+63),Vector2(77,63),Color(accent,0.12))
		badge(t,x+18,y+24,78)
		label(x+117,y+57,P.NAMES[t],25)
		var tag := L.t("大阵营" if t<6 else "小阵营")
		var threshold := L.t("%d 件")%P.FIRST[t]
		if P.SECOND[t]: threshold = L.t("%d / %d 件")%[P.FIRST[t],P.SECOND[t]]
		if picking:
			var count := 0
			for d: Dictionary in DATA.values():
				if t in d.tags: count += 1
			threshold = L.t("%d 件")%count
		label(x+117,y+92,tag+"   ·   "+threshold,19,accent.lerp(DIM,0.53),184)

func pact_page() -> void:
	var p := P.new()
	p.pieces[faction] = P.FIRST[faction]
	p.layers[faction] = layers
	p.compile_stats()
	var effects := Effects.describe(p,faction)
	faction_grid(false)
	badge(faction,1654,214,120)
	label(1120,250,P.NAMES[faction],40)
	var category := L.t("大阵营" if faction<6 else "小阵营")
	if faction<6: category += "   ·   "+L.t(preload("BanPanel.gd").METHODS[faction])
	else: category += L.t("   ·   %d 款关联插件")%DATA.values().filter(func(d: Dictionary) -> bool: return faction in d.tags).size()
	label(1121,298,category,22,DIM)
	if faction not in [P.SOLO,P.SEAT]:
		button(1119,333,95,"-","less")
		button(1226,333,233,L.t("预览   %d 层")%layers,"zero")
		button(1471,333,95,"+","more")
		label(1590,381,"每次 25 层",20,DIM)
	for j in 2:
		if effects[j].is_empty(): continue
		var y := 467+j*228
		var c := GOLD if j else MINT
		draw_line(Vector2(1122,y-21),Vector2(1122,y+1),c,3.5)
		label(1137,y,(L.t("%d 件进阶")%P.SECOND[faction]) if j else (L.t("%d 件激活")%P.FIRST[faction]),23,c)
		var sz := pact_font(effects[j])
		var lines: PackedStringArray = EffectText.effect_lines(effects[j],681,sz)
		for i in lines.size():
			EffectText.amounts(self,Vector2(1121,y+52+i*ceili(FONT.get_height(sz))),lines[i],sz,Color("d0dfea"),GOLD if j else Color("76f3df"))
	button(1120,910,687,"查看所属插件   →","related",true)

# The transfer certificate is alone on the last page. Show the pool
# before run-specific bans, using the same source as the shop.
var transfer_pacts := Run.new().transfer_pool()

func transfer_chart() -> void:
	label(425,229,"可追加阵营",26,GOLD)
	label(425,273,"从未受限的阵营中随机抽取 1 个。单击徽记查看阵营。",21,DIM)
	var center := Vector2(548,593)
	var radii := Vector2(399,241)
	var orbit := PackedVector2Array()
	for i in 121:
		orbit.append(center+Vector2.from_angle(i*TAU/120)*radii)
	draw_polyline(orbit,Color("3e576f"),1.5,true)
	Plate.dial(self,center,104,GOLD,PI/4)
	art.paint(self,offset,Run.TRANSFER,center,158,[])
	for i in transfer_pacts.size():
		var t: int = transfer_pacts[i]
		var angle := PI*((i+0.5)/6.0-1.0) if i<6 else PI*(i-5.5)/(transfer_pacts.size()-6)
		var p := center+Vector2.from_angle(angle)*radii
		var hit := Rect2(p-Vector2(58,32),Vector2(116,93))
		zones.append([hit,"tag %d"%t])
		var lit := hit.has_point(pointer)
		var accent := Color(EffectText.ACCENT[t])
		draw_circle(p,37,BG)
		# Break the orbit behind each caption, particularly at the sides.
		var caption_width := EffectText.text_width(L.t(P.NAMES[t]),21)+14
		draw_rect(Rect2(p.x-caption_width*0.5,p.y+33,caption_width,30),BG)
		if lit:
			Chart.glow(self,p,Vector2(81,75),Color(accent,0.34))
			draw_arc(p,37,0,TAU,48,accent,1.7,true)
		badge(t,p.x-29,p.y-29,58)
		label(hit.position.x,p.y+57,P.NAMES[t],21,accent if lit else TEXT,116,HORIZONTAL_ALIGNMENT_CENTER)

func module_page() -> void:
	var chart := filter<0 and page==module_pages()-1
	if choosing: faction_grid(true)
	elif chart: transfer_chart()
	for i in (0 if choosing else PER_PAGE):
		var index := items.size()-1+i if chart else page*PER_PAGE+i
		if index>=items.size() or (not chart and items[index]==Run.TRANSFER): break
		var n := items[index]
		var d: Dictionary = DATA[n]
		var x := 66+(i%3)*329
		var y := 175+floori(i/3.0)*147
		var rect := Rect2(x,y,311,133)
		zones.append([rect,"pick "+str(n)])
		var accent := ModuleArt.fleet(d.tags,ModuleArt.NEUTRAL)
		index_art.entry(rect,accent,selected==n,rect.has_point(pointer),d.tier)
		art.paint(self,offset,n,Vector2(x+61,y+65),104,d.tags)
		ModuleArt.Marks.rank(self,d.tier,Vector2(x+277,y+23),23)
		var single_use: bool = d.get("instant",false) or d.get("stored",false)
		if d.cargo and not single_use:
			draw_circle(Vector2(x+22,y+23),16,Chart.INK)
			ModuleArt.cargo_mark(self,Vector2(x+22,y+23))
		label(x+120,y+(59 if single_use else 73),d.name,25,TEXT,167)
		if single_use: label(x+120,y+94,"即时",20,GOLD,158)
	if not choosing:
		label(68,989,"全部插件" if filter<0 else L.t(P.NAMES[filter])+L.t("    ·    %d 件")%items.size(),24,MINT)
		if items.size()>PER_PAGE:
			button(480,950,158,"上一页","prev")
			label(677,989,"%02d / %02d"%[page+1,module_pages()],23)
			button(873,950,162,"下一页","next")
		else:
			label(873,989,"01 / 01",22,DIM,162,HORIZONTAL_ALIGNMENT_RIGHT)
	var d: Dictionary = DATA[selected]
	art.paint(self,offset,selected,Vector2(1714,274),149,d.tags)
	label(1120,250,d.name,40)
	var instant: bool = d.get("instant",false) or d.get("stored",false)
	var use := EffectText.usage(d)
	var category := L.t("%s 阶")%L.ROMAN[d.tier]
	label(1120,298,category if use.is_empty() else category+"    ·    "+use,22,Color("ccdae7"))
	if d.tags.is_empty(): label(1120,383,"上架时随机获得一个阵营",21,GOLD)
	for i: int in d.tags.size():
		var t: int = d.tags[i]
		var x := 1114+i*176
		var hit := Rect2(x,346,166,56)
		zones.append([hit,"tag "+str(t)])
		Chart.tab(self,hit,Color(EffectText.ACCENT[t]),false,hit.has_point(pointer))
		badge(t,x+8,355,37)
		label(x+51,383,P.NAMES[t],19,TEXT,108)
	var limit := EffectText.limits(d)
	for i in (1 if instant else 2):
		var y := 458+i*163
		var ink := GOLD if i else MINT
		draw_line(Vector2(1122,y-21),Vector2(1122,y+1),ink,3.5)
		label(1137,y,"一次性" if instant else ("精锐" if i else "普通"),24,ink)
		if not instant and (i==0 or d.has("elite_cd") or d.has("elite_cap")):
			label(1320,y,limit if not i else EffectText.limits(d,-1,true),21,DIM,482,HORIZONTAL_ALIGNMENT_RIGHT)
		var lines := EffectText.effect_lines(L.effect(selected,i==1),680,23)
		for j in lines.size():
			EffectText.amounts(self,Vector2(1120,y+44+j*34),lines[j],23,TEXT,ink)
	var divider := 605 if instant else 779
	var names := EffectText.terms(d)
	label(1120,divider,"术语释义" if show_terms else "备注",22,MINT)
	draw_line(Vector2(1237,divider-8),Vector2(1804 if names.is_empty() else 1615,divider-8),Chart.LINE,1.6)
	if not names.is_empty():
		var hit := Rect2(1648,divider-34,150,45)
		zones.append([hit,"terms"])
		Chart.control(self,hit,MINT,show_terms,hit.has_point(pointer))
		label(1648,divider-4,"备注" if show_terms else "术语释义",20,MINT,150,HORIZONTAL_ALIGNMENT_CENTER)
	if show_terms:
		for i in names.size():
			label(1120,divider+36+i*29,names[i],19,MINT,122 if L.english else 102)
			label(1255 if L.english else 1224,divider+36+i*29,EffectText.TERMS[names[i]],19,TEXT,548 if L.english else 577)
	else:
		var note := EffectText.rule_text(selected)
		var notes := EffectText.effect_lines(note,680,22)
		var sz := 22 if instant or notes.size()<=3 else 19
		if sz<22: notes = EffectText.effect_lines(note,680,sz)
		for i in notes.size(): label(1120,divider+39+i*(sz+7),notes[i],sz,Color("d3e1ec"))
	# Keep the quiet logbook fragment below every functional restriction.
	var story := EffectText.effect_lines(L.module_text(selected,"story"),675,19)
	index_art.rule(1120,914,659,Color(GOLD,0.52))
	index_art.tick(Vector2(1124,914),3,5,GOLD)
	index_art.flush()
	for i in story.size(): label(1120,947+i*29,story[i],19,Color("a0b5c7"))
