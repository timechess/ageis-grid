extends "ArchiveScreen.gd"

const Stats := preload("res://src/enemies/EnemyStats.gd")
const Art := preload("res://src/render/FleetArt.gd")
const Files := preload("res://src/enemies/EnemyFiles.gd")
const Scope := preload("TargetScope.gd")
const INFO := Files.SKILLS
var scanner := Scope.new()
var tactics := preload("Tactics.gd").new()
var display := Node2D.new()
var comparison := false
const LABELS := ["普通","精英","首领"]
const COLORS := [Color("87d8e0"),Color("e6c07b"),Color("ffa16f")]
const SECTIONS := [Stats.NORMAL,Stats.ELITE,"KJDOARY"]
const MAIN := Scope.CENTER
const COUNTER := Files.COUNTER
var badge := preload("res://src/render/bosses/Heraldry.gd").new()
# Opaque footprint in portrait space, including the orbiting parts over
# one idle cycle. Frame the artwork independently of its collision radius.
const FOOTPRINT := {
	"S":Rect2(-44,-48,95,104), "C":Rect2(-63,-37,126,105), "B":Rect2(-57,-65,117,121),
	"H":Rect2(-61,-61,123,123), "T":Rect2(-62,-60,124,122), "L":Rect2(-68,-48,157,95),
	"M":Rect2(-88,-117,159,241), "V":Rect2(-60,-46,133,117), "g":Rect2(-88,-117,164,241),
	"E":Rect2(-76,-78,152,157), "N":Rect2(-44,-68,100,136), "p":Rect2(-59,-43,123,93),
	"c":Rect2(-50,-60,101,118), "v":Rect2(-65,-64,130,130), "s":Rect2(-72,-34,138,91),
	"r":Rect2(-52,-53,105,107), "K":Rect2(-82,-30,149,100), "J":Rect2(-58,-34,115,122),
	"D":Rect2(-37,-49,91,91), "O":Rect2(-83,-63,166,126), "A":Rect2(-48,-54,96,107),
	"R":Rect2(-51,-53,100,101), "Y":Rect2(-52,-45,106,86),
}
const ROTATE := {"K":-1.36,"J":0.0,"D":2.82,"O":0.0,"A":-1.54,"R":0.0,"Y":0.0}
var chapter := 0
var index := 0
var page := 0
var clock := 0.0
var picture := Art.new()
var miniatures: Array[Art] = []
var shadow := ShaderMaterial.new()
var current := ""

func _ready() -> void:
	super()
	shadow.shader = preload("res://assets/shaders/Silhouette.gdshader")
	for i in 8:
		var item := Art.new()
		add_child(item)
		miniatures.append(item)
	add_child(picture)
	add_child(display)
	display.draw.connect(draw_tactics)
	display.hide()

func open() -> void:
	comparison = false
	super()
	for group in SECTIONS.size():
		for key: String in SECTIONS[group]:
			if known(key):
				browse(group,SECTIONS[group].find(key))
				return
	browse(0,0)

func known(key: String) -> bool:
	return flow.session.archive.seen.has(key)

func tile(i: int) -> Rect2:
	return Rect2(43,221+i*96,361,95)

static func view_scale(key: String,small: bool) -> float:
	var bounds: Rect2 = FOOTPRINT[key]
	var area := Vector2(94,73) if small else Vector2.ONE*(502 if key in SECTIONS[2] else 453)
	return minf(area.x/bounds.size.x,area.y/bounds.size.y)

func pose(art: Art,center: Vector2) -> void:
	var box: Rect2 = FOOTPRINT[art.preview]
	art.position = offset+center-box.get_center()*art.scale

func present(art: Art,key: String,small: bool) -> void:
	art.preview = key
	art.material = null if known(key) else shadow
	art.rotation = ROTATE.get(key,-0.36)
	art.scale = Vector2.ONE*view_scale(key,small)
	art.preview_clock = 0.65
	art.queue_redraw()

