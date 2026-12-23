extends RefCounted
const CampaignText := preload("res://src/ui/CampaignText.gd")

const L := preload("FlightText.gd")
const Chart := preload("StarChart.gd")
const Crest := preload("StrategyMarks.gd")
const Forecast := preload("DockForecast.gd")
const Sheet := preload("StrategyPanel.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA
const WHITE := Chart.WHITE
const MINT := Chart.MINT
const DIM := Chart.DIM
const GOLD := Chart.GOLD
const BAR := Rect2(783,10,212,69)
const APPLY := Rect2(1226,854,361,72)
const PAGE := 10
const DOUBLE := Run.Orders.DOUBLE
var preview := ""
var rows := []
var pick := []
var first := -1
var page := 0
var cursor := -1

static func active(r: Run) -> bool:
	return r.actions.preview().active and not r.tactics.get("flipped",false)

static func header(c: Variant) -> void:
	var r: Run = c.r
	var id := r.strategy
	if r.actions.preview().is_empty(): return
	var hue := Crest.color(id)
	var hot: bool = not c.read_only and c.zone(BAR,"strategy")
	var options := r.actions.options() if not c.read_only else []
	var chosen := r.actions.assignment() in options
	var live := options.size()>0 and not chosen
	Chart.control(c,BAR,hue,live or chosen,hot)
	var pos := BAR.position
	Crest.paint(c,id,pos+Vector2(37,33),58,Color.WHITE,r.tactics.get("frame",0))
	c.label(pos.x+76,pos.y+29,r.actions.preview().name,21,WHITE,127)
	var line := "局前策略" if c.read_only else r.actions.status(options)
	c.label(pos.x+76,pos.y+55,line,17,hue if live or chosen else DIM,125)
	if live: Chart.flare(c,pos+Vector2(199,12),6,hue)

func open(r: Run) -> void:
	first = -1
	page = 0
	cursor = -1
	pick = r.actions.eligible()
	if pick.size()==2 and r.strategy in DOUBLE: first = pick[0]
	_update(r)

func _update(r: Run) -> void:
	rows.clear()
	for a: Array in r.actions.options():
		if r.strategy not in DOUBLE:
			rows.append(a)
		elif first>=0:
			if a[0]==first: rows.append(a)
		elif [a[0]] not in rows: rows.append([a[0]])
	cursor = rows.find(pick)
	page = maxi(0,cursor/PAGE)
	preview = _forecast(r)

func _step(r: Run,index: int) -> void:
	if index<0 or index>=rows.size(): return
	cursor = index
	page = index/PAGE
	if r.strategy in DOUBLE and first<0:
		first = rows[cursor][0]
		pick = []
		_update(r)
	else:
		pick = rows[cursor].duplicate()
		preview = _forecast(r)

func _back(r: Run) -> void:
	pick = []
	first = -1
	_update(r)

func key(c: Variant,code: Key) -> bool:
	if code==KEY_ESCAPE:
		c.execute("order_back" if first>=0 else "close")
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and rows.size():
		var stride := 1 if code in [KEY_LEFT,KEY_RIGHT] else 2
		var index := cursor+(-stride if code in [KEY_LEFT,KEY_UP] else stride)
		cursor = posmod(index,rows.size()) if cursor>=0 else 0
		page = cursor/PAGE
		if first>=0 or c.r.strategy not in DOUBLE: pick = rows[cursor].duplicate()
		preview = _forecast(c.r)
		c.flow.lab.audio.notify("ui_detent")
		c.queue_redraw()
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		if cursor>=0 and pick.is_empty(): c.execute("order_pick %d"%cursor)
		elif not pick.is_empty(): c.execute("order_apply")
	return true

func _fire(c: Variant) -> bool:
	var r: Run = c.r
	if pick.is_empty() or pick==r.actions.eligible(): return false
	var prior := r.p.layers.duplicate()
	var original := r.at(pick[0])
	var empty := r.space()
	if not r.use_strategy(pick): return false
	var hue := Crest.color(r.strategy)
	var origin := BAR.position+Vector2(36,36)
	var notes := PackedStringArray([L.t(r.actions.preview().name)])
	var layer_gains := PackedStringArray()
	for t in P.NAMES.size():
		var delta := r.p.layers[t]-prior[t]
		if delta>0: layer_gains.append(L.t(P.NAMES[t])+" +%d"%delta)
	if r.actions.preview().targets==&"shelf":
		var j: int = pick[1]
		c.offer = j
		c.selected = -1
		c.lights.send(origin,c.offer_center(j,r.offers.size()),hue)
		c.lights.stock(c.offer_rect(j,r.offers.size()))
		notes.append(L.fmt("已上架 %s",[D[r.offers[j]].name]))
	else:
		for slot: int in pick:
			c.lights.send(origin,c.slot_rect(slot).get_center(),hue)
		if r.actions.preview().hook==&"copy" and empty>=8 and r.at(empty)==original:
			c.lights.deliver(c.slot_rect(empty))
		if r.actions.preview().targets==&"shield":
			c.lights.deliver(c.slot_rect(pick[0]))
			c.selected = pick[0] if r.at(pick[0]) else -1
			c.offer = -1
		if r.strategy in Run.Orders.INSTANT:
			notes.append(L.t(r.note))
		else:
			var names := PackedStringArray()
			for slot: int in pick: names.append(L.t(D[r.at(slot)].name))
			notes.append(L.t("已指定")+"  "+L.list(names))
	if layer_gains.size(): notes.append(L.list(layer_gains))
	r.note = "    ·    ".join(notes)
	c.flow.lab.audio.notify("ui_clasp",1.19)
	return true

func action(c: Variant,op: String,j: int) -> void:
	var r: Run = c.r
	if r.actions.preview().is_empty() or c.read_only or not r.pending.is_empty(): return
	if op=="strategy":
		open(r)
		c.flow.lab.audio.notify("ui_page")
	elif c.modal!="局前策略": return
	else:
		match op:
			"order_pick":
				_step(r,j)
				c.flow.lab.audio.notify("ui_detent")
			"order_page":
				var next := clampi(page+j,0,maxi(0,(rows.size()-1)/PAGE))
				if next==page: return
				page = next
				pick = []
				cursor = -1
				preview = ""
				c.flow.lab.audio.notify("ui_page")
			"order_back": _back(r)
			"order_clear":
				r.actions.reset_assignment()
				r.note = L.t("已取消指定")
				c.modal = ""
				return
			"order_apply":
				if _fire(c): c.modal = ""
				else: open(r)
				return
	c.modal = "局前策略"

func _status(r: Run) -> String:
	if r.actions.blocked(r.strategy): return L.t("本局该大阵营受限，无法凑齐 6 件。")
	var a := r.actions.assignment()
	var target: int = r.actions.faction(r.strategy)
	if target>=0:
		var text := L.fmt("%s    %d / 6 件",[P.NAMES[target],r.p.count_for(target)])
		if r.tactics.get("flipped",false): text += "    ·    "+L.t(r.actions.status(rows))
		return text
	match r.actions.preview().hook:
		&"veterans": return L.t("本局剩余 %d 次")%r.actions.remaining_training()
		&"graduate":
			if r.tactics.get("graduate",false): return L.t("已结业")
			for item: Dictionary in r.slots:
				if item.get("pupil",false): return L.t(D[item.id].name)+"    "+L.t("已完成 %d / 3 港")%r.tactics.get("lessons",0)
		&"cross": return L.t("初始超频能量 +%d")%r.actions.cross_charge()
		&"firepower": return L.t("主炮直击伤害 +%d%%")%roundi(100*r.actions.direct_bonus())
		&"trade":
			if r.events.has("discount"): return L.fmt("已卖出 %s，优惠待用",[D[r.events.discount].name])
	if not a.is_empty() and a not in r.actions.options(): return L.t("配装已变动，请重新指定。")
	var status := r.actions.status(rows)
	return "" if status in ["可发动","可指定"] else L.t(status)

func _summary(c: Variant,r: Run) -> void:
	var id := r.strategy
	var card: Dictionary = r.actions.preview()
	var hue := Crest.color(id)
	var tag: int = r.actions.faction(r.strategy)
	var switched: bool = r.tactics.get("flipped",false)
	c.draw_line(Vector2(735,232),Vector2(735,932),Chart.LINE,1.5)
	Chart.glow(c,Vector2(497,323),Vector2(202,164),Color(hue,0.12))
	Crest.paint(c,id,Vector2(497,319),149,Color.WHITE,r.tactics.get("frame",0))
	c.mid(268,449,458,card.name,36,WHITE)
	var status := _status(r)
	if status: c.mid(268,493,458,status,21,hue)
	if tag>=0:
		c.label(297,552,"初始效果",19,DIM if switched else hue)
		Sheet.paragraph(c,Vector2(297,591),397,card.effect,22,DIM if switched else WHITE,hue,3)
		c.label(297,706,L.fmt("%s 6 件出战后",[P.NAMES[tag]]),19,hue)
		Sheet.paragraph(c,Vector2(297,745),397,card.upgrade,22,WHITE if switched else DIM,hue,3)
	else:
		var linked: bool = card.targets in [&"partner",&"reserve"] and not rows.is_empty()
		Sheet.paragraph(c,Vector2(297,551 if linked else 582),397,card.effect,24,WHITE,hue,5)
		if linked:
			_pair(c,r,Vector2(389,747),hue)
			if card.targets==&"reserve":
				Sheet.paragraph(c,Vector2(297,867),397,"换班不能让战斗阵营掉档。返港后归位。",19,DIM,hue,2)
		else:
			var note := "上架后仍需购买。" if card.targets==&"shelf" else Sheet.note(id)
			Sheet.paragraph(c,Vector2(297,768),397,note,20,DIM,hue,4)
	if r.uses_defense(): c.mid(268,921,458,CampaignText.reserve(r),21,DIM)

func _pair(c: Variant,r: Run,p: Vector2,hue: Color) -> void:
	var end := p+Vector2(213,0)
	c.draw_dashed_line(p+Vector2(60,0),end-Vector2(60,0),hue,2.5,8)
	Chart.chevron(c,end-Vector2(64,0),9,hue)
	for j in 2:
		var slot: int = first if j==0 else (-1 if pick.is_empty() else pick.back())
		var center := p if j==0 else end
		Chart.plate(c,Rect2(center-Vector2(53,53),Vector2(106,106)),Chart.INK,hue if slot>=0 else Chart.LINE,10)
		if slot<0:
			c.draw_line(center-Vector2(14,0),center+Vector2(14,0),DIM,2)
			c.draw_line(center-Vector2(0,14),center+Vector2(0,14),DIM,2)
		else:
			c.art.paint(c,c.offset,r.at(slot),center,83,r.tags(slot))
			c.mid(center.x-98,center.y+85,196,D[r.at(slot)].name,19,WHITE)

func _headline(r: Run) -> String:
	match r.actions.preview().targets:
		&"shelf":
			if first>=0: return L.fmt("%s    ·    选择要替换的货位",[P.NAMES[first]])
			return "选择已激活的战斗阵营"
		&"reserve",&"partner":
			if first>=0:
				if r.actions.preview().targets==&"partner": return "选择新搭档"
				return "选择货舱中的替补"
			return "选择一件叠层插件"
		&"pair": return "选择一对搭档"
		&"owned": return "选择一件普通插件" if r.actions.preview().hook==&"copy" else "选择一件获得时叠层的插件"
		&"slot":
			if r.actions.preview().hook==&"graduate": return "选择一件普通战力插件"
		&"shield": return "选择护盾位的一件普通插件"
	return "选择目标"

# The confirmation line is calculated only when the target changes. Never
# resolve a random roll or inspect the next random draw in the player's run.
func _forecast(r: Run) -> String:
	if pick.is_empty(): return ""
	var info := r.actions.forecast(pick)
	if info.has("line"): return L.t(info.line)
	if info.has("stock"): return L.fmt("从 %d 款%s战力插件中随机上架一件",[info.stock,P.NAMES[pick[0]]])
	if info.has("models"):
		var lost := Forecast.lost_badges(r,pick[0])
		if lost: return lost
		var names := PackedStringArray()
		for m: int in info.models: names.append(L.t(D[m].name))
		return L.t("可能换得")+"    "+L.list(names)
	if info.has("limit"): return L.t("本波最多触发 %d 次")%info.limit
	if info.has("time_layers"): return L.t("借时者 +%d 层")%info.time_layers
	if info.has("tags"):
		var targets := PackedStringArray()
		for t: int in info.tags: targets.append(L.t(P.NAMES[t]))
		return L.t("叠层阵营")+"    "+L.list(targets) if targets.size() else L.t("当前搭配无法触发")
	if info.has("relief"): return L.fmt("离港共叠 %d 层    ·    %s 出战",[info.relief,D[r.at(pick[1])].name])
	if info.has("extra"): return L.t("离港时额外叠 %d 层")%info.extra if info.extra else L.t("当前配装没有额外收益")
	var labels := PackedStringArray()
	for tag: int in info.gains: labels.append(L.t(P.NAMES[tag])+" +%d"%info.gains[tag])
	return L.list(labels) if labels.size() else L.t("当前配装没有额外收益")

func _row(c: Variant,r: Run,j: int) -> void:
	var a: Array = rows[j]
	var k := j%PAGE
	var box := Rect2(771+426*(k%2),310+99*(k/2),406,84)
	var center := box.position+Vector2(47,42)
	var selected := a==pick
	var hovered: bool = c.zone(box,"order_pick %d"%j)
	var hue := Crest.color(r.strategy)
	Chart.row(c,box,hue,selected,hovered or cursor==j)
	var slot: int = a.back()
	var title := ""
	var desc := ""
	if r.actions.preview().targets==&"shelf" and first<0:
		c.icon(slot,center.x-26,center.y-26,52,Color(Sheet.E.ACCENT[slot]))
		title = L.t(P.NAMES[slot])
		desc = L.t("%d 层")%r.p.layers[slot]
	elif r.actions.preview().targets==&"shelf":
		var n := r.offers[slot]
		if n: c.art.paint(c,c.offset,n,center,59,r.offer_tags(slot))
		c.label(center.x+47,center.y+8,D[n].name if n else "空货位",23,WHITE,205)
		c.mid(box.end.x-84,center.y+8,49,"%02d"%(slot+1),19,hue if selected else DIM)
		if selected: Chart.chevron(c,box.end-Vector2(22,42),8,hue)
		return
	elif r.actions.preview().targets==&"pair":
		for i in 2:
			var pos := center+Vector2(i*56-10,0)
			c.art.paint(c,c.offset,r.at(a[i]),pos,56,r.tags(a[i]))
		center.x += 44
		title = L.t(Run.PART[slot/2])
		desc = L.t(D[r.at(a[0])].name)+" + "+L.t(D[r.at(slot)].name)
	else:
		var n := r.at(slot)
		c.art.paint(c,c.offset,n,center,64,r.tags(slot))
		title = L.t(D[n].name)
		desc = c.berth(slot)+"    ·    "+(L.t("精锐") if r.slots[slot].elite else L.t("%s 阶")%L.ROMAN[D[n].tier])
	var w := box.end.x-center.x-68
	c.label(center.x+47,center.y-5,title,22,WHITE,w)
	c.label(center.x+47,center.y+26,desc,18,hue if selected else DIM,w)
	if selected: Chart.chevron(c,box.end-Vector2(22,42),8,hue)

func draw(c: Variant) -> void:
	var r: Run = c.r
	_summary(c,r)
	if rows.is_empty():
		var tag: int = r.actions.faction(r.strategy)
		if tag>=0:
			c.icon(tag,1110,330,151,Color(Sheet.E.ACCENT[tag]))
		else:
			Chart.flare(c,Vector2(1180,423),20,Crest.color(r.strategy))
			c.mid(782,493,795,"主动策略" if r.actions.preview().active else "被动策略",26,DIM)
		var lines := Sheet.E.effect_lines(r.actions.idle(rows),713,26)
		for j in lines.size(): c.mid(788,580+j*41,782,lines[j],26,WHITE)
	else:
		c.label(778,268,_headline(r),26,WHITE,557)
		if first>=0: c.btn(1386,231,192,52,"重新选择","order_back",MINT)
		for j in range(page*PAGE,mini(rows.size(),(page+1)*PAGE)): _row(c,r,j)
		if preview: c.label(778,832,preview,21,MINT,807)
		if rows.size()>PAGE:
			c.btn(772,860,113,54,"上一页","order_page -1",MINT if page>0 else DIM)
			c.mid(887,896,103,"%d / %d"%[page+1,ceili(float(rows.size())/PAGE)],20,DIM)
			c.btn(992,860,113,54,"下一页","order_page 1",MINT if (page+1)*PAGE<rows.size() else DIM)
		if not pick.is_empty() and pick!=r.actions.eligible():
			var over: bool = c.zone(APPLY,"order_apply")
			Chart.launch(c,APPLY,0.0,false,over)
			var cost: int = r.actions.preview().cost
			if cost:
				c.mid(APPLY.position.x+17,APPLY.get_center().y+9,153,"发动",23,Chart.INK)
				Chart.coin(c,APPLY.get_center()+Vector2(9,0),Chart.INK)
				c.label(APPLY.get_center().x+31,APPLY.get_center().y+9,str(cost),24,Chart.INK)
			else:
				c.mid(APPLY.position.x+9,APPLY.get_center().y+9,APPLY.size.x-93,r.actions.verb(),23,Chart.INK)
		elif not pick.is_empty(): c.mid(1226,903,361,"已指定",24,GOLD)
	if r.actions.can_clear():
		c.btn(1055,130,218,54,"取消指定","order_clear",DIM)
