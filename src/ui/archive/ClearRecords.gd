extends "ArchiveScreen.gd"

const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
var art := preload("res://src/ui/ModuleArt.gd").new()
const D := preload("res://src/build/Modules.gd").DATA
const Ordeals := preload("res://src/campaign/Ordeals.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const Logbook := preload("res://src/campaign/FlightLog.gd")
const Medal := preload("res://src/ui/SortieArt.gd")
const Plate := preload("res://src/ui/ModulePlate.gd")
const ICON := preload("res://src/build/Modules.gd").BADGES
const Portrait := preload("Bestiary.gd")
const Art := preload("res://src/render/FleetArt.gd")
const TABS := ["插件装配","阵营层数","苦难选择","计分明细"]
const PER_PAGE := 6
const ROWS := 8
var selected := 0
var page := 0
var section := 0
var extra := false
var route: Array[Art] = []

func _ready() -> void:
	super()
	for i in Run.Voyage.BOSS.size():
		var ship := Art.new()
		ship.hide()
		add_child(ship)
		route.append(ship)

func open() -> void:
	super()
	select(0)

func list() -> Array:
	return flow.session.archive.records

func select(i: int) -> void:
	selected = clampi(i,0,maxi(0,list().size()-1))
	extra = false
	page = 0
	section = 0
	queue_redraw()

func current() -> Dictionary:
	var record: Dictionary = list()[selected]
	return record.endless if extra else record

func pages() -> int:
	if section<2: return 1
	var entries: Array = current().history if section==2 else current().awards
	return maxi(1,ceili(entries.size()/float(ROWS)))

func choose(action: String) -> void:
	if list().is_empty(): return
	var j := action.get_slice(" ",1).to_int()
	match action.get_slice(" ",0):
		"select":
			if j!=selected: select(j)
		"mode":
			if list()[selected].endless.is_empty() or extra==(j==1): return
			extra = j==1
			page = 0
		"panel":
			if j==section: return
			section = j
			page = 0
		"page": page = clampi(page+j,0,pages()-1)
	if flow: flow.lab.audio.notify("ui_page")

func key_pressed(key: Key) -> void:
	if list().is_empty(): return
	match key:
		KEY_UP,KEY_DOWN:
			if list().size()>1: select(posmod(selected+(1 if key==KEY_DOWN else -1),list().size()))
		KEY_LEFT,KEY_RIGHT: choose("panel %d"%posmod(section+(1 if key==KEY_RIGHT else -1),TABS.size()))
		KEY_TAB: choose("mode %d"%int(not extra))
		KEY_PAGEUP,KEY_PAGEDOWN: choose("page 1" if key==KEY_PAGEDOWN else "page -1")

func _draw() -> void:
	if not visible: return
	var history := list()
	background("通关记录",L.t("本版本    /    已通关 %d 次")%history.size())
	for ship in route: ship.hide()
	if history.is_empty():
		var p := Vector2(960,455)
		for i in 3:
			draw_arc(p,107+i*35,-2.8+0.34*i,2.6+0.34*i,92,Color(MINT,0.35-i*0.09),2,true)
		Medal.insignia(self,p,Color("7797ad"),false)
		text(0,691,"尚无通关记录",39,WHITE,1920,HORIZONTAL_ALIGNMENT_CENTER)
		text(0,755,"击败第 15 波首领后，将在此保存通关时的装配与得分。",24,DIM,1920,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var saved: Dictionary = history[selected]
	var view := current()
	draw_history(history,saved)
	draw_report(saved,view)
	for i in 4: tab(Rect2(566+i*323,309,312,59),"panel %d"%i,TABS[i],i==section)
	match section:
		0: modules(view.build)
		1: factions(view.build)
		2: contracts(view)
		3: score_rows(view.awards)
	var controls := PackedStringArray()
	if history.size()>1: controls.append("上下键或滚轮  切换记录")
	controls.append("左右键  切换详情")
	if not saved.endless.is_empty(): controls.append("Tab  主航程与无尽")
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
		var score: int = item.endless.get("score",item.score)
		text(92,b.get_center().y-7,item.date,20,DIM)
		text(312,b.get_center().y-7,Run.Voyage.LEVELS[item.get("difficulty",Run.Voyage.HARD)],19,MINT,169,HORIZONTAL_ALIGNMENT_RIGHT)
		text(92,b.get_center().y+26,L.t("%d 分")%score,28 if score<1000000000 else 19,WHITE,254)
		text(296,b.get_center().y+23,L.t("无尽 %02d 波")%item.endless.wave if item.endless.size() else "主航程",20,GOLD,185,HORIZONTAL_ALIGNMENT_RIGHT)
	var grouped := history.size()>PER_PAGE
	if grouped:
		if first>0: tab(Rect2(66,948,128,48),"select %d"%(first-PER_PAGE),"上一组")
		mid(Rect2(192,948,190,48),"%d / %d"%[selected+1,history.size()],20,DIM)
		if first+PER_PAGE<history.size(): tab(Rect2(380,948,128,48),"select %d"%(first+PER_PAGE),"下一组")
	var top := 206+stride*count
	var available := (920 if grouped else 995)-top
	text(69,top,"主航程    /    首领航迹",21,DIM)
	draw_line(Vector2(302,top-7),Vector2(505,top-7),FRAME,1.5)
	# The same four ships stay visible in a compact grid for long lists.
	var compact := available<406
	var step := (available-14.0)/(2 if compact else 4)
	for i in mini(route.size(),saved.bosses.size()):
		var key: String = saved.bosses[i]
		var cell := Vector2(66+(i%2)*222 if compact else 86,top+14+step*((i>>1 if compact else i)+0.5))
		var radius := minf(step*0.39,39 if compact else 72)
		var p := cell+Vector2(45 if compact else 89,0)
		var ship := route[i]
		var box: Rect2 = Portrait.FOOTPRINT[key]
		var hue := GOLD if i==3 else MINT
		if not compact and i<3:
			draw_line(p+Vector2.DOWN*radius,p+Vector2.DOWN*(step-radius),Color(MINT,0.38),1.8,true)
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
		var x := cell.x+(98 if compact else 195)
		text(x,p.y-8,L.t("第 %02d 波")%Run.Voyage.BOSS[i],19,DIM)
		text(x,p.y+23,Stats.ROWS[key][0],22 if compact else 28,GOLD if i==3 else WHITE)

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
	text(left,198,label,20,DIM)
	text(left,246,L.t("%d 分")%view.score,36 if view.score<1000000000 else 21,GOLD,292)
	if overtime:
		text(566,268,L.t("无尽 +%d 分")%(view.score-saved.score) if extra else L.t("总分 %d 分")%saved.endless.score,21,DIM,313)
	var captions := ["累计输出","承伤","击破首领" if extra else "剩余救援"]
	var values := [str(view.dealt),"%.1f"%view.taken,str(view.bosses if extra else saved.rescues)]
	for i in 3:
		var x := 1214+i*222
		draw_line(Vector2(x-24,181),Vector2(x-24,248),FRAME,1.5)
		text(x,198,captions[i],20,DIM)
		text(x,246,values[i],30 if values[i].length()<11 else 17,WHITE,207)
	if extra: text(left,281,L.t("无尽   /   第 %d 波")%view.wave,20,MINT)

# Added emblems stay with their name when a heavily modified module wraps.
static func tag_layout(words: PackedStringArray) -> Dictionary:
	var points := PackedVector2Array()
	for font_size: int in [20,17,16,15,14,13,12]:
		points.clear()
		var x := 0.0
		var row := 0
		for word in words:
			var width := EffectText.text_width(word,font_size)
			if x+width>489:
				x = 0.0
				row += 1
			points.append(Vector2(x,row*21))
			x += width+font_size*0.8
		if row==0 or (row==1 and font_size<=17):
			return {"points":points,"size":font_size,"double":row>0}
	return {"points":points,"size":12,"double":true}

func modules(build: Dictionary) -> void:
	var p := P.new()
	p.pieces = build.pieces
	p.honor_mask = build.get("honor_mask",0x3f)
	for i in 8:
		var slot: Dictionary = build.slots[i]
		var x := 566+(i%2)*645
		var y := 398+(i>>1)*113
		var b := Rect2(x,y,630,100)
		var part: String = L.t(Run.PART[i>>1])+" %d"%(1+i%2)
		if slot.is_empty():
			panel(b,BG)
			text(x+30,y+59,part,21,DIM)
			text(x+147,y+59,"空槽",22,FRAME.lerp(DIM,0.6))
			continue
		var card: Dictionary = D[slot.id]
		var tone := art.fleet(card.tags,art.NEUTRAL)
		Plate.bevel(self,b,tone,card.tier,false,slot.elite)
		art.paint(self,offset,slot.id,Vector2(x+60,y+50),72,card.tags)
		var badges: Array = card.tags.duplicate()
		badges.append_array(slot.get("added",[]))
		var words := PackedStringArray()
		for j in badges.size():
			words.append(("+" if j>=card.tags.size() else "")+L.t(P.NAMES[badges[j]]))
		var layout := tag_layout(words)
		var y1 := y+(36 if layout.double else 45)
		text(x+115,y1,part,20,DIM)
		text(x+205,y1,card.name,26,GOLD if slot.elite else WHITE)
		text(x+440,y1,L.fmt("%d 阶    %s",[card.tier,"精锐" if slot.elite else "普通"]),20,GOLD if slot.elite else DIM,158,HORIZONTAL_ALIGNMENT_RIGHT)
		for j in badges.size():
			var t: int = badges[j]
			var at: Vector2 = Vector2(x+115,y+(60 if layout.double else 78))+layout.points[j]
			text(at.x,at.y,words[j],layout.size,Color(EffectText.ACCENT[t]) if p.active(t) else DIM)
	cargo_rack(build.cargo)
	text(566,1003,"主阵营",22,GOLD)
	var left := 663
	for t in 6:
		if not p.active(t): continue
		var tone := Color(EffectText.ACCENT[t])
		draw_texture_rect(ICON[t],Rect2(left,975,34,34),false,tone)
		text(left+40,1001,L.fmt("%s  %d 层",[P.NAMES[t],build.layers[t]]),20,tone,154)
		left += 198
	if left==663: text(left,1003,"未激活",20,DIM)

func cargo_rack(cargo: Array) -> void:
	text(566,892,"货舱",22,GOLD)
	text(566,929,"%d / 10"%(10-cargo.count({})),20,DIM)
	for i in 10:
		var slot: Dictionary = cargo[i]
		var b := Rect2(655+i%5*239,854+55*int(i/5.0),231,45)
		if slot.is_empty():
			Chart.plate(self,b,BG,FRAME,8)
			draw_line(b.get_center()-Vector2(11,0),b.get_center()+Vector2(11,0),FRAME,2)
			continue
		var card: Dictionary = D[slot.id]
		var tone := art.fleet(card.tags,art.NEUTRAL)
		Chart.plate(self,b,SURFACE.lerp(tone,0.04),GOLD if slot.elite else FRAME.lerp(tone,0.36),8)
		art.paint(self,offset,slot.id,b.position+Vector2(29,22),43,card.tags)
		text(b.position.x+59,b.position.y+30,card.name,20,GOLD if slot.elite else WHITE,161)

func factions(build: Dictionary) -> void:
	var p := P.new()
	p.pieces = build.pieces
	p.honor_mask = build.get("honor_mask",0x3f)
	for t in 18:
		var x := 566+(t%3)*431
		var y := 400+int(t/3.0)*96
		var lit := p.active(t)
		var tone := Color(EffectText.ACCENT[t])
		var ink := tone if lit else DIM
		var b := Rect2(x,y,414,84)
		registers.etching(b,tone if lit else Color("3d5162"),p.advanced(t))
		if p.advanced(t): Chart.glow(self,Vector2(x+46,y+42),Vector2.ONE*65,Color(tone,0.19))
		draw_texture_rect(ICON[t],Rect2(x+18,y+14,56,56),false,ink if lit else Color(ink,0.53))
		text(x+89,y+36,P.NAMES[t],24,ink)
		var note := "进阶" if p.advanced(t) else ("激活" if lit else "未激活")
		text(x+89,y+66,L.fmt("%d 件    %s",[p.count_for(t),note]),19,WHITE if lit else DIM)
		var layers := "不叠层" if t in [P.SEAT,P.SOLO] else L.t("%d 层")%build.layers[t]
		text(x+216,y+53,layers,24,WHITE if lit else DIM,172,HORIZONTAL_ALIGNMENT_RIGHT)

func contracts(view: Dictionary) -> void:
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
			text(884,y+38,Ordeals.text(c),20)
			text(1272,y+38,L.t("已激活阵营 +%d 层")%c.layers,19,MINT,350)
			text(1625,y+38,L.t("分数 +%d%%")%c.score,20,WHITE,197,HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		var y := 396+j*183
		var n: int = c.recipient if c.id==Run.TRANSFER else c.id
		var card: Dictionary = D[n]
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
		text(592,y+128,Ordeals.text(c),23,WHITE)
		draw_line(Vector2(1021,y+22),Vector2(1021,y+142),FRAME,1.5)
		Plate.dial(self,Vector2(1138,y+82),59,tone)
		art.paint(self,offset,n,Vector2(1138,y+82),84,card.tags)
		text(1260,y+43,"转职追加" if c.id==Run.TRANSFER else L.t("%d 阶插件")%card.tier,19,DIM)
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