func browse(section: int, which: int) -> void:
	if flow and current!="": flow.lab.audio.notify("ui_page" if chapter!=section else "ui_detent")
	chapter = posmod(section,3)
	index = posmod(which,SECTIONS[chapter].length())
	page = 0
	current = SECTIONS[chapter][index]
	for i in 8:
		var art := miniatures[i]
		art.visible = i<SECTIONS[chapter].length()
		if art.visible: present(art,SECTIONS[chapter][i],true)
	present(picture,current,false)
	queue_redraw()

func _process(dt: float) -> void:
	if not visible or not flow or flow.lab.steady or not known(current): return
	clock += dt
	picture.preview_clock = clock
	picture.rotation = float(ROTATE.get(current,-0.36))+0.026*sin(1.5*clock)
	pose(picture,MAIN+Vector2(0,sin(clock)*6))
	picture.queue_redraw()
	if display.visible: display.queue_redraw()

func draw_tactics() -> void:
	if known(current) and chapter!=2 and not comparison:
		tactics.diagram(display,current,clock)

func key_pressed(key: Key) -> void:
	match key:
		KEY_TAB: browse(chapter+1,0)
		KEY_1,KEY_2,KEY_3: browse(key-KEY_1,0)
		KEY_LEFT,KEY_UP: browse(chapter,index-1)
		KEY_RIGHT,KEY_DOWN: browse(chapter,index+1)
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:
			if not known(current): return
			if chapter==2: choose("page %d"%(1-page))
			else: choose("tactics %d"%int(not comparison))

func choose(action: String) -> void:
	var j := action.get_slice(" ",1).to_int()
	match action.get_slice(" ",0):
		"section": browse(j,0)
		"unit","compare": browse(chapter,j)
		"tactics":
			if flow and comparison!=bool(j): flow.lab.audio.notify("ui_detent")
			comparison = bool(j)
		"page":
			if flow and page!=j: flow.lab.audio.notify("ui_page")
			page = j

