extends Control
const CampaignText := preload("res://src/ui/CampaignText.gd")

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
var art := preload("ModuleArt.gd").new()
var marks := preload("IndexArt.gd").new()
const EffectText := preload("res://src/ui/EffectText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const FONT := preload("res://assets/fonts/Dock.otf")
const ICON := preload("res://src/render/FactionBadges.gd").BADGES
const BG := Color("10191f")
const EDGE := Chart.LINE
const TEXT := Chart.WHITE
const DIM := Chart.DIM
const MINT := Chart.MINT
const RED := Color("ff9383")
const CTA := Rect2(1488,946,366,82)
const BACK := Rect2(1640,34,214,58)
const TOGGLE := Rect2(1266,34,351,58)
const METHODS := ["积热过载  ·  主炮增伤","护盾冲撞  ·  定向弹射","命中充能  ·  超频续时","施加刻痕  ·  持续伤害","漂移焰流  ·  尾迹聚爆","提高盾量  ·  以盾开火"]
var details := false
var selecting := false
var team := false
var plans := preload("StrategyPanel.gd").new()
var remaining := PackedInt32Array()
var run: Run
var flow: Control
var offset := Vector2.ZERO
var pointer := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func open(current: Run) -> void:
	run = current
	details = false
	team = false
	selecting = false
	plans.reset(flow.session.strategy_clears() if flow else PackedInt32Array())
	# Count designs in the pool, irrespective of how many copies remain.
	remaining.resize(P.NAMES.size())
	remaining.fill(0)
	for n: int in Run.DATA:
		for t: int in run.available_tags(n): remaining[t] += 1
	offset = (size-Vector2(1920,1080))/2
	pointer = Vector2.ZERO
	show()
	queue_redraw()

func open_team(state: Dictionary) -> void:
	if not visible or not team or not run:
		var preview := Run.new()
		preview.cooperative = true
		preview.set_bans(state.bans)
		preview.schedule = state.bosses.duplicate()
		open(preview)
		team = true
		selecting = true
	if state.draft.turns.front()==flow.coop.me: selecting = true
	queue_redraw()

func view_pool() -> void:
	flow.dissolve(0.18)
	selecting = false
	details = false
	plans.hovered = 0
	flow.lab.audio.notify("ui_page")
	queue_redraw()

func close(confirm: bool) -> void:
	if run.wave==0 and (team or (confirm and not run.strategy)):
		flow.dissolve(0.18)
		selecting = true
		plans.hovered = 0
		flow.lab.audio.notify("ui_page")
		queue_redraw()
		return
	hide()
	if run.wave==0:
		if confirm:
			flow.rest()
			flow.lab.audio.notify("ui_clasp",0.81)
		else: flow.title()
	run = null

func toggle() -> void:
	details = not details
	flow.lab.audio.notify("ui_page",1.09 if details else 0.96)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if selecting:
		plans.handle(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: close(true)
		elif event.keycode==KEY_ESCAPE: close(false)
		elif event.keycode==KEY_TAB: toggle()
	elif event is InputEventMouse:
		pointer = event.position-offset
		queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if CTA.has_point(pointer): close(true)
			elif BACK.has_point(pointer): close(false)
			elif TOGGLE.has_point(pointer): toggle()

func label(x: float,y: float,msg: String,sz := 22,c := TEXT,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,FONT,Vector2(x,y),msg,align,w,sz,c)

func badge(t: int,x: float,y: float,side: float,c: Color) -> void:
	draw_texture_rect(ICON[t],Rect2(x,y,side,side),false,c)

func banner(disabled: bool,y: float) -> void:
	var ink := RED if disabled else MINT
	draw_rect(Rect2(66,y,1788,82),Color(ink,0.052))
	draw_rect(Rect2(66,y,4,82),ink)
	label(92,y+50,"限池" if disabled else "常规",24,ink)
	var idx := 0
	var count := run.bans.size() if disabled else P.NAMES.size()-run.bans.size()
	if count==0: return
	var pitch := 1640.0/count
	for t in 18:
		if (t in run.bans)!=disabled: continue
		var x := 200.0+idx*pitch
		badge(t,x,y+21,40,Color(EffectText.ACCENT[t]).lerp(DIM,0.49 if disabled else 0.0))
		label(x+46,y+49,Run.P.NAMES[t],21 if disabled else 17,TEXT,pitch-51)
		idx += 1

func supply() -> void:
	draw_rect(Rect2(66,946,1398,82),Color(MINT,0.058))
	draw_rect(Rect2(66,946,4,82),MINT)
	label(92,996,"本局卡池",23,MINT)
	var counts := [0,0,0,0,0,0,0]
	for n: int in Run.DATA:
		if n not in run.blocked: counts[Run.DATA[n].tier] += 1
	for rank in range(1,7):
		var x := 263+197*(rank-1)
		art.Marks.rank(self,rank,Vector2(x+16,986),24)
		label(x+52,995,"× %d"%counts[rank],21,TEXT)

func column(t: int,x: float,w: float) -> void:
	var entries: Array = run.excluded[t]
	var tint := RED if t<6 else Color("ffca93")
	marks.film(Rect2(x,406,w,510),Color("11263ae6"),Color("071524cd"))
	marks.flush()
	draw_rect(Rect2(x+16,406,w-16,2),Color(tint,0.72))
	badge(t,x+15,423,46,tint)
	label(x+72,455,Run.P.NAMES[t],23)
	draw_line(Vector2(x+14,482),Vector2(x+w-14,482),EDGE)
	if t>=6:
		draw_line(Vector2(x+14,858),Vector2(x+w-14,858),EDGE)
		label(x+21,894,L.t("仍有 %d 款可用")%remaining[t],19,MINT)
		if entries.is_empty(): label(x+20,520,"无插件移出",18,DIM)
	var pitch := minf(37,(411.0 if t<6 else 360.0)/maxi(1,entries.size()))
	for i in entries.size():
		var n: int = entries[i]
		var d: Dictionary = Run.DATA[n]
		var left := x+15
		var top := 490+i*pitch
		var side := minf(pitch-4,27)
		art.paint(self,offset,n,Vector2(left+side/2,top+side/2),side+3,d.tags)
		label(left+34,top+minf(21,side-1),d.name,18,TEXT,w-110)
		art.Marks.rank(self,d.tier,Vector2(left+w-49,top+side/2),minf(17,side-2))

func reserve() -> String:
	if team:
		var room: Variant = flow.coop.party.room
		return L.t("选择倒计时  %d 秒")%ceili(room.remaining()/1000.0)
	if run.uses_defense():
		return "防线强度由局前策略决定" if run.wave==0 else CampaignText.reserve(run)
	return L.t("剩余救援 %d 次    ·    重试与改装共用")%run.rescues

func _stock(t: int,at: Vector2,card: Rect2) -> void:
	var restricted := t in run.bans
	var ink := RED if restricted else DIM
	if card.has_point(pointer):
		var info := L.t("可用插件    %d 款")%remaining[t]
		if restricted:
			info = L.t("移出 %d  ·  可用 %d")%[run.excluded[t].size(),remaining[t]]
		label(at.x-13,at.y+8,info,19,ink,card.end.x-at.x-8)
		return
	Chart.stack_mark(self,at,ink)
	label(at.x+26,at.y+8,str(remaining[t]),22,ink,52)
	if restricted:
		var p := at+Vector2(81,0)
		draw_circle(p,10,RED,false,2,true)
		draw_line(p+Vector2(-6,0),p+Vector2(6,0),RED,2.5,true)

func overview() -> void:
	label(66,178,"大阵营",30,TEXT,200)
	label(1240,176,reserve(),22,TEXT,614,HORIZONTAL_ALIGNMENT_RIGHT)
	var open_idx := 0
	var locked_idx := 0
	for t in 6:
		var tone := Color(EffectText.ACCENT[t])
		if t in run.bans:
			var x := 66+602*locked_idx
			locked_idx += 1
			var card := Rect2(x,473,584,83)
			marks.etching(card,Color("a47470"),false)
			badge(t,x+25,485,58,tone.lerp(DIM,0.62))
			label(x+104,523,P.NAMES[t],25,Chart.DIM,235)
			_stock(t,Vector2(x+390,515),card)
			continue
		var x := 66+602*open_idx
		open_idx += 1
		var rect := Rect2(x,208,584,247)
		marks.film(rect,Color("051323b3"),Color("0a1d2c98"))
		marks.film(rect,Color(tone,0.14),Color(tone,0.028),true)
		marks.rule(x,454,584,Color(tone,0.68),0.23)
		marks.flush()
		var center := Vector2(x+142,331)
		marks.specimen(center,98,tone)
		badge(t,x+78,267,128,tone.lerp(TEXT,0.12))
		label(x+292,295,P.NAMES[t],34,TEXT,268)
		label(x+292,341,METHODS[t],23,tone.lerp(TEXT,0.34),268)
		draw_line(Vector2(x+293,367),Vector2(x+539,367),Color(tone,0.42),1.6)
		_stock(t,Vector2(x+306,402),rect)
		draw_line(Vector2(x+24,208),Vector2(x+257,208),tone,3.0)
		Chart.flare(self,Vector2(x+142,208),9,tone)
	label(66,628,"小阵营",30,TEXT,200)
	label(292 if L.english else 211,626,"保留的插件仍可激活受限小阵营并叠层。",22,DIM)
	for t in range(6,18):
		var x := 66+(t-6)%6*300
		var y := 660+((t-6)/6)*130
		var limited := t in run.bans
		var color := Color(EffectText.ACCENT[t])
		var card := Rect2(x,y,288,116)
		marks.etching(card,color.lerp(Color("344957"),0.55),false)
		badge(t,x+20,y+26,64,color)
		label(x+99,y+49,P.NAMES[t],24,TEXT,175)
		_stock(t,Vector2(x+113,y+80),card)

func excluded_list() -> void:
	banner(false,127)
	banner(true,219)
	label(66,374,"移出卡池",29,TEXT,146)
	label(226,372,str(run.blocked.size()) if L.english else L.t("%d 件")%run.blocked.size(),23,DIM)
	label(355,372,"保留的插件仍可激活受限小阵营并叠层。",21,MINT,907)
	label(1296,372,reserve(),21,TEXT,554,HORIZONTAL_ALIGNMENT_RIGHT)
	var x := 66
	for t: int in run.bans:
		var w := 248 if t<6 else 240
		column(t,x,w)
		x += w+14

func _draw() -> void:
	if not visible or not run: return
	if team and (not flow.coop.party or flow.coop.state.get("stage")!="strategy"): return
	offset = (size-Vector2(1920,1080))/2
	Chart.sky(self,size)
	draw_set_transform(offset)
	marks.c = self
	Chart.header(self,Rect2(-offset,size),Vector2(49,81),118)
	if selecting:
		plans.draw(self)
		return
	label(109,82,"本局阵营",43)
	var legend := "受限大阵营的插件移出卡池。仅有小阵营的插件，全部阵营受限时才移出。"
	if details: label(311,77,legend,21,DIM,671 if run.cooperative else 922)
	Chart.control(self,BACK,MINT,false,BACK.has_point(pointer))
	label(1640,72,"返回策略" if team else ("返回标题" if run.wave==0 else "关闭"),22,TEXT,214,HORIZONTAL_ALIGNMENT_CENTER)
	Chart.control(self,TOGGLE,MINT,details,TOGGLE.has_point(pointer))
	var tab := L.t("返回概览") if details else L.t("移出清单   %d 件")%run.blocked.size()
	label(1266,72,tab+"     Tab",22,MINT,351,HORIZONTAL_ALIGNMENT_CENTER)
	if details: excluded_list()
	else: overview()
	supply()
	Chart.launch(self,CTA,0.0,false,CTA.has_point(pointer))
	label(1498,998,"选择策略" if run.wave==0 else "返回休整港",27,Chart.INK,274,HORIZONTAL_ALIGNMENT_CENTER)
