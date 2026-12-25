extends Control

# The mode picker, intermission and debrief share the title's viewport.
# Commands stay independent of the displayed text and language.
const Run := preload("res://src/campaign/DockRun.gd")
const Mode := Run.Mode
const S := Run.Survival
const P := Run.P
const L := preload("FlightText.gd")
const Chart := preload("StarChart.gd")
const Text := preload("EffectText.gd")
const Effects := preload("PactEffects.gd")
const Icons := preload("res://src/render/FactionBadges.gd").BADGES
const Stats := Run.Voyage.Stats
const Supply := preload("SupplyArt.gd")
const Art := preload("RouteArt.gd")
const VIEW := Vector2(1920,1080)
const WHITE := Chart.WHITE
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const DIM := Chart.DIM
const ACCENTS := [MINT,Color("75eed5"),Color("94caff"),GOLD]
const HEADINGS := Run.Voyage.ROUTES
const COPY := ["","每波补给三选一，途中不靠港。","在港整备，出港后由星舰自主迎敌。","驾驶初始星舰连战七位首领，护甲不恢复。"]
const COMMANDS := {
	&"resume":"继续航程", &"new":"开始新航程", &"crew":"编队出航", &"log":"通关记录",
	&"skip":"放弃补给", &"retire":"结束远征", &"retry":"立即重试", &"again":"再练一次",
	&"next":"挑战下一位", &"rush":"重新挑战", &"practice":"单练此战", &"title":"返回标题", &"save":"保存并返回标题"
}
const EXIT := Rect2(135,920,207,66)
const RETURN := Rect2(1475,74,301,62)
const FACTIONS := Rect2(1191,74,262,62)
enum { HUB, OPTIONS, LEVELS, REWARD, SWAP, RESULT, INTERVAL }
var flow: Control
var page := HUB
var kind: int = Mode.STANDARD
var selected := 0
var pending := -1
var actions: Array[StringName] = []
var pointer := Vector2.INF
var art := preload("ModuleArt.gd").new()
var scene := Art.new()
var run: Run
var victory := false
var defeated := ""
var opponent := "O"
var last_paint := -1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.show_behind_parent = true
	add_child(scene)
	resized.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	scene.position = (size-VIEW)*0.5
	queue_redraw()

func backdrop() -> int:
	if page==HUB: return selected+1
	if page in [REWARD,SWAP]: return Mode.STANDARD
	return kind

func advance(clock: float,force := false) -> void:
	if not visible: return
	if not force and (flow.lab.steady or not scene.visible or clock-last_paint<1.0/30.0): return
	last_paint = clock
	var boss := run.voyage.boss_key if page in [RESULT,INTERVAL] and run.rush else "O"
	if page==OPTIONS and kind==Mode.RUSH and actions[selected]==&"resume": boss = opponent
	scene.visible = page not in [REWARD,SWAP]
	if scene.visible: scene.present(backdrop(),boss,clock)
	queue_redraw()

func _screen(next: int,items: Array,focus := 0) -> void:
	page = next
	actions.assign(items)
	selected = maxi(0,focus)
	pointer = Vector2.INF
	flow.hero.hide()
	show()
	advance(flow.clock,true)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	flow.queue_redraw()

func open(index := 0) -> void:
	run = null
	kind = Mode.STANDARD
	_screen(HUB,[&"expedition",&"auto",&"rush"],index)

func options(mode: int,focus: StringName = &"") -> void:
	kind = mode
	var profile: Variant = flow.session.profile(mode)
	var items := []
	if not profile.progress.is_empty():
		items.append(&"resume")
		if mode==Mode.RUSH:
			var saved: Run = profile.resume()
			opponent = saved.voyage.boss_key if saved else "O"
	items.append(&"new")
	if mode==Mode.AUTO and not OS.has_feature("web"): items.append(&"crew")
	items.append(&"log")
	_screen(OPTIONS,items,items.find(focus))

func levels(mode: int,index: int) -> void:
	kind = mode
	var choices := [&"easy",&"normal",&"hard"]
	if mode==Mode.STANDARD: choices.append_array([&"extreme",&"ace"])
	_screen(LEVELS,choices,clampi(index,0,choices.size()-1))

