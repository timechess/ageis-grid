extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# A tier is a horizontal orbit. Sparse major factions have room for
# secondary crests, dense minor factions keep the same six baselines.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Chart := preload("StarChart.gd")
const Plate := preload("ModulePlate.gd")
const Text := preload("EffectText.gd")
const Effects := preload("PactEffects.gd")
const GOLD := Color("f5ce90")
const ICE := Color("91deda")
const DIM := Color("a3b8cd")
const WHITE := Color("edf6ff")
const INK := Color("38516a")

static func draw(d: Control, t: int) -> void:
	var r: Run = d.r
	var tone := Color(Text.ACCENT[t])
	var rows := r.faction_stock(t)
	var total := 0
	var columns := 0
	var held := {}
	for row: Array in rows:
		total += row.size()
		columns = maxi(columns,row.size())
	for i in r.slots.size():
		if r.at(i): held[r.at(i)] = true
	d.hangar.console(Rect2(92,64,624,952),tone)
	d.hangar.console(Rect2(716,64,1112,952),GOLD,true)
	_description(d,r,t,tone)
	d.label(762,144,"本局货池",32,WHITE)
	d.label(924,142,L.t("%d 款")%total,21,DIM)
	d.label(1244,141,L.t("商店 %d 阶")%r.tier,21,ICE)
	Chart.flare(d,Vector2(1436,133),8,GOLD)
	d.label(1454,141,"持有",20,GOLD)
	d.btn(1620,99,148,54,"关闭  Esc","close",DIM)
	var wide := columns<=3
	for j in rows.size():
		var row: Array = rows[j]
		var y := 247.0+135*j
		var open := j<r.tier
		var color := (GOLD if j+1==r.tier else ICE) if open else Color("849bb3")
		d.hangar.rule(734,y-68,1060,Color(INK,0.85))
		d.hangar.tick(Vector2(778,y-68),4,6,color)
		d.hangar.flush()
		d.mid(743,y+3,104,L.t("%d 阶")%(j+1),24,color)
		d.rank_marks(768,y+19,j+1,color)
		if not open:
			d.draw_arc(Vector2(796,y-41),6,PI,TAU,14,color,2.4,true)
			Chart.plate(d,Rect2(787,y-41,18,13),color,color,3)
		if row.is_empty():
			d.hangar.rule(881,y,302,INK)
			d.hangar.flush()
			continue
		var step := 926.0/maxi(3,columns) if wide else 926.0/maxi(5,columns)
		for k in row.size():
			var box := Rect2(851+k*step,y-60,step-4,120)
			var n: int = row[k]
			_model(d,n,t,box,wide,open,held.has(n))

static func _description(d: Control, r: Run, t: int, tone: Color) -> void:
	var p := r.p
	var x := 140
	Plate.dial(d,Vector2(400,204),100,tone)
	d.icon(t,325,129,150,tone)
	var factions: Array = d.faction_order(true)
	for side: int in [-1,1]:
		var target: int = factions[posmod(factions.find(t)+side,factions.size())]
		var arrow := Vector2(400+side*229,204)
		var hot: bool = d.zone(Rect2(arrow-Vector2(39,54),Vector2(78,108)),"tag %d"%target)
		if hot: Chart.glow(d,arrow,Vector2(41,56),Color(tone,0.36))
		Chart.chevron(d,arrow+Vector2(side*6,0),side*14,tone if hot else DIM,3)
	d.mid(x,367,528,P.NAMES[t],37,WHITE)
	var status := L.t("%d 件")%p.count_for(t)
	if t not in [P.SEAT,P.SOLO]: status += L.t("    ·    %d 层")%p.layers[t]
	if t in r.bans: status += L.t("    ·    限池")
	if t<6 and p.honors(t): status += L.t("    ·    荣誉席位")
	d.mid(x,411,528,status,22,tone)
	var effects: Array = d.faction_summary(t)
	var y := 482
	for j in (2 if P.SECOND[t] else 1):
		var enabled := p.active(t) if not j else p.advanced(t)
		var accent := (tone if not j else GOLD) if enabled else DIM
		var cap := p.required(t,j==1)
		d.label(x,y,L.t("%d 件激活" if not j else "%d 件进阶")%cap,23,accent)
		for k in cap:
			var lit := enabled or (k<p.count_for(t) and t!=P.SOLO)
			d.hangar.tick(Vector2(x+136+k*18,y-9),6,8,accent if lit else INK)
		d.hangar.rule(x+151+cap*18,y-10,365-cap*18,Color(accent,0.52))
		d.hangar.flush()
		y += 40
		for line in Text.effect_lines(effects[j],528,21):
			d.label(x,y,line,21,WHITE if enabled else DIM)
			y += 32
		y += 37
	var extra := Effects.etch_readout(p) if t==P.ETCH else ""
	if not extra.is_empty():
		for line in Text.effect_lines(extra,528,20):
			d.label(x,y,line,20,ICE)
			y += 30

static func _model(d: Control, n: int, t: int, box: Rect2, wide: bool, open: bool, held: bool) -> void:
	var hot: bool = d.zone(box,"model %d"%n)
	var transfer := n==Run.TRANSFER
	var datum: Dictionary = Run.DATA[n]
	var tags: Array = [t] if transfer else datum.tags
	var color: Color = d.art.fleet(tags,d.art.NEUTRAL)
	var p := box.get_center()
	var at := Vector2(box.position.x+59,p.y) if wide else p-Vector2(0,15)
	if hot:
		d.hangar.etching(box,color,true)
		Chart.glow(d,at,Vector2(82,56),Color(color,0.22))
	d.art.paint(d,d.offset,n,at,91 if wide else 73,tags)
	if not open and not hot:
		d.draw_circle(at,47 if wide else 38,Color("0c182951"),true,-1,true)
	if held: Chart.flare(d,at+Vector2(40,-35) if wide else at+Vector2(34,-29),9,GOLD)
	var ink := WHITE if open or hot else DIM
	var title: String = "随机转职" if transfer else datum.name
	if wide:
		d.label(at.x+64,p.y-4,title,23,ink)
		var x := at.x+63
		for other: int in tags:
			if other==t: continue
			d.icon(other,x,p.y+10,32,Color(Text.ACCENT[other]))
			x += 38
		var use := Text.usage(datum,true)
		if not use.is_empty(): d.label(x+3,p.y+33,use,18,DIM)
	else:
		d.mid(box.position.x,p.y+44,box.size.x,title,19,ink)
