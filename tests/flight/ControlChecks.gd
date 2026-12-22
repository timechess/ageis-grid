extends Node

# Drive actual input handlers and fixed-step dispatch. Deliberately separate
# from the ballistic fixtures which send a fully resolved aim to advance().
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
var lab := Lab.new()
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	failures += 1
	push_error(label)

func key(code: Key, repeat := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.echo = repeat
	lab._input(e)

func press(held: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = held
	e.position = Vector2(500,210)
	lab._input(e)

func step(n := 1) -> void:
	for i in n: lab._physics_process(1.0/60)

func enter() -> void:
	check(lab.menu and lab.flow.hero.visible,"title")
	key(KEY_M)
	check(lab.audio.muted,"mute")
	key(KEY_M,true)
	check(lab.audio.muted,"ignore repeat")
	var music := lab.audio.music_enabled
	key(KEY_B)
	check(lab.audio.music_enabled!=music and lab.audio.muted,"music toggle independent of mute")
	key(KEY_B)
	key(KEY_F8)
	key(KEY_F)
	key(KEY_H)
	check(lab.menu and not lab.flow.enemies.visible and not lab.steady,"no development shortcuts on title")
	key(KEY_TAB)
	check(lab.flow.selected==lab.flow.SETTINGS,"Tab focuses the normal Settings entry")
	key(KEY_ENTER)
	check(lab.flow.settings.visible,"settings available")
	for i in 3: key(KEY_DOWN)
	key(KEY_RIGHT)
	for i in 4: key(KEY_UP) # Wrap from Language to Apply
	key(KEY_ENTER)
	var angle := lab.flow.clock
	lab.flow._process(0.2)
	check(lab.steady and not lab.flow.hero.is_processing() and angle==lab.flow.clock,"reduced motion title")
	key(KEY_UP)
	check(lab.flow.selected==8,"records above settings")
	key(KEY_UP)
	check(lab.flow.selected==3,"up keeps plugin archive column")
	key(KEY_RIGHT)
	check(lab.flow.selected==4,"right switches to enemy archive")
	key(KEY_ENTER)
	key(KEY_3)
	check(lab.flow.enemies.visible and lab.flow.enemies.chapter==2,"enemy list keyboard navigation")
	var before := lab.flow.enemies.clock
	lab.flow.enemies._process(0.2)
	check(lab.flow.enemies.clock==before,"reduced motion in the archive")
	key(KEY_ENTER)
	check(lab.menu and lab.flow.enemies.visible and lab.flow.enemies.page==0,"silhouettes stay locked")
	key(KEY_ESCAPE)
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(4))
	lab.waiting = false
	check(lab.sector and lab.stage_id==4,"flight controls")
	check(not lab.ship.tune.hitstop and not lab.ship.tune.kick,"reduced motion persists on launch")

func timing() -> void:
	lab.ship.fire_cd = 5
	press(true)
	press(false)
	step(4)
	check(not lab.ship.shot and lab.fire_buffer==1,"short tap retained")
	step()
	check(lab.ship.shot and lab.bullets.size()==1 and lab.fire_buffer==0,"shot on first legal tick")
	step(12)
	check(lab.bullets.size()==1,"one tap, one shot")
	lab.ship.fire_cd = 6
	press(true)
	press(false)
	step(6)
	check(not lab.ship.shot and lab.bullets.size()==1,"early tap expires")
	lab.ship.locked = true
	lab.ship.fire_cd = 2
	press(true)
	press(false)
	step()
	check(not lab.ship.shot and not lab.fire_buffer,"no hidden shot across lock")
	lab.ship.locked = false
	lab.duel.charge = 94
	key(KEY_SPACE)
	step()
	check(not lab.duel.pulse and not lab.pulse_buffer,"no false near-ready")
	lab.duel.charge = 96
	key(KEY_SPACE)
	step(6)
	check(lab.pulse_buffer==6 and not lab.duel.pulse,"stores near-ready input")
	lab.duel.power(4)
	step()
	check(lab.duel.pulse>0 and not lab.pulse_buffer,"automatic trigger at full charge")
	check(not lab.slow_frames and not lab.feedback.stopped(),"no slow motion or impact stop")
	key(KEY_R)
	check(lab.tick==0 and not lab.duel.pulse and lab.stage_id==4,"fresh test sector")
	lab.duel.charge = 98
	key(KEY_SPACE)
	step(12)
	lab.duel.power(2)
	step()
	check(not lab.duel.pulse and not lab.pulse_buffer,"expired input stays expired")

func cancel() -> void:
	lab.ship.fire_cd = 4
	lab.duel.charge = 97
	key(KEY_SHIFT)
	key(KEY_SPACE)
	press(true)
	check(lab.pending!=Z and lab.tap and lab.fire_buffer and lab.pulse_buffer,"pending actions")
	key(KEY_ESCAPE)
	var t := lab.tick
	step(4)
	check(lab.halted and t==lab.tick and not lab.tap and not lab.activate,"pause freezes input")
	check(lab.pending==Z and not lab.fire_buffer and not lab.pulse_buffer,"pause clears buffers")
	Input.action_press("fire")
	key(KEY_ESCAPE)
	step(5)
	check(not lab.halted and not lab.ship.shot and lab.block_click,"no click-through on resume")
	Input.action_release("fire")
	press(false)
	check(not lab.block_click,"button rearmed after release")
	key(KEY_R)
	key(KEY_SHIFT)
	step()
	check(lab.ship.boosted and lab.ship.vel.length()>0,"boost reaches model immediately")
	step()
	check(not lab.ship.boosted and lab.pending==Z,"no repeat ignition")
	lab._display(0.5)
	var v := lab.previous_pos.lerp(lab.ship.pos,0.5)
	check(lab.hull.position.is_equal_approx(v) and lab.rings.position.is_equal_approx(v),"gauge and hull interpolate together")
	key(KEY_F8)
	check(lab.steady,"motion cannot change from a stray function key")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	key(KEY_ENTER)
	check(lab.flow.settings.visible,"settings available")
	for i in 3: key(KEY_DOWN)
	key(KEY_RIGHT)
	for i in 4: key(KEY_UP) # Wrap from Language to Apply
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(not lab.halted,"pause controls return to combat")
	check(not lab.steady and lab.ship.tune.hitstop and lab.ship.tune.kick,"restore full motion")
	lab._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(lab.halted,"loss of application focus pauses combat")
	key(KEY_ESCAPE)
	key(KEY_SHIFT)
	lab._notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(lab.halted and lab.pending==Z and lab.flow.selected==0,"window focus also clears queued ignition")
	lab.flow.selected = 1
	lab._lost_focus()
	check(lab.flow.selected==1,"repeat blur event does not change menu choice")
	lab.flow._choose(1)
	check(lab.menu and lab.flow.hero.visible,"return home")

func resume_controls() -> void:
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(1))
	lab.waiting = false
	lab.set_steady(true)
	step(lab.sector.intro)
	# A completed drift keeps emitting while the pilot coasts.
	lab.ship.vel = Vector2.RIGHT*600
	lab.ship.step(Z,Vector2.UP,false,Vector2.UP,true,false,-PI/2)
	check(lab.ship.drift_ready,"drift before pause")
	lab.flow.coop.show()
	lab.tap = true
	lab.pending = Vector2.RIGHT
	lab.fire_buffer = 3
	lab.pulse_buffer = 4
	lab.activate = true
	lab._lost_focus()
	check(not lab.halted and not lab.tap and lab.pending==Z and lab.fire_buffer==0 and lab.pulse_buffer==0 and not lab.activate,"co-op blur clears buffered fire and overdrive without pausing")
	lab.flow.coop.hide()
	lab.trail.advance(lab.ship,lab.duel,lab.tick)
	var clouds := lab.trail.clouds.size()
	var left := lab.ship.drift_left
	lab._lost_focus()
	key(KEY_ESCAPE)
	step(4)
	check(lab.ship.drift_left==left-4 and lab.trail.clouds.size()==clouds+4,"resume the existing plume")
	lab.ship.rebound_from_hull(Vector2.UP)
	check(not lab.ship.drift_ready and not lab.ship.drift_left,"hull contact still cuts off the plume")

	lab.preferences.keys[0] = -MOUSE_BUTTON_LEFT
	lab.preferences.keys[2] = KEY_W
	lab.preferences.apply_controls()
	key(KEY_ESCAPE)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = lab.flow._button_rect(0).get_center()
	button.pressed = true
	Input.action_press("move_up")
	lab._input(button)
	check(not lab.halted and lab._drive()==Z,"resume click is not a thrust command")
	Input.action_release("move_up")
	button.pressed = false
	lab._input(button)
	Input.action_press("move_up")
	check(lab._drive()==Vector2.UP,"thrust rearmed after releasing Resume")
	Input.action_release("move_up")
	lab.preferences.keys = Lab.Preferences.DEFAULT.duplicate()
	lab.preferences.apply_controls()
	key(KEY_ESCAPE)
	Input.action_press("move_up")
	key(KEY_ESCAPE)
	check(lab._drive()==Vector2.UP,"Escape resumes with independently held thrust")
	Input.action_release("move_up")
	lab.set_steady(false)
	lab.flow.title()

