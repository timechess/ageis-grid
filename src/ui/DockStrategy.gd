extends RefCounted
const CampaignText := preload("res://src/ui/CampaignText.gd")

const L := preload("FlightText.gd")
const Chart := preload("StarChart.gd")
const Crest := preload("StrategyMarks.gd")
const Forecast := preload("DockForecast.gd")
const Sheet := preload("StrategyPanel.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const S := Run.Strategy
const P := Run.P
const D := Run.DATA
const WHITE := Chart.WHITE
const MINT := Chart.MINT
const DIM := Chart.DIM
const GOLD := Chart.GOLD
const BAR := Rect2(783,10,212,69)
const APPLY := Rect2(1226,854,361,72)
const PAGE := 10
const DOUBLE := [S.REQUISITION,S.RELIEF,S.REMOTE]
const PAIR := [S.MATCH,S.VETERANS]
var preview := ""
var rows := []
var pick := []
var first := -1
var page := 0
var cursor := -1

static func active(r: Run) -> bool:
	return S.CARDS[r.strategy].active and not r.tactics.get("flipped",false)

static func status(r: Run,choices: Array) -> String:
	var id := r.strategy
	if r.tactics.get("flipped",false): return "战斗生效" if r.actions.battle(id) else "等待六件"
	if S.faction(id) in r.bans: return "阵营受限"
	if not S.CARDS[id].active: return "被动策略"
	if r.locked_port(): return "整备结束"
	if r.events.get("done",false): return "本港已用"
	if r.actions.assignment() in choices: return "已指定"
	if choices.size(): return "可发动" if id in Run.Orders.INSTANT else "可指定"
	if id==S.GRADUATE and r.tactics.get("graduate",false): return "已结业"
	if id==S.VETERANS and r.tactics.get("uses",0)>=2: return "次数已用完"
	if id==S.REQUISITION and r.tactics.get("used",false): return "已采购"
	if id in [S.PRISM,S.REQUISITION,S.RETEST] and not r.p.funds: return "资金不足"
	return "暂无目标" if r.actions.available() else "未到时机"

static func header(c: Variant) -> void:
	var r: Run = c.r
	var id := r.strategy
	if not S.valid(id): return
	var hue := Crest.color(id)
	var hot: bool = not c.read_only and c.zone(BAR,"strategy")
	var options := r.actions.options() if not c.read_only else []
	var chosen := r.actions.assignment() in options
	var live := options.size()>0 and not chosen
	Chart.control(c,BAR,hue,live or chosen,hot)
	var pos := BAR.position
	Crest.paint(c,id,pos+Vector2(37,33),58,Color.WHITE,r.tactics.get("frame",0))
	c.label(pos.x+76,pos.y+29,S.CARDS[id].name,21,WHITE,127)
	var line := "局前策略" if c.read_only else status(r,options)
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
	var notes := PackedStringArray([L.t(S.CARDS[r.strategy].name)])
	var layer_gains := PackedStringArray()
	for t in P.NAMES.size():
		var delta := r.p.layers[t]-prior[t]
		if delta>0: layer_gains.append(L.t(P.NAMES[t])+" +%d"%delta)
	if r.strategy==S.REQUISITION:
		var j: int = pick[1]
		c.offer = j
		c.selected = -1
		c.lights.send(origin,c.offer_center(j,r.offers.size()),hue)
		c.lights.stock(c.offer_rect(j,r.offers.size()))
		notes.append(L.fmt("已上架 %s",[D[r.offers[j]].name]))
	else:
		for slot: int in pick:
			c.lights.send(origin,c.slot_rect(slot).get_center(),hue)
		if r.strategy==S.COPY and empty>=8 and r.at(empty)==original:
			c.lights.deliver(c.slot_rect(empty))
		if r.strategy==S.PRISM:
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
	if not S.valid(r.strategy) or c.read_only or not r.pending.is_empty(): return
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
	if S.faction(r.strategy) in r.bans: return L.t("本局该大阵营受限，无法凑齐 6 件。")
	var a := r.actions.assignment()
	var target := S.faction(r.strategy)
	if target>=0:
		var text := L.fmt("%s    %d / 6 件",[P.NAMES[target],r.p.count_for(target)])
		if r.tactics.get("flipped",false): text += "    ·    "+L.t(status(r,rows))
		return text
	match r.strategy:
		S.VETERANS: return L.t("本局剩余 %d 次")%(2-int(r.tactics.get("uses",0)))
		S.GRADUATE:
			if r.tactics.get("graduate",false): return L.t("已结业")
			for item: Dictionary in r.slots:
				if item.get("pupil",false): return L.t(D[item.id].name)+"    "+L.t("已完成 %d / 3 港")%r.tactics.get("lessons",0)
		S.CROSS: return L.t("初始超频能量 +%d")%r.actions.cross_charge()
		S.FIREPOWER: return L.t("主炮直击伤害 +%d%%")%roundi(100*r.actions.direct_bonus())
		S.TRADE:
			if r.events.has("discount"): return L.fmt("已卖出 %s，优惠待用",[D[r.events.discount].name])
	if not a.is_empty() and a not in r.actions.options(): return L.t("配装已变动，请重新指定。")
	return L.t(status(r,rows))

func _summary(c: Variant,r: Run) -> void:
	var id := r.strategy
	var card: Dictionary = S.CARDS[id]
	var hue := Crest.color(id)
	var tag := S.faction(id)
	var switched: bool = r.tactics.get("flipped",false)
	c.draw_line(Vector2(735,232),Vector2(735,932),Chart.LINE,1.5)
	Chart.glow(c,Vector2(497,323),Vector2(202,164),Color(hue,0.12))
	Crest.paint(c,id,Vector2(497,319),149,Color.WHITE,r.tactics.get("frame",0))
	c.mid(268,449,458,card.name,36,WHITE)
	c.mid(268,493,458,_status(r),21,hue)
	if tag>=0:
		c.label(297,552,"初始效果",19,DIM if switched else hue)
		Sheet.paragraph(c,Vector2(297,591),397,card.effect,22,DIM if switched else WHITE,hue,3)
		c.label(297,706,L.fmt("%s 6 件出战后",[P.NAMES[tag]]),19,hue)
		Sheet.paragraph(c,Vector2(297,745),397,card.upgrade,22,WHITE if switched else DIM,hue,3)
	else:
		Sheet.paragraph(c,Vector2(297,582),397,card.effect,24,WHITE,hue,5)
		Sheet.paragraph(c,Vector2(297,768),397,Sheet.note(id),20,DIM,hue,4)
	if r.uses_defense(): c.mid(268,921,458,CampaignText.reserve(r),21,DIM)

func _headline(r: Run) -> String:
	match r.strategy:
		S.REQUISITION:
			if first>=0: return L.fmt("%s    ·    选择要替换的货位",[P.NAMES[first]])
			return "选择已激活的战斗阵营"
		S.RELIEF,S.REMOTE:
			if first>=0:
				var msg := L.t("选择货舱中的替补" if r.strategy==S.RELIEF else "选择新搭档")
				return L.t(D[r.at(first)].name)+"    ·    "+msg
			return "选择一件叠层插件"
		S.VETERANS,S.MATCH: return "选择一对搭档"
		S.RETEST: return "选择一件获得时叠层的插件"
		S.GRADUATE: return "选择一件普通战力插件"
		S.PRISM: return "选择护盾位的一件普通插件"
		S.COPY: return "选择一件普通插件"
	return "选择目标"

func _idle(r: Run) -> String:
	if r.tactics.get("flipped",false): return Sheet.note(r.strategy)
	if not S.CARDS[r.strategy].active: return "被动策略会在满足条件时自动生效。"
	if r.locked_port(): return "最终整备期间无法再指定目标。"
	if r.events.get("done",false): return "本港已发动。"
	if not r.actions.available(): return status(r,rows)
	match r.strategy:
		S.TRAIN: return "舰上没有可提高战斗叠层上限的插件。"
		S.RELAUNCH: return "请先装配离港时叠层的插件。"
		S.RETEST: return "尚未持有获得时叠层的插件。"
		S.RELIEF: return "找不到同阵营、换上后不掉档的战力插件。"
		S.REMOTE: return "需要依靠搭档叠层的插件，和其他部位的搭档。"
		S.MATCH: return "需要一对同阶搭档，其中至少一件有已激活的小阵营。"
		S.REQUISITION: return "需要可用的货位和战力插件库存。"
		S.PRISM: return "需要护盾位的普通插件和同阶折盾工坊库存。"
		S.COPY: return "需要普通插件、同款库存和空货舱。能三连时不需要空位。"
	return "暂无可选目标"

# The confirmation line is calculated only when the target changes. Never
# resolve a random roll or inspect the next random draw in the player's run.
func _forecast(r: Run) -> String:
	if pick.is_empty(): return ""
	var i: int = pick[0]
	var n := r.at(i)
	match r.strategy:
		S.REQUISITION:
			return L.fmt("从 %d 款%s战力插件中随机上架一件",[r.actions.shelf_candidates(i).size(),P.NAMES[i]])
		S.PRISM:
			var models := r.actions.prism_candidates(i)
			var names := PackedStringArray()
			for m: int in models: names.append(L.t(D[m].name))
			var lost := Forecast.lost_badges(r,i)
			if lost: return lost
			return L.t("可能换得")+"    "+L.list(names)
		S.COPY:
			return L.t("复制后将三连" if r.normals(n).size()==2 else "复制品放入货舱")
		S.GRADUATE:
			if r.tactics.get("lessons",0)>0: return L.t("改选将清空已完成的进度")
			return ""
		S.VETERANS: return L.t("两件插件仅在本波战斗中视为精锐")
	var q := Forecast.preview(r)
	if not q.use_strategy(pick): return ""
	match r.strategy:
		S.TRAIN:
			return L.t("本波最多触发 %d 次")%q.trigger_limit(n)
		S.REMOTE:
			if n==33:
				return L.t("下港触发借时者叠层" if q.belongs(pick[1],P.TIME) and q.wave<15 else "当前搭配无法触发")
			if n==3:
				return L.t("搭档加成    借时者 +1" if q.belongs(pick[1],P.TIME) else "没有搭档加成")
			if n==48:
				var gap := mini(3,absi(D[n].tier-D[q.at(pick[1])].tier))
				return L.t("借时者 +%d 层")%(q.stack_value(n)*gap) if gap else L.t("同阶搭档无法触发")
			var targets := PackedStringArray()
			for t: int in q.stack_targets(n): targets.append(L.t(P.NAMES[t]))
			return L.t("叠层阵营")+"    "+L.list(targets) if targets.size() else L.t("当前搭配无法触发")
		S.RELIEF:
			q.settle()
			if not q.events.has("relief"): return L.t("离港时未能叠层，不会换班")
			return L.fmt("离港共叠 %d 层    ·    %s 出战",[q.gains[n]-int(r.gains.get(n,0)),D[r.at(pick[1])].name])
		S.RELAUNCH:
			var base := Forecast.preview(r)
			base.actions.reset_assignment()
			base.settle()
			q.settle()
			var extra := int(q.gains.get(n,0))-int(base.gains.get(n,0))
			return L.t("离港时额外叠 %d 层")%extra if extra else L.t("当前配装没有额外收益")
		S.MATCH,S.FOCUS: q.actions.prepare()
	var labels := PackedStringArray()
	for t in P.NAMES.size():
		var gain := q.p.layers[t]-r.p.layers[t]
		if gain>0: labels.append(L.t(P.NAMES[t])+" +%d"%gain)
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
	if r.strategy==S.REQUISITION and first<0:
		c.icon(slot,center.x-26,center.y-26,52,Color(Sheet.E.ACCENT[slot]))
		title = L.t(P.NAMES[slot])
		desc = L.t("%d 层")%r.p.layers[slot]
	elif r.strategy==S.REQUISITION:
		var n := r.offers[slot]
		if n: c.art.paint(c,c.offset,n,center,59,r.offer_tags(slot))
		title = L.t("货位 %d")%(slot+1)
		desc = L.t(D[n].name if n else "空货位")
	elif r.strategy in PAIR:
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
		desc = c.berth(slot)+"    ·    "+(L.t("精锐") if r.slots[slot].elite else L.t("%d 阶")%D[n].tier)
	var w := box.end.x-center.x-68
	c.label(center.x+47,center.y-5,title,22,WHITE,w)
	c.label(center.x+47,center.y+26,desc,18,hue if selected else DIM,w)
	if selected: Chart.chevron(c,box.end-Vector2(22,42),8,hue)

func draw(c: Variant) -> void:
	var r: Run = c.r
	_summary(c,r)
	if rows.is_empty():
		var tag := S.faction(r.strategy)
		if tag>=0:
			c.icon(tag,1110,330,151,Color(Sheet.E.ACCENT[tag]))
		else:
			Chart.flare(c,Vector2(1180,423),20,Crest.color(r.strategy))
			c.mid(782,493,795,"主动策略" if S.CARDS[r.strategy].active else "被动策略",26,DIM)
		var lines := Sheet.E.effect_lines(_idle(r),713,26)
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
			var verb := "花 1 点资金发动" if r.strategy in [S.RETEST,S.REQUISITION,S.PRISM] else ("确认复制" if r.strategy==S.COPY else "确认指定")
			c.mid(APPLY.position.x+9,APPLY.get_center().y+9,APPLY.size.x-93,verb,23,Chart.INK)
		elif not pick.is_empty(): c.mid(1226,903,361,"已指定",24,GOLD)
	if not r.actions.assignment().is_empty() and r.strategy!=S.GRADUATE:
		c.btn(1055,130,218,54,"取消指定","order_clear",DIM)
