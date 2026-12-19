extends Control

const L := preload("res://src/ui/FlightText.gd")
var settings := preload("res://src/ui/Settings.gd").new()
const DuelEffects := preload("res://src/render/DuelEffects.gd")
const LessonPanel := preload("res://src/ui/LessonPanel.gd")
var panel := LessonPanel.new()
const Chart := preload("res://src/ui/StarChart.gd")
const Title := preload("res://src/ui/TitleArt.gd")
const Ship := preload("res://src/render/Starfighter.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
const GREEN := Color("61f6ce")
const WHITE := Color("ecf8ff")
const MUTED := Color("a2bed6")
const GOLD := Color("ffc566")
const BLUE := Color("24dffc")
const INK := Color("061421")
const TITLES := ["","航行与穿屏","射击与超频","漂移尾迹","完美漂移","尾迹聚爆","精准冲撞","定向弹射"]
const School := preload("res://src/training/TrickSchool.gd")
var school := School.new()
var victory_hold := 0
var quiet_ticks := 0
var goal_ribbon := -1
# The unattended lesson plays both examples. T chooses one explicitly
# and its selection survives replay, practice and retry within lesson 4.
enum DriftDemo { BOTH, WINGS, COMET }
const COMET_START := 510
var drift_demo := DriftDemo.BOTH
var flame_example := false
var slow_lesson := false
var half_step := false
const LENGTHS := [0,1030,1335,729,984,570,453,570]
const TARGET_HITS := 10
const DRIFTS := 3
const TrailRules := preload("res://src/combat/TrailRules.gd")
const Sector := preload("res://src/combat/Sector.gd")
var bans := preload("res://src/ui/BanPanel.gd").new()
var session := preload("CampaignSession.gd").new()
var enemies := preload("res://src/ui/archive/Bestiary.gd").new()
var records := preload("res://src/ui/archive/ClearRecords.gd").new()
var book := preload("res://src/ui/Handbook.gd").new()
var desk := preload("res://src/training/TrainingDesk.gd").new()
var dock := preload("res://src/ui/Dock.gd").new()
var coop := preload("res://src/coop/CoopSession.gd").new()
var updates := false
const LogInlay := preload("res://src/ui/ModuleArt.gd")
var log_art := LogInlay.new()
const NOTES := preload("res://src/ui/ReleaseNotes.gd").ENTRIES
var notes_page := 0
var lab: Node2D
var hero := Ship.new()
var gate := preload("res://src/ui/VoyageGate.gd").new()
var font := FontVariation.new()
var frame := 0
var complete := false
var clock := 0.0
var selected := 0
var demo_stride := 1
var last_mouse := Vector2.INF

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font.base_font = preload("res://assets/fonts/Dock.otf")
	hero.showroom = true
	add_child(hero)
	session.flow = self
	for view: Control in [desk, dock, book, bans, enemies, records]:
		view.flow = self
		add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coop.flow = self
	add_child(coop)
	coop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings.flow = self
	add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(gate)
	gate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.scale = Vector2.ONE*7.05
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hero.rotation = 0.97

func begin_voyage() -> void:
	lab.campaign = preload("res://src/campaign/DockRun.gd").new()
	lab.campaign.difficulty = lab.preferences.difficulty
	lab.campaign.roll_bans()
	session.start(lab.campaign)
	hero.hide()
	bans.open(lab.campaign)
	if not lab.steady and lab.manual:
		hero.position = _hero_position()
		gate.chart(bans,hero,clock)
	lab.audio.notify("ui_chart")
	queue_redraw()

func rest(start := false) -> void:
	if start: lab.campaign = preload("res://src/campaign/DockRun.gd").new()
	_start(-1,false)
	hero.hide()
	dock.open(lab.campaign)

func exhausted() -> bool:
	return lab.campaign!=null and lab.duel.finished and lab.duel.armor<=0 and (lab.campaign.endless or lab.campaign.rescues==0)

func voyage_complete() -> bool:
	return lab.campaign!=null and lab.duel.finished and lab.duel.armor>0 and lab.stage_id==15 and not lab.campaign.endless

func post_battle() -> void:
	var run: RefCounted = lab.campaign
	if not run or run.endless or not lab.duel.finished or lab.duel.armor<=0: return
	if run.wave==15:
		if not run.final_fit(lab.ship,lab.duel): return
	elif run.burden.required(run.wave):
		if not run.burden.offer(run): return
	else:
		rest()
		return
	_start(-1,false)
	hero.hide()
	dock.open(run,true)

func retry() -> void:
	if lab.campaign:
		if not lab.duel.finished or lab.duel.armor>0 or not lab.campaign.redeem(): return
		session.depart()
		if lab.campaign.ledger.audit: lab.campaign.ledger.audit.rescue("retry",lab.campaign.wave)
	_start(lab.lesson,false,drift_demo)

func can_refit() -> bool:
	return lab.campaign!=null and lab.duel.finished and lab.duel.armor<=0 and not lab.campaign.endless and lab.campaign.rescues>0 and not lab.campaign.berth.is_empty()

func refit() -> void:
	if not can_refit() or not lab.campaign.refit(): return
	if lab.campaign.ledger.audit: lab.campaign.ledger.audit.rescue("refit",lab.campaign.wave)
	_start(-1,false)
	hero.hide()
	dock.open(lab.campaign,true)

func show_ordeal(run: RefCounted) -> void:
	if lab.campaign!=run: return
	_start(-1,false)
	hero.hide()
	dock.open(run,true)

func show_enemies() -> void:
	selected = 4
	hero.hide()
	enemies.open()

func show_records() -> void:
	selected = 8
	hero.hide()
	records.open()

func title() -> void:
	if lab.campaign and lab.sector and lab.sector.audit:
		lab.sector.audit.finish(lab.sector,"abandoned")
		lab.sector.audit = null
	session.before_exit()
	session.prompt = ""
	enemies.hide()
	records.hide()
	bans.hide()
	book.hide()
	dock.arrival.finish()
	dock.hide()
	lab.campaign = null
	lab.training = false
	desk.hide()
	_start(-1,false)

func _start(stage: int, showing: bool, example := DriftDemo.BOTH) -> void:
	gate.finish()
	updates = false
	if stage!=0: lab.current_plan = null
	complete = false
	victory_hold = 0
	drift_demo = example if stage==4 else DriftDemo.BOTH
	flame_example = drift_demo==DriftDemo.COMET
	selected = 0
	option_focus = -1
	frame = 0
	panel = LessonPanel.new()
	demo_stride = 2 if stage==1 else (3 if stage==3 else 1)
	lab.menu = stage<0
	lab.demo = showing
	lab.lesson = maxi(0,stage)
	lab.duel_mode = stage>=4 or stage==0 or (stage==3 and showing)
	lab.course = stage==1
	lab.restart()
	if stage>=4:
		_prepare_trick()
		demo_stride = 2 if stage==4 else 3
	hero.visible = lab.menu
	hero.set_process(lab.menu and not lab.steady)
	if lab.menu:
		lab.hull.hide()
		lab.rings.hide()
		lab.ordnance.hide()
	else:
		lab.ordnance.show()
	if stage==1:
		lab.ship.pos.x = lab.duel.arena_size.x*0.5-340
	if stage==2:
		lab.duel.charge = 100-TARGET_HITS*Duel.HIT_CHARGE
	if showing and stage==3:
		lab.duel.sentry = Vector2(-290,150)
		lab.duel.old_sentry = lab.duel.sentry
		lab.duel.aim = Vector2.UP
		lab.duel.until_fire = -1
	if showing and stage==2:
		lab.ship.tune = lab.ship.tune.duplicate()
		lab.ship.tune.recoil = false
	lab._sync(true)
	lab.block_click = Input.is_action_pressed("fire")
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if lab.menu or showing else Input.CURSOR_CROSS)
	queue_redraw()

