extends Control

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Plate := preload("ModulePlate.gd")
const Inlay := preload("ModuleArt.gd")
const Forecast := preload("DockForecast.gd")
const PortFX := preload("DockLight.gd")
var art := Inlay.new()
var lights := PortFX.new()
var hangar := preload("HangarArt.gd").new()
var award := preload("DiscoveryArt.gd").new()
var insignia := preload("res://src/render/bosses/Heraldry.gd").new()
const METHODS := preload("BanPanel.gd").METHODS
const EffectText := preload("res://src/ui/EffectText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA
# Effects whose own physical position is checked by DockRun or ModuleFX.
# An item type alone never restricts placement. Pair conditions still apply.
const POSITIONAL := [2,12,14,16,41,50,56]
const ICON := preload("res://src/build/Modules.gd").BADGES
const S := preload("res://src/combat/Sector.gd")
const FONT := preload("res://assets/fonts/Dock.otf")
const BG := Color("09111e")
const PANEL := Color("101e2e")
const LINE := Color("2b4258")
const TEXT := Color("eef7ff")
const DIM := Color("93aabe")
const AQUA := Color("86dfdd")
const YELLOW := Color("ffd382")
const KIND := {"叠层":"6be2df","战力":"ffac83","调度":"c6adff","经济":"ffda74"}
var flow: Control
var r: Run
var drafting := false
var reward_index := 0
var arrival := preload("Arrival.gd").new()
var ship := preload("res://src/render/Starfighter.gd").new()
var zones := []
var pointer := Vector2.ZERO
var selected := -1
var offer := -1
var focus := -1
var options := []
var modal := ""
var current := 0
var archive_tags := []
var pressed := ""
var drag_from := -1
var drag_badge := Control.new()
var origin := Vector2.ZERO
var armed_id := 0
var show_all := false
var show_terms := false
const Effects := preload("PactEffects.gd")
const Atlas := preload("PactAtlas.gd")
var offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(lights)
	add_child(ship)
	drag_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_badge.draw.connect(draw_drag)
	add_child(drag_badge)
	add_child(arrival)
	arrival.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Keep the extended wings and the nose light inside the dial.
	ship.showroom = true
	ship.scale = Vector2.ONE*2.62
	hide()

func open(run: Run, returning := false) -> void:
	r = run
	drafting = not r.burden.choices.is_empty() or (returning and r.pending.size()>0 and not r.burden.history.is_empty() and r.burden.history[-1].wave==r.wave)
	reward_index = 0
	draft_age = 0.0
	if not returning:
		r.enter()
	r.rebuild()
	selected = -1
	offer = -1
	armed_id = 0
	show_all = false
	show_terms = false
	drag_from = -1
	modal = ""
	focus = -1
	options.clear()
	pressed = ""
	# The handbook renders a still example in a one-shot viewport.
	var animate: bool = flow!=null and flow.dock==self and not flow.lab.steady
	ship.set_process(not drafting and animate)
	lights.begin(animate,r.frozen)
	show()
	if returning: arrival.finish()
	else: arrival.begin(r,animate)
	checkpoint()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

func label(x: float,y: float,s: String,sz := 22,c := TEXT,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,FONT,Vector2(x,y),s,align,w,sz,c)

func mid(x: float,y: float,w: float,s: String,sz := 22,c := TEXT) -> void:
	label(x,y,s,sz,c,w,HORIZONTAL_ALIGNMENT_CENTER)

func para(x: float,y: float,w: float,s: String,sz := 21,c := TEXT) -> void:
	draw_multiline_string(FONT,Vector2(x,y),L.t(s),HORIZONTAL_ALIGNMENT_LEFT,w,sz,-1,c,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)

func box(rect: Rect2,c := PANEL,edge := LINE) -> void:
	Chart.plate(self,rect,c,edge,15 if rect.size.y>130 else 9,1.5)

func zone(rect: Rect2,key: String) -> bool:
	zones.append([rect,key])
	return rect.has_point(pointer)

func btn(x: float,y: float,w: float,h: float,s: String,key: String,ink := TEXT,on := false) -> void:
	var rect := Rect2(x,y,w,h)
	var lit := zone(rect,key)
	Chart.control(self,rect,ink,on,lit)
	mid(x,y+h/2+8,w,s,22,TEXT if on else ink)

func icon(t: int,x: float,y: float,size_px: float,c := TEXT) -> void:
	draw_texture_rect(ICON[t],Rect2(x,y,size_px,size_px),false,c)

func active_mark(at: Vector2) -> void:
	draw_circle(at,7,Color("081928"),true,-1,true)
	var v := Vector2(0,5.8)
	var h := Vector2(4.7,0)
	draw_polygon(PackedVector2Array([at-v,at+h,at+v,at-h]),PackedColorArray([Color.WHITE,AQUA,Plate.MINT,AQUA]))

func fleet_icon(t: int,x: float,y: float,w: float) -> void:
	var lit := r.p.active(t)
	var accent := Color(EffectText.ACCENT[t])
	icon(t,x,y,w,accent if lit else accent.lerp(DIM,0.82).darkened(0.23))
	if lit and w>=21: active_mark(Vector2(x+w-3,y+w-4))

func tint(n: int, shown: Array = []) -> Color:
	var a: Array = shown if shown.size() else D[n].tags
	return Color(EffectText.ACCENT[a[0]]) if a.size() else YELLOW

func strip(n: int,x: float,y: float,w: float,sz: float,shown: Array = []) -> void:
	var a: Array = shown if shown.size() else r.available_tags(n)
	if a.is_empty(): return
	sz = minf(sz,(w-8)/a.size()-4)
	x += (w-(sz+4)*a.size()+4)/2
	for t: int in a:
		fleet_icon(t,x,y,sz)
		x += sz+4

# Start at twelve o'clock and illuminate one equal length of the rim per piece.
func progress_badge(t: int, center: Vector2, side: float) -> void:
	var count := r.p.pieces[t]
	if not count:
		icon(t,center.x-side/2,center.y-side/2,side,Color("58697b"))
		return
	var active := r.p.active(t)
	var accent := Color(EffectText.ACCENT[t])
	var c := accent if active else accent.lerp(DIM,0.72).darkened(0.20)
	if r.p.advanced(t): Chart.glow(self,center,Vector2.ONE*side*0.89,Color(accent,0.24))
	icon(t,center.x-side/2,center.y-side/2,side,c)
	if active or t==P.SOLO: return
	var path := PackedVector2Array()
	if t<6:
		for j in 7:
			path.append(center+Vector2.from_angle(-PI/2+j*PI/3)*side*0.535)
	else:
		for v: Vector2 in [Vector2(0,-1),Vector2(0.76,-1),Vector2(1,-0.76),Vector2(1,0.76),Vector2(0.76,1),Vector2(0,1),Vector2(-0.76,1),Vector2(-1,0.76),Vector2(-1,-0.76),Vector2(-0.76,-1),Vector2(0,-1)]:
			path.append(center+v*side*0.469)
	var length := 0.0
	for j in range(1,path.size()): length += path[j-1].distance_to(path[j])
	var left: float = length*count/r.p.required(t)
	for j in range(1,path.size()):
		var dist := path[j-1].distance_to(path[j])
		draw_line(path[j-1],path[j-1].move_toward(path[j],minf(dist,left)),accent,maxf(2.2,side*0.052),true)
		left -= dist
		if left<=0.01: break

func faction_order(all := false) -> Array[int]:
	var list: Array[int] = []
	for t in 18:
		if r.p.active(t): list.append(t)
	list.sort_custom(func(a: int,b: int) -> bool:
		if r.p.layers[a]==r.p.layers[b]: return a<b
		return r.p.layers[a]>r.p.layers[b])
	for t in 18:
		if not r.excluded_major(t) and (all or show_all or r.p.pieces[t] or r.p.layers[t]) and not r.p.active(t): list.append(t)
	return list

func available_factions() -> void:
	var row := 0
	var count := 0
	for i in 6:
		if not r.excluded_major(i): count += 1
	var step := minf(149.0,562.0/maxi(1,count))
	label(58,207,"本局主阵营",19,DIM)
	for i in 6:
		if i in r.bans: continue
		var accent := Color(EffectText.ACCENT[i])
		var b := Rect2(49,224+step*row,274,step-8)
		var y := b.get_center().y
		var over := zone(b,"tag %d"%i)
		hangar.etching(b,accent,over)
		var h := 75.0 if step>110 else 63.0
		var p := Vector2(99,y)
		Chart.glow(self,p,Vector2(61,64),Color(accent,0.24 if over else 0.15))
		icon(i,p.x-h/2,p.y-h/2,h,accent)
		label(147,y-13,P.NAMES[i],23,TEXT)
		label(147,y+17,L.t(METHODS[i]).replace("  ·  "," · "),17,accent,167)
		if step>110:
			label(147,y+47,L.t("%d 件激活     %d 件进阶")%[r.p.required(i),r.p.required(i,true)],17,DIM,167)
		row += 1
	hangar.observatory()

func faction_rows() -> void:
	hangar.console(Rect2(30,105,304,924))
	label(49,148,"阵营羁绊",25)
	btn(215,116,97,42,"收起" if show_all else "全部","all",DIM)
	var list := faction_order()
	draw_line(Vector2(47,168),Vector2(317,168),LINE)
	if list.is_empty():
		available_factions()
		return
	var step := minf(89,792.0/list.size())
	var key_y := minf(997,213+step*list.size())
	if key_y<797: hangar.observatory()
	var slot := inspect_slot()
	var n := r.at(slot) if slot>=0 else (r.offers[offer] if offer>=0 else 0)
	for i in list.size():
		var t: int = list[i]
		var active := r.p.active(t)
		var y := 178+i*step
		var rect := Rect2(48,y,278,step-4)
		var over := zone(rect,"tag %d"%t)
		var linked: bool = n>0 and t in (r.tags(slot) if slot>=0 else r.offer_tags(offer))
		if slot>=0 and n in [73,82]: linked = t==r.config.get(n,-1)
		var accent := Color(EffectText.ACCENT[t])
		var c := accent if active else DIM
		hangar.etching(rect,c if active or over else Color("536f85"),over or focus==t)
		if linked: Chart.frame(self,rect.grow(-1),Color(c,0.78),7,1.6)
		var center := rect.get_center().y
		var sz := minf(59,step-13)
		progress_badge(t,Vector2(89,center),sz)
		var large := step>=63
		label(132,center+(-3 if large else 7),P.NAMES[t],22 if large else 19,TEXT if active or linked else DIM,98)
		if large:
			var goal: int = r.p.required(t,true) if P.SECOND[t] else r.p.required(t)
			var filled := goal if r.p.advanced(t) else r.p.pieces[t]
			for k in goal:
				draw_rect(Rect2(133+k*16,center+13,12,5),c if k<filled and (active or t!=P.SOLO) else LINE)
		var summary := L.t("%d 层")%r.p.layers[t] if t not in [15,17] else "%d/%d"%[r.p.pieces[t],r.p.required(t)]
		if not active:
			summary = L.t("存 %d")%r.p.layers[t] if r.p.layers[t] else L.t("%d/%d 件")%[r.p.pieces[t],r.p.required(t)]
		if active and t not in [P.SEAT,P.SOLO]:
			Plate.seal(self,Vector2(247,center),"叠层",c)
			summary = str(r.p.layers[t])
		label(235,center+7,summary,19,YELLOW if r.p.advanced(t) else c,76,HORIZONTAL_ALIGNMENT_RIGHT)

func stroke_at(center: Vector2, pts: Array, c: Color, width := 2.2) -> void:
	var path := PackedVector2Array()
	for i in range(0,pts.size(),2):
		path.append(center+Vector2(pts[i],pts[i+1]))
	draw_polyline(path,c,width,true)

func coin(center: Vector2, c: Color) -> void:
	draw_circle(center,11,c,false,2.2,true)
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-6),center+Vector2(4,0),center+Vector2(0,6),center+Vector2(-4,0)]),c)

