extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# Campaign checkpoints are tied to committed actions, never to a render frame.
const Run := preload("res://src/campaign/DockRun.gd")
const Archive := preload("res://src/persistence/VoyageArchive.gd")
const Mode := Run.Mode
var archive := Archive.new()
var alternatives: Dictionary[int,Archive] = {}
var requested: int = Mode.STANDARD
var flow: Control
var prompt := ""
var selection := 0
var wants_coop := false
signal exit_decided(choice: StringName)

func profile(kind: int) -> Archive:
	if kind==Mode.STANDARD: return archive
	if not alternatives.has(kind):
		var saved := Archive.new()
		saved.mode = kind
		alternatives[kind] = saved
	return alternatives[kind]

func open(directory := "user://") -> void:
	for kind: int in Mode.values(): profile(kind).open(directory,kind)

# Count wins, not difficulty bands, retries or endless checkpoints.
# Old records with no recorded strategy remain readable without crediting one.
func strategy_clears() -> PackedInt32Array:
	var counts := PackedInt32Array()
	counts.resize(Run.Strategy.CARDS.size())
	var counted := {}
	for kind: int in [Mode.STANDARD,Mode.AUTO]:
		for record: Dictionary in profile(kind).records:
			var plan: Variant = record.get("strategy",0)
			if not plan is int or not Run.Strategy.valid(plan): continue
			var key: String = record.get("run_id","")
			if key.is_empty() or counted.has(key): continue
			counted[key] = true
			counts[plan] += 1
	return counts

func known(key: String) -> bool:
	if archive.seen.has(key): return true
	for saved: Archive in alternatives.values():
		if saved.seen.has(key): return true
	return false

func encounters() -> Dictionary:
	var combined := archive.seen.duplicate()
	for saved: Archive in alternatives.values(): combined.merge(saved.seen)
	return combined

func warning() -> String:
	if archive.warning!="": return archive.warning
	for saved: Archive in alternatives.values():
		if saved.warning!="": return saved.warning
	return ""

func flush() -> bool:
	var ok := archive.flush()
	for saved: Archive in alternatives.values():
		if not saved.flush(): ok = false
	return ok

func start(run: Run) -> void:
	run.run_id = Crypto.new().generate_random_bytes(12).hex_encode()
	if run.rush:
		if not run.rush.practice: profile(run.mode).remember(run,"battle")
		return
	if run.survival: return
	attach_meter(run)
	profile(run.mode).remember(run,"opening")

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
	profile(run.mode).remember(run,stop)

func depart() -> void:
	var run: Run = flow.lab.campaign
	if not run or run.cooperative: return
	# A confirmed kill commits the next opponent. Keep that checkpoint
	# through the fight, including repeated exits and resumes.
	if run.rush: return
	run.last_loss = -1
	profile(run.mode).remember(run,"battle")

func finish(run: Run, duel: Variant, ship: Variant) -> void:
	if run.cooperative: return
	var saved := profile(run.mode)
	if run.rush:
		run.rush.finish(run,ship,duel)
		saved.record_attempt(run)
		if run.rush.practice: saved.flush()
		elif duel.armor>0: saved.remember(run,"interval")
		else: saved.retire(run)
		return
	if run.survival:
		if duel.armor>0: run.survival.offer(run)
		saved.record_attempt(run)
		if duel.armor>0:
			saved.remember(run,"reward")
			return
	if duel.armor<=0:
		if run.uses_defense():
			run.breach(duel)
			if run.defense>0: saved.remember(run,"breach")
			else: saved.retire(run)
			return
		if run.endless or run.rescues<=0: saved.retire(run)
		else: saved.remember(run,"rescue")
		return
	if run.endless:
		if not run.burden.offer_endless(run): return
		run.capture_resources(ship,duel)
		# Commit now so quitting during the finale resumes at the choices.
		# Game opens them when the boss animation has actually finished.
		saved.remember(run,"overtime")
		return
	if run.wave==15:
		run.capture_resources(ship,duel)
		saved.record_clear(run)
	saved.remember(run,"won")

func before_exit() -> bool:
	# Never replace an in-flight checkpoint with halfway-mutated combat state.
	dock_changed()
	return flush()

func confirm_exit() -> bool:
	if before_exit(): return true
	# A save can fail above any screen, including an existing rescue prompt.
	var flying: bool = not flow.lab.menu and not flow.lab.halted and not flow.lab.duel.finished and not flow.complete
	var input: bool = flow.lab.is_processing_input()
	if flying: flow.lab.set_halt(true)
	flow.lab.set_process_input(false)
	# An embedded dialog added during the close broadcast would receive that
	# same notification and cancel itself immediately.
	await flow.get_tree().process_frame
	var dialog := ConfirmationDialog.new()
	dialog.theme = Theme.new()
	dialog.theme.default_font = flow.font
	dialog.title = L.t("进度未保存")
	dialog.dialog_text = L.t(warning())+"\n"+L.t("直接退出后，未保存的进度将无法恢复。")
	dialog.ok_button_text = L.t("重试保存并退出")
	dialog.cancel_button_text = L.t("取消关闭")
	dialog.dialog_hide_on_ok = false
	dialog.add_button(L.t("不保存并退出"),true,&"discard")
	dialog.confirmed.connect(exit_decided.emit.bind(&"retry"))
	dialog.canceled.connect(exit_decided.emit.bind(&"cancel"))
	dialog.custom_action.connect(exit_decided.emit)
	flow.add_child(dialog)
	dialog.popup_centered()
	var choice: StringName = await exit_decided
	while choice==&"retry" and not flush():
		choice = await exit_decided
	dialog.hide()
	dialog.queue_free()
	if choice in [&"retry",&"discard"]: return true
	flow.lab.set_process_input(input)
	if flying: flow.lab.set_halt(false)
	return false

