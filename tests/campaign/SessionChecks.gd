extends Node

# Two invocations can share a disposable directory. The first quits in combat.
# The second must continue with no references to any scene from the first.
const Lab := preload("res://src/app/Game.gd")
const Archive := preload("res://src/persistence/VoyageArchive.gd")
const Run := Lab.Run
const V := Run.Voyage
const S := Lab.Sector
const Z := Vector2.ZERO
const X := Vector2.RIGHT
var lab := Lab.new()
var profile: Archive
var count := 0
var failures := 0
var folder := ""
var part := "all"
var exit_result := 0

func check(ok: bool, description: String) -> void:
	count += 1
	if ok: return
	if failures<12: push_error(description)
	failures += 1

func key(k: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = k
	lab.flow.handle(event)

func load_profile() -> void:
	profile = Archive.new()
	profile.open(folder)
	lab.flow.session.archive = profile
	check(profile.warning.is_empty(),"clean save read")

func restart_at(stop: String) -> void:
	var version := profile.revision
	var f := lab.flow
	f.title()
	load_profile()
	check(profile.revision>=version and profile.progress.get("stop")==stop,"restart at "+stop)
	check(f.menu_order().has(7),"show separate new run button")
	f._choose(0)

func ask_exit() -> void:
	exit_result = 0
	var allowed := await lab.flow.session.confirm_exit()
	exit_result = 1 if allowed else -1

func pending_exit() -> ConfirmationDialog:
	ask_exit()
	# The desktop close broadcast continues into the game's children.
	lab.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await get_tree().process_frame
	return lab.flow.get_child(-1) as ConfirmationDialog

func close_checks() -> void:
	var prefix := profile.prefix
	var revision := profile.revision
	# A real file cannot be the parent directory of another generation.
	profile.prefix = profile.path(profile.revision%2).path_join("blocked")
	profile.dirty = true
	var tick := lab.tick
	var modal := await pending_exit()
	if not modal:
		check(false,"failed shutdown save needs an explicit choice")
		profile.prefix = prefix
		return
	lab.advance(Z,X,false,Z)
	check(modal.visible and modal.exclusive and not lab.is_processing_input() and lab.tick==tick,"save error blocks flight and game input")
	modal.confirmed.emit()
	check(exit_result==0 and modal.visible and profile.dirty,"repeated write failure leaves one prompt and pending progress")
	modal.canceled.emit()
	check(exit_result==-1 and not lab.halted and lab.is_processing_input() and profile.dirty,"cancel restores the live battle")
	lab.set_halt(true)
	modal = await pending_exit()
	modal.canceled.emit()
	check(exit_result==-1 and lab.halted and lab.is_processing_input(),"cancel preserves an existing pause")
	modal = await pending_exit()
	modal.custom_action.emit(&"discard")
	check(exit_result==1 and profile.dirty,"explicit discard allows quitting even with a persistent failure")
	lab.set_process_input(true)
	lab.set_halt(false)
	modal = await pending_exit()
	profile.prefix = prefix
	modal.confirmed.emit()
	var disk := Archive.new()
	disk.open(folder)
	check(exit_result==1 and not profile.dirty and disk.revision==revision+1 and disk.progress==profile.progress,"explicit retry bypasses any background cooldown and writes the checkpoint")
	lab.set_process_input(true)
	lab.set_halt(false)
	ask_exit()
	check(exit_result==1 and not lab.halted,"a successful save never waits for a confirmation")

func open_run() -> void:
	var f := lab.flow
	check(not f.menu_order().has(7) and profile.progress.is_empty(),"isolated new profile")
	lab.preferences.tutorial_seen = true
	f._choose(0)
	check(f.session.prompt=="difficulty","show difficulty before a new run")
	key(KEY_3)
	# The opening bans use the global shuffle. A stock seed alone can put
	# an instant choice in slot 0, blocking this ordinary buy and launch.
	seed(0)
	key(KEY_ENTER)
	var banned := lab.campaign.bans.duplicate()
	restart_at("opening")
	check(f.bans.visible and lab.campaign.bans==banned,"opening draw retained")
	lab.campaign.stock_rng.seed = 7350883
	lab.campaign.fleet_rng.seed = 94650
	key(KEY_ENTER)
	check(f.bans.selecting and not lab.campaign.strategy and not f.dock.visible,"strategy precedes the first dock")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(lab.campaign.strategy==2 and f.dock.visible,"choosing a strategy opens the first dock")
	var dock := f.dock
	dock.arrival.finish()
	dock.execute("offer 0")
	dock.execute("offer 0")
	dock.execute("lock")
	var run := lab.campaign
	check(run.at(8)>0 and run.frozen,"normal purchase and lock")
	var funds := run.p.funds
	var shelf := run.offers.duplicate()
	var gear := run.slots.duplicate(true)
	restart_at("dock")
	run = lab.campaign
	check(run.strategy==2 and run.frozen and run.slots==gear and run.p.funds==funds and run.offers==shelf,"no duplicate purchases, reroll or income")
	dock.execute("launch")
	var stage := lab.sector
	var group := stage.voyage.groups[0]
	check(profile.progress.stop=="battle" and profile.progress.wave==1,"launch saved")
	stage.intro = 0
	var prefix := profile.prefix
	var revision := profile.revision
	profile.prefix = profile.path(revision%2).path_join("blocked")
	lab.advance(Z,X,false,Z)
	profile.prefix = prefix
	check(lab.tick>0 and profile.seen.size()>0,"an actual deployment unlocks at least one enemy")
	for i in 59: lab.advance(Z,X,false,Z)
	check(profile.dirty and profile.warning!="" and profile.revision==revision,"a failed discovery write is not retried every step")
	lab.advance(Z,X,false,Z)
	check(not profile.dirty and profile.warning=="" and profile.revision==revision+1,"background retry saves sightings after one second of simulation")
	for name: String in group: check(profile.seen.has(name),"visible hull unlocked")
	for name: String in V.Stats.BOSSES: check(not profile.seen.has(name),"boss draw is not a sighting")
	stage.armor = 1
	stage.shield = 0
	run.ledger.damage(24680,false)
	run.p.layers[0] = 777
	stage.kill(stage.units[0])
	await close_checks()
	f.session.before_exit()
	check(profile.progress.ledger.dealt==0 and profile.progress.p.layers[0]!=777,"exit never commits unfinished combat")

func fail_wave(refit: bool) -> void:
	var run := lab.campaign
	var d := lab.sector
	var lives := run.rescues
	var points := run.ledger.score
	var shelf := run.offers.duplicate()
	var groups := run.voyage.groups.duplicate()
	var prefix := profile.prefix
	profile.prefix = profile.path(profile.revision%2).path_join("blocked")
	profile.dirty = true
	profile.battle_step()
	profile.prefix = prefix
	d.intro = 0
	d.protected_ticks = 0
	d.hurt(5000,S.Kind.FIELD,X)
	lab.advance(Z,X,false,Z)
	check(d.finished and d.armor<=0,"defeat")
	check(not profile.dirty and profile.progress.stop=="rescue","a defeat saves immediately even during the discovery cooldown")
	check(lab.feedback.finish_delay>0,"the defeat animation is still running")
	lab._lost_focus()
	key(KEY_R)
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(lab.sector==d and profile.progress.stop=="rescue" and run.rescues==lives,"a pause on the fatal tick cannot spend a rescue")
	restart_at("rescue")
	check(lab.flow.session.prompt=="rescue" and not lab.campaign,"resume at rescue decision")
	key(KEY_ESCAPE)
	check(profile.progress.rescues==lives and lab.menu,"postpone without using rescue")
	lab.flow._choose(0)
	if refit: key(KEY_RIGHT)
	key(KEY_ENTER)
	if refit:
		check(lab.flow.dock.visible and lab.campaign.offers==shelf,"paid return has same shelf")
		lab.flow.dock.execute("launch")
	check(not lab.duel.finished and lab.campaign.rescues==lives-1,"exactly one rescue charged after reload")
	restart_at("battle")
	check(lab.campaign.rescues==lives-1 and lab.campaign.ledger.score==points and lab.campaign.voyage.groups==groups,"rescue survives second interruption")

func clear_sector() -> void:
	var d := lab.sector
	var v := d.voyage
	for i in v.groups.size():
		d.intro = 0
		d.protected_ticks = 60
		for u in d.units:
			if d._main(u): d.kill(u)
		lab.advance(Z,X,false,Z)
		if v.endless>0 and d.voyage!=v: break

func resume_and_finish() -> void:
	var f := lab.flow
	check(profile.progress.get("stop")=="battle" and not profile.seen.is_empty(),"new process acquired the pre-wave snapshot and sightings")
	var start := profile.progress.duplicate(true)
	f._choose(7)
	check(f.session.prompt=="new","request confirmation before overwrite")
	key(KEY_ENTER)
	check(profile.progress==start and lab.menu,"safe default preserves run")
	f._choose(0)
	check(lab.stage_id==1 and lab.duel.armor>1 and lab.duel.shield>0 and lab.tick==0,"health and timers restored to wave opening")
	check(lab.campaign.slots==start.slots and lab.campaign.voyage.groups==start.plan.groups and lab.duel.health==start.plan.total,"identical loadout and fresh hostiles")
	check(lab.campaign.ledger.dealt==0 and lab.campaign.p.layers[0]!=777,"no partial damage or stack credit")
	var total := 0
	var multiplier := 1.0
	for wave in range(1,16):
		var dock := f.dock
		if wave>1:
			check(dock.visible and not dock.drafting and lab.campaign.wave==wave,"single rest %d"%wave)
			dock.arrival.finish()
			dock.execute("launch")
		if wave==5 or wave==9: fail_wave(wave==9)
		var id := lab.campaign.run_id
		var d := lab.sector
		check(is_equal_approx(d.voyage.score_rate,multiplier),"independent score multiplier")
		clear_sector()
		total += roundi(100.0*V.HULL_CURVE[wave]*V.HIT_CURVE[wave]*multiplier)
		check(d.finished and profile.progress.stop=="won" and d.ledger.score==total and d.ledger.awards.size()==wave,"one award per wave %d"%wave)
		restart_at("won")
		var run := lab.campaign
		check(run.run_id==id and run.ledger.score==total and run.ledger.awards.size()==wave,"no reward replay after reload")
		if wave in [4,8,14]:
			var draft := run.burden.choices.duplicate(true)
			check(draft.size()==3 and dock.drafting,"open draft after restored victory")
			restart_at("draft")
			run = lab.campaign
			check(run.burden.choices==draft and run.ledger.score==total,"saved choices and receipt")
			var index := 0 if draft[0].id!=Run.TRANSFER else 1
			var grant: int = draft[index].funds
			multiplier *= 1+grant*0.05
			dock.execute("claim %d"%index)
			while run.pending.size(): dock.execute("choice 0")
			var funds := run.p.funds
			restart_at("dock")
			run = lab.campaign
			check(run.income.get("苦难奖励",0)==grant and run.p.funds==funds and run.burden.next_funds==0,"one-time funds not duplicated")
	check(lab.campaign.fitting and profile.records.size()==1 and profile.records[0].score==total,"immutable victory snapshot")
	var original := profile.records[0].duplicate(true)
	restart_at("fitting")
	var fit := lab.campaign
	if fit.at(8): fit.exchange(0,8)
	f.dock.execute("launch")
	check(lab.campaign.endless and not lab.campaign.rescues,"final refit sealed")
	for wave in range(1,5):
		var plan := lab.campaign.voyage
		check(plan.endless==wave,"correct endless wave")
		var hp := lab.duel.armor
		var fuel := lab.ship.fuel
		var hulls := plan.groups.duplicate()
		var fire_clock := lab.tick
		var turns := lab.ship.turns.duplicate()
		var streak := lab.fx.heat.rail_wait
		var stored := lab.fx.guns.voices.duplicate()
		var cooldown: int = lab.fx.cooldown.get(93,0)
		var bank := lab.duel.style.bank
		var repair_at := lab.fx.hull.scales_at
		var pulse_ready: int = lab.fx.flight.cooldown.get(127,0)
		var shots: float = lab.campaign.progress.get("126:",0.0)
		lab.duel.armor = 2
		lab.ship.fuel = 0
		restart_at("battle")
		check(lab.duel.armor==hp and lab.ship.fuel==fuel and lab.sector.voyage.groups==hulls,"endless restarts from the wave boundary")
		check(lab.ship.turns==turns and lab.duel.style.bank==bank,"drift and handling survive restart")
		check(lab.tick==fire_clock and lab.fx.cooldown.get(93,0)==cooldown,"timers share the preserved clock")
		check(lab.fx.hull.scales_at==repair_at and lab.fx.flight.cooldown.get(127,0)==pulse_ready,"overshield clock and blackout cooldown survive restart")
		check(lab.campaign.progress.get("126:",0.0)==shots,"partial rail volley survives restart")
		check(lab.fx.heat.rail_wait==streak and lab.fx.guns.voices==stored,"preserve partial volleys and sampled firing angles")
		lab.fx.hull.scales_at = lab.tick
		lab.fx.hull.scales_life = 360
		lab.fx.hull.scales_max = 20.0
		lab.fx.outer = 20.0
		lab.fx.until = lab.tick+360
		lab.fx.flight.cooldown[127] = lab.tick+1800
		lab.campaign.progress["126:"] = 4.0
		lab.fx.heat.rail_wait = 4
		lab.fx.cooldown[93] = lab.tick+123
		lab.fx.guns.voices.assign([Vector2.LEFT])
		lab.duel.style.bank = lab.duel.style.now+56
		clear_sector()
		if wave!=4: check(lab.campaign.ledger.score==total,"no points for endless escorts")
	var options := lab.campaign.burden.choices.duplicate(true)
	var win_tick := lab.tick
	check(profile.progress.stop=="overtime" and options.size()==3,"the next contract is saved on the kill frame")
	await get_tree().process_frame
	lab._process(0.6)
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	lab.advance(Z,X,true,X)
	check(not f.dock.visible and lab.duel.finished and lab.tick==win_tick and lab.feedback.finish_delay>0,"collapse keeps the battlefield, ignores input and freezes combat")
	lab._process(0.6)
	check(f.wave_cue.clearing and lab.feedback.finish_delay>0 and not f.dock.visible,"finish the boss crest after the debris")
	lab._process(lab.feedback.finish_delay+0.01)
	check(f.dock.visible and f.dock.drafting and lab.campaign.burden.choices==options,"open the saved contract after the finale")
	restart_at("overtime")
	check(lab.campaign.burden.choices==options and lab.campaign.ledger.awards.size()==16,"no repeated endless points")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(lab.campaign.voyage.endless==5 and lab.campaign.burden.history.size()==4,"single endless choice")
	check(lab.fx.guns.voices==[Vector2.LEFT] and lab.fx.cooldown[93]>lab.tick,"endless choice preserves sampled angles and cooldown")
	check(lab.fx.outer==20 and lab.fx.until>lab.tick and lab.fx.hull.scales_max==20,"endless choice retains the timed outer shield")
	check(lab.fx.flight.cooldown[127]>lab.tick and lab.campaign.progress["126:"]==4,"endless choice preserves blackout and the next fifth shot")
	var final_score := lab.campaign.ledger.score
	check(final_score>total and lab.campaign.ledger.campaign_score==total,"separate score totals")
	restart_at("battle")
	var final_duel := lab.sector
	final_duel.intro = 0
	final_duel.protected_ticks = 0
	final_duel.hurt(5000,S.Kind.FIELD,X)
	lab.advance(Z,X,false,Z)
	check(f.exhausted() and profile.progress.is_empty(),"no revive after endless defeat")
	key(KEY_ESCAPE)
	check(lab.sector==final_duel and not lab.menu,"a defeat with no rescues keeps its result until the delay expires")
	lab.feedback.finish_delay = 0
	key(KEY_ESCAPE)
	check(lab.menu,"Escape still returns to the title when defeated without rescues")
	f.title()
	load_profile()
	f._choose(8)
	var record := profile.records[0]
	check(f.records.visible and profile.records.size()==1 and record.history==original.history and record.build==original.build,"one immutable victory build")
	check(record.endless.ended and record.endless.history.size()==1 and record.endless.score==final_score,"endless totals linked to original record")
	key(KEY_ESCAPE)
	check(not f.menu_order().has(7) and profile.progress.is_empty(),"no dead checkpoint")
	f._choose(0)
	check(f.session.prompt=="difficulty" and f.session.selection==2,"remember selected difficulty")
	key(KEY_ENTER)
	check(f.bans.visible and lab.campaign.ledger.score==0 and profile.records.size()==1,"new campaign retains history and sightings")

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("part="): part = arg.trim_prefix("part=")
		if arg.begins_with("folder="): folder = arg.trim_prefix("folder=")
	if folder.is_empty():
		folder = "user://session-test-"+Crypto.new().generate_random_bytes(12).hex_encode()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	add_child(lab)
	var settings_path := folder.path_join("settings.cfg")
	lab.preferences.open(settings_path,"zh")
	lab.audio.muted = true
	lab.set_process(false)
	lab.set_physics_process(false)
	load_profile()
	if part!="load": await open_run()
	if part!="save":
		if part=="all": lab.flow.title()
		load_profile()
		await resume_and_finish()
	lab.queue_free()
	await get_tree().process_frame
	if folder.begins_with("user://session-test-"):
		if FileAccess.file_exists(settings_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
		for i in 2:
			if FileAccess.file_exists(profile.path(i)): DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path(i)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("Session checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