func _prepare_trick() -> void:
	school = School.new()
	school.setup(lab)
	if flame_example:
		lab.duel.pacts.pieces[Duel.Pacts.FLAME] = Duel.Pacts.FIRST[Duel.Pacts.FLAME]
		lab.duel.pacts.compile_stats()

func _demo_length() -> int:
	if drift_demo==DriftDemo.WINGS: return COMET_START
	if drift_demo==DriftDemo.COMET: return LENGTHS[4]-COMET_START
	return LENGTHS[lab.lesson]

func _example_frame() -> int:
	return frame-COMET_START if flame_example and drift_demo==DriftDemo.BOTH else frame

func _swap_hint() -> String:
	return L.t("T    换双翼尾迹" if flame_example else "T    换彗尾焰流")

func _process(dt: float) -> void:
	if settings.visible or coop.visible: return
	if not lab.steady: clock += dt
	if enemies.visible or records.visible or desk.visible or dock.visible or book.visible or bans.visible: return
	if updates:
		queue_redraw()
		return
	if session.prompt!="":
		hero.hide()
		queue_redraw()
		return
	if lab.menu:
		hero.visible = true
		hero.position = _hero_position()
	if lab.menu or lab.halted or complete or lab.duel.finished:
		if lab.duel.finished: Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		var mouse := get_local_mouse_position()
		if mouse!=last_mouse:
			last_mouse = mouse
			for i: int in (menu_order() if lab.menu else [0,1]):
				if _button_rect(i).has_point(mouse):
					selected = i
					option_focus = -1
		queue_redraw()

func _hero_position() -> Vector2:
	return Title.offset(size)+Vector2(1392,451+sin(clock*1.1)*8)

const SETTINGS := 5
const MENU_ORDER := [0,7,1,2,3,4,8,6,SETTINGS,9,10]
const FRESH_ORDER := [0,1,2,3,4,8,6,SETTINGS,9,10]

func menu_order() -> Array:
	var order := FRESH_ORDER if session.archive.progress.is_empty() else MENU_ORDER
	# The browser owns the tab. Leave the last row to Settings.
	return order.slice(0,-2) if OS.has_feature("web") else order

var option_focus := -1

func _button_rect(i: int) -> Rect2:
	if lab.menu:
		var box := Title.button(size,i,MENU_ORDER.find(i),session.archive.progress.size()>0)
		if OS.has_feature("web") and i==SETTINGS: box.size.x = Title.FULL
		return box
	return Rect2(size*0.5+Vector2(-330+342*i,109),Vector2(318,68))

func _option_rect() -> Rect2:
	return Rect2(size/2+Vector2(-330,1),Vector2(660,60))

func _draw_options() -> void:
	var b := _option_rect()
	var lit := option_focus==0 or b.has_point(get_local_mouse_position())
	var ink := GREEN if lit else MUTED
	Chart.plate(self,b,Color("143549") if lit else Color("0c1b2c"),ink if lit else Chart.LINE,11)
	var p := b.position+Vector2(0,b.size.y*0.5)
	Chart.sliders(self,p+R*34,ink)
	_label(p+Vector2(74,9),"设置",26,ink)
	_label(p+Vector2(0,7),"English  /  简体中文" if L.english else "简体中文  /  English",20,ink,b.size.x-59,HORIZONTAL_ALIGNMENT_RIGHT)
	Chart.chevron(self,b.end-Vector2(28,b.size.y/2),8,ink,2.5)

func _options_input(event: InputEvent,key: int) -> bool:
	if key==KEY_TAB:
		option_focus = 0 if option_focus<0 else -1
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		option_focus = -1
		if _option_rect().has_point(event.position):
			settings.open()
			return true
	if option_focus<0: return false
	if key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		settings.open()
		return true
	if key in [KEY_ESCAPE,KEY_UP,KEY_DOWN]:
		option_focus = -1
		return true
	return false

func _choose(i: int) -> void:
	if lab.menu:
		var to_menu := i in [2,3,4,6,7,8,10]
		if i==0:
			if session.archive.progress.size(): session.resume()
			else: session.ask_sortie()
		elif i==3: book.open(false)
		elif i==4: show_enemies()
		elif i==7: session.ask_new()
		elif i==8: show_records()
		elif i==9: lab._notification(NOTIFICATION_WM_CLOSE_REQUEST)
		elif i==10: session.ask_sortie(true)
		elif i==2: desk.open()
		elif i==6:
			updates = true
			notes_page = 0
			hero.hide()
			queue_redraw()
		elif i==SETTINGS: settings.open()
		elif i==1:
			session.acknowledge_lesson()
			_start(1,true)
		if to_menu: lab.audio.notify("ui_page")
	elif voyage_complete():
		if i==0: post_battle()
		else: title()
	elif exhausted():
		title()
		if i==1: session.ask_sortie()
	elif i==1:
		if can_refit(): refit()
		else: title()
	elif complete:
		var stage: int = lab.lesson+1
		if stage<TITLES.size(): _start(stage,true)
		else: book.open(true)
	elif lab.duel.finished:
		if lab.campaign and lab.duel.armor>0: post_battle()
		elif lab.campaign: retry()
		else: _start(0,false)
	else:
		lab.set_halt(false)
		if lab.demo: Input.set_default_cursor_shape(Input.CURSOR_ARROW)