func resume(kind: int = Mode.STANDARD) -> void:
	requested = kind
	var saved := profile(kind)
	var run := saved.resume()
	if not run:
		saved.warning = "当前存档无法恢复"
		return
	if saved.progress.stop=="rescue" and run.uses_defense():
		# Older checkpoints did not record a surviving fleet. Replay this wave once.
		restore(run,"battle")
		return
	if saved.progress.stop=="rescue":
		prompt = "rescue"
		selection = 0
		return
	restore(run,saved.progress.stop)

func restore(run: Run, stop: String) -> void:
	flow.lab.campaign = run
	if not run.survival and not run.rush: attach_meter(run)
	flow.hero.hide()
	match stop:
		"opening": flow.bans.open(run)
		"battle","interval": flow.launch(run.voyage)
		"reward": flow.modes.reward(run)
		"breach": flow.after_breach()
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
		if index==1: ask_sortie(false,requested)
		elif requested!=Mode.STANDARD: flow.modes.options(requested)
		return
	if prompt=="lesson":
		prompt = ""
		acknowledge_lesson()
		if index==0: flow._start(1,true)
		else: ask_sortie(wants_coop,requested)
		return
	if prompt=="difficulty":
		prompt = ""
		if requested==Mode.STANDARD:
			flow.lab.preferences.difficulty = index
			flow.lab.preferences.save()
		if requested==Mode.SURVIVAL: flow.begin_survival(index)
		else: flow.begin_voyage(requested,index)
		return
	if prompt!="rescue": return
	var run := profile(requested).resume()
	if not run: return
	prompt = ""
	if index==0:
		if run.redeem(): restore(run,"battle")
	elif run.survival: flow.title()
	elif run.refit(): restore(run,"dock")

func acknowledge_lesson() -> void:
	if flow.lab.preferences.tutorial_seen: return
	flow.lab.preferences.tutorial_seen = true
	flow.lab.preferences.save()

func ask_sortie(coop := false,kind: int = Mode.STANDARD) -> void:
	requested = kind
	wants_coop = coop
	var fresh := archive.progress.is_empty() and archive.records.is_empty() and archive.seen.is_empty()
	if kind!=Mode.AUTO and fresh and not flow.lab.preferences.tutorial_seen:
		prompt = "lesson"
		selection = 0
	elif coop:
		flow.coop.open(kind==Mode.AUTO)
	elif kind==Mode.RUSH:
		flow.begin_rush()
		return
	else:
		prompt = "difficulty"
		selection = flow.lab.preferences.difficulty if kind==Mode.STANDARD else Run.Voyage.NORMAL
		flow.modes.levels(kind,selection)
	flow.hero.hide()
	flow.queue_redraw()

func ask_new(kind: int = Mode.STANDARD) -> void:
	requested = kind
	if profile(kind).progress.is_empty():
		ask_sortie(false,kind)
	else:
		prompt = "new"
		selection = 0

func button(i: int) -> Rect2:
	return Rect2(flow.size/2+Vector2(-325+336*i,71),Vector2(314,67))

func handle(event: InputEvent) -> void:
	var count := 2
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				prompt = ""
				if requested!=Mode.STANDARD: flow.modes.return_to_route(requested)
			KEY_LEFT,KEY_UP: selection = posmod(selection-1,count)
			KEY_RIGHT,KEY_DOWN: selection = posmod(selection+1,count)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: decide(selection)
	elif event is InputEventMouse:
		if event is InputEventMouseButton and not event.pressed: return
		for i in count:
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
	var slots := ["立即重试","返港改装"] if rescue else ["保留进度","重新开始"]
	flow.draw_rect(Rect2(Vector2.ZERO,flow.size),Color("030916e6"))
	var rect := Rect2(origin-Vector2(380,185),Vector2(760,370))
	Chart.console(flow,rect,0.0,blue if rescue else Chart.GOLD)
	if prompt=="lesson":
		slots = ["进入飞行教程","继续联机" if wants_coop else "继续航程"]
		flow._center(origin.y-45,"首次出击",42,Color.WHITE)
	else:
		flow._center(origin.y-80,"等待救援" if rescue else "覆盖当前进度？",42,Color.WHITE)
		var stored := profile(requested).progress
		var survival := requested==Mode.SURVIVAL
		if survival and rescue: slots[1] = "返回标题"
		var body: String
		if rescue:
			body = L.t("第 %d 波战败    ·    剩余 %d 次救援")%[stored.wave+stored.plan.endless,stored.rescues]
		else:
			body = L.t(Run.Voyage.ROUTES[requested])+"    ·    "+flow.modes.progress(stored)
		flow._center(origin.y-8,body,25,blue if rescue else Chart.GOLD)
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