func part_mark(part: int, center: Vector2, c: Color) -> void:
	match part:
		0:
			draw_circle(center,9,c,false,2,true)
			for v: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				draw_line(center+v*5,center+v*13,c,2,true)
		1:
			for dy: int in [-4,4]: stroke_at(center+Vector2(0,dy),[-10,4,0,-3,10,4],c)
		2: stroke_at(center,[0,-11,10,-7,8,4,0,12,-8,4,-10,-7,0,-11],c)
		3:
			stroke_at(center,[0,-12,10,-6,10,6,0,12,-10,6,-10,-6,0,-12],c)
			draw_circle(center,4,c)
		4: stroke_at(center,[-10,-8,10,-8,10,8,-10,8,-10,-8,0,0,10,-8],c)

func rank_marks(x: float,y: float,tier: int,c: Color) -> void:
	for i in 6:
		draw_line(Vector2(x+i*10,y+6),Vector2(x+i*10+4,y-6),c if i<tier else Color(c,0.17),5,true)

func departure() -> void:
	var b := PortFX.ACTION
	var hover := zone(b,"launch")
	lights.ready_to_launch = hover
	hangar.launch(b,hover)
	var title := "进入无尽" if r.fitting else ("最终战" if r.wave==15 else "出  击")
	mid(b.position.x,b.get_center().y+11,b.size.x,title,32,TEXT)

func market_gauges() -> void:
	var x := 798
	for n: int in [40,7]:
		if not r.eligible_economy(n): continue
		var ticks := 6 if n==40 else 3-r.quality(7)
		var done := int(r.progress.get("ledger" if n==40 else "7:",0))
		label(x,138,"返款" if n==40 else "赠刷",17,DIM)
		for i in ticks:
			draw_rect(Rect2(x+42+11*i,124,7,15),YELLOW if i<done else LINE)
		x += 56+11*ticks
	for n: int in [73,82]:
		if not r.eligible_economy(n): continue
		var t: int = r.config.get(n,-1)
		if t<0: continue
		var ready := r.p.active(t) and not r.p.free
		var ink := Color(EffectText.ACCENT[t]) if ready else DIM
		icon(t,x,117,27,ink)
		if n==73:
			for j: int in D[n].cap:
				var point := Vector2(x+32+9*j,137)
				draw_line(point,point+Vector2(4,-12),ink if j<D[n].cap-int(r.uses.get(n,0)) else LINE,4,true)
			x += 32
		x += 37

func shelf() -> void:
	label(364,144,"补给市场",28)
	rank_marks(505,132,r.tier,YELLOW)
	if r.tier<6 and not r.upgraded:
		btn(610,105,164,52,"","up",YELLOW)
		label(624,139,"升阶",21,YELLOW,66)
		coin(Vector2(707,131),YELLOW)
		label(728,139,str(r.cost),22,YELLOW)
	elif r.tier<6: label(610,140,"已升阶",19,DIM)
	btn(1190,105,100,52,"","lock",AQUA,r.frozen)
	var ice := Color("e1f7ff") if r.frozen else AQUA
	var hub := Vector2(1223,131)
	for i in 6:
		var v := Vector2.from_angle(i*TAU/6-PI/2)
		draw_line(hub,hub+v*16,ice,2,true)
		for side: int in [-1,1]:
			draw_line(hub+v*8,hub+v*12+v.orthogonal()*side*4,ice,2,true)
	label(1255,139,"{freeze}",19,ice)
	btn(1302,105,155,52,"","roll",TEXT)
	draw_arc(Vector2(1332,131),12,-0.3,4.7,30,TEXT,2.5,true)
	stroke_at(Vector2(1332,131),[-4,-18,2,-12,-4,-6],TEXT)
	label(1359,139,"{roll}",19,DIM)
	if r.p.free: label(1400,139,"免费",19,AQUA)
	else:
		coin(Vector2(1404,131),YELLOW)
		label(1425,139,"1",21,YELLOW)
	market_gauges()
	var w := 1104.0/r.offers.size()-12
	for j in r.offers.size():
		var x := 365+j*(w+12)
		var n := r.offers[j]
		var rect := Rect2(x,178,w,284)
		if not n:
			box(rect,Color("0b1523"))
			mid(x,330,w,"售  罄",21,DIM)
			continue
		var d: Dictionary = D[n]
		var shown := r.offer_tags(j)
		var c := tint(n,shown)
		var armed := offer==j and armed_id==n
		var lit := (zone(rect,"offer %d"%j) and drag_from<0) or armed
		Plate.bevel(self,rect,c,d.tier,lit,false,armed)
		hangar.rack(rect,c,lit)
		var type_color := Color(KIND[d.kind])
		var use: String = "即时" if d.get("instant",false) else ("货舱" if d.cargo else Run.PART[d.part])
		var use_ink := YELLOW if d.get("consume",false) else DIM
		label(x+15,206,L.t("%d阶")%d.tier,17,YELLOW if d.tier>=5 else DIM)
		if L.english and w<190:
			Plate.seal(self,Vector2(x+67,200),d.kind,type_color)
		else:
			var dx := x+w*0.5-EffectText.text_width(L.t(d.kind),16)*0.5
			Plate.seal(self,Vector2(dx-13,200),d.kind,type_color)
			label(dx,206,d.kind,16,type_color)
		label(x+w-73,206,use,16,use_ink,59,HORIZONTAL_ALIGNMENT_RIGHT)
		var center := Vector2(x+w*0.5-20,251)
		art.paint(self,offset,n,center,97 if w>215 else 93,shown)
		var side := 26.0 if shown.size()>2 else 31.0
		for k in shown.size():
			var t: int = shown[k]
			fleet_icon(t,x+w*0.5+33,251+(k-(shown.size()-1)*0.5)*(side+2)-side/2,side)
		mid(x,317,w,d.name,23)
		var face := EffectText.face_lines(n,w-16)
		if n==Run.TRANSFER and shown.size():
			face = {"top":354,"font":21,"pitch":30,"lines":["追加阵营",P.NAMES[shown[0]]]}
		var line_y: int = face.top
		for line: String in face.lines:
			mid(x+6,line_y,w-12,line,face.font,Color("ccdfed"))
			line_y += face.pitch
		var own := r.normals(n).size()
		if own==0:
			for i in r.slots.size():
				if r.at(i)==n:
					own = 1
					break
		lights.market.cards.append(rect)
		lights.market.copies.append(own)
		var price := r.price(j)
		var ink := YELLOW if price<=r.p.funds else DIM
		var info := ""
		if j in r.keep: info = "保留"
		elif r.receipts.has(j): info = {21:"留货",4:"星图",9:"预订",28:"复铸",82:"定向"}[r.receipts[j]]
		elif r.base_price(n)>price: info = L.t("省%d")%(r.base_price(n)-price)
		if j in r.keep or r.receipts.get(j,0)==21:
			draw_line(Vector2(x+w-17,167),Vector2(x+w-17,189),YELLOW,4.2,true)
		if r.has(36) and r.echoes.has(n) and r.receipts.get(j,0)!=21:
			label(x+8,279,"%03d"%n,14,AQUA)
		if r.has(58) and r.frequency.has(d.tier):
			for p in 3:
				draw_rect(Rect2(x+w*0.5-13+10*p,463,6,5),YELLOW,r.receipts.get(j,0)!=21)
		if armed:
			var enough := price<=r.p.funds
			var band := (YELLOW if own==2 else Plate.MINT) if enough else Color("e0af87")
			Chart.plate(self,Rect2(x+5,414,w-10,43),Color("142837").lerp(band,0.14),band,10,2)
			info = "选目标" if n==Run.TRANSFER else "购买"
			if not enough: info = "资金不足"
			ink = YELLOW if enough else band
		if info!="":
			label(x+15,443,info,19,TEXT if armed else AQUA)
		var anchor := x+w-42 if info!="" else x+w/2
		coin(Vector2(anchor-14,436),ink)
		label(anchor+6,444,str(price),22,ink)
	if not lights.is_processing(): lights.market.draw_shelf(self,0,true)

static func slot_rect(i: int) -> Rect2:
	if i>=8: return Rect2(365+(i-8)*110,867,102,104)
	var part := i>>1
	return Rect2(365+(part%2)*705+(i%2)*199,562+(part>>1)*148,189,96)

func delivery_slot() -> int:
	if not armed_id or offer<0 or r.offers[offer]!=armed_id: return -1
	if D[armed_id].get("instant",false) or r.price(offer)>r.p.funds: return -1
	var same := r.normals(armed_id)
	if same.size()>=2: return same[0]
	var dest := r.space()
	return dest if dest>=8 else -1

func placement() -> int:
	var slot := inspect_slot()
	var n := r.at(slot) if slot>=0 else (r.offers[offer] if offer>=0 else 0)
	return D[n].part if n in POSITIONAL else -1

