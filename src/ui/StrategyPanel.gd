extends RefCounted

# Painted inside BanPanel so the roster, restriction sheet and selection
# share a single coordinate space in solo, autovoyage and the team lobby.
const L := preload("FlightText.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const S := Run.Strategy
const Crest := preload("StrategyMarks.gd")
const Chart := preload("StarChart.gd")
const E := preload("EffectText.gd")
const Room := preload("res://src/coop/Room.gd")
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const RED := Color("ff9383")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const POOL := Rect2(1266,34,351,58)
const BACK := Rect2(1640,34,214,58)
const OK := Rect2(1292,944,562,82)
const PASS := Rect2(932,955,310,64)
const GRID_COLS := 4
var focus := 1
var hovered := 0
var wins := PackedInt32Array()

func reset(counts := PackedInt32Array()) -> void:
	wins = counts.duplicate()
	wins.resize(S.CARDS.size())
	focus = 1
	hovered = 0

static func cell(id: int) -> Rect2:
	var index := id-1
	return Rect2(66+298*(index%GRID_COLS),242+114*(index/GRID_COLS),282,101)

static func note(id: int) -> String:
	match id:
		S.TRAIN: return "选有战斗叠层次数的插件。"
		S.TRADE: return "卖出上波出战的那一件才生效。"
		S.RELAUNCH: return "离港时，所选插件须能正常叠层。"
		S.RETEST: return "可以选择货舱里的插件。"
		S.SUPPLY: return "免费刷新不会带到下港。"
		S.VETERANS: return "选上波一起出战且位置不变的一对搭档。"
		S.CROSS: return "同一部位的两件插件互为搭档。"
		S.MATCH: return "从左到右，按各自的徽章顺序结算。"
		S.FIREPOWER: return "经济阵营不计入战斗阵营。"
		S.FOCUS: return "第 3、6、9、12、15 港可用。"
		S.REQUISITION: return "选要替换的货位。上架后仍需购买。"
		S.RELIEF: return "替补来自货舱，换班不能让战斗阵营掉档。返港后归位。"
		S.REMOTE: return "先选依靠搭档叠层的插件，再选一件远处的搭档。"
		S.LISTENER: return "只给受助插件的其他战斗阵营叠层。"
		S.GRADUATE: return "每港最多记一次。改选会清空进度。"
		S.COPY: return "从卡池取一件同款，能参与三连。"
		S.TURRET: return "每次漂移各有一次补射机会。"
		S.BARRIER: return "外盾先于护盾抵挡伤害。"
	return "战斗效果取代初始效果。少于 6 件时暂停生效。"

static func paragraph(c: Control,pos: Vector2,w: float,body: String,pt: int,ink: Color,accent: Color,rows: int) -> void:
	var lines := E.effect_lines(body,w,pt)
	while lines.size()>rows and pt>16:
		pt -= 1
		lines = E.effect_lines(body,w,pt)
	for j in lines.size():
		E.amounts(c,pos+Vector2(0,j*(pt+10)),lines[j],pt,ink,accent)

func _point(point: Vector2) -> int:
	for id in range(1,S.CARDS.size()):
		if cell(id).has_point(point): return id
	return 0

func _commit(c: Variant) -> void:
	if c.team:
		var coop: Variant = c.flow.coop
		var room: Room = coop.party.room
		if room.strategy_turn()!=coop.me or room.strategy_owner(focus): return
		coop.party.action("strategy",[focus])
	elif c.run.choose_strategy(focus):
		c.run.tactics.frame = S.frame(wins[focus])
		c.close(true)

func _pass(c: Variant) -> void:
	if c.team and c.flow.coop.party.room.can_pass(c.flow.coop.me):
		c.flow.coop.party.action("pass")

func handle(c: Variant,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var pick := hovered
		hovered = 0
		match event.keycode:
			KEY_LEFT: focus = wrapi(focus-1,1,S.CARDS.size())
			KEY_RIGHT: focus = wrapi(focus+1,1,S.CARDS.size())
			KEY_UP: focus = wrapi(focus-GRID_COLS,1,S.CARDS.size())
			KEY_DOWN: focus = wrapi(focus+GRID_COLS,1,S.CARDS.size())
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if pick and pick!=focus: focus = pick
				else: _commit(c)
			KEY_P: _pass(c)
			KEY_TAB: c.view_pool()
			KEY_ESCAPE:
				if c.team: c.flow.coop.execute("confirm")
				else: c.view_pool()
	elif event is InputEventMouse:
		c.pointer = event.position-c.offset
		hovered = _point(c.pointer)
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if hovered:
				focus = hovered
				c.flow.lab.audio.notify("ui_detent")
			elif POOL.has_point(c.pointer): c.view_pool()
			elif BACK.has_point(c.pointer):
				if c.team: c.flow.coop.execute("confirm")
				else: c.close(false)
			elif PASS.has_point(c.pointer): _pass(c)
			elif OK.has_point(c.pointer): _commit(c)
	c.queue_redraw()

func _strip(c: Variant,room: Room,me: int) -> void:
	if room:
		var seats: Array = room.s.draft.turns.duplicate()
		for id: int in room.s.order:
			if id not in seats: seats.append(id)
		var dx := 1798.0/seats.size()
		for k in seats.size():
			var id: int = seats[k]
			var p: Dictionary = room.s.pilots[id]
			var turn := id==room.strategy_turn()
			var tone := MINT if turn else (Crest.color(p.strategy) if p.strategy else DIM)
			var x := 66+dx*k
			c.draw_rect(Rect2(x,142,dx-10,74),Color(tone,0.13 if turn else 0.055))
			c.draw_rect(Rect2(x,142,4,74),tone)
			if p.strategy: Crest.paint(c,p.strategy,Vector2(x+44,179),53,Color.WHITE,p.frame)
			else: c.label(x+7,191,"%02d"%(k+1),30,tone,70,CENTER)
			c.label(x+88,173,p.name+(L.t("  ·  我") if id==me else ""),22,WHITE,dx-119)
			var status := "正在选择" if turn else ("已让选" if id in room.s.draft.passed else "等待选择")
			c.label(x+88,202,S.CARDS[p.strategy].name if p.strategy else status,18,tone,dx-119)
		return
	c.label(66,189,"常规大阵营",25,WHITE,179)
	var x := 265
	for t in 6:
		if t in c.run.bans: continue
		c.badge(t,x,151,53,Color(E.ACCENT[t]))
		c.label(x+65,188,Run.P.NAMES[t],23,WHITE,167)
		x += 249
	c.label(1035,188,"受限小阵营",23,DIM,185)
	x = 1222
	for t: int in c.run.bans:
		if t<6: continue
		c.badge(t,x,157,43,Color(E.ACCENT[t]))
		c.label(x+49,186,Run.P.NAMES[t],19,DIM,104)
		x += 160
	c.draw_line(Vector2(66,216),Vector2(1854,216),Chart.LINE)

func _tile(c: Variant,id: int,room: Room) -> void:
	var selected := id==focus
	var owned := room.strategy_owner(id) if room else 0
	var blocked: bool = S.faction(id) in c.run.bans
	var card: Dictionary = S.CARDS[id]
	var hue := Crest.color(id)
	var b := cell(id)
	var x := b.position.x
	var y := b.position.y
	var faded := owned or blocked
	Chart.control(c,b,hue if not faded else DIM,selected,id==hovered)
	var grade := S.frame(wins[id])
	var shown: int = room.s.pilots[owned].frame if owned else grade
	Crest.paint(c,id,b.position+Vector2(51,49),73,Color(1,1,1,0.67 if faded else 1.0),shown)
	c.label(x+99,y+41,card.name,24,DIM if owned else WHITE,167)
	var sub := L.t("主动" if card.active else "被动")
	if blocked: sub = L.t("阵营受限")
	if c.run.uses_defense(): sub += "  ·  "+L.t("防线 %d")%card.defense
	elif S.faction(id)>=0 and not blocked: sub += "  ·  "+L.t("六件")
	if owned: sub = L.t("已选")+ "  "+room.s.pilots[owned].name
	c.label(x+99,y+76,sub,18,RED if blocked and not owned else (DIM if owned else hue),168)

func _detail(c: Variant,id: int,room: Room) -> void:
	var card: Dictionary = S.CARDS[id]
	var hue := Crest.color(id)
	var tag := S.faction(id)
	var blocked: bool = tag in c.run.bans
	var rect := Rect2(1292,242,562,671)
	c.marks.film(rect,Color("142b40f8"),Color("081421ee"))
	c.marks.film(rect,Color(hue,0.075),Color(hue,0.004),true)
	c.marks.flush()
	c.draw_line(rect.position,rect.position+Vector2(562,0),hue,2.0)
	Chart.glow(c,Vector2(1391,347),Vector2(137,135),Color(hue,0.18))
	var owner := room.strategy_owner(id) if room else 0
	var grade: int = room.s.pilots[owner].frame if owner else S.frame(wins[id])
	Crest.paint(c,id,Vector2(1391,345),139,Color.WHITE,grade)
	c.label(1493,309,card.name,35,WHITE,337)
	var mode := L.t("主动策略" if card.active else "被动策略")
	if c.run.uses_defense(): mode += "    ·    "+L.t("防线强度上限 %d")%card.defense
	c.label(1494,350,mode,20,hue,331)
	var history := L.t("通关 %d 次")%wins[id]
	if owner and owner!=c.flow.coop.me: history = L.t("已选")+"    "+room.s.pilots[owner].name
	c.label(1494,396,history,20,DIM,331)
	c.draw_line(Vector2(1324,443),Vector2(1822,443),Color(hue,0.33))
	c.label(1328,492,"初始效果" if tag>=0 else ("休整港发动" if card.active else "自动生效"),21,hue)
	paragraph(c,Vector2(1328,537),490,card.effect,26,WHITE,hue,3)
	if tag>=0:
		c.badge(tag,1326,630,37,Color(E.ACCENT[tag]))
		c.label(1375,657,L.fmt("%s 6 件出战后",[Run.P.NAMES[tag]]),21,hue,444)
		paragraph(c,Vector2(1328,704),490,card.upgrade,24,WHITE,hue,3)
	c.draw_line(Vector2(1324,803),Vector2(1822,803),Chart.LINE)
	var hint := "本局该大阵营受限，无法凑齐 6 件。仍可手动选择。" if blocked else note(id)
	paragraph(c,Vector2(1328,847),490,hint,20,RED if blocked else DIM,RED if blocked else hue,2)

func draw(c: Variant) -> void:
	var room: Room = c.flow.coop.party.room if c.team else null
	var me: int = c.flow.coop.me if room else 0
	if room and room.s.stage!="strategy": return
	var my_turn := not room or room.strategy_turn()==me
	var shown := hovered if hovered else focus
	var taken := room and room.strategy_owner(shown)>0
	c.label(109,82,"局前策略",43,WHITE,199)
	if room:
		var left := ceili(room.remaining()/1000.0)
		c.label(353,78,"%02d s"%left,29,RED if left<=5 else GOLD,80)
		c.label(456,77,"轮到你选择" if my_turn else L.fmt("轮到 %s 选择",[room.s.pilots[room.strategy_turn()].name]),23,MINT if my_turn else DIM,531)
	else:
		c.label(341,77,"任选一项，整局生效。主动策略在休整港使用。",22,DIM,870)
	Chart.control(c,BACK,MINT,false,BACK.has_point(c.pointer))
	c.label(BACK.position.x,72,"离开房间" if room else "返回标题",22,WHITE,BACK.size.x,CENTER)
	Chart.control(c,POOL,MINT,false,POOL.has_point(c.pointer))
	c.label(1266,72,L.t("本局阵营")+"     Tab",22,MINT,351,CENTER)
	_strip(c,room,me)
	for id in range(1,S.CARDS.size()): _tile(c,id,room)
	_detail(c,shown,room)
	var message := "方向键选择    ·    回车确认    ·    Tab 查看阵营"
	if room: message = "每人选不同策略。首次可让选到队尾，超时随机分配。"
	c.label(66,997,message,21,DIM,839 if room else 1167)
	if room and room.can_pass(me):
		Chart.control(c,PASS,MINT,false,PASS.has_point(c.pointer))
		c.label(PASS.position.x,996,L.t("让选")+"    P",22,MINT,PASS.size.x,CENTER)
	if my_turn and not taken and shown==focus:
		Chart.launch(c,OK,0.0,false,OK.has_point(c.pointer))
		c.label(1304,996,L.fmt("选择  ·  %s",[S.CARDS[focus].name]),27,Chart.INK,462,CENTER)
	else:
		Chart.control(c,OK,DIM,false,false)
		var hint := "该策略已被选择" if taken else "单击策略卡选中"
		c.label(1292,996,hint if my_turn else "等待队友选择",24,DIM,562,CENTER)