func battle_clock() -> void:
	var lane := {"seat":2,"groups":["CSBT"],"hull":1.0,"hit":1.0,"basis":0,"cap":0}
	for reduced: bool in [false,true]:
		lab.set_steady(reduced)
		lab.flow.launch(Lab.Sector.Voyage.new(7,RandomNumberGenerator.new(),"",null,0,0,lane))
		lab.waiting = false
		step(lab.sector.intro)
		var before := lab.tick
		lab._trick("slam",Z,Vector2.UP)
		lab.duel.charge = 100
		key(KEY_SPACE)
		step(18)
		check(lab.tick==before+18 and lab.duel.pulse>0,"timed co-op combat keeps every step")
	lab.set_steady(false)
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(1))
	lab.waiting = false
	lab._present("pulse",Z,Vector2.RIGHT)
	step()
	check(lab.tick==0 and lab.slow_frames>0,"regular solo overdrive keeps its slowdown")
	lab.flow.title()

func resize_battle() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920,1080)
	add_child(view)
	var game := Lab.new()
	view.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	var plan := Lab.Sector.Voyage.new(8,RandomNumberGenerator.new(),"D")
	plan.groups = PackedStringArray(["D"])
	plan.total = plan.strength("D")
	game.flow.launch(plan)
	var d := game.sector
	var span := d.arena_size
	var pos := Vector2(-0.46*span.x,120)
	game.ship.pos = pos
	d.intro = 0
	d.begin(game.ship,1,false)
	d.apply_damage(d.boss.core,d.boss.core.hp,false,Lab.Sector.Pacts.Source.MAIN)
	var warning := d.boss.phase_field
	check(absf(warning.a.x)>span.y/2+warning.reach,"the advertised shelter is beyond a square crop")
	game.set_halt(true)
	for frame: Vector2i in [Vector2i(1920,1920),Vector2i(2560,1080),Vector2i(1280,720)]:
		view.size = frame
		var fit := Vector2(frame)/span
		check(d.arena_size==span and game.ship.pos==pos and game.crossings==0,"resizing preserves the ship and battlefield")
		check(game.camera.current_zoom.is_equal_approx(Vector2.ONE*minf(fit.x,fit.y)),"the complete arena fits the new aspect")
		check(game.threat_clip.clip_contents!=is_equal_approx(fit.x,fit.y),"clip the upper warning layer only when the view has margins")
		check(game.danger_art.global_position==Z and game.incoming.global_position==Z,"threats remain aligned with hits after resizing")
		check(warning==d.boss.phase_field and absf(warning.a.x)<d.arena_size.x/2 and absf(warning.b.x)<d.arena_size.x/2,"both advertised shelters stay inside")
		game.set_halt(false)
	view.size = Vector2i(1920,1920)
	game.restart()
	check(is_equal_approx(game.duel.arena_size.x,game.duel.arena_size.y),"a fresh battle adopts the new aspect")
	check(not game.threat_clip.clip_contents and game.incoming.global_position==Z,"the next arena has no stale clip")
	view.queue_free()