static func menu_step(current: int,key: Key,saved: bool) -> int:
	# The desktop co-op switch spans both columns directly below solo.
	var web := OS.has_feature("web")
	var ix := MENU_ORDER.find(current)
	if ix<0: return 0
	var side := ix%2
	var row := ix>>1
	if current==10:
		if key==KEY_UP: return 0
		return 2 if key==KEY_RIGHT else 1
	if key in [KEY_UP,KEY_DOWN]:
		if not web and ((row==0 and key==KEY_DOWN) or (row==1 and key==KEY_UP)): return 10
		row = posmod(row+(-1 if key==KEY_UP else 1),5)
		if row==0 and not saved: side = 0
	elif row==0 and not saved:
		return 2 if key==KEY_RIGHT else 1
	elif web and row==4: return 0
	else: side = 1-side
	if row==4 and web: return SETTINGS
	return MENU_ORDER[2*row+side]

func handle(event: InputEvent) -> bool:
	if coop.visible: return coop.handle(event)
	if settings.visible:
		settings.handle(event)
		return true
	if gate.visible and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		gate.finish()
	if lab.campaign and lab.campaign.endless and lab.duel.finished and lab.duel.armor>0 and not dock.visible: return true
	if updates:
		var flip: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_LEFT,KEY_RIGHT]
		if flip or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and log_switch().has_point(event.position)):
			notes_page = posmod(notes_page+(-1 if flip and event.keycode==KEY_RIGHT else 1),NOTES.size())
			lab.audio.notify("ui_page")
			queue_redraw()
			return true
		var close: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_U]
		if close or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and log_close().has_point(event.position)):
			updates = false
			hero.show()
			selected = 6
			option_focus = -1
			last_mouse = get_local_mouse_position()
			queue_redraw()
		return true
	if session.prompt!="":
		session.handle(event)
		return true
	if records.visible:
		records.handle(event)
		return true
	if enemies.visible:
		enemies.handle(event)
		return true
	if bans.visible:
		bans.handle(event)
		return true
	if book.visible:
		book.handle(event)
		return true
	if dock.visible:
		dock.handle(event)
		return true
	if desk.visible:
		desk.handle(event)
		return true
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo: key = event.keycode
	if lab.menu and key==KEY_U:
		_choose(6)
		return true
	if lab.menu and key==KEY_TAB:
		selected = 0 if selected==SETTINGS else SETTINGS
		lab.audio.notify("ui_detent")
		queue_redraw()
		return true
	if lab.halted and not lab.duel.finished and not complete:
		if _options_input(event,key): return true
	if lab.lesson==4 and not lab.halted and key==KEY_T:
		_start(4,lab.demo,DriftDemo.WINGS if flame_example else DriftDemo.COMET)
		return true
	if lab.lesson>=4 and not lab.halted and not complete and not lab.demo and key==KEY_G:
		slow_lesson = not slow_lesson
		queue_redraw()
		return true
	if lab.lesson and not lab.halted and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
		_start(clampi(lab.lesson+(1 if key==KEY_PAGEDOWN else -1),1,TITLES.size()-1),true)
		return true
	if lab.training and key==KEY_T:
		desk.open()
		return true
	if lab.training and not lab.halted and key==KEY_C:
		lab.duel.meter = Duel.Pacts.Meter.new()
		lab.hits = 0
		return true
	if key==KEY_ESCAPE and not lab.menu:
		if can_refit(): refit()
		elif lab.duel.finished and lab.campaign: _choose(0)
		elif lab.duel.finished or complete: title()
		elif lab.halted: _choose(0)
		else:
			selected = 0
			option_focus = -1
			lab.set_halt(true)
		return true
	if lab.menu or lab.halted or complete or lab.duel.finished:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		if lab.duel.finished and lab.feedback.finish_delay>0: return true
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			for i: int in (menu_order() if lab.menu else [0,1]):
				if _button_rect(i).has_point(event.position):
					_choose(i)
					return true
		if key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			var step := -1 if key in [KEY_UP,KEY_LEFT] else 1
			if lab.menu:
				selected = menu_step(selected,key,not session.archive.progress.is_empty())
				lab.audio.notify("ui_detent",1.05 if step>0 else 0.95)
			else: selected = posmod(selected+step,2)
		elif key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]: _choose(selected)
		elif key==KEY_R and (complete or lab.duel.finished): retry()
		return true
	if lab.lesson and key==KEY_V:
		_start(lab.lesson,true,drift_demo)
		return true
	if lab.demo:
		var chapter := key-KEY_0 if key>=KEY_1 and key<=KEY_7 else 0
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			chapter = LessonPanel.chapter_at(size,event.position)
		if chapter:
			_start(chapter,true,drift_demo if chapter==lab.lesson else DriftDemo.BOTH)
			lab.audio.notify("ui_page")
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _start(lab.lesson,false,drift_demo)
		return true
	if key==KEY_R:
		retry()
		return true
	return false

# Count each of the first three ribbons once, after its last particle leaves.
# During emission a gap at the arena edge must not count as a finished drift.
func completed_drifts() -> int:
	var count := mini(DRIFTS,lab.ship.drift_count)
	var pending := 0
	if lab.ship.drift_ready and lab.ship.drift_count<=DRIFTS:
		pending = 1<<lab.ship.drift_count
	for cloud: RefCounted in lab.trail.clouds:
		if cloud.segment.id<=DRIFTS: pending |= 1<<cloud.segment.id
	for id in range(1,DRIFTS+1):
		if pending & (1<<id): count -= 1
	return count

func check_goal() -> void:
	if victory_hold>0:
		_observe()
		return
	match lab.lesson:
		1: complete = lab.crossings>0 and lab.gate==4
		2: complete = lab.hits>=TARGET_HITS and lab.duel.pulse_ticks>=90
		3: complete = completed_drifts()>=DRIFTS
		_: complete = lab.lesson>=4 and school.passed(lab)
	if complete:
		complete = false
		victory_hold = 1
		quiet_ticks = 0
		goal_ribbon = lab.trail.last_drift
	queue_redraw()

