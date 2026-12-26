extends Node
const R := Vector2.RIGHT
const Z := Vector2.ZERO
var lab := preload("res://src/app/Game.gd").new()
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	push_error(label)
	failures += 1

func snap(id: String) -> void:
	if DisplayServer.get_name()=="headless": return
	lab._display(1.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("TEMP").path_join("Pilot-"+id+".png"))

func check_result(stage: int) -> void:
	var flow := lab.flow
	var report := flow.LessonPanel.result(lab)
	var first := ["","穿屏 %d 次"%lab.crossings,"主炮命中 %d 发"%lab.hits,"漂移 %d 次"%lab.ship.drift_count,
		"完美漂移 1 次","尾迹聚爆 1 次","精准冲撞 1 次","定向弹射 1 次"]
	check(report.begins_with(first[stage]),"lesson %d reports real input totals: %s"%[stage,report])
	if stage==7: check(report.ends_with("最长连撞 2 段"),"count the initial impact in the chain")
	var next := flow._next_lesson()
	check(next.ends_with(flow.TITLES[stage+1] if stage<7 else "休整期教学"),"correct destination")
	check(flow.font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x<=flow._button_rect(0).size.x-105,"keep arrow clear")
	check(flow.font.get_string_size(report,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x<=720,"result inside bevel")
	await snap("result"+str(stage))

func switch_example() -> void:
	var f := lab.flow
	f.title()
	click(1)
	key(KEY_6)
	check(lab.demo and lab.lesson==6,"number jumps from the single flight school to a later demo")
	var pick := InputEventMouseButton.new()
	pick.position = f.LessonPanel.chapter_box(f.size,4).get_center()
	pick.button_index = MOUSE_BUTTON_LEFT
	pick.pressed = true
	lab._input(pick)
	check(lab.demo and lab.lesson==4,"the lesson strip returns directly to perfect drift")
	key(KEY_T)
	for i in 150: f.play_frame()
	check(lab.demo and f.flame_example and not lab.trail.segments.is_empty() and lab.trail.segments.back().jet,"T plays actual comet example")
	key(KEY_ENTER)
	key(KEY_R)
	check(not lab.demo and f.flame_example and lab.duel.pacts.active(f.Duel.Pacts.FLAME),"skip and retry retain the chosen trail")
	key(KEY_V)
	key(KEY_T)
	for i in f._demo_length(): f.play_frame()
	check(not lab.demo and not f.flame_example and not lab.duel.pacts.active(f.Duel.Pacts.FLAME),"T returns to normal wings")
	key(KEY_T)
	check(f.flame_example and lab.tick==0 and not lab.demo,"T restarts practice in the chosen mode")
	key(KEY_PAGEDOWN)
	check(lab.lesson==5 and not f.flame_example and lab.duel.pacts.advanced(f.Duel.Pacts.FLAME),"lesson five uses its own advanced rig")

func check_maneuver() -> void:
	var ship := lab.ship
	var meter := lab.flow.LessonPanel
	var speed := ship.vel
	var fuel := ship.fuel
	ship.vel = R*299.9
	check(meter.maneuver(ship,false).contains("W"),"not yet at drift speed")
	ship.vel = R*300
	check(meter.maneuver(ship,false).contains("60"),"basic turn entry speed")
	ship.vel = R*399.9
	check(meter.maneuver(ship,true).contains("W"),"no rounding up to 400")
	ship.vel = R*400
	check(meter.maneuver(ship,true).contains("70"),"perfect turn entry speed")
	ship.drift_windup = 4
	check(meter.maneuver(ship,true)=="蓄势中，继续转向","coach does not ask for another ignition during windup")
	ship.drift_windup = 0
	ship.fuel = 0
	check(not meter.maneuver(ship,true).contains("Shift"),"no premature cue during fuel debt")
	ship.vel = speed
	ship.fuel = fuel

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	lab._input(event)

func click(i: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = lab.flow._button_rect(i).get_center()
	lab._input(e)
	e.pressed = false
	lab._input(e)

func fire_at_target() -> void:
	var travel := lab.ship.pos.distance_to(lab.target)/(lab.Model.MUZZLE_SPEED*lab.Model.DT)
	lab.advance(Z,lab.ship.pos.direction_to(lab.practice_target(lab.tick+travel)),true,Z)
	lab.activate = false
	lab.flow.check_goal()

func overdrive_practice() -> void:
	var flow := lab.flow
	for attempt in 2:
		for i in 240:
			fire_at_target()
			if lab.duel.charge==100: break
		check(lab.duel.charge==100 and not flow.victory_hold,"main hits prepare overdrive without passing")
		key(KEY_SPACE)
		if attempt==0:
			for i in lab.duel.pacts.duration+1:
				lab.advance(Z,R,false,Z)
				lab.activate = false
				flow.check_goal()
			check(lab.pulse_hits==0 and not flow.victory_hold and lab.duel.charge>=flow.START_CHARGE,
				"an idle pulse and late ordinary hits give no credit, with another try in reach")
	for i in 180:
		fire_at_target()
		if flow.victory_hold: break
	check(lab.duel.pulse>0 and lab.pulse_hits==flow.PULSE_HITS,"actual overdrive hits pass the drill")

func interception_practice() -> void:
	var flow := lab.flow
	check_maneuver()
	check(lab.duel.active.size()==5 and lab.duel.dummy,"a fresh five-round practice volley")
	for i in flow.VOLLEY_INTERVAL:
		lab.advance(Z,R,false,Z)
		flow.check_goal()
	check(lab.duel.shield==lab.duel.pacts.shield and lab.duel.armor==lab.duel.pacts.armor
		and not lab.duel.taken and not lab.trail.blocks and not flow.victory_hold,
		"taking the entire salvo does no damage and earns nothing")
	check(lab.duel.active.size()==5,"the next volley needs no restart")
	lab.manual = false
	var turn := R.rotated(deg_to_rad(-66))
	for i in 125:
		lab.advance(Vector2.UP if i<40 else Z,R if i<40 else turn,false,turn if i==40 else Z,i>=40 and i<50)
		flow.check_goal()
		if flow.victory_hold: break
	lab.manual = true
	check(lab.ship.drift_count==1 and lab.duel.charge==lab.Duel.DRIFT_CHARGE,"one real drift grants its usual charge")
	check(lab.trail.blocks==flow.BLOCKS and flow.victory_hold==1,"intercepting with a live trail passes immediately")

func pointer(point: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=lab.flow.desk.origin+point
	e.pressed=true
	lab._input(e)
	e.pressed=false
	lab._input(e)

func training() -> void:
	var desk := lab.flow.desk
	var targets := desk.targets
	var archive := lab.flow.session.archive
	var before := archive.progress.duplicate(true)
	var original := lab.loadout
	key(KEY_T)
	key(KEY_SPACE)
	check(original.pieces[0]>0,"training changes loadout")
	key(KEY_TAB)
	check(desk.visible and targets.selecting,"Tab opens the target selection")
	key(KEY_DOWN)
	key(KEY_RIGHT)
	var t := targets.clock
	check(targets.choice==1 and targets.paused,"stepping freezes the chosen demonstration")
	key(KEY_LEFT)
	check(targets.clock!=t,"step backward")
	key(KEY_SPACE)
	check(not targets.paused,"resume demonstration")
	pointer(targets.TRACK.get_center())
	check(targets.clock>95 and targets.clock<112 and targets.paused and not targets.scrubbing,"click seeks without sticking")
	pointer(targets.row(3).get_center())
	key(KEY_ESCAPE)
	check(not targets.selecting and desk.visible and targets.choice==3 and original.pieces[0]>0,"target selection retains equipment")
	pointer(targets.TAB.get_center())
	check(targets.selecting,"target tab supports pointer input")
	pointer(desk.action(2).get_center())
	check(lab.training and lab.sector and not lab.duel.dummy and not lab.campaign and lab.sector.units[0].k=="W","start a live gate drill")
	lab.flow.gate.finish()
	var start := lab.sector
	for i in 158: lab.advance(Z,R,i>80,Z)
	check(lab.hits>0 and start.zones.size()==2,"live drill has standard hits and a warning")
	var prior := lab.hits
	key(KEY_C)
	check(lab.hits==prior,"dummy meter reset cannot clear live results")
	key(KEY_ESCAPE)
	var saved := start.zones[0].age
	lab.advance(Z,R,false,Z)
	check(lab.halted and start.zones[0].age==saved,"pause freezes the cast")
	key(KEY_ESCAPE)
	key(KEY_R)
	check(lab.sector!=start and lab.tick==0 and lab.sector.zones.is_empty() and lab.sector.units[0].k=="W","retry starts a clean instance")
	lab.sector.intro=0
	lab.sector.kill(lab.sector.units[0])
	lab.advance(Z,R,false,Z)
	check(lab.duel.finished and lab.duel.armor>0 and not lab.campaign,"practice win requires no campaign")
	lab.feedback.finish_delay=0
	click(1)
	check(desk.visible and targets.selecting and targets.choice==3,"reselect from the debrief")
	pointer(targets.row(0).get_center())
	key(KEY_ENTER)
	check(lab.duel.dummy and not lab.sector and not lab.current_plan and lab.loadout==original,"restore original dummy and build")
	check(archive.progress==before,"training leaves voyage progress alone")
	key(KEY_ESCAPE)
	check(lab.flow.builds.visible and lab.halted,"dummy opens training readout")
	key(KEY_T)
	check(not lab.flow.builds.visible and desk.visible,"change build directly from the paused readout")
	key(KEY_SPACE)
	key(KEY_SPACE)
	key(KEY_ENTER)

func _ready() -> void:
	add_child(lab)
	lab.set_physics_process(false)
	var flow := lab.flow
	check(lab.menu,"opens on title")
	await snap("title")
	var prefs_path := "user://intro-"+Crypto.new().generate_random_bytes(8).hex_encode()+".cfg"
	lab.preferences.open(prefs_path,"zh")
	click(10)
	check(flow.session.prompt=="lesson" and not flow.coop.visible,"first multiplayer entry suggests flight training")
	key(KEY_ESCAPE)
	check(not lab.preferences.tutorial_seen and lab.menu,"cancel is not a tutorial decision")
	click(0)
	check(flow.session.prompt=="lesson" and flow.session.selection==0,"training recommended before a first solo voyage")
	await snap("lesson")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(flow.session.prompt=="difficulty" and flow.session.selection==1 and lab.preferences.tutorial_seen,"skip training leads to normal by default")
	await snap("difficulty")
	key(KEY_1)
	key(KEY_ENTER)
	var stored := preload("res://src/app/Preferences.gd").new()
	stored.open(lab.preferences.file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs_path))
	lab.preferences.file = ""
	check(stored.tutorial_seen and stored.difficulty==0 and lab.campaign.difficulty==0,"save first-run decision and difficulty")
	check(flow.bans.visible and not flow.dock.visible and lab.campaign.wave==0,"bans before shopping")
	await snap("bans")
	key(KEY_ENTER)
	check(flow.bans.selecting and not lab.campaign.strategy,"pick a strategy before the first rest")
	await snap("strategy")
	key(KEY_ENTER)
	check(flow.dock.visible and lab.campaign.wave==1,"start opens market")
	var intro := flow.dock.arrival
	check(intro.visible and intro.funds==4,"intro")
	intro.set_process(false)
	intro._process(0.7)
	await snap("arrival")
	key(KEY_SPACE)
	check(not intro.visible and flow.dock.visible,"skip")
	var opening := lab.campaign.offers.duplicate()
	flow.dock.execute("bans")
	key(KEY_ESCAPE)
	check(not flow.bans.visible and opening==lab.campaign.offers and lab.campaign.wave==1,"review keeps market")
	await snap("ban-dock")
	flow.title()
	click(3)
	var book := flow.book
	check(book.visible and not book.guide,"codex")
	await snap("pacts")
	var by_tag := {}
	for tier in range(1,7):
		for id: int in book.DATA:
			if book.DATA[id].tier!=tier: continue
			for tag: int in book.DATA[id].tags:
				by_tag.get_or_add(tag,[]).append(id)
	for t in 18:
		book.action("tag "+str(t))
		book.action("related")
		book.action("choose")
		check(book.choosing,"filter accessible in the module list")
		book.action("filter "+str(t))
		check(book.items==by_tag[t],"filter %d expected %s, found %s"%[t,by_tag[t],book.items])
	book.action("modules")
	check(book.items.size()==book.DATA.size(),"all modules")
	await snap("modules")
	# Transfer has a dedicated chart after all fitted and instant models.
	var rows := ceili((book.DATA.size()-1)/float(book.PER_PAGE))
	check(book.module_pages()==rows+1,"the chart has its own page")
	for page in range(1,rows):
		key(KEY_RIGHT)
		check(book.selected==book.items[page*book.PER_PAGE],"page begins with the displayed model %d"%page)
	for i in range(1,book.items.size()):
		check(book.DATA[book.items[i]].tier>=book.DATA[book.items[i-1]].tier,"ascending tier")
	var newest: int = book.items[-2]
	check(book.items.find(newest)/book.PER_PAGE==book.page,"latest module is on the final grid page")
	book.action("pick %d"%newest)
	check(book.selected==newest,"new models can be opened without selecting Transfer")
	await snap("last")
	key(KEY_RIGHT)
	check(book.page==rows and book.selected==book.Run.TRANSFER,"the dedicated chart follows the last module grid")
	key(KEY_RIGHT)
	check(book.page==0 and book.selected==book.items.front(),"module index wraps after the chart")
	key(KEY_ESCAPE)
	click(2)
	await snap("desk")
	key(KEY_ENTER)
	check(lab.duel.dummy and lab.training,"dummy is the default")
	training()
	key(KEY_ESCAPE)
	check(lab.halted,"pause")
	click(1)
	check(lab.menu,"return title")
	click(1)
	for stage in range(1,4):
		check(lab.demo and lab.lesson==stage,"automatic demo")
		var locked := false
		var taps := 0
		for i: int in flow.LENGTHS[stage]-1:
			flow.play_frame()
			if lab.ship.locked: locked = true
			if flow.panel.last_dash==flow.frame: taps += 1
			if stage==2:
				if i==40: check(flow.panel.thrust and not flow.panel.firing,"demo approach uses thrust")
				if i==100: check(flow.panel.firing and flow.panel.aim.x<0 and lab.ship.vel.x>0,"fire back while coasting")
				if i==820: check(not flow.panel.firing,"released trigger at the end of the burst")
				if lab.duel.pulse_ticks==1: check(flow.panel.last_pulse==flow.frame,"pulse key marks activation")
			if stage==3 and flow.frame==123:
				check(flow.panel.boost and not flow.panel.thrust and flow.panel.aim.y< -0.9,"drift keys and course change together")
			if stage==3 and flow.frame==154:
				check(not flow.panel.boost,"released dash is distinct from a hold")
			if stage==1 and i==150: await snap("wrap")
			if stage==2 and i==615: await snap("pulse")
			if i==[0,245,290,263][stage]: await snap("demo"+str(stage))
		print(stage," demo: ",lab.ship.pos," gates ",lab.gate," hits ",lab.hits," drift ",lab.ship.drift_count," blocks ",lab.trail.blocks," damage ",lab.trail.hits)
		check(taps==(0 if stage==2 else 1),"ignition marks "+str(stage))
		if stage==1: check(lab.crossings>0 and lab.gate==4,"demonstration crosses and docks")
		if stage==2: check(locked and not lab.ship.locked and lab.pulse_hits>=flow.PULSE_HITS and lab.duel.pulse_ticks>=350 and lab.duel.pulse==0,"demo overheats and activates overdrive")
		if stage==3: check(not lab.ship.perfect_turn and lab.trail.clouds.is_empty(),"ordinary trail completed")
		if stage==3: check(lab.ship.drift_count>0 and lab.trail.blocks>=flow.BLOCKS and lab.trail.hits>0,"demo blocks and damages")
		flow.play_frame()
		check(not lab.demo and not flow.complete and lab.tick==0 and lab.hits==0 and lab.pulse_hits==0 and lab.trail.blocks==0 and lab.ship.drift_count==0,"practice resets")
		check(flow.panel.last_dash<0 and flow.panel.last_pulse<0 and not flow.panel.firing,"controls clear on practice")
		await snap("practice"+str(stage))
		key(KEY_V)
		check(lab.demo,"replay")
		key(KEY_ESCAPE)
		check(lab.halted,"demo can pause")
		key(KEY_ESCAPE)
		check(lab.demo and not lab.halted,"resume demonstration")
		key(KEY_SPACE)
		check(not lab.demo,"skip")
		if stage==1:
			check(lab.crossings==0,"reset traversal")
			lab.ship.pos = R*(lab.duel.arena_size.x*0.5-1)
			lab.ship.vel = R*600
			lab.advance(Z,R,false,Z)
			check(lab.crossings==1 and lab.ship.pos.x<0 and lab.ship.vel.x>590,"crossing with momentum")
			lab.ship.vel = Z
			for point: Vector2 in lab.GATES:
				lab.ship.pos = point
				lab.advance(Z,R,false,Z)
			for i in 30: lab.advance(Z,R,false,Z)
		if stage==2:
			overdrive_practice()
			await snap("exercise2")
		if stage==3: interception_practice()
		flow.check_goal()
		check(not flow.complete and flow.victory_hold>0,"observe first")
		for j in 500:
			if flow.complete: break
			lab.advance(Z,R,false,Z)
			flow.check_goal()
		check(flow.complete,"practice goal "+str(stage))
		await check_result(stage)
		click(0)
	for stage in range(4,8):
		check(lab.demo and lab.lesson==stage,"advanced demo")
		var loads := [0]
		var impulses := 0
		var caption_before := ""
		var forecast: Vector2 = flow.School.preview(lab.duel.sentry)
		for i: int in flow.LENGTHS[stage]-1:
			flow.play_frame()
			if stage==5:
				var marks := 3 if flow.school.passed(lab) else flow.DuelEffects.active_marks(lab.duel.scorch,lab.duel.style.now)
				if marks!=loads[-1]: loads.append(marks)
			if flow.frame==flow.panel.last_dash:
				impulses += 1
				if stage==7:
					check(flow.school.moved==(impulses==2),"relaunch only after collision")
					check(flow.panel.aim.x>0 if impulses==1 else flow.panel.aim.x<0,"relaunch reads reversed aim")
					if impulses==1: caption_before = flow._caption()
					else:
						check(caption_before!=flow._caption(),"change cue after collision")
						check(forecast.distance_to(lab.duel.sentry)<1.0,"target forecast %s, second impact at %s"%[forecast,lab.duel.sentry])
			if stage==4 and i in [165,675]:
				check(not lab.trail.segments.is_empty() and lab.trail.segments[-1].perfect and lab.trail.segments[-1].jet==(i==675),"distinct perfect trails")
			if stage==4 and flow.frame in [116,626]:
				check(flow.panel.boost and not flow.panel.thrust,"finish the held turn even after perfect drift registers")
		if stage==4: check(lab.duel.style.counts.has("尾迹聚爆"),"the three-piece drift bursts on a real target")
		if stage==5: check(loads==[0,1,2,3],"flame demo shows three real hits in order")
		check(impulses==(2 if stage in [4,7] else 1),"skill impulses "+str(stage))
		check(lab.trail.clouds.is_empty(),"demonstration cleared")
		print("TRICK ",stage," ",lab.duel.style.counts," ",lab.tick," ",lab.ship.pos," ",lab.ship.vel," ",lab.hits)
		check(flow.school.passed(lab),"demonstrate "+str(stage))
		await snap("trick"+str(stage))
		flow.play_frame()
		check(not lab.demo and not flow.complete,"reset practice")
		if stage==5:
			lab.advance(Z,R,false,R)
			for i in 130: lab.advance(Z,R,false,Z)
			flow.check_goal()
			check(not flow.victory_hold,"copying the demo heading misses the offset practice target")
			key(KEY_R)
		lab.manual = false
		for j in 450:
			if stage==4 and j in [0,33]: await snap("exercise4-"+str(j))
			if flow.victory_hold==0:
				flow.school.play(lab)
				flow.check_goal()
			else:
				lab.advance(Z,lab.ship.aim,false,Z)
				flow.check_goal()
			if flow.complete: break
		lab.manual = true
		check(flow.victory_hold>=100 and lab.trail.clouds.is_empty() and flow.quiet_ticks>=42,"effect finished")
		check(flow.complete,"perform "+str(stage))
		if not flow.complete: break
		await check_result(stage)
		click(0)
	check(lab.menu and book.guide and book.visible,"rest lesson")
	for i in book.LESSONS.size():
		check(book.page==i,"lesson %d"%i)
		await snap("guide"+str(i))
		key(KEY_ENTER)
	check(lab.menu and not book.visible and flow.hero.visible,"return title after guide")
	switch_example()
	flow.title()
	# An uncapped visual run may finish five frames before the audio
	# thread processes its last synchronized music buffer.
	await lab.audio.shutdown()
	lab.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Pilot checks: ", count," failures: ",failures)
	get_tree().quit(failures)