func fittings() -> void:
	label(365,516,"舰体装配",27)
	label(1150,515,L.t("护甲 %d     护盾 %d     燃料 %d")%[r.p.armor,r.p.shield,r.p.fuel],19,AQUA)
	var dragging := r.at(drag_from)
	var part_hint := placement()
	if part_hint>=0: label(535,515,L.t("装入")+L.t(Run.PART[part_hint])+L.t("位生效"),19,YELLOW)
	ship.position = offset+Vector2(909,676)
	ship.visible = not modal_open()
	var fitted := PackedByteArray()
	for i in 8: fitted.append(int(r.at(i)!=0 and i!=drag_from))
	hangar.drydock(PortFX.CENTER,fitted)
	var delivery := delivery_slot()
	var pairing := delivery>=0 and r.at(delivery)!=0
	for i in 18:
		var cargo := i>=8
		var part := i>>1
		var rect := slot_rect(i)
		var x := rect.position.x
		var y := rect.position.y
		var w := rect.size.x
		if not cargo and i%2==0:
			var similar := part_hint==part
			part_mark(part,Vector2(x+13,y-19),YELLOW if similar else DIM)
			var name_ := L.t(Run.PART[part])
			var guide := Vector2(x+56+EffectText.text_width(name_,18),y-18)
			label(x+36,y-12,name_,18,YELLOW if similar else DIM)
			if similar:
				draw_dashed_line(guide,Vector2(x+387,y-18),YELLOW,2.3,9.0)
			else: draw_line(guide,Vector2(x+387,y-18),LINE,1.2)
			var joint := Vector2(x+193,y-18)
			if r.has(37) and r.group(part,true).size()>=2 and r.stack_target(37)>=0:
				var mixed := r.group(part,true)
				for k in 2: draw_arc(joint,7,k*PI,(k+1)*PI-0.1,12,Color(EffectText.ACCENT[mixed[k]]),4,true)
			if r.has(62) and (r.slots[i].get("elite",false) or r.slots[i+1].get("elite",false)):
				stroke_at(joint+Vector2(34,0),[-7,4,0,-5,7,4],YELLOW)
			if part==2 and r.has(8):
				for j in 2:
					draw_circle(joint+Vector2(63+j*16,0),4.6,YELLOW,r.at(i+j)>0,1.5 if not r.at(i+j) else -1,true)
		var hot := zone(rect,"slot %d"%i) or (selected==i and not dragging)
		var dropping := dragging!=0 and drag_from!=i and hot
		if dropping:
			Chart.frame(self,rect.grow(3),Plate.MINT,13,3.1)
			if not cargo:
				var aim := rect.get_center()
				var axis := PortFX.CENTER.direction_to(aim)
				var p := PortFX.CENTER+axis*119
				var q := aim-axis*91
				draw_line(p,q,Color(AQUA,0.42),5.0,true)
				draw_line(p,q,Plate.WHITE,1.9,true)
				Chart.flare(self,p,10,Plate.MINT)
		var n := r.at(i)
		var receive := delivery==i and not pairing
		var merging: bool = pairing and n==armed_id and not r.slots[i].elite
		if not n or drag_from==i:
			hangar.socket(rect,cargo,hot,receive)
			var pt := rect.get_center()
			if receive and not dropping:
				var outline := Chart.outline(rect,11)
				for j in outline.size():
					draw_dashed_line(outline[j-1],outline[j],Color(AQUA,0.64),1.8,8,true,true)
			if hot or receive:
				draw_line(pt-Vector2(9,0),pt+Vector2(9,0),AQUA,2)
				draw_line(pt-Vector2(0,9),pt+Vector2(0,9),AQUA,2)
			if dropping:
				Chart.glow(self,pt,rect.size*0.54,Color(AQUA,0.19))
			continue
		var d: Dictionary = D[n]
		var elite: bool = r.slots[i].elite
		var tags := r.tags(i)
		var c := tint(n,tags)
		Plate.bevel(self,rect,c,d.tier,hot,elite,hot)
		if merging:
			Chart.frame(self,rect.grow(-4),Plate.GOLD,10,2.5)
			Chart.flare(self,Vector2(x+w*0.5,y+2),8,Plate.GOLD)
		if selected==i and not dragging: Plate.focus(self,rect)
		if i==r.config.get(28,-1) and not r.fitting:
			var stamp_at := Vector2(x+w-16,y+16)
			var ink := YELLOW if i in r.dispatch_targets(28) else DIM
			draw_circle(stamp_at,12,BG)
			stroke_at(stamp_at,[-9,0,0,-9,9,0,0,9,-9,0],ink,2)
			Chart.flare(self,stamp_at,5,ink)
		if elite: lights.elite.append(rect)
		if receive or dropping:
			Chart.frame(self,rect.grow(2),AQUA,14,2.3)
		if cargo:
			art.paint(self,offset,n,Vector2(x+w/2,y+39),62,tags)
			if r.slots[i].has("added"): label(x+w-19,y+21,"+",18,YELLOW)
			mid(x,y+91,w,d.name,16,YELLOW if elite else TEXT)
		else:
			art.paint(self,offset,n,Vector2(x+43,y+47),71,tags)
			mid(x+72,y+39,w-76,d.name,20,YELLOW if elite else TEXT)
			strip(n,x+71,y+50,w-79,28,tags)
			Plate.seal(self,Vector2(x+14,y+81),d.kind,Color(KIND[d.kind]))
			if r.owners.get(n,-1)!=i: label(x+24,y+86,"重复",15,DIM)
		if n in [73,82] and r.owners.get(n,-1)==i and r.config.has(n) and not r.fitting:
			var t: int = r.config[n]
			var medallion := Vector2(x+16,y+13)
			var ready := r.eligible_economy(n) and r.p.active(t)
			var hue := Color(EffectText.ACCENT[t]) if ready else DIM
			draw_circle(medallion,16,BG)
			draw_arc(medallion,15,0,TAU,24,Color(hue,0.65),1.5,true)
			icon(t,medallion.x-11,medallion.y-11,22,hue)
		elif r.has(36) and r.echoes.has(n):
			label(x+8,y+16,"%03d"%n,13,AQUA)
		if elite and not cargo:
			var stamp := Rect2(x+w-71,y-21,60,28)
			Chart.plate(self,stamp,Color("f1cb89"),Color("ffe9ba"),5,1)
			mid(stamp.position.x,stamp.end.y-7,stamp.size.x,"精锐",20,Chart.INK)
	label(365,853,L.t("货舱    %d / 10")%(10-r.slots.slice(8).count({})),23)
	if not r.fitting:
		btn(1292,816,165,43,"本轮账单","ledger",YELLOW)
	var key := key_at(pointer)
	var hint := ""
	if dragging and key.begins_with("slot "):
		hint = Forecast.refit(r,drag_from,key.get_slice(" ",1).to_int())
	elif key=="roll": hint = Forecast.roll_hint(r)
	elif key=="lock" and not r.frozen and lights.market.elapsed>=0.55: hint = "冻结至下次休整"
	elif key.begins_with("slot "):
		var index := key.get_slice(" ",1).to_int()
		if index>=8 and r.at(index):
			var counted := PackedStringArray()
			for t: int in r.tags(index):
				if t in Run.CARGO_PACTS: counted.append(L.t(P.NAMES[t]))
			if counted.size(): hint = L.t("货舱计件    ")+L.list(counted)
	if not hint: hint = r.note
	if hint: label(365,1018,hint,20,AQUA,1080)

# Show receivers for this exact card, with the current partner and any
# added badges. Use the same snapshot as award(), never a separate rule.
func receivers(n: int) -> String:
	var names := PackedStringArray()
	for t: int in r.stack_targets(n):
		names.append(L.t(P.NAMES[t])+("" if r.p.active(t) else L.t("（预存）")))
	return L.list(names) if names.size() else "暂无符合条件的阵营"

# The cursor card is a sibling above the ship. It must remain readable as it
# crosses the hangar, and should never cover the actual drop point.
func draw_drag() -> void:
	if not r or drag_from<0: return
	var n := r.at(drag_from)
	if not n: return
	var dim := Vector2(202,78)
	var pos := pointer+Vector2(17,17)
	if pos.x+dim.x>1920: pos.x = pointer.x-dim.x-17
	if pos.y+dim.y>1080: pos.y = pointer.y-dim.y-17
	var x := offset+pos
	var to := key_at(pointer)
	var caption: String = "货舱有效" if D[n].cargo else part_type(D[n].part)
	if to.begins_with("slot "):
		var slot := to.get_slice(" ",1).to_int()
		if slot!=drag_from:
			caption = L.t("交换" if r.at(slot) else "移入")+"  ·  "+L.t(Run.PART[mini(4,slot>>1)])
	Chart.plate(drag_badge,Rect2(x,dim),PANEL,Plate.MINT,12,2.4)
	art.paint(drag_badge,Vector2.ZERO,n,x+Vector2(37,39),60,r.tags(drag_from))
	L.draw(drag_badge,FONT,x+Vector2(72,33),D[n].name,HORIZONTAL_ALIGNMENT_LEFT,126,20,TEXT)
	L.draw(drag_badge,FONT,x+Vector2(72,61),caption,HORIZONTAL_ALIGNMENT_LEFT,126,17,AQUA)

func inspect_slot() -> int:
	return drag_from if drag_from>=0 else selected

