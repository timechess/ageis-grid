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
var keyboard := false
var wins := PackedInt32Array()

func reset(counts := PackedInt32Array()) -> void:
	wins = counts.duplicate()
	wins.resize(S.CARDS.size())
	focus = 1
	hovered = 0
	keyboard = false

static func cell(id: int) -> Rect2:
	var index := S.candidates([]).find(id)
	return Rect2(66+298*(index%GRID_COLS),242+114*(index/GRID_COLS),282,101)

static func note(id: int) -> String:
	return S.CARDS[id].note

static func paragraph(c: Control,pos: Vector2,w: float,body: String,pt: int,ink: Color,accent: Color,rows: int) -> void:
	var lines := E.effect_lines(body,w,pt)
	while lines.size()>rows and pt>16:
		pt -= 1
		lines = E.effect_lines(body,w,pt)
	for j in lines.size():
		E.amounts(c,pos+Vector2(0,j*(pt+10)),lines[j],pt,ink,accent)

func _point(point: Vector2) -> int:
	for id: int in S.candidates([]):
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
		keyboard = true
		var ids := S.candidates([])
		var index := ids.find(focus)
		var pick := hovered
		hovered = 0
		match event.keycode:
			KEY_LEFT: focus = ids[posmod(index-1,ids.size())]
			KEY_RIGHT: focus = ids[posmod(index+1,ids.size())]
			KEY_UP: focus = ids[posmod(index-GRID_COLS,ids.size())]
			KEY_DOWN: focus = ids[posmod(index+GRID_COLS,ids.size())]
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if pick and pick!=focus: focus = pick
				else: _commit(c)
			KEY_P: _pass(c)
			KEY_TAB: c.view_pool()
			KEY_ESCAPE:
				if c.team: c.flow.coop.execute("confirm")
				else: c.view_pool()
	elif event is InputEventMouse:
		keyboard = false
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
	var card: Dictionary = c.run.actions.preview(id)
	var blocked: bool = c.run.actions.blocked(id)
	var hue := Crest.color(id)
	var b := cell(id)
	var x := b.position.x
	var y := b.position.y
	var faded := owned or blocked
	Chart.control(c,b,hue if not faded else DIM,selected,id==hovered)
	var grade := S.frame(wins[id])
	var shown: int = room.s.pilots[owned].frame if owned else grade
	Crest.paint(c,id,b.position+Vector2(51,49),73,Color(1,1,1,0.67 if faded else 1.0),shown)
	var defense: bool = c.run.uses_defense()
	var specialized: bool = c.run.actions.faction(id)>=0
	var metadata := defense or specialized or owned
	c.label(x+99,y+(42 if metadata else 60),card.name,25,DIM if owned else WHITE,169)
	if owned:
		Chart.check_mark(c,Vector2(x+110,y+69),DIM)
		c.label(x+132,y+76,room.s.pilots[owned].name,18,DIM,134)
		return
	if defense:
		var p := Vector2(x+110,y+68)
		c.draw_polyline(PackedVector2Array([p+Vector2(-10,9),p+Vector2(-10,-9),p+Vector2(-5,-9),p+Vector2(-5,-3),p+Vector2(4,-3),p+Vector2(4,-9),p+Vector2(10,-9),p+Vector2(10,9),p+Vector2(-10,9)]),hue,2)
		c.label(x+131,y+76,str(card.defense),20,hue,57)
	if specialized:
		var left := x+(194 if defense else 99)
		c.badge(c.run.actions.faction(id),left,y+54,28,RED if blocked else hue)
		c.label(left+34,y+76,"!" if blocked else "×6",21,RED if blocked else hue,42)

func _detail(c: Variant,id: int,room: Room) -> void:
	var card: Dictionary = c.run.actions.preview(id)
	var hue := Crest.color(id)
	var tag: int = c.run.actions.faction(id)
	var blocked: bool = c.run.actions.blocked(id)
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
	if owner and owner!=c.flow.coop.me:
		c.label(1494,396,L.t("已选")+"    "+room.s.pilots[owner].name,20,DIM,331)
	elif wins[id]>0:
		Chart.trophy(c,Vector2(1508,388),GOLD)
		c.label(1536,396,str(wins[id]),22,GOLD,286)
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
		if my_turn:
			Chart.turn_signal(c,Vector2(474,68),216,c.flow.coop.clock-c.flow.coop.since,c.flow.lab.steady)
		c.label(478,77,"轮到你选择" if my_turn else L.fmt("轮到 %s 选择",[room.s.pilots[room.strategy_turn()].name]),23,MINT if my_turn else DIM,531)
	else:
		for j in 2:
			var p := Vector2(370+j*181,59)
			var ink := Color(Crest.INK[j])
			c.draw_colored_polygon(PackedVector2Array([p,p+Vector2(24,0),p+Vector2(24,28-9*j),p+Vector2(12,19+10*j),p+Vector2(0,28-9*j)]),ink)
			c.label(p.x+39,81,"主动" if j==0 else "被动",21,ink,120)
	Chart.control(c,BACK,MINT,false,BACK.has_point(c.pointer))
	c.label(BACK.position.x,72,"离开房间" if room else "返回标题",22,WHITE,BACK.size.x,CENTER)
	Chart.control(c,POOL,MINT,false,POOL.has_point(c.pointer))
	c.label(1266,72,L.t("本局阵营")+"     Tab",22,MINT,351,CENTER)
	_strip(c,room,me)
	for id: int in S.candidates([]): _tile(c,id,room)
	_detail(c,shown,room)
	var message := "方向键选择    ·    回车确认    ·    Tab 查看阵营"
	if room: message = "每人选不同策略。首次可让选到队尾，超时随机分配。"
	if room or keyboard: c.label(66,997,message,21,DIM,839 if room else 1167)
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