func _draw() -> void:
	if not visible or current=="": return
	var known_now := known(current)
	display.visible = known_now and chapter!=2 and not comparison
	if display.visible:
		display.position = offset+Vector2(1213,773)
		display.queue_redraw()
	var accent: Color = COLORS[chapter] if known_now else DIM
	background("敌人图鉴",L.t("已遭遇    %02d / %02d")%[flow.session.archive.seen.size(),Stats.ROWS.size()],scanner)
	# One mark per contact. The gaps separate normal, elite and flagship lists.
	var x := 598
	for i in 3:
		var group: String = SECTIONS[i]
		for k in group:
			draw_rect(Rect2(x,55,12,25 if k==current else 15),COLORS[i] if known(k) else FRAME)
			if k==current: draw_rect(Rect2(x,47,12,4),GOLD)
			x += 18
		x += 16
		tab(Rect2(43+123*i,140,115,60),"section %d"%i,LABELS[i],i==chapter,COLORS[i])
	var seen := 0
	for i: int in SECTIONS[chapter].length():
		var k: String = SECTIONS[chapter][i]
		var b := tile(i)
		var over := hot(b,"unit %d"%i)
		var identified := known(k)
		if identified: seen += 1
		var tone: Color = COLORS[chapter] if identified else DIM
		scanner.contact(b,tone,i==index,over)
		text(b.position.x+17,b.position.y+54,"%02d"%(i+1),19,GOLD if i==index else DIM)
		pose(miniatures[i],b.position+Vector2(106,47))
		var caption := L.t(Stats.caption(k)).get_slice(" · ",0) if identified else "未遭遇"
		text(b.position.x+170,b.position.y+56,caption,23,WHITE if identified else DIM,167)
	text(1182,74,L.t("本类已遭遇    %02d / %02d")%[seen,SECTIONS[chapter].length()],21,DIM,403,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_scope(accent)
	pose(picture,MAIN)
	content_bottom = 0
	if known_now: details(accent)
	else:
		scanner.lock_marker(Vector2(1246,369))
		text(1293,388,"未遭遇",40,WHITE)
		text(1225,461,"在航程中遇见这艘敌舰后解锁档案。",23,DIM,613)
		draw_line(Vector2(1225,505),Vector2(1842,505),FRAME,1.5)
		text(1225,568,"基础属性     /     待确认",23,DIM)
		text(1225,623,"作战技能     /     待确认",23,DIM)
	var controls := L.t("1 – 3  切换类别       方向键或滚轮  浏览")
	if known_now: controls += L.t("       空格  切换技能页" if chapter==2 else "       空格  切换战术页")
	text(48,1050,controls,21,DIM,1103)

func draw_scope(accent: Color) -> void:
	var visible_contact := known(current)
	var footprint: Rect2 = FOOTPRINT[current]
	scanner.glass(accent,visible_contact,footprint.size*picture.scale)
	var name_ := L.t(Stats.caption(current)).get_slice(" · ",0) if visible_contact else "未识别目标"
	text(486,204,name_,47,WHITE if visible_contact else DIM,477)
	text(950,198,L.fmt("%s    /    %02d",[LABELS[chapter],index+1]),24,accent,186,HORIZONTAL_ALIGNMENT_RIGHT)
	if not visible_contact:
		text(480,908,"未遭遇",30,DIM,647,HORIZONTAL_ALIGNMENT_CENTER)
		return
	if chapter==2:
		var thresholds: Array = Stats.PHASES[current]
		text(471,868,"换相耐久",20,DIM,113)
		var start := Vector2(617,857)
		scanner.phase_scale(start,491,thresholds)
		for limit: float in thresholds:
			var x := start.x+491*(1.0-limit)
			text(x-55,899,"%d%%"%roundi(limit*100),21,WHITE,110,HORIZONTAL_ALIGNMENT_CENTER)
		badge.c = self
		badge.cartouche(current,Vector2(511,948),34,accent,clock*0.26)
		badge.flush()
		text(572,958,COUNTER[current],25,GOLD,564)
	else:
		text(484,878,"交战要点",22,accent)
		draw_line(Vector2(484,899),Vector2(1131,899),FRAME,1.5)
		text(484,951,Files.cue(current),27,WHITE,646)

static func skill_lines(body: String,sz: int,points := false) -> PackedStringArray:
	var lines := PackedStringArray()
	body = L.t(body)
	var list := body.replace("。","。\n") if points else body.replace("。「","。\n「")
	for move in list.split("\n",false):
		lines.append_array(EffectText.effect_lines(move,591 if points else 615,sz))
	return lines

func details(accent: Color) -> void:
	var entry: Array = Stats.ROWS[current]
	text(1213,179,"基础属性",28,WHITE)
	text(1213,179,"未计波次和苦难",19,DIM,624,HORIZONTAL_ALIGNMENT_RIGHT)
	var cycle := "分阶段" if chapter==2 else L.t("%.2f 秒")%(entry[Stats.INTERVAL]/60.0)
	var values := [str(entry[Stats.HP]),str(entry[Stats.DAMAGE]).trim_suffix(".0"),str(entry[Stats.RADIUS]),cycle]
	registers.rule(1205,199,636,Color(accent,0.93))
	registers.flush()
	for i in 4:
		var x := 1221+157*i
		if i: draw_line(Vector2(x-13,225),Vector2(x-13,294),Chart.LINE,1.5)
		text(x,240,["耐久","基础伤害","半径","行动周期"][i],20,DIM)
		text(x,292,values[i],33,WHITE,136)
	if chapter==2:
		tab(Rect2(1213,314,244,55),"page 0","招式与破招",page==0,accent)
		tab(Rect2(1469,314,244,55),"page 1","换相与强化",page==1,accent)
		var keycap := Rect2(1730,321,106,41)
		Chart.plate(self,keycap,Color("152941"),Color("91abbc"),6,1.5)
		mid(Rect2(1765,321,62,41),"空格",20,WHITE)
		for side: int in [-1,1]:
			var end := Vector2(1753+8*side,341-6*side)
			draw_line(end-Vector2(16*side,0),end,MINT,2.0,true)
			Chart.chevron(self,end,4*side,MINT,2)
	else:
		draw_line(Vector2(1213,319),Vector2(1837,319),FRAME,1.4)
	var y := 420.0 if chapter==2 else 378.0
	var entries: Array = INFO[current]
	for j in range(2 if page else 0,entries.size() if page else 2):
		var part: Array = entries[j]
		draw_rect(Rect2(1213,y-22,7,22),accent)
		text(1240,y,part[0],25,accent)
		var sz := (20 if page else 22) if chapter==2 else 24
		y += 39
		var points: bool = chapter==2 and (j==1 or part[0].begins_with("第三相"))
		var start := true
		var first := true
		for line in skill_lines(part[1],sz,points):
			if not first and start and not points and line.begins_with("「"): y += 4
			if points and start: Chart.flare(self,Vector2(1220,y-8),4,accent)
			var ink := Color("84f3e1") if points and ("打断" in line or "断招" in line or "弱节" in line) else WHITE
			EffectText.amounts(self,Vector2(1237 if points else 1213,y),line,sz,ink,Color("a3eafa"))
			start = line.ends_with("。")
			first = false
			y += sz+(10 if points else 11)
		content_bottom = maxf(content_bottom,y-15.0)
		y += 26 if page else 31
	if chapter!=2:
		tab(Rect2(1213,702,194,52),"tactics 0","战术示意",not comparison,accent)
		tab(Rect2(1418,702,194,52),"tactics 1","同类对照",comparison,accent)
		if comparison: compare_class(accent)
		else:
			text(1632,736,"我舰",18,tactics.COOL,60,HORIZONTAL_ALIGNMENT_RIGHT)
			text(1701,736,"威胁",18,tactics.HOT,65,HORIZONTAL_ALIGNMENT_RIGHT)
			text(1775,736,"目标",18,tactics.BRIGHT,64,HORIZONTAL_ALIGNMENT_RIGHT)
	if page: text(1213,1046,"第 15 波首领及无尽中第 3 位起的首领拥有强化技。",20,GOLD)

func compare_class(accent: Color) -> void:
	var y := 800.0
	var group: String = SECTIONS[chapter]
	var keys := PackedStringArray()
	var max_hp := 0
	var max_damage := 0.0
	for key in group:
		if not known(key): continue
		keys.append(key)
		max_hp = maxi(max_hp,Stats.ROWS[key][Stats.HP])
		max_damage = maxf(max_damage,Stats.ROWS[key][Stats.DAMAGE])
	text(1213,y,"仅比较已遭遇的敌舰" if keys.size()>1 else "尚无其他同类记录",19,DIM,627,HORIZONTAL_ALIGNMENT_CENTER)
	if keys.size()<2: return
	text(1213,y+42,"耐久",18,tactics.COOL)
	text(1213,y+42,"基础伤害",18,GOLD,628,HORIZONTAL_ALIGNMENT_RIGHT)
	var step := minf(78.0,533.0/(keys.size()-1))
	var origin := 1525-step*(keys.size()-1)*0.5
	for j in keys.size():
		var k := keys[j]
		var x := origin+step*j
		var ship: Array = Stats.ROWS[k]
		var height := 89.0
		var hp := float(ship[Stats.HP])/max_hp*height
		var damage := float(ship[Stats.DAMAGE])/max_damage*height
		var over := hot(Rect2(x-32,837,64,161),"compare %d"%group.find(k))
		var alpha := 1.0 if current==k or over else 0.51
		if current==k: draw_rect(Rect2(x-29,946-height,58,height+52),Color(accent,0.09))
		draw_rect(Rect2(x-16,947-hp,13,hp),Color(tactics.COOL,alpha))
		draw_rect(Rect2(x+3,947-damage,13,damage),Color(GOLD,alpha))
		draw_line(Vector2(x+1,947-damage),Vector2(x+18,947-damage),Color(tactics.BRIGHT,alpha),2.5)
		text(x-30,980,"%02d"%(group.find(k)+1),18,WHITE if current==k else DIM,60,HORIZONTAL_ALIGNMENT_CENTER)
