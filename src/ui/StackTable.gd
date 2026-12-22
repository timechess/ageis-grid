extends RefCounted

# Both columns describe the same combat gain. Launch bonuses never enter
# either column. All values come from the attempt, including after docking.
const Stacks := preload("res://src/campaign/StackReport.gd")
const Modules := preload("res://src/build/Modules.gd")
const Art := preload("ModuleArt.gd")
const Colors := preload("EffectText.gd").ACCENT
const Chart := preload("StarChart.gd")
const L := Chart.L
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const RULE := Color("354c5c")
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER

static func gain(c: Control,row: Stacks.Gain,at: Vector2,width: float,height: float,source: bool,total: int) -> void:
	var n := row.id
	var ink := GOLD if source else Color(Colors[n]).lerp(WHITE,0.14)
	var name: String = Modules.DATA[n].name if source else Stacks.Run.P.NAMES[n]
	var side := clampf(height*0.71,21,41)
	var icon := at+Vector2(side/2,0)
	if source: Art.framed(c,n,icon,side)
	else: c.draw_texture_rect(preload("res://src/render/FactionBadges.gd").texture(n,side),Rect2(icon-Vector2.ONE*side/2,Vector2.ONE*side),false,ink)
	var pt := clampi(roundi(height*0.54),18,26)
	var delta := "+%d"%row.amount
	var gain_w := minf(width*0.32,clampf(Chart.FONT.get_string_size(delta,HORIZONTAL_ALIGNMENT_LEFT,-1,pt+3).x+15,59,114))
	var meta := "%d  →  %d"%[row.total-row.amount,row.total]
	if source: meta = L.t("触发 %d 次")%row.total if row.total>0 else ""
	var meta_w := clampf(width*0.30,110,173) if width>=384 else 0.0
	var x := side+clampf(width*0.03,7,15)
	var available := width-gain_w-meta_w-x-7
	var actual := L.fitted(Chart.FONT,L.t(name),available,pt)
	Chart.label(c,at+Vector2(x,actual*0.35),name,actual,WHITE,available)
	if meta_w>0:
		var small := L.fitted(Chart.FONT,meta,meta_w,mini(pt,21))
		Chart.label(c,at+Vector2(width-meta_w-gain_w,small*0.35),meta,small,DIM,meta_w,RIGHT)
	var big := L.fitted(Chart.FONT,delta,gain_w-4,pt+3)
	Chart.label(c,at+Vector2(width-gain_w+4,big*0.35),delta,big,ink,gain_w-4,RIGHT)
	if total>0 and height>=43:
		var a := at+Vector2(x,height*0.42)
		var length := width-x
		c.draw_line(a,a+Vector2.RIGHT*length,Color(ink,0.11),2)
		c.draw_line(a,a+Vector2.RIGHT*length*minf(1.0,float(row.amount)/total),Color(ink,0.67),2)

static func _column(c: Control,b: Rect2,data: Stacks,source: bool) -> void:
	var rows := data.modules if source else data.factions
	var hue := GOLD if source else MINT
	var title := "插件来源" if source else "阵营增量"
	Chart.label(c,b.position+Vector2(0,29),title,26,hue,b.size.x-110)
	var y := b.position.y+47
	c.draw_line(Vector2(b.position.x,y),Vector2(b.end.x,y),RULE,1.5)
	c.draw_line(Vector2(b.position.x,y),Vector2(b.position.x+50,y),hue,3.2)
	if rows.is_empty():
		Chart.label(c,b.get_center()+Vector2(-b.size.x/2,28),"无插件来源",22,DIM,b.size.x,CENTER)
		return
	var room := b.size.y-57
	var cols := 2 if rows.size()>maxi(8,floori(room/34)) else 1
	var lines := ceili(float(rows.size())/cols)
	var h := minf(66,room/lines)
	var width := (b.size.x-23*(cols-1))/cols
	var start := Vector2(b.position.x,y+7+h/2)
	for i in rows.size():
		var v := start+Vector2((width+23)*(i%cols),h*floorf(float(i)/cols))
		gain(c,rows[i],v,width,h,source,data.combat)

static func paint(c: Control,b: Rect2,data: Stacks) -> void:
	if not data: return
	var tint := Color("ff968a") if data.discarded else MINT
	Chart.plate(c,b,Color("0b1823f5"),RULE,20,1.6)
	var side := clampf(b.size.x*0.202,255,304)
	var origin := b.position+Vector2(0,b.size.y/2)
	Chart.glow(c,origin+Vector2(side/2,-12),Vector2(side*0.78,minf(229,b.size.y*0.56)),Color(tint,0.14))
	Chart.label(c,origin+Vector2(0,-65),"本波战斗叠层",25,WHITE,side,CENTER)
	var value := "+%d"%data.combat
	var pt := L.fitted(Chart.FONT,value,side-42,84)
	Chart.label(c,origin+Vector2(0,24),value,pt,tint,side,CENTER)
	var a := origin+Vector2(45,52)
	c.draw_line(a,a+Vector2.RIGHT*(side-90),RULE,1.5)
	var hint := L.t("本次叠层不保留") if data.discarded else L.t("离港叠层   +%d")%data.launch
	Chart.label(c,origin+Vector2(15,94),hint,22,DIM,side-30,CENTER)
	var x := b.position.x+side
	c.draw_line(Vector2(x,b.position.y+29),Vector2(x,b.end.y-29),RULE,1.3)
	var left := Vector2(x+37,b.position.y+21)
	var w := b.end.x-left.x-38
	if data.combat==0:
		var mid := Vector2(left.x+30,origin.y)
		Chart.label(c,mid+Vector2(0,-9),"暂无新增层数",33,WHITE,w-60)
		Chart.label(c,mid+Vector2(0,43),data.empty_hint(),24,DIM,w-60)
		return
	var column := Rect2(left,Vector2((w-56)*0.5,b.size.y-40))
	_column(c,column,data,false)
	column.position.x += column.size.x+56
	_column(c,column,data,true)