# Only the scripted replay takes over steering.
func _demo_coast() -> void:
	# Once the plume has separated, let the ship settle inside the training frame.
	if lab.lesson==4 and not lab.ship.drift_ready: lab.ship.vel *= 0.95
	lab.advance(Z,lab.ship.aim,false,Z)

# Called after normal player input. Later actions cannot restart this timer.
func _observe() -> void:
	victory_hold += 1
	var busy: bool = lab.lesson==2 and lab.duel.pulse>0
	if lab.lesson in [3,4,5] and goal_ribbon>=0:
		for segment: RefCounted in lab.trail.segments:
			if segment.id<=goal_ribbon:
				busy = true
				break
	quiet_ticks = 0 if busy else quiet_ticks+1
	if victory_hold>=100 and quiet_ticks>=42:
		complete = true
		panel.stamped_at = clock
		lab.audio.stop_engines()
		lab._display(1.0)
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		selected = 0
	queue_redraw()

# Scripted controls run on the same 60 Hz simulation as practice.
func play_frame() -> void:
	frame += 1
	if frame>=_demo_length():
		_start(lab.lesson,false,drift_demo)
		return
	queue_redraw()
	var f: int = lab.tick
	if lab.lesson>=4:
		if lab.lesson==4 and drift_demo==DriftDemo.BOTH and frame==COMET_START:
			flame_example = true
			panel = LessonPanel.new()
			lab.restart()
			_prepare_trick()
			lab._sync(true)
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			return
		var local := _example_frame()
		if local>=44 and local%demo_stride==0:
			if not school.passed(lab): school.play(lab)
			else:
				_demo_coast()
		return
	match lab.lesson:
		1:
			if frame<74 or frame%2!=0 or lab.gate==4: return
			if lab.crossings==0:
				lab.advance(Vector2.UP,R,false,R if f==12 else Z)
				return
			var goal: Vector2 = lab.GATES[mini(3,lab.gate)]
			var delta: Vector2 = goal-lab.ship.pos
			var desired := delta.normalized()*minf(575,delta.length()*3.0)
			var steering: Vector2 = desired-lab.ship.vel
			var direction := steering.normalized()
			var drive := Vector2.UP if steering.length()>45 and lab.ship.heading.dot(direction)>0.87 else Z
			if lab.gate>=3 and delta.length()<103:
				drive = Z
				direction = lab.ship.heading
			lab.advance(drive,direction,false,Z)
		2:
			var lead := Vector2(330,145*sin((f+28)*0.024))
			var firing := (f>=55 and f<128) or (f>=202 and f<815) or (f>=884 and f<1170)
			lab.activate = f==884
			lab.advance(Z,lab.ship.pos.direction_to(lead),firing,Z)
		3:
			if frame%3!=0: return
			var turn := f>=40
			var aim := (R.rotated(deg_to_rad(-66)) if f<50 else Vector2.UP) if turn else R
			var brake: bool = f>=76 and lab.ship.vel.length()>95
			if f>=86: lab.ship.vel *= 0.95
			if brake: aim = -lab.ship.vel.normalized()
			if f==56:
				for j in 5:
					lab.duel.spawn(Duel.Kind.ROW,Vector2(200+58*j,40),Vector2.LEFT*780,8,16,110)
			lab.advance(Vector2.UP if not turn or (brake and lab.ship.heading.dot(aim)>0.8) else Z,aim,false,aim if f==40 else Z,f>=40 and f<50)


func _label(pos: Vector2, text: String, height: int, ink: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,font,pos,text,align,width,height,ink)

