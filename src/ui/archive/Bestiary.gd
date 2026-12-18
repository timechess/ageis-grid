extends "ArchiveScreen.gd"

const Stats := preload("res://src/enemies/EnemyStats.gd")
const Art := preload("res://src/render/FleetArt.gd")
const INFO := preload("res://src/enemies/EnemyFiles.gd").SKILLS
const LABELS := ["普通","精英","首领"]
const COLORS := [Color("86d6db"),Color("ebc58a"),Color("efa78e")]
const SECTIONS := [Stats.NORMAL,Stats.ELITE,"KJDOARY"]
const MAIN := Vector2(874,570)
const COUNTER := preload("res://src/enemies/EnemyFiles.gd").COUNTER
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

func open() -> void:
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
	return Rect2(66+(i%2)*253,252+(i>>1)*183,240,170)

static func view_scale(key: String,small: bool) -> float:
	var bounds: Rect2 = FOOTPRINT[key]
	var area := Vector2(176,112) if small else Vector2.ONE*(502 if key in SECTIONS[2] else 429)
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

func key_pressed(key: Key) -> void:
	match key:
		KEY_TAB: browse(chapter+1,0)
		KEY_1,KEY_2,KEY_3: browse(key-KEY_1,0)
		KEY_LEFT,KEY_UP: browse(chapter,index-1)
		KEY_RIGHT,KEY_DOWN: browse(chapter,index+1)
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:
			if chapter==2 and known(current): choose("page %d"%(1-page))

func choose(action: String) -> void:
	var j := action.get_slice(" ",1).to_int()
	match action.get_slice(" ",0):
		"section": browse(j,0)
		"unit": browse(chapter,j)
		"page":
			if flow and page!=j: flow.lab.audio.notify("ui_page")
			page = j

func _draw() -> void:
	if not visible or current=="": return
	var known_now := known(current)
	var accent: Color = COLORS[chapter] if known_now else DIM
	background("敌人图鉴",L.t("已遭遇    %02d / %02d")%[flow.session.archive.seen.size(),Stats.ROWS.size()])
	for i in 3: tab(Rect2(66+168*i,168,157,61),"section %d"%i,LABELS[i],i==chapter,COLORS[i])
	for i: int in SECTIONS[chapter].length():
		var k: String = SECTIONS[chapter][i]
		var b := tile(i)
		var over := hot(b,"unit %d"%i)
		var tone: Color = COLORS[chapter] if known(k) else DIM
		registers.entry(b,tone,i==index,over)
		text(b.position.x+15,b.position.y+29,"%02d"%(i+1),16,tone)
		pose(miniatures[i],b.get_center()+Vector2(0,-17))
		var label: String = Stats.ROWS[k][Stats.NAME].get_slice(" · ",0) if known(k) else "未遭遇"
		text(b.position.x,b.end.y-19,label,21,WHITE if known(k) else DIM,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	draw_scope(accent)
	pose(picture,MAIN)
	content_bottom = 0
	if known_now: details(accent)
	else:
		text(1246,424,"未遭遇",43,DIM)
		text(1246,490,"在航程中遇见这艘敌舰后解锁档案。",23,DIM)
		draw_line(Vector2(1246,536),Vector2(1820,536),FRAME,1.5)
		text(1246,598,"基础属性     /     待确认",24,DIM)
		text(1246,656,"作战技能     /     待确认",24,DIM)
	var controls := L.t("1 – 3  切换类别       方向键或滚轮  浏览")
	if known_now and chapter==2: controls += L.t("       空格  切换技能页")
	text(66,1040,controls,21,DIM)

func draw_scope(accent: Color) -> void:
	var c := MAIN
	Chart.glow(self,c,Vector2(308,308),Color(accent,0.14))
	for i in 3:
		draw_arc(c,227+i*27,0,TAU,144,Color(accent,0.16),1.3,true)
	for i in 72:
		var dir := Vector2.RIGHT.rotated(TAU*i/72)
		draw_line(c+dir*254,c+dir*(268 if i%6==0 else 259),Color(accent,0.47),1.6,true)
	for i in 4:
		draw_arc(c,281,i*PI/2-0.17,i*PI/2+0.17,14,accent,2.4,true)
	text(602,211,L.fmt("%s    /    %02d",[LABELS[chapter],index+1]),22,accent,544,HORIZONTAL_ALIGNMENT_CENTER)
	text(602,924,Stats.ROWS[current][Stats.NAME].get_slice(" · ",0) if known(current) else "未识别目标",36,WHITE if known(current) else DIM,544,HORIZONTAL_ALIGNMENT_CENTER)
	if chapter==2 and known(current):
		badge.c = self
		var hub := Vector2(874,275)
		badge.disc(hub,42,BG)
		badge.cartouche(current,hub,36,accent,clock*0.26)
		badge.flush()
		text(602,968,COUNTER[current],22,GOLD,544,HORIZONTAL_ALIGNMENT_CENTER)

static func skill_lines(body: String,sz: int,points := false) -> PackedStringArray:
	var lines := PackedStringArray()
	body = L.t(body)
	var list := body.replace("。","。\n") if points else body.replace("。「","。\n「")
	for move in list.split("\n",false):
		lines.append_array(EffectText.effect_lines(move,591 if points else 615,sz))
	return lines

func details(accent: Color) -> void:
	var entry: Array = Stats.ROWS[current]
	text(1213,208,"基础属性",28,accent)
	text(1213,208,"未计波次和苦难",19,DIM,624,HORIZONTAL_ALIGNMENT_RIGHT)
	var cycle := "分阶段" if chapter==2 else L.t("%.2f 秒")%(entry[Stats.INTERVAL]/60.0)
	var values := [str(entry[Stats.HP]),str(entry[Stats.DAMAGE]).trim_suffix(".0"),str(entry[Stats.RADIUS]),cycle]
	registers.film(Rect2(1205,229,636,112),Color(accent,0.086),Color(SURFACE,0.24))
	registers.rule(1205,229,636,Color(accent,0.68))
	registers.flush()
	for i in 4:
		var x := 1221+157*i
		if i: draw_line(Vector2(x-13,245),Vector2(x-13,325),Chart.LINE,1.5)
		text(x,269,["耐久","基础伤害","半径","行动周期"][i],20,DIM)
		text(x,317,values[i],29)
	if chapter==2:
		tab(Rect2(1213,359,244,55),"page 0","招式与破招",page==0,accent)
		tab(Rect2(1469,359,244,55),"page 1","换相与强化",page==1,accent)
		var keycap := Rect2(1730,366,106,41)
		Chart.plate(self,keycap,Color("152941"),Color("91abbc"),6,1.5)
		mid(Rect2(1765,366,62,41),"空格",20,WHITE)
		for side: int in [-1,1]:
			var end := Vector2(1753+8*side,386-6*side)
			draw_line(end-Vector2(16*side,0),end,MINT,2.0,true)
			Chart.chevron(self,end,4*side,MINT,2)
	else:
		draw_line(Vector2(1213,367),Vector2(1837,367),FRAME,1.4)
	var y := 457.0 if chapter==2 else 438.0
	var entries: Array = INFO[current]
	for j in range(2 if page else 0,entries.size() if page else 2):
		var part: Array = entries[j]
		Chart.flare(self,Vector2(1221,y-10),7,accent)
		text(1240,y,part[0],25,accent)
		var sz := 20 if page else 22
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
	if page: text(1213,1024,"第 15 波首领及无尽中第 3 位起的首领拥有强化技。",20,GOLD)
