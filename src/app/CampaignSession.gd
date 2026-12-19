extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# Campaign checkpoints are tied to committed actions, never to a render frame.
const Run := preload("res://src/campaign/DockRun.gd")
var archive := preload("res://src/persistence/VoyageArchive.gd").new()
var flow: Control
var prompt := ""
var selection := 0
var wants_coop := false

func start(run: Run) -> void:
	run.run_id = Crypto.new().generate_random_bytes(12).hex_encode()
	attach_meter(run)
	archive.remember(run,"opening")

func attach_meter(run: Run) -> void:
	if "--flight-audit" in OS.get_cmdline_user_args():
		run.ledger.audit = preload("res://src/diagnostics/FlightAudit.gd").new(true)

func dock_changed() -> void:
	var run: Run = flow.lab.campaign
	if not run or run.cooperative or not flow.dock.visible or flow.dock.r!=run: return
	var stop := "dock"
	if run.fitting: stop = "fitting"
	elif run.endless: stop = "overtime"
	elif flow.dock.drafting: stop = "draft"
	archive.remember(run,stop)

func depart() -> void:
	if flow.lab.campaign and not flow.lab.campaign.cooperative: archive.remember(flow.lab.campaign,"battle")

func finish(run: Run, duel: Variant, ship: Variant) -> void:
	if run.cooperative: return
	if duel.armor<=0:
		if run.endless or run.rescues<=0: archive.retire(run)
		else: archive.remember(run,"rescue")
		return
	if run.endless:
		if not run.burden.offer_endless(run): return
		run.capture_resources(ship,duel)
		# Commit now so quitting during the finale resumes at the choices.
		# Game opens them when the boss animation has actually finished.
		archive.remember(run,"overtime")
		return
	if run.wave==15:
		run.capture_resources(ship,duel)
		archive.record_clear(run)
	archive.remember(run,"won")

func before_exit() -> void:
	# Never replace an in-flight checkpoint with halfway-mutated combat state.
	dock_changed()
	archive.flush()

func resume() -> void:
	var run := archive.resume()
	if not run:
		archive.warning = "当前存档无法恢复"
		return
	if archive.progress.stop=="rescue":
		prompt = "rescue"
		selection = 0
		return
	restore(run,archive.progress.stop)

func restore(run: Run, stop: String) -> void:
	flow.lab.campaign = run
	attach_meter(run)
	flow.hero.hide()
	match stop:
		"opening": flow.bans.open(run)
		"battle": flow.launch(run.voyage)
		"won":
			if run.wave==15:
				run.fitting = true
				run.berth.clear()
				run.before.clear()
				flow.show_ordeal(run)
			elif run.burden.required(run.wave):
				run.burden.offer(run)
				flow.show_ordeal(run)
			else: flow.rest()
		_: flow.show_ordeal(run)

func decide(index: int) -> void:
	if prompt=="new":
		prompt = ""
		if index==1: ask_sortie()
		return
	if prompt=="lesson":
		prompt = ""
		acknowledge_lesson()
		if index==0: flow._start(1,true)
		else: ask_sortie(wants_coop)
		return
	if prompt=="difficulty":
		prompt = ""
		flow.lab.preferences.difficulty = index
		flow.lab.preferences.save()
		flow.begin_voyage()
		return
	if prompt!="rescue": return
	var run := archive.resume()
	if not run: return
	prompt = ""
	if index==0:
		if run.redeem(): restore(run,"battle")
	elif run.refit(): restore(run,"dock")

func acknowledge_lesson() -> void:
	if flow.lab.preferences.tutorial_seen: return
	flow.lab.preferences.tutorial_seen = true
	flow.lab.preferences.save()

func ask_sortie(coop := false) -> void:
	wants_coop = coop
	var fresh := archive.progress.is_empty() and archive.records.is_empty() and archive.seen.is_empty()
	if fresh and not flow.lab.preferences.tutorial_seen:
		prompt = "lesson"
		selection = 0
	elif coop:
		flow.coop.open()
	else:
		prompt = "difficulty"
		selection = flow.lab.preferences.difficulty
	flow.hero.hide()
	flow.queue_redraw()

func ask_new() -> void:
	if archive.progress.is_empty():
		ask_sortie()
	else:
		prompt = "new"
		selection = 0

func button(i: int) -> Rect2:
	if prompt=="difficulty": return Rect2(flow.size/2+Vector2(-384,-120+126*i),Vector2(768,106))
	return Rect2(flow.size/2+Vector2(-325+336*i,71),Vector2(314,67))

