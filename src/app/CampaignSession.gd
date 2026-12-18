extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# Campaign checkpoints are tied to committed actions, never to a render frame.
const Run := preload("res://src/campaign/DockRun.gd")
var archive := preload("res://src/persistence/VoyageArchive.gd").new()
var flow: Control
var prompt := ""
var selection := 0

func start(run: Run) -> void:
	run.run_id = Crypto.new().generate_random_bytes(12).hex_encode()
	attach_meter(run)
	archive.remember(run,"opening")

func attach_meter(run: Run) -> void:
	if "--flight-audit" in OS.get_cmdline_user_args():
		run.ledger.audit = preload("res://src/diagnostics/FlightAudit.gd").new(true)

func dock_changed() -> void:
	var run: Run = flow.lab.campaign
	if not run or not flow.dock.visible or flow.dock.r!=run: return
	var stop := "dock"
	if run.fitting: stop = "fitting"
	elif run.endless: stop = "overtime"
	elif flow.dock.drafting: stop = "draft"
	archive.remember(run,stop)

func depart() -> void:
	if flow.lab.campaign: archive.remember(flow.lab.campaign,"battle")

func finish(run: Run, duel: Variant, ship: Variant) -> void:
	if duel.armor<=0:
		if run.endless or run.rescues<=0: archive.retire(run)
		else: archive.remember(run,"rescue")
		return
	if run.endless:
		if not run.burden.offer_endless(run): return
		run.capture_resources(ship,duel)
		archive.remember(run,"overtime")
		# The current frame must finish presenting boss collapse before
		# Game is reset for a modal view.
		flow.call_deferred("show_ordeal",run)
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
		if index==1: flow.begin_voyage()
		return
	if prompt!="rescue": return
	var run := archive.resume()
	if not run: return
	prompt = ""
	if index==0:
		if run.redeem(): restore(run,"battle")
	elif run.refit(): restore(run,"dock")

func ask_new() -> void:
	if archive.progress.is_empty():
		flow.begin_voyage()
	else:
		prompt = "new"
		selection = 0

func button(i: int) -> Rect2:
	return Rect2(flow.size/2+Vector2(-325+336*i,71),Vector2(314,67))

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: prompt = ""
			KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN: selection = 1-selection
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: decide(selection)
	elif event is InputEventMouse:
		for i in 2:
			if not button(i).has_point(event.position): continue
			selection = i
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed: decide(i)
			break
	flow.queue_redraw()

const Chart := preload("res://src/ui/StarChart.gd")

func draw_prompt() -> void:
	var origin := flow.size/2
	var rescue := prompt=="rescue"
	var blue := Color("87d5dd")
	var backdrop := Color("071526")
	var slots := ["立即重试","返港改装"] if rescue else ["保留进度","重新开始"]
	flow.draw_rect(Rect2(Vector2.ZERO,flow.size),Color("030916e6"))
	var rect := Rect2(origin-Vector2(380,185),Vector2(760,370))
	Chart.plate(flow,rect,backdrop,Chart.LINE,21,2)
	Chart.frame(flow,rect.grow(-7),Color(Chart.LINE,0.63),16)
	flow.draw_line(origin-Vector2(108,185),origin+Vector2(108,-185),blue,2.8,true)
	Chart.flare(flow,origin-Vector2(0,185),9,Chart.WHITE)
	flow._center(origin.y-93,"等待救援" if rescue else "开始新航程？",42,Color.WHITE)
	var body := L.t("第 %d 波战败    ·    剩余 %d 次救援")%[archive.progress.wave,archive.progress.rescues] if rescue else "这会覆盖尚未结束的航程。"
	flow._center(origin.y-34,body,25,blue if rescue else Chart.GOLD)
	flow._center(origin.y+18,"重试与返港均消耗 1 次救援，Esc 稍后决定。" if rescue else "通关记录与敌人图鉴会保留。",22,Color("a2bed6"))
	for i in 2:
		var selected := i==selection
		var b := button(i)
		var overwrite := not rescue and i==1
		var accent := Chart.GOLD if overwrite else blue
		Chart.control(flow,b,accent,selected,false)
		if overwrite and not selected:
			flow.draw_line(b.position+Vector2(18,0),b.position+Vector2(88,0),Color(accent,0.65),2,true)
		var ink := Color.WHITE if selected else (Color("d5b78b") if overwrite else Chart.DIM)
		flow._label(b.position+Vector2(0,44),slots[i],25,ink,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)