func return_to_route(mode: int) -> void:
	if mode==Mode.STANDARD:
		hide()
		flow.hero.show()
		flow.last_mouse = flow.get_local_mouse_position()
		flow.queue_redraw()
	else: options(mode)

func _rest(r: Run) -> void:
	run = r
	kind = r.mode
	flow._start(-1,false)

func reward(r: Run) -> void:
	_rest(r)
	_offers(0)

func _offers(focus: int) -> void:
	pending = -1
	var r := run
	var items := [&"pick",&"pick",&"pick"]
	if S.empty_slot(r)<0: items.append(&"skip")
	if S.wave(r)>=15: items.append(&"retire")
	_screen(REWARD,items,focus)

func interval(r: Run) -> void:
	defeated = r.voyage.boss_key
	r.rush.next_fight(r)
	_rest(r)
	_screen(INTERVAL,[&"next",&"save"])

func result(r: Run,won: bool) -> void:
	_rest(r)
	victory = won
	if r.rush:
		_screen(RESULT,[&"again",&"rush",&"title"] if r.rush.practice else [&"rush",&"practice",&"title"])
	elif r.rescues:
		_screen(RESULT,[&"retry",&"save"])
	else:
		_screen(RESULT,[&"new",&"title"])

func _roster() -> void:
	flow.builds.open()
	flow.lab.audio.notify("ui_page")

func _title() -> void:
	hide()
	run = null
	flow.title()
	flow.selected = 11
	flow.last_mouse = flow.get_local_mouse_position()

func back() -> void:
	match page:
		SWAP:
			_offers(pending)
		LEVELS:
			flow.session.prompt = ""
			return_to_route(kind)
		OPTIONS: open(kind-1)
		_: _title()
	flow.lab.audio.notify("ui_page")

func _claim(index: int,slot := -1) -> void:
	if not run.survival.choose(run,index,slot): return
	var plan := run.voyage
	run = null
	hide()
	flow.launch(plan)

func choose(i: int) -> void:
	if i<0 or i>=actions.size() or not visible: return
	var action := actions[i]
	flow.lab.audio.notify("ui_page")
	match page:
		HUB: options(i+1)
		OPTIONS:
			hide()
			match action:
				&"resume": flow.session.resume(kind)
				&"new": flow.session.ask_new(kind)
				&"crew": flow.session.ask_sortie(true,kind)
				&"log": flow.records.open(kind)
		LEVELS:
			hide()
			flow.session.decide(i)
		REWARD:
			if action==&"skip": _claim(-1)
			elif action==&"retire":
				flow.session.profile(kind).retire(run)
				_title()
			elif run.survival.choices[i].kind==S.FIT and S.empty_slot(run)<0:
				pending = i
				_screen(SWAP,[&"fit",&"fit",&"fit",&"fit",&"fit",&"fit",&"fit",&"fit"])
			else: _claim(i)
		SWAP: _claim(pending,i)
		INTERVAL:
			if action==&"save": _title()
			else:
				var plan := run.voyage
				run = null
				hide()
				flow.launch(plan)
		RESULT:
			var r := run
			run = null
			hide()
			match action:
				&"retry":
					if r.redeem(): flow.launch(r.voyage)
				&"new": flow.begin_survival(r.difficulty)
				&"rush": flow.begin_rush()
				&"practice",&"again": flow.begin_rush(r.voyage.boss_key,r.rush.cleared)
				_: flow.title()

func box(i: int) -> Rect2:
	match page:
		HUB: return Rect2(137,312+i*179,759,154)
		REWARD:
			if i<3: return Rect2(139+i*560,216,522,556)
			return Rect2(1801-(actions.size()-i)*292,900,272,68)
		SWAP: return Rect2(137+(i%4)*418,523+(i/4)*222,389,188)
		INTERVAL: return Rect2(137,554+i*110,704,88)
		LEVELS:
			if kind==Mode.STANDARD: return Rect2(137,417+i*96,705,83)
			return Rect2(137,430+i*129,705,103)
		_: return Rect2(137,427+i*108,694,86)