func handle(event: InputEvent) -> void:
	var count := 3 if prompt=="difficulty" else 2
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: prompt = ""
			KEY_LEFT,KEY_UP: selection = posmod(selection-1,count)
			KEY_RIGHT,KEY_DOWN: selection = posmod(selection+1,count)
			KEY_1,KEY_2,KEY_3:
				if count==3: selection = int(event.keycode)-KEY_1
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: decide(selection)
	elif event is InputEventMouse:
		for i in count:
			if not button(i).has_point(event.position): continue
			selection = i
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed: decide(i)
			break
	flow.queue_redraw()

const Chart := preload("res://src/ui/StarChart.gd")

func draw_difficulty() -> void:
	const TONES := [Color("7cdac9"),Color("c3d8ee"),Color("f5af72")]
	var o := flow.size*0.5
	var accent: Color = TONES[selection]
	var rect := Rect2(o-Vector2(440,320),Vector2(880,640))
	Chart.sky(flow,flow.size)
	Chart.console(flow,rect,125,accent)
	flow._label(o+Vector2(-384,-239),"选择航程难度",42,Color.WHITE)
	flow._label(o+Vector2(134,-244),"单人航程",23,accent,250,HORIZONTAL_ALIGNMENT_RIGHT)
	flow._label(o+Vector2(-372,-156),"威胁等级",22,Chart.DIM)
	flow._label(o+Vector2(98,-156),"分数倍率",22,Chart.DIM,250,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var box := button(i)
		var ink: Color = TONES[i]
		var active := i==selection
		Chart.row(flow,box,ink,active,active)
		var start := box.position
		for k in 3:
			var tip := start+Vector2(39+k*16,53)
			var tone := ink if k<=i else Color(ink,0.14)
			flow.draw_polyline(PackedVector2Array([tip-Vector2(9,16),tip,tip+Vector2(-9,16)]),tone,5.3,true)
		flow._label(start+Vector2(109,66),Run.Voyage.LEVELS[i],32,ink)
		var multiplier := Run.Voyage.score_multiplier(i)
		flow._label(start+Vector2(482,66),"×%.2f"%multiplier,34,ink,250,HORIZONTAL_ALIGNMENT_RIGHT)
	flow._label(o+Vector2(-381,281),"↑ ↓  选择    /    Enter  确认    /    Esc  返回",21,Chart.DIM,760)

func draw_prompt() -> void:
	if prompt=="difficulty":
		draw_difficulty()
		return
	var origin := flow.size/2
	var rescue := prompt=="rescue"
	var blue := Color("87d5dd")
	var slots := ["立即重试","返港改装"] if rescue else ["保留进度","重新开始"]
	flow.draw_rect(Rect2(Vector2.ZERO,flow.size),Color("030916e6"))
	var rect := Rect2(origin-Vector2(380,185),Vector2(760,370))
	Chart.console(flow,rect,0.0,blue if rescue else Chart.GOLD)
	if prompt=="lesson":
		slots = ["进入飞行教程","继续联机" if wants_coop else "继续航程"]
		flow._center(origin.y-93,"首次出击",42,Color.WHITE)
		flow._center(origin.y-34,"建议先完成飞行教程，熟悉操纵、漂移和冲撞。",24,blue)
		flow._center(origin.y+18,"联机航程固定为困难难度。" if wants_coop else "也可以稍后从标题画面进入教程。",21,Color("a2bed6"))
	else:
		flow._center(origin.y-93,"等待救援" if rescue else "开始新航程？",42,Color.WHITE)
		var body := L.t("第 %d 波战败    ·    剩余 %d 次救援")%[archive.progress.wave,archive.progress.rescues] if rescue else "这会覆盖尚未结束的航程。"
		flow._center(origin.y-34,body,25,blue if rescue else Chart.GOLD)
		flow._center(origin.y+18,"重试与返港均消耗 1 次救援，Esc 稍后决定。" if rescue else "通关记录与敌人图鉴会保留。",22,Color("a2bed6"))
	for i in 2:
		var selected := i==selection
		var b := button(i)
		var overwrite := prompt=="new" and i==1
		var accent := Chart.GOLD if overwrite else blue
		Chart.control(flow,b,accent,selected,false)
		if overwrite and not selected:
			flow.draw_line(b.position+Vector2(18,0),b.position+Vector2(88,0),Color(accent,0.65),2,true)
		var ink := Color.WHITE if selected else (Color("d5b78b") if overwrite else Chart.DIM)
		flow._label(b.position+Vector2(0,44),slots[i],25,ink,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)
