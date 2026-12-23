extends "ArchiveScreen.gd"
const CampaignText := preload("res://src/ui/CampaignText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
var art := preload("res://src/ui/ModuleArt.gd").new()
const D := preload("res://src/build/Modules.gd").DATA
const Ordeals := preload("res://src/campaign/Ordeals.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const Logbook := preload("res://src/campaign/FlightLog.gd")
const Medal := preload("res://src/ui/SortieArt.gd")
const Plate := preload("res://src/ui/ModulePlate.gd")
const ICON := preload("res://src/render/FactionBadges.gd").BADGES
const Portrait := preload("Bestiary.gd")
const Art := preload("res://src/render/FleetArt.gd")
const Pennant := preload("res://src/ui/StrategyMarks.gd")
const TEAM_TABS := ["插件装配","阵营层数","编队成员"]
const TABS := ["插件装配","阵营层数","苦难选择","计分明细"]
const PER_PAGE := 6
const ROWS := 8

# Only for reading clear reports. Resuming a voyage uses the live loadout rules.
const RETIRED := {9:{"name":"明日舱单","tier":1,"tags":[12, 16]},
	12:{"name":"隔舱准线","tier":3,"tags":[5, 6]},
	21:{"name":"泊位留痕","tier":1,"tags":[15]},
	102:{"name":"掠险舷窗","tier":1,"tags":[11]},
	152:{"name":"签筒雷达","tier":4,"tags":[12]},
	13:{"name":"冬眠金库","tier":1,"tags":[13,16]},
	17:{"name":"拾火网","tier":2,"tags":[9]},
	25:{"name":"拟态甲片","tier":2,"tags":[8,10]},
	27:{"name":"疾时瓣","tier":2,"tags":[2,11]},
	49:{"name":"单星锁","tier":4,"tags":[6,12]},
	94:{"name":"重洋","tier":4,"tags":[14,10]},
	111:{"name":"银弧风帆","tier":3,"tags":[9,11]}}
const PRIOR_TAGS := {3:[2,7], 5:[4,11], 6:[5,14], 7:[12,7], 10:[3,9,11], 18:[8,10], 20:[1,11], 21:[12,15], 22:[13,16], 23:[11,10], 24:[5,17,6], 26:[13,15], 29:[14,11], 30:[5,6], 31:[10,11], 34:[3,7], 35:[4,11], 37:[7,13], 38:[2,7], 39:[4,11], 40:[12,13], 41:[17,10,7], 45:[5,10], 47:[1,16], 48:[2,11], 50:[11,13], 51:[5,6], 52:[2,7,10], 53:[1,11], 55:[3,6], 56:[10,11], 57:[8,15], 59:[12,6], 60:[4,11], 62:[0,10,12], 63:[1,11], 64:[2,7], 67:[5,6], 68:[0,10], 69:[1,11], 70:[13,16], 71:[3,9,13], 72:[0,10,13], 73:[15,16], 74:[17,7], 77:[3,6], 78:[4,9], 79:[5,10], 80:[0,11], 81:[8,13], 82:[16,14], 83:[7,16], 86:[8,11], 87:[11,10], 88:[2,7], 89:[5,6], 91:[1,11], 92:[0,10], 93:[4,9], 95:[2,10], 96:[0,6], 97:[4,9], 100:[8,11], 102:[8,11], 103:[2,7,10], 104:[3,6,9], 105:[4,9,11], 106:[5,10], 107:[0,10], 109:[2,10,6], 110:[8,10], 112:[14,16], 114:[1,11], 115:[14,16], 116:[3,9], 117:[9,11], 118:[14,16], 119:[14,10], 120:[4,9,6], 123:[13], 126:[6,7], 128:[0,11], 129:[4,9]}
const LEGACY_TAGS := {
	15:[7,6], 17:[9,17], 36:[12,6], 38:[2,7,6], 41:[17,10],
	58:[12,13], 84:[11,17], 101:[0,10], 114:[1,11,15],
}

class LegacyPacts extends P:
	func count_for(i: int) -> int:
		return pieces[i]

	func required(i: int, promotion := false) -> int:
		if i==SEAT and not promotion: return 2
		return super.required(i,promotion)-int(i<6 and pieces[SEAT]>=2)

var selected := 0
var page := 0
var section := 0
var extra := false
var mode: int = Run.Mode.STANDARD
var route: Array[Art] = []

func _ready() -> void:
	super()
	for i in Stats.BOSSES.size():
		var ship := Art.new()
		ship.hide()
		add_child(ship)
		route.append(ship)

func open(kind: int = Run.Mode.STANDARD) -> void:
	mode = kind
	super()
	select(0)

func close() -> void:
	super()
	if mode!=Run.Mode.STANDARD: flow.modes.options(mode,&"log")

func list() -> Array:
	return flow.session.profile(mode).records

func select(i: int) -> void:
	selected = clampi(i,0,maxi(0,list().size()-1))
	extra = false
	page = 0
	section = 0
	queue_redraw()

func current() -> Dictionary:
	var record: Dictionary = list()[selected]
	return record.endless if extra else record

static func legacy_build(record: Dictionary, build: Dictionary) -> bool:
	# A later endless sortie can update just its build on a pre-0.9 clear.
	return record.get("version","") in ["0.7.1","0.8.0"] and not build.has("honor_mask")

static func report_pacts(build: Dictionary, legacy: bool) -> P:
	var p := LegacyPacts.new() if legacy else P.new()
	p.pieces = build.pieces
	p.honor_mask = build.get("honor_mask",0x3f)
	return p

static func report_card(n: int, legacy: bool,prior := false) -> Dictionary:
	var source: Dictionary = RETIRED[n] if RETIRED.has(n) else D[n]
	if not legacy and not prior: return source
	var card := source.duplicate()
	card.tags = PRIOR_TAGS.get(n,card.tags)
	if n==82: card.tier = 6
	if legacy:
		card.tags = LEGACY_TAGS.get(n,card.tags)
		if n==28: card.tier = 2
	return card

func pages() -> int:
	if mode==Run.Mode.RUSH: return 1+current().get("previous",[]).size()
	if section<2 or (mode in [Run.Mode.STANDARD,Run.Mode.AUTO] and current().has("team")): return 1
	var entries: Array = current().history if section==2 else current().awards
	return maxi(1,ceili(entries.size()/float(ROWS)))

func choose(action: String) -> void:
	if list().is_empty(): return
	var j := action.get_slice(" ",1).to_int()
	match action.get_slice(" ",0):
		"select":
			if j!=selected: select(j)
		"mode":
			if list()[selected].get("endless",{}).is_empty() or extra==(j==1): return
			extra = j==1
			page = 0
		"panel":
			if j==section or j<0 or j>=_tabs(): return
			section = j
			page = 0
		"page": page = clampi(page+j,0,pages()-1)
	if flow: flow.lab.audio.notify("ui_page")

func _tabs() -> int:
	if mode==Run.Mode.RUSH: return 0
	if mode==Run.Mode.SURVIVAL: return 2 if list()[selected].has("build") else 0
	return TEAM_TABS.size() if list()[selected].has("team") else TABS.size()

func key_pressed(key: Key) -> void:
	if list().is_empty(): return
	match key:
		KEY_UP,KEY_DOWN:
			if list().size()>1: select(posmod(selected+(1 if key==KEY_DOWN else -1),list().size()))
		KEY_LEFT,KEY_RIGHT:
			if mode==Run.Mode.RUSH: choose("page 1" if key==KEY_RIGHT else "page -1")
			elif _tabs()>1: choose("panel %d"%posmod(section+(1 if key==KEY_RIGHT else -1),_tabs()))
		KEY_TAB: choose("mode %d"%int(not extra))
		KEY_PAGEUP,KEY_PAGEDOWN: choose("page 1" if key==KEY_PAGEDOWN else "page -1")

func _draw() -> void:
	if not visible: return
	var history := list()
	var attempt := mode in [Run.Mode.RUSH,Run.Mode.SURVIVAL]
	var summary := "" if history.is_empty() or attempt else L.t("累计通关 %d 次")%history.size()
	background("通关记录" if mode==Run.Mode.STANDARD else Run.Voyage.ROUTES[mode],summary)
	for ship in route: ship.hide()
	if history.is_empty():
		var p := Vector2(960,455)
		for i in 3:
			draw_arc(p,107+i*35,-2.8+0.34*i,2.6+0.34*i,92,Color(MINT,0.35-i*0.09),2,true)
		Medal.insignia(self,p,Color("7797ad"),false)
		text(0,691,"尚无记录" if attempt else "尚无通关记录",39,WHITE,1920,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var saved: Dictionary = history[selected]
	draw_history(history,saved)
	if attempt:
		_best(history[0].best)
		if mode==Run.Mode.RUSH: _trial(saved)
		else: _expedition(saved)
		_hints(history,saved)
		return
	var view := current()
	var legacy := legacy_build(saved,view.build)
	draw_report(saved,view)
	var tabs: Array = TEAM_TABS if saved.has("team") else TABS
	var pitch := 1292.0/tabs.size()
	for i in tabs.size(): tab(Rect2(566+i*pitch,309,pitch-11,59),"panel %d"%i,tabs[i],i==section)
	match section:
		0: modules(view.build,legacy)
		1: factions(view.build,legacy)
		2:
			if saved.has("team"): crew(view)
			else: contracts(view,legacy)
		3: score_rows(view.awards)
	_hints(history,saved)

func _hints(history: Array,saved: Dictionary) -> void:
	var controls := PackedStringArray()
	if history.size()>1: controls.append("上下键或滚轮  切换记录")
	if _tabs()>1: controls.append("左右键  切换详情")
	if not saved.get("endless",{}).is_empty(): controls.append("Tab  主航程与无尽")
	if pages()>1:
		if page>0: tab(Rect2(1392,939,139,53),"page -1","上一页")
		mid(Rect2(1531,939,174,53),"%d / %d"%[page+1,pages()],22)
		if page+1<pages(): tab(Rect2(1705,939,139,53),"page 1","下一页")
		controls.append("Page Up / Down  翻页")
	for i in controls.size(): controls[i] = L.t(controls[i])
	text(66,1043,"       ".join(controls),21,DIM)

func draw_history(history: Array,saved: Dictionary) -> void:
	var first := selected-selected%PER_PAGE
	var count := mini(PER_PAGE,history.size()-first)
	var stride := 84 if count>4 else 110
	for i in range(first,first+count):
		var item: Dictionary = history[i]
		var b := Rect2(66,170+(i-first)*stride,442,stride-9)
		var over := i!=selected and hot(b,"select %d"%i)
		registers.entry(b,MINT,i==selected,over)
		if mode in [Run.Mode.RUSH,Run.Mode.SURVIVAL]:
			_attempt_row(item,b)
			continue
		var score: int = item.endless.get("score",item.get("score",0))
		var plan: int = item.get("strategy",0)
		var y := b.get_center().y
		var start := 92
		if Run.Strategy.valid(plan):
			Pennant.paint(self,plan,Vector2(104,y),48,Color.WHITE,item.get("frame",0))
			start = 140
		text(start,y-7,item.date,19,DIM,213)
		text(355,y-7,"联机" if item.has("team") else Run.Voyage.LEVELS[item.get("difficulty",Run.Voyage.HARD)],19,MINT,126,HORIZONTAL_ALIGNMENT_RIGHT)
		if item.has("team"):
			text(start,y+24,"联机通关",22,WHITE,155)
		else: text(start,y+25,L.t("%d 分")%score,24,WHITE,189)
		var mark: String = L.t("无尽 %02d 波")%item.endless.wave if item.endless.size() else "主航程"
		if Run.Strategy.valid(plan): mark = Run.Strategy.CARDS[plan].name
		text(322,y+23,mark,20,GOLD,159,HORIZONTAL_ALIGNMENT_RIGHT)
	var grouped := history.size()>PER_PAGE
	if grouped:
		if first>0: tab(Rect2(66,948,128,48),"select %d"%(first-PER_PAGE),"上一组")
		mid(Rect2(192,948,190,48),"%d / %d"%[selected+1,history.size()],20,DIM)
		if first+PER_PAGE<history.size(): tab(Rect2(380,948,128,48),"select %d"%(first+PER_PAGE),"下一组")
	if mode in [Run.Mode.RUSH,Run.Mode.SURVIVAL]: return
	var top := 206+stride*count
	var available := (920 if grouped else 995)-top
	text(69,top,"主航程    /    首领航迹",21,DIM)
	draw_line(Vector2(302,top-7),Vector2(505,top-7),FRAME,1.5)
	# The same four ships stay visible in a compact grid for long lists.
	var compact := available<406
	var step := (available-14.0)/(2 if compact else 4)
	for i in mini(Run.Voyage.BOSS.size(),saved.bosses.size()):
		var key: String = saved.bosses[i]
		var cell := Vector2(66+(i%2)*222 if compact else 86,top+14+step*((i>>1 if compact else i)+0.5))
		var radius := minf(step*0.39,39 if compact else 72)
		var p := cell+Vector2(45 if compact else 89,0)
		var hue := GOLD if i==3 else MINT
		if not compact and i<3:
			draw_line(p+Vector2.DOWN*radius,p+Vector2.DOWN*(step-radius),Color(MINT,0.38),1.8,true)
		_portrait(i,key,p,radius,hue)
		var x := cell.x+(98 if compact else 195)
		text(x,p.y-8,L.t("第 %02d 波")%Run.Voyage.BOSS[i],19,DIM)
		text(x,p.y+23,Stats.ROWS[key][0],22 if compact else 28,GOLD if i==3 else WHITE)

func _portrait(i: int,key: String,p: Vector2,radius: float,hue: Color) -> void:
	var ship := route[i]
	var box: Rect2 = Portrait.FOOTPRINT[key]
	Chart.glow(self,p,Vector2.ONE*radius*1.6,Color(hue,0.17))
	draw_arc(p,radius,0,TAU,64,Color(hue,0.40),1.5,true)
	for side in 2: draw_arc(p,radius+4,side*PI-0.3,side*PI+0.3,11,hue,2,true)
	ship.visible = true
	ship.preview = key
	ship.preview_clock = 0.65
	ship.rotation = Portrait.ROTATE[key]
	ship.scale = Vector2.ONE*radius*1.68/maxf(box.size.x,box.size.y)
	ship.position = offset+p-box.get_center()*ship.scale
	ship.queue_redraw()

func _attempt_row(item: Dictionary,b: Rect2) -> void:
	var trial := mode==Run.Mode.RUSH
	var level: String = L.t("第 %d 轮")%_round(item) if trial else Run.Voyage.LEVELS[item.difficulty]
	var result := L.t("%d 连胜" if trial else "完成 %d 波")%item.cleared
	var y := b.get_center().y
	text(92,y-7,item.get("date",""),20,DIM,226)
	text(320,y-7,level,19,MINT,161,HORIZONTAL_ALIGNMENT_RIGHT)
	text(92,y+26,result,27,WHITE,237)
	if trial:
		text(319,y+24,Stats.caption(item.boss),21,GOLD,162,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		text(316,y+24,L.t("击败首领    %d")%item.bosses,21,GOLD,165,HORIZONTAL_ALIGNMENT_RIGHT)

func _best(best: Dictionary) -> void:
	var trial := mode==Run.Mode.RUSH
	var top := 750 if not trial else 817
	draw_line(Vector2(66,top-42),Vector2(505,top-42),FRAME,1.5)
	text(86,top,"最佳成绩",24,GOLD)
	if trial:
		text(86,top+70,L.t("%d 连胜")%best.get(Run.Voyage.NORMAL,0),46,WHITE,381)
		return
	for i in 3:
		var y := top+49+i*48
		text(86,y,Run.Voyage.LEVELS[i],22,DIM,180)
		text(261,y,L.t("完成 %d 波")%best[i] if best.has(i) else "-",23,WHITE,222,HORIZONTAL_ALIGNMENT_RIGHT)

static func _round(item: Dictionary) -> int:
	# The last boss may have ended the streak. A round contains at most one loss.
	return maxi(0,item.cleared-item.order.size()+1)/Stats.BOSSES.size()+1

func _trial(item: Dictionary) -> void:
	var fights: Dictionary = item if page==0 else item.previous[-page]
	var circuit := _round(item)-page
	var start := (circuit-1)*Stats.BOSSES.size()
	text(580,214,L.t("第 %d 轮")%circuit,37,WHITE)
	text(1334,212,L.t("击破 %d 位首领")%item.cleared,29,GOLD,481,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(566,247),Vector2(1849,247),FRAME,1.5)
	for i: int in fights.order.size():
		var y := 307+i*89
		var failed: bool = start+i>=item.cleared
		var tone := Color("ff987e") if failed else GOLD
		registers.etching(Rect2(566,y-40,1283,80),tone,false)
		text(602,y+9,"%02d"%(start+i+1),25,DIM,104)
		_portrait(i,fights.order[i],Vector2(768,y),36,tone)
		text(857,y+10,Stats.caption(fights.order[i]),29,WHITE,356)
		text(1250,y+9,L.t("护甲损失  %.1f")%fights.losses[i],24,DIM,275)
		text(1540,y+9,"战败" if failed else "已击破",25,tone,266,HORIZONTAL_ALIGNMENT_RIGHT)

func _expedition(item: Dictionary) -> void:
	text(578,224,L.t("完成 %d 波    ·    击破 %d 位首领")%[item.cleared,item.bosses],34,WHITE,1230)
	if not item.has("build"): return # Older reports only kept the two totals.
	for i in 2: tab(Rect2(566+i*646,302,634,60),"panel %d"%i,TABS[i],i==section)
	if section==0: modules(item.build,false)
	else: factions(item.build,false)

func draw_report(saved: Dictionary,view: Dictionary) -> void:
	var overtime: bool = not saved.endless.is_empty()
	if overtime:
		tab(Rect2(566,170,145,52),"mode 0","主航程",not extra)
		tab(Rect2(724,170,135,52),"mode 1","无尽",extra,GOLD)
	else:
		draw_set_transform(offset+Vector2(699,215),0.0,Vector2.ONE*0.77)
		Medal.insignia(self,Vector2.ZERO,GOLD,false)
		draw_set_transform(offset)
	var left := 886
	var label := "总分" if extra else "通关"
	if saved.has("team"):
		text(left,198,"联机通关",20,DIM)
		text(left,246,L.t("出战至第 %d 波")%saved.last_wave,28,GOLD,292)
	else:
		text(left,198,label,20,DIM)
		text(left,246,L.t("%d 分")%view.score,36 if view.score<1000000000 else 21,GOLD,292)
	if overtime:
		text(566,268,L.t("无尽 +%d 分")%(view.score-saved.score) if extra else L.t("总分 %d 分")%saved.endless.score,21,DIM,313)
	var captions := ["累计输出","承伤","击破首领" if extra else "剩余救援"]
	var values := [str(view.dealt),"%.1f"%view.taken,str(view.bosses if extra else saved.get("rescues",0))]
	if saved.has("team"):
		captions[0] = "最终首领伤害"
		captions[1] = "编队人数"
		values[1] = str(saved.team.size())
		for member: Dictionary in saved.team:
			if member.self: values[0] = str(member.damage)
	if not extra and saved.has("defense"):
		captions[2] = "防线强度"
		values[2] = str(saved.defense)
		if Run.Strategy.valid(saved.get("strategy",0)): values[2] += " / %d"%Run.Strategy.limit(saved.strategy)
	for i in 3:
		var x := 1214+i*222
		draw_line(Vector2(x-24,181),Vector2(x-24,248),FRAME,1.5)
		text(x,198,captions[i],20,DIM)
		text(x,246,values[i],30 if values[i].length()<11 else 17,WHITE,207)
	var plan: int = saved.get("strategy",0)
	if Run.Strategy.valid(plan):
		Pennant.paint(self,plan,Vector2(1214,280),39,Color.WHITE,saved.get("frame",0))
		text(1246,288,L.fmt("局前策略    %s",[Run.Strategy.CARDS[plan].name]),21,WHITE,504)
	if extra: text(left,281,L.t("无尽   /   第 %d 波")%view.wave,20,MINT)

# Added emblems stay with their name when a heavily modified module wraps.
static func tag_layout(words: PackedStringArray,span := 489) -> Dictionary:
	var points := PackedVector2Array()
	for font_size: int in [20,17,16,15,14,13,12]:
		points.clear()
		var x := 0.0
		var row := 0
		for word in words:
			var width := EffectText.text_width(word,font_size)
			if x+width>span:
				x = 0.0
				row += 1
			points.append(Vector2(x,row*21))
			x += width+font_size*0.8
		if row==0 or (row==1 and font_size<=17):
			return {"points":points,"size":font_size,"double":row>0}
	return {"points":points,"size":12,"double":true}

func modules(build: Dictionary, legacy: bool) -> void:
	var p := report_pacts(build,legacy)
	for i in 8:
		var slot: Dictionary = build.slots[i]
		var x := 672+(i%2)*591
		var y := 398+(i>>1)*113
		var b := Rect2(x,y,578,100)
		if i%2==0: text(566,y+59,Run.PART[i>>1],22,DIM,100)
		if slot.is_empty():
			panel(b,BG)
			draw_line(b.get_center()-Vector2(16,0),b.get_center()+Vector2(16,0),FRAME,2)
			continue
		var card := report_card(slot.id,legacy,not list()[selected].has("strategy"))
		var tone := art.fleet(card.tags,art.NEUTRAL)
		Plate.bevel(self,b,tone,card.tier,false,slot.elite)
		art.paint(self,offset,slot.id,Vector2(x+60,y+50),72,card.tags,card.tier)
		var badges: Array = card.tags.duplicate()
		badges.append_array(slot.get("added",[]))
		var hovered := b.has_point(pointer)
		var words := PackedStringArray()
		var layout := {}
		if hovered:
			for j in badges.size():
				words.append(("+" if j>=card.tags.size() else "")+L.t(P.NAMES[badges[j]]))
			layout = tag_layout(words,445)
		var y1 := y+(36 if hovered and layout.double else 45)
		text(x+115,y1,card.name,26,GOLD if slot.elite else WHITE,293)
		art.Marks.rank(self,card.tier,Vector2(x+529,y1-10),23)
		if slot.elite: text(x+410,y1,"精锐",20,GOLD,87,HORIZONTAL_ALIGNMENT_RIGHT)
		if hovered:
			for j in badges.size():
				var t: int = badges[j]
				var at: Vector2 = Vector2(x+115,y+(60 if layout.double else 78))+layout.points[j]
				text(at.x,at.y,words[j],layout.size,Color(EffectText.ACCENT[t]) if p.active(t) else DIM)
		else:
			var dx := 115.0
			for j in badges.size():
				var t: int = badges[j]
				if j==card.tags.size():
					text(x+dx,y+81,"+",21,MINT)
					dx += 23
				draw_texture_rect(ICON[t],Rect2(x+dx,y+54,33,33),false,Color(EffectText.ACCENT[t]) if p.active(t) else DIM)
				dx += 42
	if mode==Run.Mode.SURVIVAL: return
	cargo_rack(build.cargo,legacy)
	text(566,1003,"主阵营",22,GOLD)
	var left := 663
	for t in 6:
		if not p.active(t): continue
		var tone := Color(EffectText.ACCENT[t])
		draw_texture_rect(ICON[t],Rect2(left,975,34,34),false,tone)
		text(left+40,1001,L.fmt("%s  %d 层",[P.NAMES[t],build.layers[t]]),20,tone,154)
		left += 198
	if left==663: text(left,1003,"未激活",20,DIM)

func cargo_rack(cargo: Array, legacy: bool) -> void:
	text(566,892,"货舱",22,GOLD)
	text(566,929,"%d / 10"%(10-cargo.count({})),20,DIM)
	for i in 10:
		var slot: Dictionary = cargo[i]
		var b := Rect2(655+i%5*239,854+55*int(i/5.0),231,45)
		if slot.is_empty():
			Chart.plate(self,b,BG,FRAME,8)
			draw_line(b.get_center()-Vector2(11,0),b.get_center()+Vector2(11,0),FRAME,2)
			continue
		var card := report_card(slot.id,legacy,not list()[selected].has("strategy"))
		var tone := art.fleet(card.tags,art.NEUTRAL)
		Chart.plate(self,b,SURFACE.lerp(tone,0.04),GOLD if slot.elite else FRAME.lerp(tone,0.36),8)
		art.paint(self,offset,slot.id,b.position+Vector2(29,22),43,card.tags,card.tier)
		text(b.position.x+59,b.position.y+30,card.name,20,GOLD if slot.elite else WHITE,161)

func factions(build: Dictionary, legacy: bool) -> void:
	var p := report_pacts(build,legacy)
	var index := 0
	for t in 18:
		if mode==Run.Mode.SURVIVAL and not p.active(t): continue
		var x := 566+(index%3)*431
		var y := 400+(index/3)*96
		index += 1
		var lit := p.active(t)
		var tone := Color(EffectText.ACCENT[t])
		var ink := tone if lit else DIM
		var b := Rect2(x,y,414,84)
		registers.etching(b,tone if lit else Color("3d5162"),p.advanced(t))
		if p.advanced(t): Chart.glow(self,Vector2(x+46,y+42),Vector2.ONE*65,Color(tone,0.19))
		draw_texture_rect(ICON[t],Rect2(x+18,y+14,56,56),false,ink if lit else Color(ink,0.53))
		var hover := b.has_point(pointer)
		if not hover and not lit and not p.count_for(t) and not build.layers[t]:
			text(x+89,y+51,P.NAMES[t],24,DIM,272)
			continue
		var count := L.t("%d 件")%p.count_for(t) if mode!=Run.Mode.SURVIVAL else ""
		if hover:
			var note := "进阶" if p.advanced(t) else ("激活" if lit else "未激活")
			count = L.t(note) if count.is_empty() else L.fmt("%d 件    %s",[p.count_for(t),note])
		text(x+89,y+(51 if count.is_empty() else 36),P.NAMES[t],24,ink,191)
		if count: text(x+89,y+66,count,19,WHITE if lit else DIM,190)
		if lit:
			var mark := Vector2(x+70,y+61)
			draw_circle(mark,14,BG)
			if p.advanced(t):
				for dy in 2:
					var tip := mark+Vector2(0,dy*7-7)
					draw_polyline(PackedVector2Array([tip+Vector2(-8,6),tip,tip+Vector2(8,6)]),GOLD,2.5,true)
			else: Chart.check_mark(self,mark,MINT)
		var layers := "不叠层" if t in [P.SEAT,P.SOLO] else L.t("%d 层")%build.layers[t]
		text(x+216,y+53,layers,24,WHITE if lit else DIM,172,HORIZONTAL_ALIGNMENT_RIGHT)
	if index==0: text(582,454,"尚未激活阵营",24,DIM)

func contracts(view: Dictionary, legacy: bool) -> void:
	var entries: Array = view.history
	if not entries.size(): text(566,454,"尚未选择无尽苦难" if extra else "尚未选择苦难",24,DIM)
	for j in range(page*ROWS,mini((page+1)*ROWS,entries.size())):
		var c: Dictionary = entries[j]
		var name := L.fmt("%s %s",[Ordeals.KINDS[c.kind],["I","II","III"][c.grade]])
		if extra:
			var y := 393+66*(j%ROWS)
			registers.etching(Rect2(566,y,1283,58),Color("607c8e"),false)
			text(585,y+38,L.t("第 %d 波")%c.endless,21,DIM)
			text(715,y+38,name,21,GOLD)
			text(884,y+38,CampaignText.ordeal(c),20)
			text(1272,y+38,L.t("已激活阵营 +%d 层")%c.layers,19,MINT,350)
			text(1625,y+38,L.t("分数 +%d%%")%c.score,20,WHITE,197,HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		var y := 396+j*183
		var n: int = c.get("recipient",c.id) if c.id==Run.TRANSFER else c.id
		var card := report_card(n,legacy,not list()[selected].has("strategy"))
		var tone := art.fleet(card.tags,art.NEUTRAL)
		var reward: String = L.t(card.name)
		if c.id==Run.TRANSFER: reward += " + "+L.t(P.NAMES[c.tag])
		registers.etching(Rect2(566,y,1283,164),tone,false)
		var edge := Color("efa78e")
		for i in int(c.grade)+1:
			var point := Vector2(598+i*11,y+22)
			draw_line(point,point+Vector2(-7,17),edge,5,true)
		text(644,y+39,L.t("第 %02d 波")%c.wave,21,DIM)
		text(592,y+84,name,27,edge)
		text(592,y+128,CampaignText.ordeal(c),23,WHITE)
		draw_line(Vector2(1021,y+22),Vector2(1021,y+142),FRAME,1.5)
		Plate.dial(self,Vector2(1138,y+82),59,tone)
		art.paint(self,offset,n,Vector2(1138,y+82),84,card.tags,card.tier)
		text(1260,y+43,"转职追加" if c.id==Run.TRANSFER else L.t("%s 阶插件")%L.ROMAN[card.tier],19,DIM)
		text(1260,y+87,reward,24 if EffectText.text_width(reward,24)<=313 else 20,tone,313)
		text(1260,y+125,L.t("资金 +%d")%c.funds,21,MINT)
		text(1500,y+73,L.t("本次计分  × %s")%Logbook.multiplier(1.0+c.score/100.0),24,GOLD,316,HORIZONTAL_ALIGNMENT_RIGHT)
		# Read the actual next receipt. Each bonus applies after the boss.
		for award: Dictionary in view.awards:
			if award.wave==c.wave+1:
				text(1500,y+116,L.fmt("第 %02d 波起  × %s",[award.wave,Logbook.multiplier(award.rate)]),20,DIM,316,HORIZONTAL_ALIGNMENT_RIGHT)
				break

	if not extra and not entries.is_empty():
		var base := 0
		for a: Dictionary in view.awards: base += roundi(a.base)
		draw_line(Vector2(566,949),Vector2(1849,949),FRAME,1.5)
		text(588,994,L.t("各波基础分合计    %d 分")%base,22,DIM)
		text(1050,994,L.t("倍率加分    +%d 分")%(view.score-base),22,MINT)
		text(1490,994,L.t("通关    %d 分")%view.score,24,GOLD,327,HORIZONTAL_ALIGNMENT_RIGHT)

func crew(view: Dictionary) -> void:
	for i: int in view.team.size():
		var entry: Dictionary = view.team[i]
		var y := 402+131*i
		var tone := GOLD if entry.self else MINT
		registers.etching(Rect2(566,y,1283,116),tone,entry.self)
		Pennant.paint(self,entry.strategy,Vector2(632,y+57),82,Color.WHITE,entry.frame)
		text(698,y+48,entry.name,24,WHITE,324)
		text(698,y+85,Run.Strategy.CARDS[entry.strategy].name if Run.Strategy.valid(entry.strategy) else "已退役策略",22,tone,324)
		text(1074,y+44,"防线强度",20,DIM)
		text(1074,y+85,"%d / %d"%[entry.life,Run.Strategy.limit(entry.strategy)],26,WHITE)
		text(1356,y+44,"最终首领伤害",20,DIM,400)
		text(1356,y+85,str(entry.damage),26,WHITE)

func score_rows(entries: Array) -> void:
	if not entries.size(): text(566,454,"击破无尽首领后获得分数",24,DIM)
	for j in range(page*ROWS,mini((page+1)*ROWS,entries.size())):
		var c: Dictionary = entries[j]
		var y := 393+66*(j%ROWS)
		var boss: bool = c.boss!=""
		registers.etching(Rect2(566,y,1283,58),GOLD if boss else Color("435970"),boss)
		if boss: Chart.flare(self,Vector2(741,y+30),12,GOLD)
		text(585,y+38,L.t("第 %02d 波")%(c.endless if extra else c.wave),21,GOLD if boss else DIM)
		var label: String = Stats.ROWS[c.boss][0] if c.boss!="" else Run.Voyage.NAMES[c.wave]
		text(774,y+38,label,22,WHITE)
		text(1093,y+38,L.fmt("基础 %s    × %s",[String.num(c.base,4),Logbook.multiplier(c.rate)]),20,DIM,445)
		text(1450,y+38,L.t("+%d 分")%c.points,24,MINT,369,HORIZONTAL_ALIGNMENT_RIGHT)