func inspector() -> void:
	hangar.console(Rect2(1484,105,406,747),hangar.COLD,true)
	var x := 1508
	var slot := inspect_slot()
	var n := r.at(slot) if slot>=0 else (r.offers[offer] if offer>=0 else 0)
	if not n:
		label(x,156,"舰体属性",25,YELLOW)
		hangar.rule(x+117,148,204,hangar.BRASS)
		hangar.flush()
		var stats := [
			["已装配","%d / 8"%(8-r.slots.slice(0,8).count({}))],
			["主炮单发","%.1f"%(r.p.shot(false,false))],
			["主炮射速",L.t("%.1f 发 / 秒")%(P.BASE_HZ*r.p.fire_rate(false,false))],
			["暴击率","%.1f%%"%(100*r.p.crit)],
			["尾迹伤害","%.1f"%r.p.trail],
			["护盾回复",L.t("%.1f / 秒")%r.p.shield_regen],
			["超频时长",L.t("%.1f 秒")%(r.p.duration/60.0)]]
		for j in stats.size():
			var y := 211+44*j
			hangar.gauge(Vector2(x+13,y-7),j)
			label(x+42,y,stats[j][0],19,DIM)
			label(x+132,y,stats[j][1],20,TEXT,214,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_line(Vector2(1510,520),Vector2(1864,520),LINE)
		if r.fitting:
			label(x,575,"本局战绩",23,AQUA)
			label(x,634,L.t("击败首领    %d")%r.ledger.bosses,22,TEXT)
			label(x,685,L.t("累计输出    %d")%r.ledger.dealt,22,TEXT)
			label(x,736,L.t("累计承伤    %.1f")%r.ledger.taken,22,TEXT)
			return
		label(x,575,"敌舰编队",23,AQUA)
		if r.voyage.boss_key!="":
			insignia.c = self
			insignia.cartouche(r.voyage.boss_key,Vector2(x+295,556),30,YELLOW,0.0)
			insignia.flush()
		for i in r.voyage.groups.size():
			var names := PackedStringArray()
			for k in r.voyage.groups[i]: names.append(L.t(S.Stats.caption(k)).replace(" · Elite" if L.english else " · 精英","★"))
			label(x,622+i*72,"%02d"%(i+1),18,DIM)
			para(x+40,622+i*72,314,L.list(names),18)
		if r.burden.history.size():
			label(x,778,L.t("苦难    × %d")%r.burden.history.size(),19,Color("ff9d89"))
			label(x,818,r.burden.summary(),17,TEXT)
		return
	var d: Dictionary = D[n]
	var elite: bool = slot>=0 and r.slots[slot].elite
	var a: Array = r.tags(slot) if slot>=0 else r.offer_tags(offer)
	label(x,148,L.fmt("%d 阶    ·    %s",[d.tier,d.kind]),20,tint(n,a))
	label(x,198,d.name,33)
	art.paint(self,offset,n,Vector2(1822,163),88,a)
	var cols := 2 if a.size()<=4 else (3 if a.size()<=9 else 4)
	var side := 36 if cols==2 else (24 if cols==3 else 18)
	for j in a.size():
		var pos := Vector2(x+(j%cols)*(354.0/cols),224+floori(j/float(cols))*(side+4))
		var added: bool = slot>=0 and a[j] not in d.tags
		fleet_icon(a[j],pos.x,pos.y,side)
		label(pos.x+side+5,pos.y+side*0.78,P.NAMES[a[j]],20 if cols==2 else (16 if cols==3 else 12),YELLOW if added else TEXT)
	draw_line(Vector2(x,317),Vector2(1864,317),LINE)
	var mark := YELLOW if elite else AQUA
	draw_line(Vector2(x,330),Vector2(x,351),mark,3.6)
	var usage: String = L.t("货舱有效") if d.cargo else part_type(d.part)
	label(x+13,350,"一次性    /    即时使用" if d.get("instant",false) else L.t("精锐" if elite else "普通")+"    /    "+usage,19,mark)
	effect_text(x,383,354,d,elite,19)
	var spent: bool = (n==42 or (slot<0 and n in DIRECTED)) and r.uses.get(n,0)>=d.cap
	if slot>=0 and n==73 and not r.fitting:
		label(x,493,L.t("本港剩余 %d 次")%(d.cap-int(r.uses.get(n,0))),18,DIM)
		if r.gains.get(n,0): label(x,493,L.t("+%d 层")%r.gains[n],20,YELLOW,352,HORIZONTAL_ALIGNMENT_RIGHT)
	elif not d.get("instant",false):
		label(x,493,"本港次数已用完" if spent else EffectText.limits(d),18,YELLOW if spent else DIM)
	draw_line(Vector2(x,510),Vector2(1864,510),LINE)
	if r.fitting and d.kind in ["经济","叠层","调度"]:
		label(x,546,"无尽模式",21,YELLOW)
		para(x,589,352,"保留阵营羁绊",19,DIM)
	elif d.get("instant",false):
		if n==Run.TRANSFER and a.size():
			label(x,546,"追加阵营",21,AQUA)
			label(x,589,P.NAMES[a[0]],24,YELLOW)
		else:
			label(x,546,"购买后立即结算",21,AQUA)
	elif n in DIRECTED and slot>=0 and drag_from<0:
		var state := Forecast.dispatch_status(r,n)
		var target := Forecast.target_name(r,n)
		var ready := r.can_assign(n) and (target!="" or not r.dispatch_targets(n).is_empty())
		var inset := 0
		if target and n in [73,82]:
			fleet_icon(r.config[n],x,521,34)
			inset = 43
		elif target and n==28:
			var original: int = r.config[28]
			art.paint(self,offset,r.at(original),Vector2(x+19,539),38,r.tags(original))
			inset = 46
		elif target and n==21:
			for item: int in r.keep:
				art.paint(self,offset,r.offers[item],Vector2(x+19+inset,539),38,r.offer_tags(item))
				inset += 46
		label(x+inset,549,state,20,AQUA if target else DIM,352-inset)
		if ready:
			var verb := "指定目标" if not target else "更改目标"
			if n==59: verb = "选择置换原件"
			btn(x,574,352,54,verb,"config %d"%n,AQUA,true)
	elif d.kind=="经济" and slot>=0 and r.owners.get(n,-1)==slot:
		label(x,546,"本轮收益",21,YELLOW)
		var profit := int(r.income.get(d.name,0))
		if n==7: label(x,589,L.t("已送 %d 次刷新")%r.uses.get(n,0),20)
		elif n not in [13,50]: label(x,589,L.t("获得 %d 资金")%profit,20)
		label(x,589 if n in [13,50] else 627,Forecast.economy(r,n),19,AQUA,350)
	elif d.has("target") and r.has(n) and r.owners[n]==slot:
		label(x,546,"本轮记录",21,AQUA)
		label(x,589,L.t("已触发 %d / %d 次     合计 %d 层")%[r.uses.get(n,0),d.cap,r.gains.get(n,0)],19)
		var targets := L.t("结算对象    ")+receivers(n)
		if n==118: targets = Forecast.yard(r,Forecast.departure(r))
		var lines := EffectText.effect_lines(targets,352,17)
		if lines.size()<=2:
			for i in lines.size(): label(x,624+22*i,lines[i],17,AQUA)
		else:
			# A transferred item may have more recipients than fit on two lines.
			label(x,625,"结算对象",17,AQUA)
			var badges := r.stack_targets(n)
			for i in badges.size(): icon(badges[i],x+86+(i%8)*32,604+31*(i>>3),27,AQUA)
	else:
		var other := AQUA if elite else YELLOW
		draw_line(Vector2(x,526),Vector2(x,547),other,3.6)
		var upgrade := EffectText.promotion(n)
		if not upgrade.is_empty():
			upgrade_stats(x,n,upgrade)
		else:
			label(x+13,546,"普通效果" if elite else "精锐效果",21,other)
			effect_text(x,577,352,d,not elite,18)
	# The dossier owns the full reference. On the dock show only live
	# consequences of this loadout, or the sale currently under the cursor.
	var feedback := ""
	if not r.fitting and selected>=0 and Rect2(x,789,168,50).has_point(pointer):
		feedback = "\n".join(Forecast.sale(r,selected))
	elif n==72:
		feedback = Forecast.spark_preview(r,elite)
	elif slot>=0 and r.owners.get(n,-1)==slot:
		feedback = Forecast.mode(r,n)
	if feedback:
		var lines := EffectText.effect_lines(feedback,352,17)
		for k in mini(5,lines.size()): label(x,686+k*21,lines[k],17,YELLOW if not k else TEXT)
	if drag_from>=0:
		mid(x,820,350,"拖动装配    ·    Esc 取消",20,AQUA)
	elif selected>=0 and not r.fitting:
		btn(x,789,168,50,L.t("出售  +%d")%r.sell_value(selected),"sell",YELLOW)
		btn(x+182,789,170,50,"查看档案","info",AQUA)
	else:
		btn(x,789,352,50,"查看档案","info",AQUA)

# Only name changes that use the same unit twice. Distinct units already
# tell the player which two parts of the effect improve.
const UPGRADE_STATS := {
	41:["满槽 · 完美","空槽 · 普通","空槽 · 完美"],
	63:["破阵层数","伤害下限","返还"],85:["直击","贯穿"],87:["尾迹","每层长燃"],
	88:["易伤","每层连珠","武器位"],90:["主炮","刻痕"],91:["冲撞","擦身"],
	96:["过载","每层精准","无赤线"],97:["尾迹","彗尾层数"],98:["命中","停火后"],99:["单束","每层连珠"],
	108:["副目标","折返"],120:["命中窗口","追踪"]
}

func upgrade_stats(x: float,n: int,summary: String) -> void:
	label(x+13,546,"精锐",21,YELLOW)
	draw_line(Vector2(x+78,538),Vector2(x+267,538),Color(YELLOW,0.24),1.4)
	for j in 3: Plate.seal(self,Vector2(x+284+j*23,538),"调度",YELLOW)
	var changes := summary.split("·")
	var names: Array = UPGRADE_STATS.get(n,[])
	for i in changes.size():
		var line := changes[i].strip_edges()
		var y := 604+(i-(changes.size()-1)*0.5)*34
		if names.size()==changes.size():
			label(x+13,y,names[i],18,DIM,118)
			label(x+134,y,line,21,TEXT,216,HORIZONTAL_ALIGNMENT_RIGHT)
		elif changes.size()==1 and line.count("→")==1 and line.substr(0,1).is_valid_int():
			var before := line.get_slice("→",0).strip_edges()
			var after := line.get_slice("→",1).strip_edges()
			var arrow := Vector2(x+128,y-9)
			Chart.glow(self,arrow,Vector2(33,22),Color(YELLOW,0.14))
			draw_line(arrow-Vector2(16,0),arrow,YELLOW,2.0,true)
			Chart.chevron(self,arrow,7,YELLOW,2.0)
			label(x+13,y,before,24,AQUA,88,HORIZONTAL_ALIGNMENT_RIGHT)
			label(x+149,y,after,24,YELLOW,204)
		else:
			label(x+13,y,line,21,TEXT,337)

# The trigger and the outcome use the same words in every view.
func effect_text(x: float,y: float,w: float,d: Dictionary,elite: bool,sz: int,measure := false) -> float:
	var body := L.t(d.elite if elite else d.normal)
	var lines := EffectText.effect_lines(body,w,sz)
	var cut := body.rfind("，",body.find("获得 ")) if d.kind=="叠层" else body.find("，")
	if L.english: cut = body.find(",")
	var pos := 0
	for line: String in lines:
		while pos<body.length() and body[pos]==" ": pos += 1
		if not measure:
			var split := clampi(cut+1-pos,0,line.length())
			var condition := line.left(split)
			if split: label(x,y,condition,sz,AQUA)
			if split<line.length():
				label(x+EffectText.text_width(condition,sz),y,line.substr(split),sz,YELLOW if d.kind=="叠层" else TEXT)
		pos += line.length()
		y += sz+8
	return y+9

func modal_open() -> bool:
	return modal!="" or r.pending.size()>0

func option(text: String, key: String, n := 0) -> void:
	options.append([text,key,n])

func select_transfer(j: int) -> void:
	var targets := r.transfer_targets(j)
	if targets.is_empty():
		r.note = "没有可追加该阵营的已装配插件"
		return
	if r.p.funds<r.price(j):
		r.note = "资金不足"
		return
	options.clear()
	var t: int = r.badges[j]
	modal = L.fmt("追加%s    /    选择已装配插件    ·    支付 %d 资金",[P.NAMES[t],r.price(j)])
	for i: int in targets:
		var id := r.at(i)
		var text := berth(i)+"    "+L.t(D[id].name)
		if r.slots[i].elite: text += "    ·    "+L.t("精锐")
		if r.owners.get(id,-1)!=i: text += L.t("  ·  重复")
		option(text,"transfer %d"%i,id)

const DIRECTED := Run.DIRECTED

# Only a live action gets a hit target. Show the same conditions that
# previously filtered unavailable protocols out of this panel altogether.
func unavailable(n: int) -> String:
	if n in r.blocked: return "本局已移出"
	if not r.has(n): return "未持有"
	if not r.can_assign(n): return "本港次数已用完"
	return ""

func protocols() -> void:
	for i in DIRECTED.size():
		var n: int = DIRECTED[i]
		var data: Dictionary = D[n]
		var reason := unavailable(n)
		var assigned := Forecast.target_name(r,n)
		if not reason and not assigned and r.dispatch_targets(n).is_empty():
			reason = Forecast.dispatch_status(r,n)
		var ready := reason.is_empty()
		var b := Rect2(297,213+i*147,1322,131)
		var hot := ready and zone(b,"config %d"%n)
		var tone := art.primary(n,data.tags)
		var ink := AQUA if ready else DIM
		Chart.plate(self,b,Color("132e41") if hot else (PANEL if ready else BG),AQUA if hot else (Color(AQUA,0.53) if ready else LINE),14)
		var c := b.get_center()
		var center := Vector2(369,c.y)
		if ready: Plate.dial(self,center,47,tone)
		art.paint(self,offset,n,center,77,data.tags)
		if not ready: draw_rect(Rect2(center-Vector2.ONE*46,Vector2.ONE*92),Color(BG,0.46))
		label(449,c.y-4,data.name,27,TEXT if ready else DIM)
		var tier := "精锐" if r.quality(n)==2 else L.t("%d 阶")%data.tier
		label(449,c.y+33,tier,19,YELLOW if r.quality(n)==2 else DIM)
		var lines := EffectText.effect_lines(data.elite if r.quality(n)==2 else data.normal,704,21)
		for j in lines.size():
			label(650,c.y+8+(j-(lines.size()-1)*0.5)*32,lines[j],21,TEXT if ready else DIM)
		if ready:
			var button := Rect2(1390,c.y-28,198,56)
			Chart.control(self,button,ink,not assigned.is_empty(),hot)
			mid(1395,c.y+8,188,assigned if assigned else ("选择置换原件" if n==59 else "指定目标  →"),19,ink)
		else:
			var status := EffectText.effect_lines(reason,206,18)
			for k in status.size(): mid(1386,c.y+6+(k-(status.size()-1)*0.5)*25,206,status[k],18,ink)

func no_target() -> void:
	var line := ""
	if current in DIRECTED and modal==D[current].name:
		var card: Dictionary = D[current]
		var center := Vector2(960,410)
		Plate.dial(self,center,115,art.primary(current,card.tags))
		art.paint(self,offset,current,center,163,card.tags)
		line = Forecast.dispatch_status(r,current)
	mid(295,669,1320,line if line else "暂无可选目标",30,TEXT)

func configure(n: int) -> void:
	current = n
	options.clear()
	modal = D[absi(n)].name
	var targets := r.dispatch_targets(n)
	var assigned: int = r.config.get(n,-1)
	# Keep a resting target in the picker so it can still be changed.
	if r.can_assign(n) and assigned>=0 and assigned not in targets:
		if (n==28 and r.at(assigned)) or (n in [73,82] and assigned<P.NAMES.size()): targets.push_front(assigned)
	for j: int in targets:
		match n:
			21:
				var id := r.offers[j]
				option("%02d    %s"%[j+1,L.t(D[id].name)],"keep "+str(j),id)
			28,59:
				var id := r.at(j)
				var key := "set " if n==28 else "trade "
				option(berth(j)+"    "+L.t(D[id].name),key+str(j),id)
			73: option(L.t(P.NAMES[j])+"    ·    "+L.t("%d 层")%r.p.layers[j],"set %d"%j)
			82: option(L.t(P.NAMES[j]),"set %d"%j)

func picked(key: String) -> bool:
	var j := key.get_slice(" ",1).to_int()
	if key.begins_with("keep "): return j in r.keep
	return key.begins_with("set ") and j==r.config.get(current,-1)

const CHOICE_BADGE_Y := 465
const CHOICE_BADGE_SIZE := 34
var hover_lift := PackedFloat32Array()
var sparkle := 0.0
var draft_age := 0.0

func choice_hit(j: int,columns: int) -> Rect2:
	var w := minf(502,1320.0/columns)
	return Rect2(960+(j-columns*0.5)*w+9,220,w-18,660)

func _process(dt: float) -> void:
	if not visible or not r or not lights.is_processing(): return
	if r.pending.is_empty():
		if drafting and draft_age<1.1 and not modal_open():
			draft_age += dt
			queue_redraw()
		return
	var count: int = r.pending[0].choices.size()
	hover_lift.resize(count)
	sparkle += dt
	var repaint := sparkle<1.02
	for j in count:
		var hot := choice_hit(j,count).has_point(pointer)
		var h := move_toward(hover_lift[j],1.0 if hot else 0.0,dt*7)
		repaint = repaint or hot or h!=hover_lift[j]
		hover_lift[j] = h
	if repaint: queue_redraw()

static func choice_size(columns: int) -> int:
	return 16 if columns>3 else 22

static func choice_pad(lines: int,sz: int) -> float:
	return maxf(0,(5-lines)*(sz+8)*0.38)

func choice_baseline(sz: int) -> float:
	return CHOICE_BADGE_Y+CHOICE_BADGE_SIZE+22+FONT.get_ascent(sz)

# Announce existing synergies, never a projected activation. A new copy may
# land in cargo, replace a duplicate or merge, each with different results.
func reward_badges(n: int,x: float,y: float,w: float) -> void:
	var tags := r.available_tags(n)
	if tags.is_empty(): return
	var size_px := 19 if w>350 else 17
	var used := -8.0
	var labels := PackedStringArray()
	for t: int in tags:
		var text: String = L.t(P.NAMES[t])+(L.t(" · 已激活") if r.p.active(t) else "")
		labels.append(text)
		used += EffectText.text_width(text,size_px)+54
	if used>w-14:
		used = -8.0
		for j in tags.size():
			labels[j] = L.t(P.NAMES[tags[j]])
			used += EffectText.text_width(labels[j],size_px)+54
	if used>w-14:
		strip(n,x,y,w,CHOICE_BADGE_SIZE,tags)
		return
	var left := x+(w-used)*0.5
	for j in tags.size():
		var t: int = tags[j]
		var active := r.p.active(t)
		var c := Color(EffectText.ACCENT[t])
		var width := EffectText.text_width(labels[j],size_px)+46
		if active: Chart.glow(self,Vector2(left+22,y+17),Vector2(52,38),Color(c,0.22))
		fleet_icon(t,left+4,y+3,28)
		label(left+36,y+24,labels[j],size_px,TEXT if active else Color("bed1e1"))
		left += width+8

func discovery(j: int) -> void:
	var hit := choice_hit(j,options.size())
	var x := hit.position.x
	var w := hit.size.x+18
	var n: int = options[j][2]
	var d: Dictionary = D[n]
	var accent := tint(n)
	var hot := zone(hit,options[j][1])
	var age := sparkle-j*0.067 if lights.is_processing() else 1.0
	var lift := -10.0*smoothstep(0.0,1.0,hover_lift[j]) if j<hover_lift.size() else 0.0
	lift += 9.0*(1.0-smoothstep(0,0.32,age))
	var rect := Rect2(x,232+lift,w-18,640)
	var middle := rect.get_center().x
	var wide := options.size()<=3
	var radius := minf(81,(w-26)/3.5)
	var center := Vector2(middle,332+lift)
	if hot: Chart.glow(self,center,Vector2(w*0.64,246),Color(accent,0.29))
	Plate.reward(self,rect,accent,hot,d.tier,sparkle*0.68)
	award.field(rect,center,radius,accent,hot,age)
	Plate.dial(self,center,radius,accent,0.19*(1.0-smoothstep(0.0,0.64,age))+(0.12*sparkle if hot else 0.0))
	art.paint(self,offset,n,center,radius*1.83,r.available_tags(n))
	label(x+24,277+lift,L.t("%d 阶")%d.tier,18,YELLOW if d.tier>=5 else accent)
	label(x+19,277+lift,d.kind,18,Color(KIND[d.kind]),w-61,HORIZONTAL_ALIGNMENT_RIGHT)
	mid(x,450+lift,w-18,d.name,32 if wide else 25)
	reward_badges(n,x,CHOICE_BADGE_Y+lift,w-18)
	var sz := choice_size(options.size())
	draw_line(Vector2(x+20,511+lift),Vector2(x+w-38,511+lift),Color(accent,0.35))
	var lines := EffectText.effect_lines(d.normal,w-58,sz).size()
	var pad := choice_pad(lines,sz)
	effect_text(x+20,choice_baseline(sz)+pad+lift,w-58,d,false,sz)
	if r.pin==n and r.pending[0].type==0:
		Chart.frame(self,rect.grow(-8),Plate.GOLD,16,2.1)
		Chart.flare(self,Vector2(middle,rect.position.y+9),12,YELLOW)
	var foot := 708.0+lift
	var type_ink := accent.lerp(TEXT,0.42)
	draw_line(Vector2(x+27,foot-22),Vector2(x+w-45,foot-22),Color(accent,0.24))
	var use := L.t("货舱有效") if d.cargo else part_type(d.part)
	Plate.seal(self,Vector2(middle-20-EffectText.text_width(use,19)*0.5,foot+14),d.kind,accent)
	mid(x,foot+21,w-18,use,19,type_ink)
	mid(x,foot+59,w-18,EffectText.limits(d),18,DIM)
	var task: int = r.pending[0].type
	var action := "领取" if task==0 else "确定置换"
	if task in [4,9]:
		action = L.t("上架" if task==4 else "预订")+L.t("  ·  预计 %d 资金")%r.quoted(n,int(task==4))
	var fs := 23 if EffectText.text_width(L.t(action),23)<=hit.size.x*0.60 else 18
	mid(x,rect.end.y-32,w-18,action,fs,YELLOW if hot else accent.lerp(TEXT,0.58))

func popup() -> void:
	zones.clear()
	var choices := r.pending.size()>0
	if not choices: draw_rect(Rect2(-offset,size),Color(BG,0.94))
	var title := modal
	if choices:
		var task: Dictionary = r.pending[0]
		title = {0:"三连发现",4:"初见星图  /  选择上架商品",9:L.t("预订下次刷新  /  还可选 %d 件")%task.left,59:"货舱置换"}[task.type]
		options.clear()
		for i: int in task.choices.size():
			var n: int = task.choices[i]
			option(D[n].name,"choice %d"%i,n)
		var ink := YELLOW if task.type==0 else AQUA
		award.c = self
		award.stage(ink,sparkle if lights.is_processing() else 1.0)
		var heading := L.t(title).split("  /  ")
		mid(238,143,1444,heading[0],40,ink)
		if heading.size()>1: mid(238,190,1444,heading[1],23,TEXT)
	else:
		box(Rect2(238,99,1444,882),BG)
		label(295,174,title,34,AQUA)
		btn(1450,130,163,54,"返回   Esc" if focus>=0 else "关闭   Esc","close")
	if modal=="调度协议":
		protocols()
		return
	if modal=="本轮账单":
		ledger()
		return
	if modal=="插件档案":
		var d: Dictionary = D[current]
		var shown: Array = archive_tags if archive_tags.size() else d.tags
		Plate.dial(self,Vector2(416,370),111,tint(current,shown))
		art.paint(self,offset,current,Vector2(416,370),171,shown)
		mid(270,555,292,d.name,38)
		strip(current,270,588,292,49,shown)
		label(601,253,EffectText.limits(d) if d.get("instant",false) else L.t("普通    ")+EffectText.limits(d),23,DIM)
		effect_text(601,300,970,d,false,23)
		if not d.get("instant",false):
			label(601,453,"精锐",23,YELLOW)
			effect_text(601,500,970,d,true,23)
		elif current==Run.TRANSFER and shown.size():
			label(601,453,L.t("可能追加    " if focus>=0 else "本次追加    ")+L.t(P.NAMES[shown[0]]),23,YELLOW)
		var names := EffectText.terms(d)
		if names.size():
			btn(309,685,216,52,"生效说明" if show_terms else "术语释义","terms",AQUA,show_terms)
		if show_terms:
			for i in names.size():
				label(601,696+i*33,names[i],21,AQUA,129)
				label(735,696+i*33,EffectText.TERMS[names[i]],21,TEXT,830)
		else:
			para(601,710,970,"\n".join(EffectText.effect_lines(EffectText.rule_text(d),970,21)),21,DIM)
		para(300,871,1270,d.story,23,AQUA)
		return
	if options.is_empty():
		no_target()
		return
	if choices:
		for j in options.size(): discovery(j)
		if r.pending[0].type in [4,9]:
			mid(254,938,1412,L.t("余额  %d")%r.p.funds,23,YELLOW)
		if r.pending[0].type==59:
			var idx: int = r.pending[0].slot
			btn(1450,119,163,54,"返回   Esc","reselect")
			var spent := L.t("移除 ")+L.t(D[r.at(idx)].name)
			var badges := Forecast.lost_badges(r,idx)
			mid(254,938,1412,spent+("    ·    "+badges if badges else ""),21,YELLOW)
		if r.pending[0].type==0 and r.rerolls>0:
			btn(300,901,247,50,L.t("重抽  ×%d")%r.rerolls,"reroll",YELLOW)
			if r.discovery_rank==2:
				for j in options.size(): btn(630+j*285,901,263,50,L.t("已保留" if r.pin==options[j][2] else "保留")+"  "+L.t(options[j][0]),"pin %d"%j,AQUA)
		return
	var active := 0
	for j in options.size():
		if picked(options[j][1]):
			active = j
			break
	for j in options.size():
		var assigned := picked(options[j][1])
		if options.size()<=3 or (options.size()==4 and options[j][1].get_slice(" ",0) in ["keep","set"]):
			var entry: Array = options[j]
			var id: int = entry[2]
			var part: int = entry[1].get_slice(" ",1).to_int()
			var width := minf(598,1315.0/options.size())
			var tile := Rect2(960+(j-0.5*options.size())*width+12,249,width-24,389)
			var hue := tint(id) if id else Color(EffectText.ACCENT[part])
			var over := zone(tile,entry[1])
			if over: active = j
			Plate.reward(self,tile,hue,over,D[id].tier if id else 0,0)
			var center := tile.get_center()-Vector2(0,41)
			Plate.dial(self,center,86 if options.size()==4 else 111,hue)
			if id: art.paint(self,offset,id,center,164,r.offer_tags(part) if id==Run.TRANSFER else r.available_tags(id))
			else: icon(part,center.x-65,center.y-65,130,hue)
			mid(tile.position.x+9,562,tile.size.x-18,entry[0],22 if options.size()==4 else 24,TEXT)
			if assigned: Plate.focus(self,tile)
			var action := ("取消指定" if over else "已指定") if assigned else "指定目标"
			if entry[1].begins_with("trade"): action = "查看候选"
			if over or assigned: mid(tile.position.x,606,tile.size.x,action,20,YELLOW if assigned else hue)
			continue
		var entry: Array = options[j]
		var id: int = entry[2]
		var part: int = entry[1].get_slice(" ",1).to_int()
		var rows := ceili(options.size()/2.0)
		var step := 445.0/rows
		var tile := Rect2(300+666*(j%2),225+(j>>1)*step,624,step-15)
		var over := zone(tile,entry[1])
		if over: active = j
		var shown: Array = r.offer_tags(part) if id==Run.TRANSFER else (D[id].tags if id else [])
		var hue := tint(id,shown) if id else Color(EffectText.ACCENT[part])
		var rim := YELLOW if assigned else (AQUA if over else hue)
		Chart.plate(self,tile,Color("0f2031").lerp(rim,0.13 if over else (0.08 if assigned else 0.018)),rim if assigned or over else LINE.lerp(rim,0.31),12,2 if assigned else 1.5)
		var side := minf(112,tile.size.y-15)
		var cy := tile.get_center().y
		var center := Vector2(tile.position.x+side+9,cy)
		if side>72: Plate.dial(self,center,side*0.52,hue)
		if id: art.paint(self,offset,id,center,side,shown)
		else: icon(part,center.x-side*0.39,cy-side*0.39,side*0.78,hue)
		var x := center.x+side*0.94+14
		var end := tile.end.x
		var tag := L.t("取消指定") if assigned and over else ""
		label(x,cy+8,entry[0],24 if side>72 else 21,TEXT,end-x-(116 if tag else 50))
		if assigned:
			Plate.focus(self,tile)
			if tag: label(end-130,cy+7,tag,17,YELLOW,111,HORIZONTAL_ALIGNMENT_RIGHT)
			else: Plate.seal(self,Vector2(end-36,cy),"调度",YELLOW)
		elif over:
			stroke_at(Vector2(end-37,cy),[-4,-8,4,0,-4,8],AQUA)

	var parts: PackedStringArray = options[active][1].split(" ")
	if parts[0] in ["transfer","trade","set","keep"]:
		var lines := Forecast.option(r,current,parts[0],parts[1].to_int(),offer)
		var frame := Rect2(300,696,1290,234)
		Chart.plate(self,frame,Color("0d1c2c"),Color("3e6172"),17)
		var n: int = options[active][2] if options[active][2] else current
		var at := Vector2(433,812)
		var target := parts[1].to_int()
		var faction := parts[0]=="set" and current in [73,82]
		var hue := Color(EffectText.ACCENT[target]) if faction else tint(n)
		Plate.dial(self,at,73,hue)
		if faction: icon(target,at.x-46,at.y-46,92,hue)
		else: art.paint(self,offset,n,at,104,r.offer_tags(target) if n==Run.TRANSFER else r.available_tags(n))
		if parts[0]!="transfer" or EffectText.text_width(lines[1],26)<508:
			label(590,824,lines[0],31,TEXT,372)
			if not lines[1] and not lines[2]: return
			draw_line(Vector2(987,754),Vector2(987,872),Color(hue,0.53),1.5)
			label(1035,806 if lines[2] else 822,lines[1],26,hue,524)
			if lines[2]: label(1035,856,lines[2],22,YELLOW,524)
			return
		for k in 3:
			var sz := 28 if k==0 else 22
			var rows := EffectText.effect_lines(lines[k],973,sz)
			for idx in rows.size():
				label(553,758+63*k+idx*28,rows[idx],sz,[AQUA,TEXT,YELLOW][k])

func _draw() -> void:
	if not visible or not r: return
	offset = (size-Vector2(1920,1080))/2
	Chart.sky(self,size)
	draw_set_transform(offset)
	hangar.c = self
	drag_badge.visible = drag_from>=0 and not modal_open() and not drafting
	if drag_badge.visible: drag_badge.queue_redraw()
	lights.position = offset
	lights.visible = lights.is_processing() and not drafting and not modal_open()
	lights.elite.clear()
	lights.market.reset(r.frozen)
	if not r.pending.is_empty():
		ship.hide()
		popup()
		return
	if not drafting:
		draw_line(Vector2(30,90),Vector2(1890,90),Color("34495d"),1.5)
		draw_line(Vector2(30,90),Vector2(160,90),AQUA,2.5)
	zones.clear()
	hover_lift.clear()
	sparkle = 0
	if drafting:
		award.c = self
		var age := draft_age if lights.is_processing() else 1.1
		award.verdict(YELLOW,age)
		if r.voyage and not r.voyage.boss_key.is_empty():
			insignia.c = self
			insignia.cartouche(r.voyage.boss_key,Vector2(103,97),51,YELLOW,0.74*smoothstep(0,0.68,age))
			insignia.flush()
		if r.endless: challenges()
		else: ordeals()
		if modal=="退出航程": exit_popup()
		elif modal_open(): popup()
		return
	label(34,63,"最终整备" if r.fitting else "休整港",33)
	if r.bans.size(): btn(181,20,150,56,"本局阵营","bans",DIM)
	if r.fitting:
		label(365,61,"第 15 波已完成",28,AQUA)
	else:
		label(365,61,L.fmt("第 %d 波    %s",[r.wave,r.voyage.title()]),28,AQUA)
		label(769,60,L.t("敌舰 %d 批")%r.voyage.groups.size(),21,DIM)
		if r.burden.history.size(): label(968,60,L.t("苦难  × %d")%r.burden.history.size(),21,Color("ff9d89"))
		coin(Vector2(1358,50),YELLOW)
		label(1383,61,"%02d"%r.p.funds,30,YELLOW)
		btn(1484,20,218,56,"调度协议","dispatch",AQUA)
	label(1102,60,L.t("%d 分")%r.ledger.score,22,AQUA,194,HORIZONTAL_ALIGNMENT_RIGHT)
	btn(1716,20,174,56,"返回标题","exit",DIM)
	faction_rows()
	if r.fitting: staging()
	else: shelf()
	fittings()
	inspector()
	departure()
	if not r.fitting and key_at(pointer)=="launch":
		var loss := r.p.funds-(2 if r.can_deposit() else 0)
		var summary := L.t("剩余救援 %d 次")%r.rescues
		if loss>0: summary += L.t("    ·    离港扣除余款 %d")%loss
		mid(1484,1018,406,summary,19,DIM)
	if modal=="阵营羁绊": faction_popup()
	elif modal=="退出航程": exit_popup()
	elif modal_open(): popup()

# The sector chart and the statement share the same ordered receipt.
# Dividends credited during a refit are not recorded in the arrival ledger.
func income_sources() -> Dictionary:
	var lines := r.income.duplicate()
	var balance := r.p.funds+r.spent
	for amount: int in lines.values(): balance -= amount
	if balance>0: lines["本轮分红"] = balance
	return lines

func account_pair(y: int,caption: String,value: String,ink := TEXT) -> void:
	label(998,y,caption,21,DIM)
	label(1270,y,value,22,ink,314,HORIZONTAL_ALIGNMENT_RIGHT)

func ledger() -> void:
	const SOURCE_COLORS := {"拨款":AQUA,"利息":Color("a4b8d2"),"本金":Color("809ab6"),"出售":Color("c9d8e2"),
		"分红":YELLOW,"本轮分红":Color("d8b376"),"苦难奖励":Color("de9d83")}
	var lines := income_sources()
	var total := r.p.funds+r.spent
	label(538,173,L.t("第 %d 波")%r.wave,22,DIM)
	label(757,173,L.t("总收入  %d")%total,24,TEXT)
	label(951,173,L.t("支出  %d")%r.spent,24,TEXT)
	coin(Vector2(1178,163),YELLOW)
	label(1208,174,L.t("余额  %d")%r.p.funds,29,YELLOW)
	box(Rect2(295,214,648,527))
	label(327,265,"资金来源",25,AQUA)
	draw_line(Vector2(328,290),Vector2(910,290),LINE,1.5)
	var p := Vector2(456,510)
	Chart.glow(self,p,Vector2(308,298),Color("337b993e"))
	draw_arc(p,111,0,TAU,96,Color("7093a9"),1.5,true)
	for tick in 60:
		var axis := Vector2.from_angle(TAU*tick/60)
		draw_line(p+axis*116,p+axis*(125 if tick%5==0 else 120),DIM if tick%5==0 else LINE,1.5,true)
	mid(353,497,206,"总收入",21,DIM)
	mid(353,554,206,str(total),45,TEXT)
	var angle := -PI*0.5
	var row := 0
	var pitch := minf(51.0,376.0/maxi(1,lines.size()-1))
	for key: String in lines:
		var hue: Color = SOURCE_COLORS.get(key,Color("87aeda"))
		var arc: float = TAU*lines[key]/maxi(total,1)
		var gap := minf(arc*0.08,0.017) if lines.size()>1 else 0.0
		draw_arc(p,95,angle+gap,angle+arc-gap,maxi(3,ceili(arc*22)),hue,10,true)
		var y := 517+(row-(lines.size()-1)*0.5)*pitch
		Chart.flare(self,Vector2(620,y-8),6,hue)
		label(646,y,"上波分红" if key=="分红" else key,21,TEXT)
		label(796,y,"+%d"%lines[key],22,hue,110,HORIZONTAL_ALIGNMENT_RIGHT)
		row += 1
		angle += arc
	box(Rect2(966,214,655,527))
	label(998,265,"经营明细",25,AQUA)
	draw_line(Vector2(998,290),Vector2(1587,290),LINE,1.5)
	account_pair(335,"插件与分红收入","+%d"%r.earnings(),AQUA)
	account_pair(382,"折扣与免费刷新节省",str(r.refunds))
	account_pair(429,"手动刷新",L.t("%d 次    /    付费 %d 次")%[r.rolls,r.paid_rolls])
	account_pair(476,"剩余免费刷新",L.t("%d 次")%r.p.free)
	var report := Forecast.departure(r)
	var deposit := report.saved>0
	label(998,544,"本次离港",25,YELLOW)
	draw_line(Vector2(998,562),Vector2(1587,562),LINE,1.5)
	account_pair(604,"存款",L.t("本金 2    /    净息 +%d")%report.saved_bonus if deposit else "本轮无存款")
	var leftover := r.p.funds-(2 if deposit else 0)
	account_pair(650,"未存余款",L.t("%d    /    其中苦难奖励 %d")%[leftover,r.temporary_balance()],YELLOW)
	if r.has(118): account_pair(696,D[118].name,Forecast.yard(r,report),AQUA)
	elif r.has(8): account_pair(696,D[8].name,Forecast.economy(r,8),AQUA)
	var top := 841-21*int(maxi(0,r.changes.size()-1)/6.0)
	label(322,841,"上波新增层数",22,AQUA)
	if r.changes.is_empty(): label(519,841,"暂无新增层数",21,DIM)
	for i in r.changes.size():
		label(519+i%6*183,top+42*int(i/6.0),r.changes[i],20,TEXT,175)
	draw_line(Vector2(298,902),Vector2(1620,902),LINE,1.5)
	label(316,948,"苦难奖励优先使用，不可存入金库。离港时未存余款与本轮优惠清空。",21,DIM)

func exit_popup() -> void:
	zones.clear()
	draw_rect(Rect2(-offset,size),Color(BG,0.81))
	var rect := Rect2(596,351,728,378)
	draw_rect(rect.grow(9),Color("030811",0.5))
	box(rect,PANEL,Color("365069"))
	draw_rect(Rect2(597,352,726,3),AQUA)
	var center := Vector2(690,454)
	draw_circle(center,46,Color(AQUA,0.07))
	draw_arc(center,43,-2.6,2.6,64,Color(AQUA,0.45),2,true)
	stroke_at(center,[17,-17,17,15,-20,15],AQUA,3)
	stroke_at(center,[-7,2,-20,15,-7,28],AQUA,3)
	label(769,436,"返回标题？",37)
	label(769,481,r.voyage.title() if r.endless else L.fmt("第 %02d 波    /    %s",[r.wave,r.voyage.title()]),22,AQUA)
	label(646,560,"当前进度会保存在本机，可从标题页继续航程。",24,TEXT)
	draw_line(Vector2(646,596),Vector2(1274,596),LINE)
	btn(646,625,288,65,"保存并返回标题","title",AQUA)
	btn(953,625,321,65,"返回    Esc" if drafting or r.fitting else "继续休整    Esc","close",AQUA,true)

func faction_summary(t: int) -> Array[String]:
	return Effects.describe(r.p,t)

func faction_popup() -> void:
	zones.clear()
	zone(Rect2(-offset,size),"close")
	zone(Rect2(92,64,1736,952),"")
	draw_rect(Rect2(-offset,size),Color(BG,0.92))
	Atlas.draw(self,focus)

func key_at(pt: Vector2) -> String:
	for j in range(zones.size()-1,-1,-1):
		if zones[j][0].has_point(pt): return zones[j][1]
	return ""

func handle(event: InputEvent) -> void:
	if arrival.visible:
		arrival.handle(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if modal=="阵营羁绊" and event.keycode in [KEY_LEFT,KEY_RIGHT]:
			var factions := faction_order(true)
			execute("tag %d"%factions[posmod(factions.find(focus)+(1 if event.keycode==KEY_RIGHT else -1),factions.size())])
			return
		if drafting and not modal_open():
			if event.keycode in [KEY_LEFT,KEY_RIGHT]:
				reward_index = posmod(reward_index+(1 if event.keycode==KEY_RIGHT else -1),3)
				flow.lab.audio.notify("ui_detent")
				queue_redraw()
			elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]: execute("claim %d"%reward_index)
			elif event.keycode==KEY_ESCAPE: execute("exit")
			return
		if modal=="退出航程" and event.keycode in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
			execute("close")
			return
		if event.keycode==KEY_ESCAPE and pressed!="":
			pressed = ""
			drag_from = -1
			queue_redraw()
			return
		if event.keycode==KEY_ESCAPE and not r.pending.is_empty() and r.pending.front().type==59: execute("reselect")
		elif event.keycode==KEY_ESCAPE and not r.pending.size(): execute("close" if modal_open() else "exit")
		elif pressed=="" and not modal_open() and flow:
			if flow.lab.preferences.matches("roll",event): execute("roll")
			elif flow.lab.preferences.matches("freeze",event): execute("lock")
		return
	if event is InputEventMouse:
		pointer = event.position-offset
		queue_redraw()
	if event is InputEventMouseMotion and pressed.begins_with("slot ") and pointer.distance_to(origin)>6:
		var i := pressed.get_slice(" ",1).to_int()
		if r.at(i): drag_from = i
	if not event is InputEventMouseButton: return
	var key := key_at(pointer)
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and not modal_open():
		if pressed!="" or drag_from>=0: return
		armed_id = 0
		show_terms = false
		if key.begins_with("reward "):
			execute(key)
			return
		if key.begins_with("slot ") or key.begins_with("offer "):
			var i := key.get_slice(" ",1).to_int()
			current = r.at(i) if key.begins_with("slot ") else r.offers[i]
			archive_tags = r.tags(i) if key.begins_with("slot ") else r.offer_tags(i)
			if current:
				modal = "插件档案"
				flow.lab.audio.notify("ui_page")
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		origin = pointer
		pressed = key
		if key!="offer %d"%offer: armed_id = 0
		return
	if drag_from>=0:
		if key.begins_with("slot "):
			var dest := key.get_slice(" ",1).to_int()
			if dest!=drag_from:
				r.exchange(drag_from,dest)
				if dest<8 and r.at(dest):
					lights.pulse(slot_rect(dest),tint(r.at(dest),r.tags(dest)))
				elif drag_from<8 and r.at(drag_from):
					lights.pulse(slot_rect(drag_from),tint(r.at(drag_from),r.tags(drag_from)))
				checkpoint()
				flow.lab.audio.notify("fit" if dest<8 else "ui_clasp",1.0 if dest<8 else 0.81)
			selected = dest
			offer = -1
			focus = -1
	elif key!="" and key==pressed: execute(key)
	drag_from = -1
	pressed = ""

func checkpoint() -> void:
	if flow and flow.dock==self: flow.session.dock_changed()

static func part_type(part: int) -> String:
	if L.english: return "Shield" if part==2 else L.t(Run.PART[part])
	return Run.PART[part]+"型"

static func berth(i: int) -> String:
	return L.fmt("%s %d",[Run.PART[i>>1],i%2+1]) if i<8 else L.t("货舱 %d")%(i-7)

func execute(key: String) -> void:
	if key=="terms" and modal=="插件档案":
		show_terms = not show_terms
		flow.lab.audio.notify("ui_detent")
		queue_redraw()
		return
	show_terms = false
	# A purchased card or a discovery can itself form a triple. Show the
	# actual winning slot after any chained discovery dialogs have closed.
	var before := r.triples
	var slots := r.slots.duplicate()
	var discovery: bool = key.begins_with("choice ") and not r.pending.is_empty() and r.pending[0].type==0
	_action(key)
	if not r.pending.is_empty() and key.get_slice(" ",0) in ["choice","reroll"]:
		sparkle = 0.0
		hover_lift.clear()
	if r.triples>before:
		flow.lab.audio.notify("ui_discovery")
		for i in slots.size():
			if r.slots[i].get("elite",false) and not slots[i].get("elite",false):
				lights.promote(slot_rect(i))
				break
	elif discovery:
		flow.lab.audio.notify("ui_clasp",1.20)
		for i in slots.size():
			if slots[i].is_empty() and r.at(i):
				lights.deliver(slot_rect(i))
				break
	if visible and flow:
		match key.get_slice(" ",0):
			"ledger","dispatch","bans","info","model","config","tag","reward","trade":
				flow.lab.audio.notify("ui_page")
			"close","reselect": flow.lab.audio.notify("ui_page",0.86)
			"slot","all": flow.lab.audio.notify("ui_detent",1.0 if selected>=0 else 0.84)
			"keep","pin","set": flow.lab.audio.notify("ui_clasp")
			"lock": flow.lab.audio.notify("freeze" if r.frozen else "thaw")
			"reroll": flow.lab.audio.notify("ui_ratchet",1.14)
	if visible and key.get_slice(" ",0) in ["offer","take","claim","set","keep","transfer","choice","trade","reselect","pin","reroll","lock","roll","up","sell"]:
		checkpoint()

func _action(key: String) -> void:
	var a := key.split(" ")
	var j := a[1].to_int() if a.size()>1 else -1
	if drafting and a[0] not in ["exit","close","title","reward","claim","take","choice","reroll","pin"]: return
	if r.fitting and a[0] not in ["exit","close","title","info","model","slot","tag","all","launch","bans"]: return
	if r.endless and a[0] not in ["exit","close","title","claim","reward"]: return
	queue_redraw()
	if a[0]=="close" and modal=="插件档案" and focus>=0:
		modal = "阵营羁绊"
		return
	modal = ""
	if a[0]!="offer": armed_id = 0
	match a[0]:
		"reward":
			if r.endless:
				if j>=0 and j<3: reward_index = j
				return
			if not drafting or j<0 or j>=r.burden.choices.size(): return
			reward_index = j
			current = r.burden.choices[j].id
			archive_tags = draft_tags(r.burden.choices[j])
			modal = "插件档案"
		"claim":
			if r.endless:
				if drafting and r.next_challenge(j):
					flow.lab.audio.notify("upgrade")
					hide()
					flow.launch(r.voyage)
			elif drafting: begin_claim(j)
			return
		"take":
			if drafting: commit_claim(j)
			return
		"exit":
			modal = "退出航程"
		"bans": flow.bans.open(r)
		"title":
			flow.title()
			return
		"ledger": modal = "本轮账单"
		"dispatch": modal = "调度协议"
		"config": configure(j)
		"model":
			if focus<0: return
			current = j
			archive_tags = [focus] if j==Run.TRANSFER else r.available_tags(j)
			modal = "插件档案"
		"info":
			current = r.at(selected) if selected>=0 else r.offers[offer]
			archive_tags = r.tags(selected) if selected>=0 else r.offer_tags(offer)
			modal = "插件档案"
		"set":
			r.dispatch(current,j)
			if r.config.has(current):
				lights.deliver(slot_rect(r.owners[current]))
				if current==28: lights.send(slot_rect(r.owners[28]).get_center(),slot_rect(j).get_center())
		"keep":
			r.toggle_mark(j)
			if r.keep.size()<r.quality(21): configure(current)
			else:
				var w := 1104.0/r.offers.size()
				for k: int in r.keep: lights.send(slot_rect(r.owners[21]).get_center(),Vector2(359+(k+0.5)*w,251))
		"trade": r.trade(j)
		"reselect":
			if r.back_from_trade(): configure(59)
		"transfer":
			if r.transfer(offer,j):
				lights.deliver(slot_rect(j))
				flow.lab.audio.notify("upgrade")
				selected = j
				offer = -1
		"choice":
			var task: Dictionary = r.pending.front()
			var dest: int = task.get("slot",-1)
			r.choose(j)
			if task.type!=0: flow.lab.audio.notify("ui_clasp",1.18)
			if task.type==59 and dest>=0: lights.deliver(slot_rect(dest))
			if task.type==4 and dest>=0:
				var w := 1104.0/r.offers.size()
				lights.stock(Rect2(365+dest*w,178,w-12,284))
			if drafting:
				finish_draft()
				return
		"pin":
			var choice: int = r.pending[0].choices[j]
			r.pin = choice if choice!=r.pin else -1
		"reroll": r.reroll_discovery()
		"all": show_all = not show_all
		"tag":
			focus = j
			modal = "阵营羁绊"
		"close": focus = -1
		"offer":
			selected = -1
			if j==offer and armed_id!=0 and armed_id==r.offers[j]:
				if armed_id==Run.TRANSFER:
					select_transfer(j)
				else:
					r.buy(j)
					if not r.offers[j]:
						flow.lab.audio.notify("buy")
						if armed_id in DIRECTED: selected = r.owners.get(armed_id,-1)
					offer = -1
				armed_id = 0
			else:
				flow.lab.audio.notify("cursor")
				offer = j
				armed_id = r.offers[j]
			focus = -1
		"slot":
			focus = -1
			offer = -1
			selected = -1 if selected==j else j
		"lock": r.frozen = not r.frozen
		"roll":
			offer = -1
			var prior := r.rolls
			var coupons := int(r.uses.get(7,0))
			var awarded := int(r.gains.get(73,0))
			var stamps := {}
			for n: int in [21,28,82]:
				if r.eligible_economy(n): stamps[n] = slot_rect(r.owners[n]).get_center()
			r.refresh()
			if not r.at(selected): selected = -1
			if r.rolls>prior:
				# These cards have just arrived. Never shatter the old ice over them.
				lights.market.reset(false)
				lights.market.elapsed = 1.0
				flow.lab.audio.notify("ui_ratchet")
				var w := 1104.0/r.offers.size()
				for k in r.offers.size():
					var source: int = r.receipts.get(k,0)
					if stamps.has(source): lights.send(stamps[source],Vector2(359+(k+0.5)*w,251),YELLOW)
					if source==21 or not r.offers[k]: continue
					lights.stock(Rect2(365+k*w,178,w-12,284))
				if r.uses.get(7,0)>coupons: lights.send(Vector2(962,130),Vector2(1417,130),AQUA)
				if int(r.gains.get(73,0))>awarded:
					var t: int = r.config[73]
					var rows := faction_order()
					var step := minf(89,792.0/rows.size())
					var emblem := Vector2(89,176+(rows.find(t)+0.5)*step)
					lights.send(slot_rect(r.owners[73]).get_center(),emblem,Color(EffectText.ACCENT[t]))
		"up":
			var prior := r.tier
			r.upgrade()
			if r.tier>prior: flow.lab.audio.notify("upgrade")
		"sell":
			if selected>=0 and r.at(selected):
				flow.lab.audio.notify("ui_refund")
				var from := slot_rect(selected).get_center()
				lights.send(from,Vector2(1358,50))
				var extras := r.sale_sources(selected)
				for n: int in extras: lights.send(slot_rect(r.owners[n]).get_center(),Vector2(1358,50),AQUA,0.1)
				if r.at(selected)!=70 and D[r.at(selected)].tier>=3 and r.stack_target(70)>=0 and r.eligible_economy(70):
					lights.send(from,slot_rect(r.partner(70)).get_center(),AQUA)
			r.sell(selected)
			selected = -1
		"launch":
			if r.pending.size(): return
			arrival.finish()
			if r.fitting:
				if not r.seal(): return
			else: r.leave()
			hide()
			flow.launch(r.voyage)
			return
	r.rebuild()

# A choice and its enemy modifier are one atomic transaction. A target
# picker is reversible, including the replacement of an item in full cargo.
func draft_tags(choice: Dictionary) -> Array:
	return [choice.tag] if choice.id==Run.TRANSFER else r.available_tags(choice.id)

# Group the status once even for three-tag cards. Leave enough padding
# for the longest combination of two minor names and a major.
static func reward_affiliations(a: Array, active: Array) -> String:
	var ready := PackedStringArray()
	var other := PackedStringArray()
	for t: int in a:
		if t in active: ready.append(L.t(P.NAMES[t]))
		else: other.append(L.t(P.NAMES[t]))
	var groups := PackedStringArray()
	if ready.size(): groups.append(L.t("已激活  ") + L.list(ready))
	if other.size(): groups.append(L.t("未激活  ") + L.list(other))
	return "     ".join(groups)

func claim_button(i: int, b: Rect2, top: float, h: float, text: String, ink: Color, hot: bool) -> void:
	var claim := Rect2(b.position.x,top,b.size.x,h)
	var chosen := i==reward_index
	btn(b.position.x,top,b.size.x,h,text,"claim %d"%i,ink,chosen)
	award.contract(b,claim,ink,hot or claim.has_point(pointer),chosen)

func ordeals() -> void:
	ship.hide()
	if r.burden.choices.is_empty(): return
	var warm := Color("ef9b86")
	var rank: int = r.burden.TIER[r.wave]
	var title := L.t("苦难奖励    /    第 %d 次")%(1+r.burden.history.size())
	label(184,94,title,40,TEXT)
	label(184,149,L.t("选择 %d 阶插件与苦难。资金留给下一港，苦难和计分倍率持续到本局结束。")%rank,23,DIM)
	btn(1533,54,202,57,"返回标题","exit",DIM)
	for i in 3:
		var x := 184+528*i
		var choice := r.burden.choices[i]
		var n: int = choice.id
		var d: Dictionary = D[n]
		var a := draft_tags(choice)
		var ink := tint(n,a)
		var rect := Rect2(x,201,494,625)
		var highlighted := zone(rect,"reward %d"%i) or i==reward_index or Rect2(x,849,494,74).has_point(pointer)
		var age := draft_age-i*0.085 if lights.is_processing() else 1.1
		Plate.reward(self,rect,ink,highlighted,d.tier,age)
		var center := Vector2(x+247,323)
		award.field(rect,center,81,ink,highlighted,age)
		label(x+29,252,L.fmt("%d 阶    ·    %s",[d.tier,d.kind]),22,ink)
		label(x+29,252,"转职" if n==Run.TRANSFER else part_type(d.part),20,TEXT,436,HORIZONTAL_ALIGNMENT_RIGHT)
		Plate.dial(self,center,81,ink,0.18*(1.0-smoothstep(0,0.62,age)))
		art.paint(self,offset,n,center,145,a)
		for k in a.size():
			var t: int = a[k]
			var badge_point := center+Vector2((-183 if k%2==0 else 145),-20+floori(k/2.0)*42)
			icon(t,badge_point.x,badge_point.y,40,Color(EffectText.ACCENT[t]))
		mid(x,441,494,d.name,33,TEXT)
		var ready := a.filter(func(t: int) -> bool: return r.p.active(t))
		mid(x,486,494,reward_affiliations(a,ready),20,ink if ready.size() else DIM)
		effect_text(x+36,543,422,d,false,20)
		label(x+36,663,EffectText.limits(d),18,DIM)
		draw_rect(Rect2(x+1,690,492,61),Color(warm,0.096))
		draw_line(Vector2(x+1,690),Vector2(x+493,690),Color(warm,0.46),1.4)
		mid(x,732,494,L.fmt("%s   %s     ·     %s",[r.burden.KINDS[choice.kind],["I","II","III"][choice.grade],r.burden.text(choice)]),21,warm)
		mid(x,790,494,L.t("资金 +%d      后续分数 +%d%%")%[choice.grade+1,r.burden.bonus(choice.grade)],25,YELLOW)
		var select := "领取插件"
		if choice.id==Run.TRANSFER: select = "指定转职目标"
		elif r.burden.targets(r,i).size(): select = "替换货舱插件"
		var pair := r.normals(n).size()>=2
		claim_button(i,rect,849,74,select,YELLOW if pair else AQUA,highlighted)
		if pair:
			for j in 3: Chart.flare(self,Vector2(x+215+j*32,844),9,YELLOW)
	label(184,984,L.t("当前苦难    /    ")+r.burden.summary(),21,warm)
	label(1124,984,L.fmt("航程 %d 分     ·     计分 ×%s",[r.ledger.score,r.ledger.multiplier(r.burden.score_rate)]),22,AQUA,610,HORIZONTAL_ALIGNMENT_RIGHT)

func begin_claim(i: int) -> void:
	if i<0 or i>=r.burden.choices.size(): return
	reward_index = i
	var targets := r.burden.targets(r,i)
	if not targets.size():
		commit_claim(-1)
		return
	options.clear()
	var choice := r.burden.choices[i]
	var badge: bool = choice.id==Run.TRANSFER
	if badge: modal = L.t("追加%s    /    选择已装配插件")%L.t(P.NAMES[choice.tag])
	else: modal = "货舱已满    /    选择要丢弃的插件"
	for dest: int in targets:
		var id := r.at(dest)
		var pos := berth(dest)
		var status := L.t("精锐" if r.slots[dest].elite else "普通")
		if r.slots[dest].has("added"): status += L.t(" · 已转职")
		option(L.fmt("%s    %s    /    %s",[pos,D[id].name,status]),"take %d"%dest,id)

func commit_claim(target: int) -> void:
	if r.burden.accept(r,reward_index,target):
		flow.lab.audio.notify("upgrade")
		options.clear()
		finish_draft()

func finish_draft() -> void:
	if not drafting or r.burden.choices.size() or r.pending.size(): return
	drafting = false
	flow.rest()

func staging() -> void:
	var warm := Color("ffa28b")
	box(Rect2(365,105,1092,352),PANEL,Color("335465"))
	label(405,167,"无尽模式",37,AQUA)
	label(405,221,"最后一次调整装配",26,TEXT)
	label(405,263,"出击后锁定装配，连续作战至星舰被击毁。",22,DIM)
	label(405,303,"每四波迎战首领。击破后获得积分、选择苦难，为已激活的阵营叠层。",22,DIM)
	draw_line(Vector2(405,341),Vector2(1416,341),LINE)
	var armor := minf(r.p.armor,r.transition.armor)
	var shield := minf(r.p.shield,r.transition.shield)
	label(405,389,L.t("带入无尽    /    护甲 %.1f     护盾 %.1f     燃料 %.1f")%[armor,shield,minf(r.p.fuel,r.transition.fuel)],22,YELLOW)
	label(405,432,L.t("当前苦难    /    ")+r.burden.summary(),20,warm)

func challenges() -> void:
	ship.hide()
	var warm := Color("ff9c81")
	label(184,94,"无尽苦难    /    首领击破",40,TEXT)
	label(184,150,L.fmt("本次 +%d 分      累计 %d 分      计分 ×%s",[r.ledger.last_award(),r.ledger.score,r.ledger.multiplier(r.burden.score_rate)]),24,YELLOW)
	btn(1533,54,202,57,"返回标题","exit",DIM)
	for i in r.burden.choices.size():
		var x := 184+528*i
		var entry := r.burden.choices[i]
		var rect := Rect2(x,207,494,586)
		var focus_card := zone(rect,"reward %d"%i) or reward_index==i or Rect2(x,825,494,80).has_point(pointer)
		var age := draft_age-i*0.085 if lights.is_processing() else 1.1
		var color: Color = [Color("8fdde5"),YELLOW,warm][i]
		Plate.reward(self,rect,color,focus_card,i+1,age)
		mid(x,273,494,L.t("狂热   ")+["I","II","III"][i],30,color)
		var center := Vector2(x+247,407)
		Chart.glow(self,center,Vector2(206,185),Color(color,0.14+0.15*sin(smoothstep(0,0.6,age)*PI)))
		Plate.dial(self,center,101,color,0.3*(1.0-smoothstep(0,0.64,age)))
		draw_circle(center,77,Color("081526"),true,-1,true)
		for j in range(1+i):
			var a := -PI*0.5+(j-i*0.5)*0.53
			draw_arc(center,80,a-0.2,a+0.2,12,color,3.2,true)
		mid(x,424,494,L.t("+%d 层")%entry.layers,45,color)
		mid(x,558,494,"所有已激活的可叠层阵营",22,TEXT)
		mid(x,620,494,L.t("后续首领分数 +%d%%")%entry.score,27,YELLOW)
		Chart.plate(self,Rect2(x+27,665,440,96),Color("311f2c"),Color("ad725b96"),12)
		mid(x,722,494,L.t("敌方伤害 +%d%%")%entry.percent,28,warm)
		claim_button(i,rect,825,80,"选择并继续",color,focus_card)
	label(184,969,"敌人伤害与计分倍率从下一波起叠乘。阵营加层立即生效，层数上限为 999。",23,TEXT)
