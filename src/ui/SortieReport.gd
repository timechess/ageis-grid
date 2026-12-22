extends RefCounted

const Stacks := preload("res://src/campaign/StackReport.gd")
const Run := Stacks.Run
const Table := preload("StackTable.gd")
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

static func shown(run: Run, won: bool) -> bool:
	if not run or run.endless or run.cooperative or (run.wave==15 and not won): return false
	return run.mode in [Run.Mode.STANDARD,Run.Mode.AUTO]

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

func paint(c: Control, run: Run, lost: bool) -> void:
	if not data: data = Stacks.new(run)
	var mid := c.size/2
	var left := mid+Vector2(-488,0)
	var tint := Art.RED if lost else MINT
	var rows := data.modules if by_module else data.factions
	var columns := 1 if rows.size()<=3 else (2 if rows.size()<=10 else 3)
	var lines := ceili(float(rows.size())/columns)
	var height := minf(47.0,156.0/maxi(1,lines))
	var bottom := 87
	Chart.plate(c,Rect2(left+Vector2(0,-119),Vector2(258,119+bottom)),Color("0c2334"),RULE,12)
	Chart.glow(c,left+Vector2(129,(bottom-119)*0.5),Vector2(159,108),Color(tint,0.10))
	var origin := left+Vector2(10,(bottom-119)*0.5)
	Chart.label(c,origin+Vector2(0,-48),"本波战斗叠层",23,WHITE,238,CENTER)
	Chart.label(c,origin+Vector2(0,27),"+%d"%data.combat,66,tint,238,CENTER)
	var footer := L.t("离港叠层   +%d")%data.launch
	if data.discarded or (lost and run.mode!=Run.Mode.AUTO): footer = L.t("本次叠层不保留")
	Chart.label(c,origin+Vector2(0,72),footer,19,DIM,238,CENTER)
	if data.combat==0:
		Chart.label(c,mid+Vector2(-180,-34),"暂无新增层数",28,WHITE,650)
		var hint := data.empty_hint()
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
		if i>=columns and height<43: c.draw_line(at,at+Vector2(width,0),Color(RULE,0.69),1.0)
		Table.gain(c,rows[i],at+Vector2(0,height/2),width,height,by_module,data.combat)