func _center(y: float, text: String, height: int, ink: Color) -> void:
	_label(Vector2(0,y),text,height,ink,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _next_lesson() -> String:
	return L.t("下节    ")+L.t(TITLES[lab.lesson+1]) if lab.lesson<TITLES.size()-1 else "休整期教学"

func _button(i: int, text: String) -> void:
	var box := _button_rect(i)
	var lit := i==selected and option_focus<0
	Chart.control(self,box,Color("8edcda"),lit,false)
	var ink := Color("b5f3f0") if lit else WHITE
	var width := box.size.x-104
	var pt := L.fitted(font,L.t(text),width,26 if complete and i==0 else 30)
	_label(box.position+Vector2(24,box.size.y/2+pt/3.0),text,pt,ink,width)
	var end := box.end-Vector2(36,box.size.y*0.5)
	draw_line(end-R*28,end,ink,2,true)
	draw_polyline(PackedVector2Array([end-Vector2(11,10),end,end-Vector2(11,-10)]),ink,2,true)

func _title() -> void:
	var p := _hero_position()
	Title.shipyard(self,clock)
	Title.jets(self,p,Vector2.UP.rotated(hero.rotation),hero.scale.x,clock)
	Title.brand(self)
	var saved := session.archive.progress
	var progress := ""
	if saved.size():
		progress = L.t("第 %d 波")%saved.wave if saved.wave else L.t("查看限池")
		if saved.endless: progress = L.t("无尽 %02d")%saved.plan.endless
		elif saved.stop=="rescue": progress += L.t(" · 等待救援")
		elif saved.stop=="fitting" or (saved.stop=="won" and saved.wave==15): progress = L.t("无尽前整备")
		elif saved.stop=="draft": progress += L.t(" · 苦难奖励")
		elif saved.stop=="dock": progress += L.t(" · 休整港")
		elif saved.stop=="won": progress += L.t(" · 已通过")
		elif saved.stop=="battle": progress += L.t(" · 出击")
		if saved.stop=="overtime": progress += L.t(" · 选择苦难")
		progress += L.t("   /   %d 分")%saved.ledger.score
	for i: int in menu_order():
		Title.navigation(self,_button_rect(i),i,i==selected,clock,progress)
	if session.archive.warning!="":
		_label(Title.offset(size)+Vector2(137,1042),session.archive.warning,22,GOLD)

func _caption() -> String:
	match lab.lesson:
		1:
			if lab.crossings==0:
				if frame<74: return "鼠标朝右，按住 {move_up} 沿舰首方向推进。"
				return "轻点 {dash} 加速，穿过右边界。"
			if lab.gate==0: return "从左边界返回。保持瞄准方向，驶向亮起的 01 号航标。"
			if lab.gate<3: return "按顺序穿过 3 枚航标。转向后按 {move_up}，可以修正航向。"
			if lab.gate==3: return "驶入停泊圈，松开 {move_up} 和 {dash}。速度降到 35 以下，保持半秒。"
			return "停泊完成。练习时先穿屏，再依次通过 3 枚航标，最后停稳。"
		2:
			if lab.ship.locked: return "左弧变红，主炮已锁定。热量降至零后自动解锁。"
			if lab.duel.pulse>0: return "超频持续 6 秒，主炮每秒多发 4 枚，开火不积热。"
			if lab.duel.pulse_ticks>0: return L.t("超频结束。练习从 90 点能量开始，命中 %d 次后按{overdrive}。")%TARGET_HITS
			if frame<129: return "鼠标瞄准，按住{fire}开火。左侧弧线显示热量。"
			if frame<203: return "松开{fire}，停火散热。"
			if frame<325: return "右侧银色五格是燃料，内侧青环是护盾。"
			if frame<443: return "持续开火会积热。热量满后，主炮暂时锁定。"
			if frame<738: return "主炮已解锁。普通主炮每次命中获得 1 点超频能量。"
			return "能量达到 100 点、主炮未锁定时，按{overdrive}启动超频。"
		3:
			if frame<89: return "鼠标朝右，按住 {move_up} 把速度提高到 300 以上。"
			if lab.ship.drift_count==0: return "迅速向右上方转约 60°，同时按住 {dash}。"
			if lab.trail.segments.is_empty() or lab.trail.segments.back().durability<=0:
				if frame<466: return "尾迹耐久耗尽。尾迹能拦截普通子弹，无法拦截光束。"
				return L.t("每次漂移补充 %d 点超频能量。练习时，尾迹消散后才计次。")%Duel.DRIFT_CHARGE
			return L.t("尾迹初始耐久 %d 点。命中目标和拦截普通子弹都会消耗耐久。")%TrailRules.DURABILITY
		4:
			if not school.passed(lab): return School.TIPS[0]
			if _example_frame()<320: return School.NOTES[0]
			if flame_example: return "彗尾航社激活后，漂移会留下向外扩张的金色焰流。"
			return "金翼展开表示完美漂移。按 T 可换成彗尾焰流再看一次。"
		5:
			if school.passed(lab): return School.NOTES[1]
			if lab.tick>0: return "彗尾航社已进阶。点火就能放出焰流，观察靶外的 4 格刻度。"
			return School.TIPS[1]
		6:
			return School.NOTES[2] if school.passed(lab) else School.TIPS[2]
		7:
			if not school.moved: return "破阵舰团已激活。按住 {move_up} 接近右靶，进金圈按 {dash}，准备向左弹射。"
			if not school.passed(lab): return "松开 {dash}，瞄准左侧新靶，在 0.6 秒内再按 {dash}。"
			if frame<366: return "已弹射命中。关键是撞击后 0.6 秒内重新按下 {dash}，长按无法弹射。"
			return School.NOTES[3]
	return ""

func _trail_meter() -> void:
	if lab.ship.drift_count==0: return
	var remaining := 0
	if not lab.trail.segments.is_empty(): remaining = lab.trail.segments.back().durability
	var ink := GREEN if remaining>0 else GOLD
	if lab.trail.segments.is_empty() and lab.trail.blocks>0:
		_center(69,L.t("达成    漂移拦截    × %d")%lab.trail.blocks,27,GOLD)
		return
	_center(69,L.t("尾迹耐久    %d / %d")%[remaining,TrailRules.DURABILITY],26,ink)
	var start := Vector2(size.x/2-156,87)
	draw_rect(Rect2(start,Vector2(312,6)),Color("284054"))
	if remaining>0: draw_rect(Rect2(start,Vector2(312.0*remaining/TrailRules.DURABILITY,6)),ink)

func _gauges() -> void:
	var p: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var z: float = lab.camera.zoom.x
	for i in 3:
		var pos: Vector2 = p+[Vector2(-67,0),Vector2(69,-39),Vector2(0,58)][i]*z
		var diff: Vector2 = [Vector2(-110,-92),Vector2(110,-120),Vector2(85,115)][i]
		var ink: Color = [GOLD,lab.rings.FUEL,lab.rings.SHIELD][i]
		var side := signf(diff.x)
		draw_circle(pos,4,ink)
		draw_polyline(PackedVector2Array([pos,pos+diff,pos+diff+R*side*105]),ink,1.5,true)
		_label(pos+diff+Vector2(-102 if side<0 else 4,-12),["热量","燃料","护盾"][i],26,ink)

func _training_meter() -> void:
	var d: Duel = lab.duel
	var active := d.pulse>0
	var y := size.y-(253 if lab.demo else 165)
	var value := d.pulse/float(Duel.PULSE) if active else d.charge/100.0
	var text := L.t("超频    %d / 100")%d.charge
	if active: text = L.t("超频    %.1f 秒")%(d.pulse/60.0)
	elif d.charge==100: text = "冷却后可超频" if lab.ship.locked else "{overdrive}    启动超频"
	_center(y,text,24,Color("d0b7ff"))
	var start := Vector2(size.x/2-156,y+16)
	draw_rect(Rect2(start,Vector2(312,6)),Color("373054"))
	draw_rect(Rect2(start,Vector2(312*value,6)),Color("d0b7ff"))

func _training() -> void:
	var stage: int = lab.lesson
	if stage in [2,3]: _training_meter()
	if stage==1 and (lab.crossings==0 or (lab.demo and frame<205)):
		for side: int in [-1,1]:
			var pos := Vector2(size.x-28 if side>0 else 52,size.y*0.5+200*lab.camera.zoom.y)
			for j in 3:
				var a := pos-R*(j*16)
				draw_polyline(PackedVector2Array([a-Vector2(11,15),a,a-Vector2(11,-15)]),GREEN,3,true)
	LessonPanel.header(self,TITLES,stage,lab.demo)
	if stage>=4: _coach()
	if lab.demo:
		if stage in [3,4]:
			var pilot: Vector2 = size/2+lab.camera.relative(lab.hull.position)
			LessonPanel.bend(self,pilot,_example_frame(),stage==4)
		if stage==2: _gauges()
		if stage==3: _trail_meter()
		panel.draw(self,stage,frame,_demo_length(),_caption())
		return
	var goal := ""
	var tip := ""
	match stage:
		1:
			goal = L.t("穿过航标    %d / 3")%mini(lab.gate,3)
			tip = "鼠标转向    {move_up} 推进    {dash} 冲刺    依次穿过亮起的航标"
			if lab.crossings==0:
				goal = "穿过屏幕边界    0 / 1"
				tip = "将鼠标移至右侧，按住 {move_up} 穿过右边界，从左边界进入。"
			elif lab.gate>=3:
				goal = "在停泊圈内停稳"
				tip = "驶入停泊圈后松开 {move_up} 和 {dash}。速度低于 35，保持半秒即可停稳。"
		2:
			goal = L.t("命中移动靶    %d / %d")%[mini(lab.hits,TARGET_HITS),TARGET_HITS]
			tip = "鼠标瞄准，按住{fire}开火。起始能量 90 点，每次命中获得 1 点。"
			if lab.duel.pulse>0:
				goal = L.t("超频中    ·    命中 %d 次")%lab.hits
				tip = "超频期间可以持续开火，主炮不积热。"
			elif lab.hits>=TARGET_HITS and lab.duel.pulse_ticks==0:
				goal = "启动超频"
				tip = "等待主炮冷却后按{overdrive}。" if lab.ship.locked else "超频能量已满。按{overdrive}启动超频，按住{fire}持续射击。"
		3:
			var done := completed_drifts()
			goal = L.t("完成漂移    %d / %d")%[done,DRIFTS]
			tip = "按 {move_up} 提速，快速转向约 60° 并按住 {dash}。尾迹消失后计数。"
			if lab.ship.drift_count>done:
				tip = "最后一段尾迹消散后，自动完成训练。" if lab.ship.drift_count>=DRIFTS else "尾迹消散后计次。多次漂移可连续触发。"
	if stage>=4:
		goal = School.GOALS[stage-4]
		tip = School.TIPS[stage-4]
		if stage==5 and lab.tick==0: goal = "背对橙靶    /    轻点 {dash}"
		if stage in [6,7] and not school.moved and not school.passed(lab):
			if lab.duel.style.counts.has("冲撞"):
				goal = "未达成精准冲撞    ·    R 重试"
				tip = "等舰心进入金圈再按 {dash}，点火后 0.15 秒内撞中橙靶。"
			elif stage==7: goal = "精准撞击右靶    /    进圈按 {dash}"
	if stage==7 and school.moved and not school.passed(lab):
		var style: Variant = lab.duel.style
		if style.returning():
			goal = "弹射中"
			tip = ""
		elif style.redirect>=style.now: tip = "松开 {dash}，瞄准新靶，再按一次 {dash}。"
		else:
			goal = "未连撞命中    ·    R 重试"
			tip = "撞击后只有 0.6 秒，先松开 {dash}，再瞄准新靶点火。"
	if stage==4:
		if lab.ship.drift_count>0 and not lab.ship.perfect_turn and lab.duel.style.now-lab.duel.style.last_drift<102:
			tip = "这次是普通漂移。点火前速度需达到 400，0.2 秒内转向至少 70°。"
	if victory_hold==0 and (stage==4 or (stage==3 and lab.ship.drift_count<DRIFTS)):
		var strip := Rect2(size.x/2-246,90,492,55)
		LessonPanel.turn_meter(self,lab.ship,stage==4,lab.instruments.visibility_for(strip))
	if victory_hold>0:
		goal = L.t("达成    ")+L.t(TITLES[stage])
		if stage==2: goal = L.t("超频已启动    ·    命中 %d 次")%lab.hits
		tip = ""
	_center(72,goal,32,GREEN)
	_center(size.y-87,tip,25,WHITE)
	_center(size.y-39,"V  演示       R  重试       PgUp / PgDn  换课       Esc  暂停",20,MUTED)

func launch(plan: Sector.Voyage) -> void:
	session.depart()
	lab.current_plan = plan
	_start(0,false)
	lab.audio.notify("ui_launch")
	if not lab.steady and lab.manual: gate.release()

func _coach() -> void:
	var point: Vector2 = size/2+lab.camera.relative(lab.duel.sentry)
	var pilot: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var demo: bool = lab.demo
	var row := 142 if demo else 162
	if lab.lesson==5:
		_label(Vector2(50,row),"彗尾航社已进阶",25,Chart.GOLD)
		_label(Vector2(50,row+38),"1.6 秒内命中 4 次聚爆",23,WHITE)
		var count := 4 if school.passed(lab) else DuelEffects.active_marks(lab.duel.scorch,lab.duel.style.now)
		LessonPanel.ignition(self,point,count)
		if lab.tick==0: LessonPanel.target_arrow(self,pilot,point,true)
	if lab.lesson in [6,7]:
		_label(Vector2(50,row),"破阵舰团已激活",25,LessonPanel.AIR)
		_label(Vector2(50,row+38),"有盾时冲撞才能造成伤害",23,WHITE)
		if not school.moved and not school.passed(lab):
			if demo and lab.lesson==7:
				var ghost: Vector2 = size/2+lab.camera.relative(School.preview(lab.duel.sentry))
				LessonPanel.next_target(self,ghost,pilot)
			LessonPanel.strike_zone(self,point,pilot,School.RAM_GATE*lab.camera.zoom.x)
		if school.moved and not school.passed(lab) and lab.duel.style.redirect>=lab.duel.style.now:
			LessonPanel.target_arrow(self,pilot,point,false)
	if not demo or lab.lesson==4:
		var meters := L.t("燃料  %d    /    护盾  %d")%[lab.ship.fuel,lab.duel.shield]
		if demo or lab.lesson!=4: meters = L.t("速度  %d    /    ")%floori(lab.ship.vel.length())+meters
		_label(Vector2(50,119),meters,22,MUTED)
	if not lab.demo:
		_label(Vector2(size.x-410,66),"半速练习    G 恢复原速" if slow_lesson else "G    切换半速练习",22,GREEN,360,HORIZONTAL_ALIGNMENT_RIGHT)
	if demo and school.passed(lab):
		_center(104,L.t("达成    ")+L.t(School.GOALS[lab.lesson-4]),30,GOLD)
	if lab.lesson==4:
		var ink := Chart.GOLD if flame_example else LessonPanel.AIR
		_label(Vector2(50,165),L.t("当前    ")+L.t("彗尾焰流" if flame_example else "双翼尾迹"),26,ink)
		_label(Vector2(50,205),_swap_hint()+L.t("并重播" if demo else "并重练"),23,WHITE)

func _style() -> void:
	var s: Variant = lab.duel.style
	if lab.duel.finished or lab.halted or complete: return
	var point: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	if s.speed_fx>0.05 and not lab.steady:
		var dir: Vector2 = lab.ship.vel.normalized()
		for j in 8:
			var pos := point+dir.orthogonal()*(62+13*j)*(1 if j%2 else -1)-dir*(30+posmod(lab.tick*12+j*53,165))
			draw_line(pos,pos-dir*96*s.speed_fx,Color(BLUE,s.speed_fx*0.36),1.6,true)
	if s.dash_echo>s.now and not lab.steady:
		var along: Vector2 = lab.ship.vel.normalized()
		for j in range(1,5):
			var p := point-along*float(j*39)
			var side := along.orthogonal()*17
			draw_colored_polygon(PackedVector2Array([p+along*29,p+side-along*16,p-along*9,p-side-along*16]),Color(BLUE,0.085*(5-j)*(s.dash_echo-s.now)/16.0))
	if s.redirect>=s.now and lab.duel.shield>0:
		var timing: float = (s.redirect-s.now+1.0)/(s.redirect-s.last_ram+1.0)
		var armed: bool = not s.waiting_dir.is_zero_approx()
		var dry: bool = lab.rings.fuel_low
		var ink := Color("ff8068") if dry else (GREEN if armed else GOLD)
		var aim: Vector2 = s.waiting_dir if armed else lab.ship.aim
		var radius: float = Duel.HIT_RADIUS*lab.camera.zoom.x+15.0+12.0*timing
		var angle := aim.angle()
		# An open sector shrinks towards the launch vector. Leave the
		# centre and the incoming side free instead of adding another ring.
		var arc := timing*1.23
		draw_arc(point,radius,angle-1.23,angle+1.23,36,Color(INK,0.85),6,true)
		draw_arc(point,radius,angle-arc,angle+arc,36,ink,4.5,true)
		for side: int in [-1,1]:
			var end := Vector2.from_angle(angle+side*arc)
			draw_line(point+end*(radius-4),point+end*(radius+4),WHITE,2.7,true)
		var tip := point+aim*(radius+13)
		var chevron := PackedVector2Array([tip-aim*12+aim.orthogonal()*9,tip,tip-aim*12-aim.orthogonal()*9])
		draw_polyline(chevron,INK,7,true)
		draw_polyline(chevron,ink,3.5,true)
		if armed: draw_circle(point+aim*radius,4,WHITE,true,-1,true)
		var center := point+Vector2(0,radius+16)
		if center.y>size.y-14: center.y = point.y-radius-16
		for index in 5:
			var at := center+Vector2((index-2)*13,0)
			draw_line(at-Vector2(3,-3),at+Vector2(3,-3),INK,7,true)
			draw_line(at-Vector2(3,-3),at+Vector2(3,-3),ink if s.chain>index else Color(MUTED,0.48),4,true)
		if not dry and lab.lesson:
			var cue := "已锁定" if armed else "{dash}  弹射"
			if lab.lesson==7 and not armed and not school.passed(lab):
				var tenths := maxi(1,ceili((s.redirect-s.now)/6.0))
				cue = L.t("再按 {dash}    %.1f 秒")%(tenths*0.1)
			cue = L.t(cue)
			var width := font.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
			var at := point+Vector2(-width*0.5,-radius-29)
			if at.y<227 or at.x<18 or at.x+width>size.x-18: at = Vector2(size.x-296,351)
			draw_string_outline(font,at,cue,HORIZONTAL_ALIGNMENT_LEFT,-1,22,6,INK)
			_label(at,cue,22,ink)
	# Mark the actual shielded ram window. The blades describe a contact
	# attack, not a full circle that might suggest immunity to projectiles.
	if lab.duel.shield>0 and lab.duel.pacts.active(Duel.Pacts.RAM) and lab.duel.rushing(lab.ship):
		var axis: Vector2 = lab.ship.boost_dir.rotated(-lab.camera.rotation)
		var distance: float = Duel.HIT_RADIUS*lab.camera.zoom.x
		var crest := point+axis*(distance+12)
		for side: int in [-1,1]:
			var wing := point+axis.rotated(side*0.64)*(distance+4)
			var root := point+axis*(distance-2)
			draw_colored_polygon(PackedVector2Array([crest,wing,root]),Color(INK,0.94))
			draw_line(wing,crest,BLUE,5.5,true)
			draw_line(wing.lerp(crest,0.26),crest,WHITE,2.6,true)
	if s.streak==0: return
	_streak(s)

# Keep the combat grade against the instruments. Only the lettering casts a
# shadow, so a laser crossing the timer stays visible all the way to its source.
func _streak(s: Variant) -> void:
	var right := size.x-48.0
	var baseline := 93.0 if not lab.lesson else (139.0 if lab.demo else 181.0)
	var fade: float = lab.instruments.visibility_for(Rect2(right-420,baseline-32,420,47),true)
	var accent := Color(GOLD if s.rank>=4 else GREEN,fade)
	var grade: String = s.GRADES[s.rank]
	var score := "%04d"%s.points
	var chain := "× %d"%s.streak
	var grade_pos := Vector2(right-178,baseline+1)
	_grade_text(grade_pos,grade,32,accent)
	_grade_text(Vector2(right-93,baseline),score,21,Color(WHITE,fade))
	_grade_text(Vector2(right,baseline),chain,22,accent)
	var p := Vector2(right,baseline+11)
	var time := clampf(1.0-(s.now-s.last)/180.0,0.0,1.0)
	draw_line(p-R*215,p,Color(MUTED,0.24*fade),2,true)
	if time>0:
		draw_line(p-R*(215*time),p,accent,2.5,true)
		var marker := p-R*(215*time)
		draw_line(marker+Vector2(-2,4),marker+Vector2(2,-4),Color(WHITE,fade),2.5,true)

func _grade_text(end: Vector2,msg: String,pt: int,ink: Color) -> void:
	msg = L.t(msg)
	var at := end-R*font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	draw_string_outline(font,at,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,5,Color(INK,ink.a))
	_label(at,msg,pt,ink)

func _draw() -> void:
	if settings.visible or coop.visible: return
	if enemies.visible or records.visible or desk.visible or dock.visible or book.visible or bans.visible: return
	if session.prompt!="":
		session.draw_prompt()
		return
	if lab.menu:
		if updates: patch_notes()
		else: _title()
		return
	if lab.duel_mode and lab.lesson!=3: _style()
	if lab.lesson and not complete and not lab.halted: _training()
	if lab.duel.finished:
		if lab.feedback.finish_delay<=0:
			var primary := "重新对练"
			if lab.campaign and lab.duel.armor>0: primary = "返回休整港"
			if voyage_complete():
				_button(0,"无尽模式 · 整备")
				_button(1,"保存并返回标题")
				return
			if lab.campaign and lab.duel.armor>0 and lab.campaign.burden.required(lab.campaign.wave):
				primary = "选择苦难奖励"
			if exhausted():
				_button(0,"返回标题")
				_button(1,"开始新航程")
				return
			if can_refit(): primary = "立即重试"
			_button(0,primary)
			if can_refit():
				_button(1,"返港改装")
				_center(size.y/2+222,L.t("两项均消耗 1 次救援    ·    剩余 %d 次")%lab.campaign.rescues,21,MUTED)
			else: _button(1,"保存并返回标题" if lab.campaign else "返回标题")
		return
	if lab.halted or complete:
		draw_rect(Rect2(Z,size),Color(INK,0.78))
		if complete:
			var shortcuts := L.t("R    再练一次")
			if lab.lesson==4: shortcuts += "          "+_swap_hint()+L.t("并重练")
			panel.finish(self,lab.lesson,TITLES[lab.lesson],LessonPanel.result(lab),1.0 if lab.steady else clock-panel.stamped_at,shortcuts)
			_button(0,_next_lesson())
			_button(1,"返回标题")
			return
		var origin := size/2
		var bounds := Rect2(origin-Vector2(412,207),Vector2(824,480 if lab.campaign else 438))
		Chart.console(self,bounds)
		var accent := Chart.DIM
		for side: int in [-1,1]:
			var pt := origin+Vector2(side*180,-87)
			Chart.flare(self,pt,7,accent)
			draw_line(pt+R*side*15,pt+R*side*149,Color(accent,0.50),1.4,true)
		if lab.campaign and lab.sector:
			var tip: String = lab.sector.hint()
			if lab.sector.boss and lab.sector.boss.regalia.left>0:
				tip = lab.sector.boss.regalia.tip
			tip = L.t(tip)
			var pt := 21
			while pt>16 and font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>760: pt -= 1
			_center(origin.y-150,tip,pt,GOLD)
		_center(size.y/2-65,"已暂停",62,WHITE)
		_draw_options()
		if lab.campaign: _center(size.y/2+229,"已保存本波起点    ·    继续航程时将从本波开头重打" if session.archive.warning=="" else session.archive.warning,21,MUTED)
		_button(0,"继续")
		_button(1,"保存并返回标题" if lab.campaign else "返回标题")

func log_close() -> Rect2:
	return Rect2(size*0.5+Vector2(507,-424),Vector2(199,55))

func log_switch() -> Rect2:
	return Rect2(size*0.5+Vector2(257,-424),Vector2(224,55))

func patch_notes() -> void:
	var origin := size/2-Vector2(754,465)
	draw_rect(Rect2(Z,size),Color(INK,0.83))
	Chart.console(self,Rect2(origin,Vector2(1508,930)),122,Chart.GOLD)
	_label(origin+Vector2(55,78),"版本更新日志",42,WHITE)
	_label(origin+Vector2(364,75),L.fmt("V %s     /     %s",[NOTES[notes_page].version, NOTES[notes_page].title]),27,GREEN)
	var switcher := log_switch()
	var hover := switcher.has_point(get_local_mouse_position())
	Chart.control(self,switcher,GREEN,false,hover)
	_label(switcher.position+Vector2(0,36),L.t("←    查看 %s")%NOTES[(notes_page+1)%NOTES.size()].version,23,GREEN if hover else WHITE,switcher.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	var btn := log_close()
	var lit := btn.has_point(get_local_mouse_position())
	Chart.control(self,btn,GREEN,false,lit)
	_label(btn.position+Vector2(0,36),"返回    Esc",23,GREEN if lit else WHITE,btn.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	var sections: Array = NOTES[notes_page].sections
	for i in NOTES.size():
		var mark := origin+Vector2(953-i*31,68)
		if i==notes_page: Chart.flare(self,mark,10,GOLD)
		else: draw_circle(mark,4,Chart.LINE,true,-1,true)
	var axis := origin+Vector2(132,275)
	const STEP := 168
	const LEFT := 238
	const RIGHT := 800
	coop.Art.compass(self,origin+Vector2(1126,526),clock,notes_page==0)
	draw_line(axis,axis+Vector2(0,STEP*(sections.size()-1)),Color("54788c"),1.7,true)
	for i in sections.size():
		var y := 191+STEP*i
		var code: int = NOTES[notes_page].icons[i]
		var tags: Array = LogInlay.DATA[code].tags
		var ink := LogInlay.fleet(tags,LogInlay.NEUTRAL)
		var p := axis+Vector2(0,STEP*i)
		draw_line(origin+Vector2(LEFT,y),origin+Vector2(RIGHT,y),Color("234358"),1.5)
		draw_line(origin+Vector2(LEFT,y),origin+Vector2(LEFT+96,y),Color(ink,0.56),2.0)
		draw_circle(p,61,Color("061425"),true,-1,true)
		draw_arc(p,59,0,TAU,64,Color(ink,0.40),1.5,true)
		for s: int in [-1,1]:
			draw_arc(p,62,s*PI*0.5-0.37,s*PI*0.5+0.37,16,ink,2.1,true)
		Chart.glow(self,p,Vector2(111,93),Color(ink,0.19))
		log_art.paint(self,Z,code,p,96,tags)
		_label(origin+Vector2(LEFT,y+94),"%02d"%(i+1),23,ink)
		_label(origin+Vector2(LEFT+62,y+96),sections[i],35,WHITE,RIGHT-LEFT-62)
