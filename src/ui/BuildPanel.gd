extends Control
const Hints := preload("res://src/ui/CombatHints.gd")
const CHANGE := Rect2(461,900,536,69)
var practice := preload("res://src/training/PracticeReadout.gd").new()
const CampaignText := preload("res://src/ui/CampaignText.gd")

# Shared by combat, port and deep-space supplies. Only a solo flight pauses.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Chart := preload("StarChart.gd")
const Dial := preload("DefenseDial.gd")
const L := Chart.L
const Text := preload("EffectText.gd")
const Effects := preload("PactEffects.gd")
const ICONS := preload("res://src/render/FactionBadges.gd").BADGES
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const LINE := Chart.LINE
const VIEW := Vector2(1920,1080)
const R := Vector2.RIGHT
const D := Vector2.DOWN
const PACT := 18
const SHIP := Vector2(242,417)
const BOX := Rect2(98,70,1724,940)
const BUTTONS := [Rect2(1079,900,323,69),Rect2(1422,900,334,69),Rect2(164,900,260,69)]
var flow: Control
var run: Run
var p: P
var art := preload("ModuleArt.gd").new()
var model := preload("res://src/render/Starfighter.gd").new()
var factions: Array[int] = []
var cargo: Array[int] = []
var entries: Array[int] = []
var focus := -1
var choice := 0
var pointer := Vector2.INF
var offset: Vector2:
	get: return (size-VIEW)*0.5
var refresh := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	model.showroom = true
	add_child(model)
	model.set_process(false)
	model.scale = Vector2.ONE*1.92
	resized.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	model.position = offset+(Vector2(1410,334) if flow and flow.lab.training else SHIP)

func open() -> void:
	run = flow.lab.campaign
	if run and run.rush:
		run = null
		return
	p = run.p if run else flow.lab.duel.pacts
	factions.clear()
	cargo.clear()
	entries.clear()
	if run:
		for i in PACT:
			if not run.at(i): continue
			if i>=8:
				if not run.owns_slot(i): continue
				cargo.append(i)
			entries.append(i)
	for t in P.NAMES.size():
		if p.active(t):
			factions.append(t)
			entries.append(PACT+t)
	focus = PACT+factions.front() if factions else (-1 if entries.is_empty() else entries.front())
	choice = 0
	pointer = Vector2.INF
	model.visible = not flow.lab.training or factions.is_empty()
	_layout()
	show()
	if flow.coop.visible: flow.coop.cover_flight(true)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()
	flow.queue_redraw()

func close() -> void:
	if not visible: return
	hide()
	if flow.coop.visible: flow.coop.cover_flight(false)
	run = null
	p = null
	flow.queue_redraw()

func _process(dt: float) -> void:
	if not visible or not flow.coop.visible: return
	# A multiplayer room can still advance counters behind the manifest.
	refresh -= dt
	if refresh<=0:
		refresh = 0.1
		queue_redraw()

func button(i: int) -> Rect2:
	return Rect2(BUTTONS[i].position+offset,BUTTONS[i].size)

func _act(i: int) -> void:
	if i==2:
		choice = 0
		flow.settings.open()
		return
	close()
	if flow.coop.visible:
		if i: flow.coop.execute("confirm")
	elif flow.modes.visible:
		if i: flow.modes.back()
	elif flow.dock.visible:
		if i: flow.dock.execute("exit")
	else:
		flow._choose(i)

func _buttons() -> int:
	return 3 if flow.lab.halted else 2

func _entry(i: int) -> Rect2:
	if i<8: return Rect2(435+290*(i%2),225+103*(i/2),277,92)
	if i<PACT: return Rect2(342+cargo.find(i)*66,636,62,80)
	var k := factions.find(i-PACT)
	if factions.size()<=8: return Rect2(1062,222+61*k,697,61)
	var rows := (factions.size()+1)/2
	return Rect2(1055+368*(k/rows),220+54*(k%rows),343,54)