func _focus(i: int) -> void:
	if selected==i: return
	selected = i
	if page==LEVELS: flow.session.selection = i
	if page==HUB or (page==OPTIONS and kind==Mode.RUSH): advance(flow.clock,true)
	flow.lab.audio.notify("ui_detent")
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventMouse:
		# A click can open another page before its release reaches us.
		if event is InputEventMouseButton and not event.pressed: return
		pointer = event.position-(size-VIEW)*0.5
		var pressed: bool = event is InputEventMouseButton
		if pressed and event.button_index==MOUSE_BUTTON_LEFT and page==REWARD and FACTIONS.has_point(pointer):
			_roster()
			return
		var exit := RETURN if page in [REWARD,SWAP] else EXIT
		if pressed and (event.button_index==MOUSE_BUTTON_RIGHT or (page not in [RESULT,INTERVAL] and event.button_index==MOUSE_BUTTON_LEFT and exit.has_point(pointer))):
			back()
			return
		for i in actions.size():
			if not box(i).has_point(pointer): continue
			_focus(i)
			if pressed and event.button_index==MOUSE_BUTTON_LEFT: choose(i)
			break
	elif event is InputEventKey and event.pressed and not event.echo:
		pointer = Vector2.INF
		var key: Key = event.keycode
		if key==KEY_ESCAPE and page==REWARD: _roster()
		elif key in [KEY_ESCAPE,KEY_BACKSPACE]: back()
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: choose(selected)
		elif key>=KEY_1 and key<=KEY_8 and (key<KEY_4 or page==SWAP or (page==LEVELS and key-KEY_1<actions.size())):
			if page==LEVELS: _focus(key-KEY_1)
			else: choose(key-KEY_1)
		elif key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]:
			var step := -1 if key in [KEY_UP,KEY_LEFT] else 1
			if page==SWAP and key in [KEY_DOWN,KEY_UP]: step *= 4
			_focus(posmod(selected+step,actions.size()))
	queue_redraw()

