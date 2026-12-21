extends RefCounted

const Stacks := preload("res://src/campaign/StackReport.gd")
const Run := Stacks.Run
const Modules := preload("res://src/build/Modules.gd")
const Marks := preload("ModuleMarks.gd")
const Colors := preload("EffectText.gd").ACCENT
const Chart := preload("StarChart.gd")
const Art := preload("SortieArt.gd")
const L := Chart.L
const WHITE := Chart.WHITE
const MINT := Chart.MINT
const DIM := Color("a4bdcf")
const RULE := Color("365269")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const TAB_Y := -125
const BUTTON_Y := 207
var by_module := false
var data: Stacks

func clear() -> void:
	data = null
	by_module = false

static func shown(run: Run) -> bool:
	return run!=null and not run.endless and not run.cooperative and run.mode in [Run.Mode.STANDARD,Run.Mode.AUTO]

static func button(size: Vector2, right: bool) -> Rect2:
	return Rect2(size/2+Vector2(86 if right else -483,BUTTON_Y),Vector2(397,72))

static func tab(size: Vector2, index: int) -> Rect2:
	return Rect2(size/2+Vector2(-187+154*index,TAB_Y),Vector2(150,48))

func switch_view(c: Control,event: InputEvent,key: Key) -> bool:
	if not data or data.modules.is_empty(): return false
	if key==KEY_TAB:
		by_module = not by_module
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if tab(c.size,0).has_point(event.position): by_module = false
		elif tab(c.size,1).has_point(event.position): by_module = true
		else: return false
	else: return false
	c.queue_redraw()
	return true

func _gain(c: Control, row: Stacks.Gain, at: Vector2, width: float, dense: bool) -> void:
	var n := row.id
	var ink := Chart.GOLD if by_module else Color(Colors[n]).lerp(WHITE,0.14)
	var label: String = Modules.DATA[n].name if by_module else Run.P.NAMES[n]
	var side := 25.0 if dense else 33.0
	var icon := at+Vector2(17,0)
	if by_module: Marks.paint(c,n,icon,side)
	else: c.draw_texture_rect(Modules.BADGES[n],Rect2(icon-Vector2.ONE*side/2,Vector2.ONE*side),false,ink)
	var pts := 20 if dense else 23
	var value := "+%d"%row.amount
	var delta_width := 68 if width<400 else 96
	var hint := L.t("触发 %d 次")%row.total if by_module else "%d  →  %d"%[row.total-row.amount,row.total]
	var hint_w := 148 if width>400 else 0
	var available := width-48-delta_width-hint_w
	pts = L.fitted(Chart.FONT,L.t(label),available,pts)
	Chart.label(c,at+Vector2(43,pts*0.34),label,pts,WHITE,available)
	if hint_w: Chart.label(c,at+Vector2(width-hint_w-delta_width,7),hint,20,DIM,hint_w,RIGHT)
	Chart.label(c,at+Vector2(width-delta_width,8),value,23 if dense else 27,ink,delta_width,RIGHT)

func paint(c: Control, run: Run, lost: bool) -> void:
	if not data: data = Stacks.new(run)
	var mid := c.size/2
	var left := mid+Vector2(-488,0)
	var tint := Art.RED if lost else MINT
	var rows := data.modules if by_module else data.factions
	var columns := 1 if rows.size()<=3 else (2 if rows.size()<=10 else 3)
	var lines := ceili(float(rows.size())/columns)
	var dense := lines>3
	var height := minf(47.0,156.0/maxi(1,lines))
	var bottom := 87
	Chart.plate(c,Rect2(left+Vector2(0,-119),Vector2(258,119+bottom)),Color("0c2334"),RULE,12)
	Chart.glow(c,left+Vector2(129,(bottom-119)*0.5),Vector2(159,108),Color(tint,0.10))
	var origin := left+Vector2(10,(bottom-119)*0.5)
	Chart.label(c,origin+Vector2(0,-48),"本波战斗叠层",23,WHITE,238,CENTER)
	Chart.label(c,origin+Vector2(0,27),"+%d"%data.combat,66,tint,238,CENTER)
	var footer := L.t("离港叠层   +%d")%data.launch
	if lost: footer = L.t("本次叠层不保留")
	Chart.label(c,origin+Vector2(0,72),footer,19,DIM,238,CENTER)
	if data.combat==0:
		var active := false
		for n: int in run.owners:
			if run.counts_growth(n) and not Run.DATA[n].has("when"):
				active = true
				break
		Chart.label(c,mid+Vector2(-180,-34),"暂无新增层数",28,WHITE,650)
		var hint := "未装配战斗叠层插件" if not active else "查看插件的触发条件和层数上限"
		Chart.label(c,mid+Vector2(-180,14),hint,22,DIM,650)
		return
	for i in 2:
		if i==1 and data.modules.is_empty(): break
		var b := tab(c.size,i)
		var on := by_module==(i==1)
		Chart.tab(c,b,MINT,on,false)
		Chart.label(c,b.position+Vector2(0,33),"阵营增量" if i==0 else "插件来源",22,MINT if on else DIM,b.size.x,CENTER)
	if not data.modules.is_empty():
		Chart.label(c,mid+Vector2(146,-93),"Tab   切换",19,DIM,341,RIGHT)
	var width := (674.0-28*(columns-1))/columns
	var y := -69.0+(bottom+69-height*lines)*0.5
	for i in rows.size():
		var x := -187.0+(i%columns)*(width+28)
		var at := mid+Vector2(x,y+floorf(float(i)/columns)*height)
		if i>=columns: c.draw_line(at,at+Vector2(width,0),Color(RULE,0.69),1.0)
		_gain(c,rows[i],at+Vector2(0,height/2),width,dense)