func hangar() -> void:
	lab.flow.rest(true)
	lab.flow.dock.arrival.finish()
	var run := lab.campaign
	var plan := run.voyage
	var goods := run.offers.duplicate()
	run.slots[0] = run.card(103)
	run.slots[1] = run.card(119)
	run.slots[2] = run.card(26)
	run.slots[6] = run.card(3)
	run.slots[7] = run.card(27)
	run.slots[8] = run.card(13)
	run.slots[9] = run.card(85,false,2)
	run.rebuild()
	run.sell(9)
	run.frozen = true
	run.p.free = 2
	run.p.pay_this_wave = 10
	run.progress["check"] = 0.5
	var money := run.p.funds
	var stock := run.pool.duplicate()
	var stack := run.p.layers.duplicate()
	var uses := run.uses.duplicate()
	var session: PackedInt32Array
	for i in run.RESCUES:
		lab.flow.dock.execute("launch")
		check(not lab.flow.can_refit(),"no mid-combat rollback")
		if i==0: session = run.p.layers.duplicate()
		check(session==run.p.layers and session!=stack,"one departure settlement")
		run.award(3)
		lab.duel.armor = 0
		lab.duel.finished = true
		lab.feedback.finish_delay = 0
		check(lab.flow.can_refit(),"destroyed ship may refit")
		if i%2: key(KEY_ESCAPE)
		else: lab.flow._choose(1)
		check(lab.flow.dock.visible and not lab.flow.dock.arrival.visible,"no second payday")
		check(lab.campaign==run and run.wave==1 and run.voyage==plan,"no new formation")
		check(run.p.layers==stack and run.uses==uses and run.progress.check==0.5,"revert triggers and layers")
		check(run.p.funds==money and run.p.free==2 and run.saved==0 and run.p.pay_this_wave==10,"restore unspent resources")
		check(run.pool==stock and run.frozen and run.offers==goods and run.uses.has(26),"sale receipt and shelves stay intact")
		check(not run.refit() and run.rescues==run.RESCUES-1-i,"no second rollback in port")
	run.exchange(8,0)
	lab.flow.dock.execute("launch")
	check(run.at(0)==13 and run.at(8)==103 and lab.stage_id==1,"changed equipment in same wave")
	lab.duel.finished = true
	check(not lab.flow.can_refit(),"win is final")
	key(KEY_ESCAPE)
	check(lab.flow.dock.visible and lab.campaign.wave==2 and not run.refit(),"advance and retire the old snapshot")
	lab.flow.dock.execute("launch")
	lab.duel.finished = true
	lab.duel.armor = 0
	lab.feedback.finish_delay = 0
	key(KEY_R)
	check(lab.duel.finished and not lab.flow.can_refit() and lab.flow.exhausted(),"no retry after two refits")
	lab.flow._choose(0)
	check(lab.menu and not lab.campaign,"retire exhausted run")
	lab.flow.rest(true)
	run = lab.campaign
	lab.flow.dock.execute("launch")
	key(KEY_R)
	check(run.rescues==run.RESCUES,"no accidental loss during flight")
	for i in run.RESCUES:
		lab.duel.finished = true
		lab.duel.armor = 0
		lab.feedback.finish_delay = 0
		if i==0: key(KEY_R)
		else: lab.flow._choose(0)
		check(run.rescues==run.RESCUES-1-i and not lab.duel.finished,"same pool for R and button")
	lab.flow.title()