func handle(event: InputEvent) -> void:
	if flow.lab.training and event.is_pressed() and not event.is_echo():
		var change: bool = event is InputEventKey and event.keycode==KEY_T
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			change = CHANGE.has_point(event.position-offset)
		if change:
			close()
			flow.desk.open()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		pointer = Vector2.INF
		match event.keycode:
			KEY_ESCAPE,KEY_BACKSPACE: _act(0)
			KEY_LEFT,KEY_RIGHT: choice = 1 if choice==0 else 0
			KEY_TAB:
				if _buttons()==3: choice = 2 if choice!=2 else 0
			KEY_UP,KEY_DOWN:
				_step(-1 if event.keycode==KEY_UP else 1)
			KEY_ENTER,KEY_KP_ENTER: _act(choice)
			KEY_SPACE:
				if not flow.coop.visible: _act(choice)
	elif event is InputEventMouse:
		pointer = event.position-offset
		var click: bool = event is InputEventMouseButton and event.pressed
		if click and event.button_index==MOUSE_BUTTON_RIGHT:
			_act(0)
			return
		if click and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_step(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		else:
			for i in _buttons():
				if not BUTTONS[i].has_point(pointer): continue
				choice = i
				if click and event.button_index==MOUSE_BUTTON_LEFT: _act(i)
				break
			for i in entries:
				if _entry(i).has_point(pointer):
					focus = i
					break
	queue_redraw()

func _step(delta: int) -> void:
	if entries: focus = entries[posmod(entries.find(focus)+delta,entries.size())]

func _label(x: float,y: float,s: String,pt := 24,ink := WHITE,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	Chart.label(self,Vector2(x,y),s,pt,ink,w,align)

func _icon(t: int,center: Vector2,side: int,ink: Color) -> void:
	draw_texture_rect(ICONS[t],Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),false,ink)

func _source() -> String:
	if not run:
		return L.t("训练场" if flow.lab.training else "飞行训练")
	var route: String = Run.Voyage.ROUTES[run.mode]
	if run.cooperative and run.mode==Run.Mode.STANDARD: route = "联机航程"
	var stage := L.t("第 %02d 波")%run.wave
	if run.survival: stage = L.t("第 %02d 波")%Run.Survival.wave(run)
	elif run.fitting: stage = L.t("无尽前整备")
	elif run.endless and run.voyage: stage = L.t("无尽 %02d")%run.voyage.endless
	return L.t(route)+"    /    "+stage

func _header() -> void:
	_label(163,141,"星舰配置",43)
	_label(463 if L.english else 393,134,_source(),24,MINT,673)
	if flow.coop.visible:
		var room: Variant = flow.coop.party.room
		var time: int = room.remaining()
		var handle_text: String = room.s.pilots[flow.coop.me].name
		draw_string(Chart.FONT,Vector2(1110,136),handle_text,HORIZONTAL_ALIGNMENT_RIGHT,375,L.fitted(Chart.FONT,handle_text,375,25),DIM)
		if room.s.stage=="boss" and room.reserve():
			Dial.draw(self,Vector2(1529,137),time,room.reserve())
		elif time>0:
			var t := ceili(time/1000.0)
			_label(1580,138,"%02d:%02d"%[t/60,t%60],30,GOLD,176,HORIZONTAL_ALIGNMENT_RIGHT)
	elif flow.lab.halted:
		if run and run.uses_defense():
			Dial.draw(self,Vector2(1310,137),run.clock_left(flow.lab.tick),run.final_reserve,1.0,run.defense)
		_label(1434,138,"已暂停",29,GOLD,321,HORIZONTAL_ALIGNMENT_RIGHT)
	if not flow.lab.training:
		var amount := entries.size()-cargo.size()-factions.size()
		_label(164,209,"装配插件",26)
		_label(847,209,"%d  /  8"%amount,25,MINT,150,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(1064,209,"已激活阵营",26)
	_label(1576,209,str(factions.size()),25,MINT,180,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(1030,185),Vector2(1030,703),LINE,1.5,true)

func _rig() -> void:
	if flow.lab.training:
		if flow.lab.sector: practice.paused(self,flow.lab.sector,offset,flow.lab.hits)
		else: practice.meter(self,flow.lab.duel.meter,flow.lab.hits)
		_stats(164,684,837)
		return
	Chart.glow(self,SHIP,Vector2(171,195),Color(MINT,0.15))
	for i in 24:
		var a := i*TAU/24
		var ray := Vector2.from_angle(a)
		draw_line(SHIP+ray*94,SHIP+ray*(104 if i%6==0 else 98),LINE,1.5,true)
		if i%6==0: draw_arc(SHIP,87,a+0.07,a+PI*0.5-0.07,26,LINE,1.6,true)
	for part in 4:
		var y := 271+103*part
		var ink := DIM if not run or (not run.at(2*part) and not run.at(2*part+1)) else MINT
		var d := Vector2(324,y)
		var a := SHIP+SHIP.direction_to(d)*70
		var b := Vector2(d.x-13,a.y)
		draw_polyline(PackedVector2Array([a,b,d-R*13,d]),Color(ink,0.37),1.5,true)
		draw_circle(d,3.3,ink)
		_label(331,y+8,Run.PART[part],23,ink,99,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 8: _module(i)
	if cargo:
		_label(164,682,"货舱有效",23,DIM,168)
		for i in cargo:
			var box := _entry(i)
			var n := run.at(i)
			var center := box.get_center()
			var counted := run.counts_growth(n)
			var ink := GOLD if run.slots[i].elite else MINT
			if i==focus: Chart.glow(self,center,Vector2(66,48),Color(ink,0.4))
			art.paint(self,offset,n,center-D*13 if counted else center,49 if counted else 58,[])
			if counted:
				_label(box.position.x,box.end.y-5,_ratio(n),19,ink,box.size.x,HORIZONTAL_ALIGNMENT_CENTER)
			if i==focus: draw_line(center+Vector2(-23,40),center+Vector2(23,40),ink,3)
	else:
		_stats(164,684,837)

func _stats(x: float,y: float,w: float) -> void:
	for j in 3:
		var a := x+j*(w+46)/3
		var span := (w+46)/3-46
		_label(a,y,["护甲上限","护盾上限","燃料上限"][j],22,DIM,124)
		_label(a+123,y,Effects.points([p.armor,p.shield,p.fuel][j]),25,[WHITE,MINT,Color("96c5ff")][j],span-123,HORIZONTAL_ALIGNMENT_RIGHT)
		if j<2: draw_line(Vector2(a+span+23,y-24),Vector2(a+span+23,y+6),LINE,1.3,true)

func _status(slot: int,n: int) -> String:
	if not run.owns_slot(slot): return "重复" if run.has(n) else "未激活"
	if not run.effect_enabled(n): return L.fmt("装入%s位生效",[Run.PART[Run.EFFECT_SLOT[n]]])
	var card: Dictionary = Run.DATA[n]
	if (run.fitting or run.endless) and not run.survival and card.kind in ["经济","叠层","调度"]: return "保留阵营羁绊"
	var s := L.t("%s 阶")%L.ROMAN[card.tier]
	if run.slots[slot].elite: s += "   "+L.t("精锐")
	return s

func _ratio(n: int) -> String:
	var used: int = run.uses.get(n,0)
	if run.unlimited(n): return L.t("%d 次")%used
	return "%d / %d"%[used,run.trigger_limit(n)]

func _counter(at: Vector2,n: int,ink: Color) -> void:
	var timing: String = Run.DATA[n].get("when","")
	var port := not timing.is_empty()
	_label(at.x+94,at.y+69,"本港触发" if port else "本波触发",19,DIM,98)
	_label(at.x+193,at.y+69,_ratio(n),22,ink,68,HORIZONTAL_ALIGNMENT_RIGHT)
	if run.unlimited(n): return
	var limit := run.trigger_limit(n)
	var used: int = run.uses.get(n,0)
	var step := 170.0/limit
	for j in limit:
		var bar := Rect2(at+Vector2(94+j*step,79),Vector2(step-4,3))
		draw_rect(bar,ink if j<used else Color("48606d"))

func _module(slot: int) -> void:
	var b := _entry(slot)
	var at := b.position
	var n := run.at(slot) if run else 0
	if not n:
		Chart.plate(self,b,Color("0b131a"),Color("2c3a43"),10)
		var hub := b.get_center()
		for leg: Vector2 in [D,R]: draw_line(hub-leg*10,hub+leg*10,LINE,2,true)
		return
	var online := run.owns_slot(slot) and run.effect_enabled(n)
	var ink := GOLD if run.slots[slot].elite else MINT
	var hot := slot==focus
	Chart.plate(self,b,Color("213541") if hot else Color("17252e"),ink if hot else LINE,10)
	if hot: draw_line(at+R*10,at+R*85,ink,3,true)
	art.paint(self,offset,n,at+Vector2(46,46),76,[])
	_label(at.x+94,at.y+39,Run.DATA[n].name,25,WHITE if online else DIM,176)
	if run.owns_slot(slot) and run.counts_growth(n):
		_counter(at,n,ink)
	else:
		_label(at.x+94,at.y+71,_status(slot,n),19,ink if online else GOLD,174)

func _factions() -> void:
	if not factions:
		var origin := Vector2(1410,440)
		if flow.lab.training:
			Chart.glow(self,Vector2(1410,334),Vector2(155,155),Color(MINT,0.21))
			origin.y += 24
		for i in 6:
			var pt := origin+R*(i-2.5)*86
			_icon(i,pt,65,Color(DIM,0.27))
		_label(1062,529,"尚未激活阵营",25,DIM,697,HORIZONTAL_ALIGNMENT_CENTER)
		if flow.lab.training: _label(1062,584,"可在装配页选择阵营和层数",22,MINT,697,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var compact := factions.size()>8
	for t in factions:
		var ink := Color(Text.ACCENT[t])
		var box := _entry(PACT+t)
		var a := box.position+D*(box.size.y*0.5)
		var hot := focus==PACT+t
		if hot:
			draw_rect(box,Color(ink,0.103))
			draw_line(box.position,box.position+D*box.size.y,ink,3)
		if not hot: draw_line(box.end-R*box.size.x,box.end,Color(LINE,0.59),1.1,true)
		_icon(t,a+R*(28 if compact else 38),41 if compact else 49,ink)
		var start := 55 if compact else 83
		_label(a.x+start,a.y+9,P.NAMES[t],23 if compact else 26,WHITE,153 if compact else 271)
		if p.advanced(t):
			var pin := a+R*(216 if compact else 363)
			for shift: int in [-4,4]:
				var peak := pin+D*(shift-3)
				draw_polyline(PackedVector2Array([peak+Vector2(-9,6),peak,peak+Vector2(9,6)]),GOLD,2.8,true)
			if not compact: _label(pin.x+22,a.y+8,"进阶",22,GOLD,154)
		if t not in [P.SEAT,P.SOLO]:
			var w := 98 if compact else 146
			var value := str(p.layers[t]) if compact and L.english else L.t("%d 层")%p.layers[t]
			_label(box.end.x-15-w,a.y+9,value,24 if compact else 27,ink,w,HORIZONTAL_ALIGNMENT_RIGHT)

func _details() -> void:
	var b := Rect2(162,725,1594,144)
	if focus<0:
		Chart.plate(self,b,Color("131f27"),LINE,12)
		_label(201,808,"初始星舰",30)
		_label(636,805,"主炮伤害",25,DIM,208)
		_label(877,805,Effects.points(p.base),28,MINT)
		_label(1261,805,"热量上限",25,DIM,211)
		_label(1505,805,Effects.points(p.heat),28,GOLD)
		return
	var pact := focus>=PACT
	var t := focus-PACT
	var ink := Color(Text.ACCENT[t]) if pact else (GOLD if run.slots[focus].elite else MINT)
	Chart.plate(self,b,Color("111c24").lerp(ink,0.042),Color(ink,0.36),11)
	var icon := Vector2(245,797)
	Chart.glow(self,icon,Vector2(117,89),Color(ink,0.17))
	var title: String
	var rank: String
	var body: String
	var row := 790
	if pact:
		_icon(t,icon,92,ink)
		title = P.NAMES[t]
		rank = L.t("进阶" if p.advanced(t) else "激活")
		if t not in [P.SEAT,P.SOLO]: rank += "     "+L.t("%d 层")%p.layers[t]
		var tiers := Effects.describe(p,t)
		body = tiers[0]
		if p.advanced(t): body += "\n"+tiers[1]
	else:
		var n := run.at(focus)
		var card: Dictionary = Run.DATA[n]
		art.paint(self,offset,n,icon,109,[])
		title = card.name
		rank = _status(focus,n)
		body = L.effect(n,run.slots[focus].elite)
		if run.owns_slot(focus) and run.counts_growth(n):
			_label(324,763,rank,20,ink,316)
			rank = CampaignText.trigger_status(run,n)
			row += 15
	_label(324,row,title,30,WHITE,312)
	_label(324,row+39,rank,21,ink,319)
	draw_line(Vector2(656,751),Vector2(656,845),LINE,1.7,true)
	var pt := 24
	var lines := Text.effect_lines(body,1027,pt)
	while lines.size()>3 and pt>16:
		pt -= 1
		lines = Text.effect_lines(body,1027,pt)
	var line := Vector2(686,805-(lines.size()-1)*(pt+10)*0.5)
	for s in lines:
		Text.amounts(self,line,s,pt,WHITE,ink)
		line.y += pt+10

func _footer() -> void:
	var tip := ""
	if flow.lab.halted:
		if run and not flow.lab.pilot and flow.lab.sector:
			var field: Variant = flow.lab.sector
			tip = field.boss.regalia.tip if field.boss and field.boss.regalia.left>0 else Hints.describe(field)
		if run and flow.session.warning()!="": tip = flow.session.warning()
		if tip: _label(453,943,tip,L.fitted(Chart.FONT,L.t(tip),596,21),GOLD,597)
	if flow.lab.training:
		Chart.control(self,CHANGE,MINT,false,CHANGE.has_point(pointer))
		_label(CHANGE.position.x,944,"T   结束本次并重新装配",24,WHITE,CHANGE.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	var saved := "保存并返回标题" if run else "返回标题"
	if flow.coop.visible: saved = "离开房间"
	elif flow.dock.visible: saved = "退出航程"
	var back := "继续" if flow.lab.halted else "返回"
	if flow.modes.visible: back = "返回补给  Esc"
	var labels := [back,saved,"设置"]
	for i in _buttons():
		var box: Rect2 = BUTTONS[i]
		var ink := MINT if i!=1 else GOLD
		var lit := i==choice
		Chart.control(self,box,ink,lit,box.has_point(pointer))
		var tint := ink if lit else (WHITE if i!=2 else DIM)
		if i==2: Chart.sliders(self,box.position+Vector2(43,35),tint)
		_label(box.position.x,944,labels[i],26,tint,box.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if not visible: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("030b13ce"))
	draw_set_transform(offset)
	Chart.console(self,BOX,96)
	_header()
	_rig()
	_factions()
	_details()
	_footer()