func _text(x: float,y: float,s: String,pt := 24,ink := WHITE,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	Chart.label(self,Vector2(x,y),s,pt,ink,w,align)

func _body(p: Vector2,width: int,body: String,ink: Color,max_lines := 6,pt := 24) -> void:
	var lines := Text.effect_lines(body,width,pt)
	while lines.size()>max_lines and pt>16:
		pt -= 1
		lines = Text.effect_lines(body,width,pt)
	for line in lines:
		_text(p.x,p.y,line,pt,ink,width)
		p.y += pt+9

func _bar(rect: Rect2,caption: String,lit: bool,ink := MINT) -> void:
	Chart.control(self,rect,ink,lit,rect.has_point(pointer))
	_text(rect.position.x+12,rect.get_center().y+8,caption,25,ink if lit else WHITE,rect.size.x-24,HORIZONTAL_ALIGNMENT_CENTER)

func _masthead(title: String,section: String,ink: Color) -> void:
	var origin := Vector2(158,129)
	draw_arc(origin,17,-1.06,4.10,36,ink,2.0,true)
	draw_line(origin+Vector2(-24,12),origin+Vector2(23,-12),ink,2.0,true)
	Chart.flare(self,origin,11,ink)
	_text(201,138,section,24,Color("baced8"),405)
	_text(137,252,title,73,WHITE,731)

func _leave() -> void:
	var ink := GOLD if EXIT.has_point(pointer) else DIM
	var tip := EXIT.position+Vector2(5,34)
	draw_line(tip,tip+Vector2(30,0),ink,2.8,true)
	draw_polyline(PackedVector2Array([tip+Vector2(12,-12),tip,tip+Vector2(12,12)]),ink,2.8,true)
	_text(193,963,"返回  Esc",25,ink,141)

static func route_mark(canvas: CanvasItem,p: Vector2,route: int,ink: Color) -> void:
	var u := Vector2.UP
	var x := Vector2.RIGHT
	match route:
		Mode.SURVIVAL:
			Chart.flare(canvas,p+Vector2(14,-14),19,ink)
			for i in 3:
				var a := p+Vector2(-35+15*i,20+7*i)
				var b := p+Vector2(1+6*i,-13+7*i)
				var n := (b-a).orthogonal().normalized()*4.4
				canvas.draw_colored_polygon(PackedVector2Array([a,b+n,b-n]),ink)
		Mode.AUTO:
			for i in 3:
				var ray := u.rotated(TAU*i/3)
				var end := ray.rotated(TAU/3.0)
				canvas.draw_line(p+ray*31,p+end*31,Color(ink,0.68),2.3,true)
				canvas.draw_circle(p+ray*31,5,ink,true,-1,true)
				canvas.draw_arc(p,29,-1.2+TAU*i/3,0.13+TAU*i/3,24,ink,2.6,true)
			canvas.draw_colored_polygon(PackedVector2Array([p+u*16,p+x*12-u*10,p-u*4,p-x*12-u*10]),ink)
		Mode.RUSH:
			Chart.flare(canvas,p+u*7,17,ink)
			for s: int in [-1,1]:
				for i in 2:
					var a := p-u*(17+i*11)
					var b := p+x*s*(36-i*9)+u*(12-i*18)
					canvas.draw_colored_polygon(PackedVector2Array([a,b,b-u*10,a-u*4]),ink)

func _hub() -> void:
	_masthead("特别航线","星  轨  协  议" if L.english else "A E G I S     /     G R I D",MINT)
	for i in 3:
		var route := i+1
		var rect := box(i)
		var active := i==selected
		var ink: Color = ACCENTS[route]
		var p := rect.position
		var base := p+Vector2(0,rect.size.y)
		var top := Vector2(rect.end.x,p.y)
		var end := rect.end-Vector2(54,0)
		var c := Color("183342").lerp(ink,0.12) if active else Color("132732")
		draw_polygon(PackedVector2Array([p,top,end,base]),PackedColorArray([Color(c,0.90 if active else 0.64),Color(c,0.64 if active else 0.12),Color(c,0.51 if active else 0.04),Color(c.darkened(0.34),0.86 if active else 0.58)]))
		draw_line(p,top,Color(ink,0.66 if active else 0.2),1.8,true)
		if active:
			draw_line(p,base,GOLD,7.0,true)
			draw_line(p,p+Vector2(118,0),GOLD,3.6,true)
			draw_line(top,end,Color(ink,0.52),2.0,true)
			var tip := rect.end-Vector2(82-sin(last_paint*3.4)*4,79)
			Chart.chevron(self,tip,14,GOLD,4)
			Chart.chevron(self,tip-Vector2(18,0),14,Color(GOLD,0.62),4)
		var mark := p+Vector2(71,77)
		Chart.glow(self,mark,Vector2.ONE*91,Color(ink,0.16 if active else 0.055))
		route_mark(self,mark,route,ink if active else Color(ink,0.79))
		_text(p.x+134,p.y+70,HEADINGS[route],42,WHITE if active else Color("c4d5dd"),337)
		_text(p.x+135,p.y+117,COPY[route],25,WHITE if active else DIM,536)
		var slot: Variant = flow.session.profile(route)
		var info := ""
		if not slot.progress.is_empty(): info = progress(slot.progress)
		elif route==Mode.AUTO and not OS.has_feature("web"): info = "可联机"
		elif route==Mode.RUSH and not slot.records.is_empty():
			var best: int = slot.records[0].best[Run.Voyage.NORMAL]
			if best>0: info = L.t("最佳击破 %d")%best
		_text(p.x+478,p.y+65,info,21,ink,151,HORIZONTAL_ALIGNMENT_RIGHT)

static func progress(saved: Dictionary) -> String:
	if saved.get("mode")==Mode.RUSH:
		return L.t("%d 连胜")%saved.cleared if saved.cleared else L.t("第 %d 轮")%1
	if saved.wave==0: return L.t("查看限池")
	var n: int = saved.wave+saved.plan.get("endless",0)
	if saved.endless: return L.t("无尽 %02d")%(saved.plan.endless+int(saved.stop=="breach"))
	if saved.stop=="breach": n = mini(15,n+1)
	return L.t("第 %d 波")%n

func _resume(saved: Dictionary) -> String:
	var line := progress(saved)
	if kind==Mode.RUSH: return L.t(Stats.caption(opponent))+"    /    "+line
	if saved.stop=="reward": line = L.t("第 %d 波    ·    待选补给")%(saved.wave+saved.plan.endless)
	elif saved.stop=="rescue" and kind==Mode.SURVIVAL: line += L.t(" · 等待救援")
	elif saved.stop=="breach": line += "    /    "+L.t("防线强度 %d")%saved.defense
	elif saved.stop=="fitting": line = L.t("无尽前整备")
	elif saved.stop=="draft": line += L.t(" · 苦难奖励")
	elif saved.stop=="dock": line += L.t(" · 休整港")
	return L.t(Run.Voyage.LEVELS[saved.difficulty])+"    /    "+line

func _buttons() -> void:
	for i in actions.size():
		var command := actions[i]
		var b := box(i)
		var p := b.position
		var lit := selected==i
		if lit: Art.Title.signal_bar(self,b,last_paint,false)
		else: Chart.control(self,b,ACCENTS[kind],false,false)
		var tint := Chart.INK if lit else WHITE
		var caption: String = COMMANDS[command]
		if command==&"log":
			if kind==Mode.SURVIVAL: caption = "远征记录"
			if kind==Mode.RUSH: caption = "试炼记录"
		if command==&"new" and kind==Mode.SURVIVAL: caption = "开始远征"
		if command==&"new" and kind==Mode.RUSH: caption = "开始试炼" if actions[0]==&"new" else "重新挑战"
		if kind==Mode.RUSH and command==&"resume": caption = "继续连战"
		if command==&"new" and kind==Mode.AUTO and actions[0]==&"new": caption = "单舰出航"
		_text(p.x+38,p.y+54,caption,31,tint,b.size.x-141)
		if command==&"next":
			_text(p.x+283,p.y+55,Stats.caption(run.voyage.boss_key),27,tint if lit else GOLD,318,HORIZONTAL_ALIGNMENT_RIGHT)
		if command==&"resume":
			_text(p.x+253,p.y+53,_resume(flow.session.profile(kind).progress),22,tint if lit else DIM,341,HORIZONTAL_ALIGNMENT_RIGHT)
		if lit: Chart.chevron(self,b.end-Vector2(63,43),11,tint,3.8)

func _options() -> void:
	var ink: Color = ACCENTS[kind]
	_masthead(HEADINGS[kind],"特别航线",ink)
	_text(141,324,COPY[kind],29,DIM,736)
	_buttons()

func _levels() -> void:
	if kind==Mode.STANDARD:
		_masthead(HEADINGS[kind],"星  轨  协  议" if L.english else "A E G I S     /     G R I D",MINT)
	else:
		_masthead(HEADINGS[kind],"特别航线",ACCENTS[kind])
		_text(141,324,COPY[kind],29,DIM,736)
	_text(141,397,"威胁等级",23,DIM)
	if kind!=Mode.SURVIVAL: _text(491,397,"分数倍率",23,DIM,284,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in actions.size():
		var b := box(i)
		var lit := i==selected
		var p := b.get_center()-Vector2(b.size.x/2,52)
		var tint: Color = [Color("7cdac9"),Color("c3d8ee"),Color("f5af72"),Color("ff8178"),Color("ce9aff")][i]
		Chart.control(self,b,tint,lit,b.has_point(pointer))
		for k in actions.size():
			Chart.chevron(self,p+Vector2(32+k*16,52),13,tint if k<=i else Color(tint,0.17),4.2)
		_text(p.x+121,p.y+64,Run.Voyage.LEVELS[i],33,WHITE if lit else DIM,277)
		if kind==Mode.SURVIVAL:
			var records: Array = flow.session.profile(kind).records
			var best: int = records[0].best.get(i,0) if not records.is_empty() else 0
			if best>0: _text(p.x+413,p.y+62,L.t("最远 %d 波")%best,25,DIM,225,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_text(p.x+413,p.y+64,"×%.2f"%Run.Voyage.score_multiplier(i),32,tint,225,HORIZONTAL_ALIGNMENT_RIGHT)

func _interval() -> void:
	var wins := run.rush.cleared
	var index := (wins-1)%7
	var section := L.t(HEADINGS[kind])+"    /    "+L.t("第 %d 轮")%((wins-1)/7+1)
	_masthead(L.t("击破 %s")%L.t(Stats.caption(defeated)),section,GOLD)
	var row := Vector2(161,332)
	draw_line(row,row+Vector2(450,0),Chart.LINE,2,true)
	draw_line(row,row+Vector2(index*75,0),Color(GOLD,0.7),2,true)
	for i in 7:
		var at := row+Vector2(i*75,0)
		if i<=index:
			if i==index:
				Chart.glow(self,at,Vector2.ONE*88,Color(GOLD,0.3))
				draw_circle(at,24,Color(GOLD,0.9),false,1.5,true)
			Chart.flare(self,at,17 if i==index else 13,GOLD)
		else: Chart.flare(self,at,9,Chart.LINE)
	_text(655,342,L.t("%d 连胜")%wins,30,GOLD,176,HORIZONTAL_ALIGNMENT_RIGHT)
	var state := run.transition
	for i in 3:
		var x := 143.0+241.0*i
		var amount: float = [state.armor,state.shield,maxf(0,state.fuel)][i]
		var cap := 50.0 if i==1 else 100.0
		var tint: Color = [Color("ff9d71") if amount<30 else WHITE,MINT,Color("98caff")][i]
		_text(x,435,["护甲","护盾","燃料"][i],24,DIM,98)
		_text(x+100,436,"%.1f"%amount,31,tint,106,HORIZONTAL_ALIGNMENT_RIGHT)
		var bar := Rect2(x,458,206,6)
		draw_rect(bar,Chart.LINE)
		bar.size.x *= clampf(amount/cap,0.0,1.0)
		draw_rect(bar,tint)
	_buttons()

func _result() -> void:
	var title: String
	var detail: String
	var ink: Color = ACCENTS[kind]
	if run.rush:
		var boss := L.t(Stats.caption(run.voyage.boss_key))
		if run.rush.practice:
			title = "练习完成" if victory else "练习结束"
			detail = boss
		else:
			title = L.t("击破 %d 位首领")%run.rush.cleared if run.rush.cleared else "首战失利"
			detail = L.t("第 %d 轮    ·    %s")%[run.rush.circuit(),boss]
			for i in 7:
				var center := Vector2(161+i*54,365)
				if i<run.rush.position(): Chart.flare(self,center,14,ink)
				elif i==run.rush.position():
					Chart.flare(self,center,15,Color("fc8768"))
					draw_circle(center,22,Color("fc8768"),false,1.7,true)
				else: Chart.flare(self,center,10,Chart.LINE)
	else:
		title = L.t("第 %d 波战败")%S.wave(run)
		detail = L.t("剩余 %d 次救援")%run.rescues if run.rescues else L.t("救援耗尽")
		var cleared := run.survival.cleared(run)
		var bosses := run.survival.bosses(run)
		if bosses>0: _text(141,371,L.t("完成 %d 波    ·    击破 %d 位首领")%[cleared,bosses],25,DIM,687)
	_masthead(title,HEADINGS[kind],ink)
	_text(141,313,detail,29,ink,701)
	_buttons()

# A reward names the immediate change. No shopping, badge count or draft
# instructions are needed here. The fitted modules still use their own text.
const OPENING := [
	"热量越高，主炮越强。75% 热量时火力全开。",
	"带盾冲撞造成伤害。冲刺撞击免伤、回盾，可连撞。",
	"主炮命中充能 +3，满能量超频 8 秒。",
	"主炮叠加刻痕，持续伤害 10 秒，最多 10 层。",
	"漂移回油 5 点并喷焰。2 秒内烧中同一目标 3 次聚爆。",
	"护盾上限 +5。每发消耗 1 点盾追加伤害，超频免耗。"
]

const UPGRADE := [
	"过热后可消耗护盾、护甲继续射击。",
	"额外护盾上限等于护甲上限的 {0}%。",
	"25 能量可超频。能量耗尽后消耗盾甲续时，最多 3 秒。",
	"尾迹也能叠刻痕，刻痕伤害 +30%。",
	"点火即喷焰，焰流伤害 +30%。",
	"半盾以下开火免耗盾。"
]

# Show the actual before/after values. An inactive promotion or a capped
# secondary stat contributes no change and therefore gets no line.
static func _pct(value: float) -> String:
	return Effects.pct(value)+"%"

static func _stats(p: P,id: int) -> Dictionary:
	match id:
		P.HEAT: return {"过载火力":Effects.points(p.shot(false,1.0)),"过载射速":Effects.points(P.BASE_HZ*p.fire_rate(false,1.0))}
		P.RAM: return {"满盾撞击":Effects.points(p.ram(p.shield)),"撞伤减免":_pct(p.ram_resistance())}
		P.TIME: return {"超频火力":Effects.points(p.shot(true)),"超频射速":Effects.points(P.BASE_HZ*p.fire_rate(true))}
		P.ETCH: return {"每层刻痕秒伤":Effects.points(2*p.tick_damage())}
		P.FLAME: return {"焰流伤害":Effects.points(p.trail)}
		P.FOLD: return {"护盾上限":Effects.points(p.shield),"主炮附伤":Effects.points(p.attached)}
		P.AIM: return {"主炮伤害":Effects.points(p.shot(false)),"暴击率":_pct(p.crit)}
		P.VOLLEY: return {"主炮射速":Effects.points(P.BASE_HZ*p.rate),"副弹数":str(p.extra)}
		P.REPAIR: return {"护甲上限":Effects.points(p.armor),"每秒修复":Effects.points(p.armor_regen)}
		P.ASH: return {"尾迹伤害":Effects.points(p.trail),"尾迹耐久":str(p.durability),"超频点火消耗":_pct(0.0 if p.free_ignition(true) else p.cost)}
		P.COOL: return {"热量上限":Effects.points(p.heat),"免积热概率":_pct(p.no_heat)}
		P.FUEL: return {"燃料上限":Effects.points(p.fuel),"冲刺消耗":_pct(p.cost)}
		P.WAVE: return {"护盾上限":Effects.points(p.shield),"每秒回盾":Effects.points(p.shield_regen),"免伤率":_pct(p.immune)}
	return {}

static func description(r: Run,choice: Dictionary) -> String:
	var id: int = choice.id
	if choice.kind==S.FIT: return L.effect(id)
	if choice.kind==S.OPEN: return L.t(OPENING[id]) if id<6 else Effects.describe(r.p,id)[0]
	if choice.kind==S.PROMOTE:
		if id==P.RAM: return L.t(UPGRADE[id]).format([Effects.pct(P.RAM_SHIELD)])
		return L.t(UPGRADE[id]) if id<6 else Effects.describe(r.p,id)[1]
	var p := r.p.snapshot()
	var before := _stats(p,id)
	p.layers[id] += S.amount(choice)
	p.compile_stats()
	var after := _stats(p,id)
	var lines := PackedStringArray()
	for stat: String in before:
		if before[stat]!=after[stat]:
			lines.append(L.t(stat)+"    "+before[stat]+" → "+after[stat])
	return "\n".join(lines)

func _supply_heading() -> void:
	Supply.deck(self,(size-VIEW)*0.5)
	var swapping := page==SWAP
	var ink: Color = ACCENTS[kind]
	_text(138,134,"替换插件" if swapping else "远征补给",54,WHITE,417)
	if not swapping:
		var number := S.wave(run)+1
		var next := L.t("下一波    %02d")%number
		if number in Run.Voyage.BOSS:
			next += "     /     "+L.t(Stats.caption(run.schedule[Run.Voyage.BOSS.find(number)]))
			ink = GOLD
		var at := 563 if L.english else 399
		Chart.chevron(self,Vector2(at,117),12,ink,3.3)
		Chart.chevron(self,Vector2(at+15,117),12,ink,3.3)
		_text(at+44,128,next,30,ink,1122-at)
		_bar(FACTIONS,"星舰配置  Esc",false)
	_bar(RETURN,"返回  Esc" if swapping else "保存并返回标题",false)
	draw_line(Vector2(139,171),Vector2(1781,171),Chart.LINE,1.8,true)
	draw_line(Vector2(139,171),Vector2(235,171),MINT,3.0,true)

func _reward() -> void:
	_supply_heading()
	for i in 3:
		var option := run.survival.choices[i]
		var id: int = option.id
		var module: bool = option.kind==S.FIT
		var ink := Color(art.Marks.TRIM[Run.DATA[id].tier]) if module else Color(Text.ACCENT[id])
		var rect := box(i)
		var pos := rect.position
		var center := pos+Vector2(261,161)
		var category := "战力插件" if module else "激活阵营"
		var title: String = Run.DATA[id].name if module else P.NAMES[id]
		Supply.offer(self,rect,ink,selected==i,module)
		if option.kind==S.PROMOTE: category = "阵营进阶"
		var grow: bool = option.kind==S.GROW
		if grow:
			category = "阵营强化"
			_text(pos.x+334,pos.y+351,L.t("+%d 层")%S.amount(option),30,ink,150,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(pos.x+36,pos.y+50,"0%d"%(i+1),24,ink,47)
		_text(pos.x+93,pos.y+50,category,23,ink,288)
		if module:
			art.Marks.rank(self,Run.DATA[id].tier,pos+Vector2(459,42),28)
			art.paint(self,(size-VIEW)*0.5,id,center,189,[])
		else:
			draw_texture_rect(Icons[id],Rect2(center-Vector2.ONE*96,Vector2.ONE*192),false,ink)
		_text(pos.x+36,pos.y+351,title,39,WHITE,298 if grow else 447)
		_body(pos+Vector2(37,399),449,description(run,option),Color("cee0e9"),5,25)
	_loadout()
	for i in range(3,actions.size()): _bar(box(i),COMMANDS[actions[i]],selected==i,GOLD)

func _loadout() -> void:
	var x := 139.0
	var hover := 0
	for i in 8:
		var n := run.at(i)
		var rect := Rect2(139+98*i+21*(i/2),905,83,83)
		var over := n>0 and rect.has_point(pointer)
		if over: hover = n
		Supply.mount(self,rect,n>0,over)
		if n>0: art.paint(self,(size-VIEW)*0.5,n,rect.get_center(),73,[])
	if hover:
		_text(x,863,Run.DATA[hover].name,26,GOLD,259)
		_body(Vector2(x+283,860),1328,L.effect(hover),WHITE,2,23)
		return
	for t: int in S.FACTIONS:
		if not run.p.active(t): continue
		var color := Color(Text.ACCENT[t])
		draw_texture_rect(Icons[t],Rect2(x,829,51,51),false,color)
		if run.p.layers[t]>0: _text(x+59,864,"%d"%run.p.layers[t],24,color)
		x += 124 if run.p.layers[t]>0 else 75

func _swap() -> void:
	_supply_heading()
	var incoming: int = run.survival.choices[pending].id
	var outgoing := run.at(selected)
	for i in 2:
		var n := outgoing if i==0 else incoming
		var color := GOLD if i==0 else MINT
		var rect := Rect2(139+i*875,221,767,244)
		var p := rect.position
		Chart.plate(self,rect,Color("101e2a"),Color(color,0.62),19)
		draw_line(p+Vector2(20,0),p+Vector2(137,0),color,4.5,true)
		Chart.glow(self,p+Vector2(109,122),Vector2(124,129),Color(color,0.22))
		art.paint(self,(size-VIEW)*0.5,n,p+Vector2(109,122),151,[])
		_text(p.x+215,p.y+67,L.t("换下    %s" if i==0 else "装上    %s")%L.t(Run.DATA[n].name),32,color,516)
		_body(p+Vector2(215,115),511,L.effect(n),WHITE,4,23)
	Chart.chevron(self,Vector2(953,342),22,Chart.LINE,6)
	Chart.chevron(self,Vector2(976,342),22,MINT,6)
	for i in 8:
		var b := box(i)
		var p := b.position
		var n := run.at(i)
		var ink := GOLD if selected==i else DIM
		Chart.control(self,b,GOLD,selected==i,b.has_point(pointer))
		_text(p.x+26,p.y+43,"%02d   /   "%(i+1)+L.t(Run.PART[i/2]),22,ink,327)
		art.paint(self,(size-VIEW)*0.5,n,p+Vector2(69,112),87,[])
		_text(p.x+133,p.y+121,Run.DATA[n].name,29,WHITE,224)

func _draw() -> void:
	if not visible: return
	draw_set_transform((size-VIEW)*0.5)
	match page:
		HUB: _hub()
		OPTIONS: _options()
		LEVELS: _levels()
		INTERVAL: _interval()
		RESULT: _result()
		REWARD: _reward()
		SWAP: _swap()
	if page in [HUB,OPTIONS,LEVELS]: _leave()
	if flow.session.warning()!="": _text(139,1032,flow.session.warning(),21,GOLD,1576)
	draw_set_transform(Vector2.ZERO)