func settings_click(i: int,dx := 0.0) -> void:
	var page := lab.flow.settings
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = page.origin+page.rect(i).get_center()+Vector2(dx,0)
		event.pressed = down
		lab._input(event)

func preferences() -> void:
	const Prefs := Lab.Preferences
	var page := lab.flow.settings
	var path := "user://preferences-%s.cfg"%Time.get_ticks_usec()
	var first := Prefs.new()
	first.open(path,"zh")
	check(not first.english and not first.economy,"new Chinese profile at full detail")
	first.open(path,"fr")
	check(first.english,"English fallback on a new profile")
	check(Prefs.SIZES[Prefs.max_index(Vector2i(1366,728))]==Vector2i(1152,648),"keep window chrome in usable area")
	lab.preferences.file = path
	lab.audio.muted = false
	lab.preferences.muted = false
	page.open()
	settings_click(0)
	settings_click(page.MASTER,40)
	settings_click(page.GRAPHICS)
	check(page.edit.economy and not lab.economy,"preview quality is isolated")
	key(KEY_ESCAPE)
	check(not page.visible and not Lab.L.english and not FileAccess.file_exists(path),"dismiss previews without saving")
	page.open()
	settings_click(0)
	settings_click(page.MASTER,40)
	settings_click(page.GRAPHICS)
	settings_click(page.MUSIC,140)
	settings_click(page.EFFECTS,100)
	settings_click(page.BIND+1)
	key(KEY_W)
	check(page.capture==1 and page.error!="" and page.edit.keys[1]==KEY_SHIFT,"conflict cannot steal a key")
	key(KEY_ESCAPE)
	check(page.visible and page.capture<0,"escape cancels only key capture")
	for i in 4:
		settings_click(page.BIND+i)
		key([KEY_E,KEY_Q,KEY_Z,KEY_X][i])
	settings_click(page.APPLY)
	var loaded := Prefs.new()
	loaded.open(path,"zh")
	check(loaded.english and Lab.L.english and loaded.keys.slice(0,4)==[KEY_E,KEY_Q,KEY_Z,KEY_X],"saved language and controls")
	check(Lab.L.t("按住 {move_up} 提速").contains("E") and Lab.L.t("急转约 60° + {dash}").contains("Q"),"tutorial follows live bindings")
	check(loaded.economy and loaded.draft().economy and lab.economy and lab.flow.coop.live.economy,"performance setting saved and shared with viewing")
	check(not loaded.steady and not lab.steady and lab.wake.economy and lab.fleet_art.portraits.economy,"quality independent of motion")
	check(lab.fleet_art.signals.economy and lab.danger_art.signals.economy and lab.flow.coop.live.danger_art.signals.economy,"boss cues and strikes share detail in both views")
	check(lab.fleet_art.contact_light.light.get_shader_parameter("economy"),"phase lighting follows performance setting")
	check(loaded.levels==[50,82,69],"independent slider persistence")
	check(is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(0.25)),"master gain")
	var threat_bus := AudioServer.get_bus_index(lab.audio.alerts[0].bus)
	check(lab.audio.music.active.bus=="Score" and lab.audio.alerts[0].bus==lab.audio.ACCENTS
		and AudioServer.get_bus_send(threat_bus)=="Effects","alert routing follows effects slider")
	check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effects")),
		linear_to_db(0.69*0.69)),"effect gain stays independent of score")
	lab.flow._start(2,false)
	lab.duel.charge = 100
	key(KEY_SHIFT)
	key(KEY_SPACE)
	press(true)
	check(not lab.tap and not lab.activate and lab.pending==Z,"retired keys no longer fire")
	key(KEY_Q)
	key(KEY_X)
	key(KEY_Z)
	check(lab.tap and lab.activate and lab.pending!=Z,"new bindings drive flight events")
	check(InputMap.action_get_events("move_up")[0].physical_keycode==KEY_E,"held controls use new key")
	key(KEY_ESCAPE)
	lab.preferences.tutorial_seen = true
	lab.preferences.difficulty = 2
	page.open()
	settings_click(page.RESET)
	settings_click(0)
	settings_click(page.APPLY)
	loaded.open(path)
	check(loaded.difficulty==2 and loaded.tutorial_seen,"defaults keep difficulty and completed tutorial")
	check(not lab.economy and not lab.flow.coop.live.economy,"defaults restore both views")
	check(not lab.danger_art.signals.economy and not lab.fleet_art.contact_light.light.get_shader_parameter("economy"),"defaults restore phase lighting")
	check(not Lab.L.english and lab.preferences.keys==Prefs.DEFAULT and lab.halted,"defaults preserve pause")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	lab.preferences.file = ""
	lab.flow.title()

func crew_palette() -> void:
	var crew := lab.flow.coop
	var panel := lab.flow.comms
	check(panel.atlas==null,"solo play doesn't load squad stickers")
	if OS.has_feature("web"): return
	crew.open()
	crew.party = crew.Party.new()
	crew.party.self_id = 1
	crew.party.room.create("test",1,"North",41)
	panel._process(0)
	check(panel.atlas and panel.atlas.get_size()==Vector2(panel.COLS*panel.CELL,3*panel.CELL),"the lobby has all eighteen stickers")
	key(KEY_T)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(not panel.picking and crew.party.emotes.get(1,{}).get("frame")==1,"send the second sticker by keyboard")
	crew._return_title()
	check(not panel.visible and panel.atlas==null,"leaving the room releases the palette")

func _ready() -> void:
	add_child(lab)
	lab.set_physics_process(false)
	enter()
	timing()
	cancel()
	resume_controls()
	battle_clock()
	resize_battle()
	hangar()
	preferences()
	crew_palette()
	lab.queue_free()
	await get_tree().process_frame
	print("Control checks: ",count," failures: ",failures)
	get_tree().quit(failures)
