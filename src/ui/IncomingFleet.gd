extends Node2D

# Static contacts reuse the archive's measured portraits. Unknowns stay in
# silhouette, even when a dock is opened from the handbook's sample viewport.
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
const GOLD := Color("ffc16b")
const GREY := Color("a6b7c3")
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

func plot(desk: Control,run: Run,seen: Dictionary,mouse: Vector2) -> bool:
	used = 0
	show()
	var focus := ""
	var plan := run.voyage
	desk.label(LEFT,493,"敌舰编队",24,Chart.WHITE)
	var batches := plan.battle_groups()
	for i in batches.size():
		var group := batches[i]
		if run.cooperative and i==1 and plan.extra: group = group.left(-plan.extra)
		var y := 552+118*i
		var pitch := minf(74.0,312.0/maxi(1,group.length()))
		desk.label(LEFT,y+7,"%02d"%(i+1),21,CYAN)
		for j in group.length():
			var key := group[j]
			var center := Vector2(LEFT+43+(j+0.5)*pitch,y)
			var box := Rect2(center-Vector2(pitch/2,32),Vector2(pitch,64))
			var over := box.has_point(mouse)
			var special := key in Stats.ELITE or key in Stats.BOSSES
			var ink := GOLD if special else CYAN
			Chart.plate(desk,box.grow(-2),Color(ink,0.06),ink if over else Color(ink,0.26),7)
			if over:
				focus = key
				desk.draw_rect(box,Color(ink,0.12))
				desk.draw_line(box.end-Vector2(pitch,0),box.end,ink,2.5)
			if special:
				Chart.flare(desk,center+Vector2(21,-23),4.8,ink)
			show_ship(key,center,Vector2(pitch-9,48),seen.has(key))
		var bosses := PackedStringArray()
		for key in group:
			if key in Stats.BOSSES: bosses.append(L.t(Stats.caption(key)))
		if bosses.size(): desk.label(LEFT+43,y+58,L.list(bosses),20,Chart.WHITE,WIDTH-43)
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
