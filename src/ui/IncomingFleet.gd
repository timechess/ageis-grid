extends Node2D

# Static contacts reuse the archive's measured portraits. Unknowns stay in
# silhouette, even when a dock is opened from the handbook's sample viewport.
const Tokens := preload("UiTokens.gd")
const Archive := preload("archive/Bestiary.gd")
const Stats := Archive.Stats
const Art := Archive.Art
const L := preload("FlightText.gd")
const Text := preload("EffectText.gd")
const Chart := preload("StarChart.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const LEFT := 1508
const WIDTH := 356
const CYAN := Color("88dce4")
const GOLD := Tokens.GOLD
const GREY := Tokens.TEXT_FAINT
var contacts: Array[Art] = []
var shadow := ShaderMaterial.new()
var used := 0

func _ready() -> void:
	shadow.shader = preload("res://assets/shaders/Silhouette.gdshader")

func show_ship(key: String,at: Vector2,bounds: Vector2,known: bool) -> void:
	if used==contacts.size():
		var image := Art.new()
		add_child(image)
		contacts.append(image)
	var item := contacts[used]
	var shape: Rect2 = Archive.FOOTPRINT[key]
	var scale_factor := minf(bounds.x/shape.size.x,bounds.y/shape.size.y)
	item.position = at-shape.get_center()*scale_factor
	item.scale = Vector2.ONE*scale_factor
	item.material = null if known else shadow
	if item.preview!=key:
		item.preview = key
		item.preview_clock = 0.65
		item.rotation = Archive.ROTATE.get(key,-0.36)
		item.queue_redraw()
	item.show()
	used += 1

static func name_list(group: String) -> PackedStringArray:
	var counts := {}
	for key in group: counts[key] = int(counts.get(key,0))+1
	var titles := PackedStringArray()
	for key: String in counts:
		var caption := L.t(Stats.caption(key)).replace(" · Elite" if L.english else " · 精英","★")
		titles.append(caption+(" ×%d"%counts[key] if counts[key]>1 else ""))
	return titles

# Balance the two lines only at ship boundaries. A suffix such as ★ or a
# multiplier must travel with its name.
static func group_lines(names: PackedStringArray,sz: int) -> PackedStringArray:
	var all := L.list(names)
	if names.size()<2 or Text.text_width(all,sz)<=WIDTH: return PackedStringArray([all])
	var best := PackedStringArray()
	var widest := INF
	for cut in range(1,names.size()):
		var a := L.list(names.slice(0,cut))
		var b := L.list(names.slice(cut))
		var span := maxf(Text.text_width(a,sz),Text.text_width(b,sz))
		if span<widest:
			widest = span
			best = PackedStringArray([a,b])
	return best

func plot(desk: Control,run: Run,seen: Dictionary,mouse: Vector2) -> bool:
	used = 0
	show()
	var focus := ""
	var plan := run.voyage
	desk.label(LEFT,493,"敌舰编队",24,Chart.WHITE)
	desk.label(LEFT+124,492,"悬停查看敌情",Tokens.FONT_BODY,Tokens.TEXT_DIM,WIDTH-124,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in plan.groups.size():
		var group := plan.groups[i]
		if run.cooperative and i==1 and plan.extra: group = group.left(-plan.extra)
		var y := 540+119*i
		var pitch := minf(61.0,312.0/maxi(1,group.length()))
		desk.label(LEFT,y+7,"%02d"%(i+1),21,CYAN)
		for j in group.length():
			var key := group[j]
			var center := Vector2(LEFT+43+(j+0.5)*pitch,y)
			var box := Rect2(center-Vector2(pitch/2,32),Vector2(pitch,64))
			var over := box.has_point(mouse)
			var special := key in Stats.ELITE or key in Stats.BOSSES
			var ink := GOLD if special else CYAN
			if over:
				focus = key
				desk.draw_rect(box,Color(ink,0.12))
				desk.draw_line(box.end-Vector2(pitch,0),box.end,ink,2.5)
			if special:
				Chart.flare(desk,center+Vector2(21,-23),4.8,ink)
			show_ship(key,center,Vector2(pitch-9,48),seen.has(key))
		var lines := group_lines(name_list(group),20)
		for j in lines.size():
			var size_pt := L.fitted(Chart.FONT,lines[j],WIDTH,20)
			desk.label(LEFT,y+54+j*23,lines[j],size_pt,Chart.WHITE,WIDTH)
	# The meeting point for contracts stays separate from the ordinary
	# group. Each target is inspectable, including both ships of a +3.
	if run.cooperative and plan.extra:
		var bonus := plan.groups[1].right(plan.extra)
		desk.draw_line(Vector2(LEFT,751),Vector2(LEFT+WIDTH,751),Chart.LINE,1.4)
		desk.label(LEFT,779,L.t("第二批增援    ·    赏金 +%d")%plan.bounty,21,GOLD,WIDTH)
		for j in bonus.length():
			var key := bonus[j]
			var row := Rect2(LEFT,784+j*37,WIDTH,37)
			if row.has_point(mouse):
				focus = key
				desk.draw_rect(row,Color(GOLD,0.15))
				desk.draw_line(row.position,row.position+Vector2(0,37),GOLD,2.7)
			show_ship(key,row.position+Vector2(26,18),Vector2(41,32),seen.has(key))
			desk.label(LEFT+55,row.position.y+26,Stats.caption(key),20,Chart.WHITE,WIDTH-55)
	if focus: intel(desk,plan,focus,seen.has(focus))
	for j in range(used,contacts.size()): contacts[j].hide()
	return not focus.is_empty()

func intel(desk: Control,plan: Run.Voyage,key: String,known: bool) -> void:
	var tone := GOLD if key in Stats.BOSSES or key in Stats.ELITE else CYAN
	desk.label(LEFT,150,Stats.caption(key),27,tone,WIDTH)
	var center := Vector2(LEFT+84,252)
	Chart.glow(desk,center,Vector2(110,110),Color(tone,0.13))
	show_ship(key,center,Vector2(152,144),known)
	if not known:
		desk.label(LEFT+183,255,"未遭遇",23,GREY,169)
		desk.label(LEFT,384,"在航程中遇见这艘敌舰后解锁档案。",20,GREY,WIDTH)
		return
	var hp_known := not (plan.cooperative and plan.boss_key==key)
	desk.label(LEFT+186,199,"耐久",19,GREY)
	desk.label(LEFT+186,237,str(plan.hp(key)) if hp_known else "出击时锁定",26,Chart.WHITE,164)
	desk.label(LEFT+186,284,"基础伤害",19,GREY)
	desk.label(LEFT+186,319,"%.1f"%plan.damage(key),26,Chart.WHITE)
	if key not in Archive.COUNTER:
		desk.label(LEFT,368,Archive.INFO[key][0][0],21,GREY,WIDTH)
	var tip := Archive.Files.cue(key)
	var lines := Text.effect_lines(L.t(tip),WIDTH,22)
	for j in lines.size():
		desk.label(LEFT,400+j*29,lines[j],22,tone,WIDTH)
