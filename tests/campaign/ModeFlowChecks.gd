extends Node

# Exercise real transitions including an on-disk reload. Speed up only the
# final kill of each group; the campaign and presentation loops still own
# the next fight, all awards and each checkpoint.
const Lab := preload("res://src/app/Game.gd")
const Session := preload("res://src/app/CampaignSession.gd")
const Mode := Lab.Run.Mode
const S := Lab.Run.Survival
const V := Lab.Run.Voyage
const Z := Vector2.ZERO
const X := Vector2.RIGHT
var lab := Lab.new()
var flow: Lab.Flow
var folder := ""
var checks := 0
var failures := 0

func check(value: bool,why: String) -> void:
	checks += 1
	if value: return
	if failures<8: push_error(why)
	failures += 1

func reopen() -> void:
	flow.title()
	flow.session = Session.new()
	flow.session.flow = flow
	flow.session.open(folder)
	check(flow.session.warning().is_empty(),"all four profiles load")

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	lab._input(e)

func click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	lab._input(e)
	e.pressed = false
	lab._input(e)

func receipt() -> void:
	const Report := preload("res://src/ui/SortieReport.gd")
	var r := Lab.Run.new()
	r.run_id = "receipt"
	r.fleet_rng.seed = 4321
	r.stock_rng.seed = 1234
	r.set_bans([1,4,5,8,10,11,14])
	r.enter()
	r.slots[0] = r.card(1,true)
	r.slots[1] = r.card(3,false)
	r.slots[2] = r.card(65,false)
	r.rebuild()
	r.p.grant(0,998,true)
	r._obtain(16,false)
	r.leave()
	var first := Report.Stacks.new(r)
	check(first.combat==0 and first.launch==3 and first.modules.is_empty(),"exclude port purchases and separate departure stacks")
	lab.campaign = r
	flow.launch(r.voyage)
	flow.gate.finish()
	r.award(1,4)
	r.award(65)
	var info := Report.Stacks.new(r)
	check(info.combat==11 and info.factions.size()==3 and info.modules.size()==2,"count both printed recipients once and clamp at 999")
	check(info.factions[0].id==3 and info.factions[2].total==999 and info.factions[2].amount==1,"stable sort and applied amounts")
	check(info.modules[0].amount==10 and info.modules[0].total==1 and info.modules[1].total==3,"one trigger can earn multiple stacks")
	sink()
	check(not flow.can_refit() and lab.instruments.report.data.combat==11 and not lab.instruments.report.data.discarded,"breach preserves earned stacks")
	debrief()
	key(KEY_ENTER)
	flow.gate.finish()
	check(flow.dock.visible and r.wave==2 and r.p.layers[0]==999,"advance after breach with capped stacks")
	flow.dock.arrival.finish()
	flow.dock.execute("launch")
	flow.gate.finish()
	check(not lab.duel.finished and not lab.instruments.report.data and Report.Stacks.new(r).combat==0,"next wave has its own report")
	var earned := r.p.layers[3]+5
	r.award(65)
	flow.selected = 1
	for i in 6:
		if lab.duel.finished: break
		group()
	debrief()
	var report := lab.instruments.report
	check(lab.duel.finished and report.data and report.data.combat==10,"no double counting after breach")
	check(flow.selected==0 and flow._button_rect(0).position.x>flow.size.x/2 and flow._button_rect(1).end.x<flow.size.x/2,"default continue on right, exit on left")
	key(KEY_TAB)
	check(report.by_module,"Tab shows module sources")
	click(Report.tab(flow.size,0).get_center())
	check(not report.by_module and lab.duel.finished,"click faction tab without advancing")
	key(KEY_LEFT)
	check(flow.selected==1,"left highlights title")
	key(KEY_RIGHT)
	check(flow.selected==0,"right highlights dock")
	click(Report.button(flow.size,true).get_center())
	check(flow.dock.visible and r.wave==3 and r.p.layers[3]==earned and r.p.layers[0]==999,"right click target advances exactly once with actual earnings")
	flow.dock.arrival.finish()
	flow.dock.execute("launch")
	flow.gate.finish()
	for i in 6:
		if lab.duel.finished: break
		group()
	debrief()
	click(Report.button(flow.size,false).get_center())
	check(lab.menu and not flow.dock.visible,"left click target returns to title")
	reopen()
	flow.session.resume()
	check(flow.dock.visible and lab.campaign.wave==4 and lab.campaign.p.layers[3]==earned,"save and resume advances only one wave")
	flow.title()

func group() -> void:
	var d := lab.sector
	d.intro = 0
	if d.boss: d.boss.phase = d.boss.thresholds.size()+1
	for u: Lab.Sector.Unit in d.units.duplicate():
		if d._main(u) and u.hp>0: d.kill(u)
	lab.advance(Z,X,false,Z)

func debrief() -> void:
	for j in 181:
		if lab.menu or not lab.duel.finished: return
		lab._process(1.0/60)

func sink() -> void:
	var d := lab.sector
	d.intro = 0
	d.protected_ticks = 0
	d.hurt(5000,d.Kind.FIELD,X)
	lab.advance(Z,X,false,Z)

func routes() -> void:
	var menu := flow.modes
	var pointer := InputEventMouseButton.new()
	pointer.button_index = MOUSE_BUTTON_LEFT
	pointer.position = flow._button_rect(11).get_center()
	pointer.pressed = true
	lab._input(pointer)
	pointer.pressed = false
	lab._input(pointer)
	check(menu.visible and menu.page==menu.HUB and menu.selected==0,"a release in the new screen must not pick another route")
	key(KEY_3)
	check(menu.page==menu.OPTIONS and menu.actions==[&"new",&"log"] and not lab.campaign,"first visit to trials waits for a choice")
	key(KEY_ENTER)
	check(flow.session.prompt=="lesson" and not menu.visible,"first manual challenge can start in flight school")
	key(KEY_ESCAPE)
	check(menu.visible and menu.page==menu.OPTIONS and menu.kind==Mode.RUSH and not lab.preferences.tutorial_seen,"cancel returns to trial options")
	key(KEY_ESCAPE)
	key(KEY_2)
	menu.choose(menu.actions.find(&"log"))
	check(flow.records.visible and flow.records.mode==Mode.AUTO,"independent autopilot run log")
	key(KEY_ESCAPE)
	check(menu.visible and menu.actions[menu.selected]==&"log","leave log with the same command selected")
	key(KEY_1)
	key(KEY_3)
	key(KEY_5)
	check(menu.actions.size()==3 and menu.page==menu.LEVELS and flow.session.selection==V.HARD and not lab.campaign,"number keys only highlight a difficulty")
	key(KEY_ESCAPE)
	check(menu.visible and menu.page==menu.OPTIONS and flow.session.prompt.is_empty(),"cancel new voyage")
	key(KEY_ESCAPE)
	check(menu.page==menu.HUB and menu.selected==1,"back to autopilot")
	key(KEY_ESCAPE)
	check(lab.menu and flow.selected==11 and not menu.visible,"return to the title")

func voyage() -> void:
	var normal := Lab.Run.new()
	normal.roll_bans()
	normal.choose_strategy(1)
	normal.wave = 13
	normal.enter()
	normal.run_id = "fourteenth"
	check(flow.session.archive.remember(normal,"dock"),"seed manual campaign")
	flow._choose(11)
	key(KEY_2)
	flow.modes.choose(0)
	check(flow.session.prompt=="difficulty","AUTO skips the flight lesson")
	key(KEY_ENTER)
	check(lab.campaign.mode==Mode.AUTO and flow.bans.visible and not lab.preferences.tutorial_seen,"same shop, independent onboarding")
	key(KEY_ENTER)
	check(flow.bans.selecting and lab.campaign.defense==0 and lab.campaign.defense_limit()==0,"defense is unassigned before selection")
	key(KEY_ENTER)
	flow.dock.arrival.finish()
	check(flow.dock.visible and not lab.pilot,"human port")
	flow.dock.execute("launch")
	check(lab.pilot!=null and lab.current_plan.mode==Mode.AUTO,"autopilot at launch")
	var start := lab.campaign.run_id
	check(lab.campaign.strategy==1 and lab.campaign.defense==29 and lab.campaign.rescues==0,"start with a full defense line")
	lab.campaign.pilot_ticks = 659
	lab.pilot.rhythm.sample(659)
	var since := lab.pilot.rhythm.start
	lab.campaign.pilot_since = since
	sink()
	check(lab.campaign.defense==26 and not flow.can_refit() and not lab.campaign.redeem(),"lose the first hull plus both reserves")
	reopen()
	flow._choose(11)
	key(KEY_2)
	key(KEY_ENTER)
	check(flow.dock.visible and lab.campaign.run_id==start and lab.campaign.pilot_ticks==659 and lab.campaign.pilot_since==since and lab.campaign.defense==26 and lab.campaign.wave==2,"return to the next dock once")
	flow.dock.arrival.finish()
	flow.dock.execute("launch")
	reopen()
	flow.session.resume(Mode.AUTO)
	check(lab.pilot!=null and lab.campaign.defense==26 and lab.tick==0,"reopen the flight without another penalty")
	group()
	group()
	check(lab.duel.finished and lab.campaign.ledger.awards.size()==1,"AUTO scores a wave")
	flow.post_battle()
	check(flow.dock.visible and not lab.pilot and lab.campaign.wave==3 and lab.campaign.defense==26,"clear for no cost")
	flow.dock.execute("launch")
	group()
	lab.sector.kill(lab.sector.units[0])
	lab.tick = lab.campaign.clock_origin+120*60-1
	lab.advance(Z,X,false,Z)
	check(lab.campaign.timed_out and lab.duel.finished,"timed out in the last group")
	lab.feedback.finish_delay = 0
	key(KEY_ENTER)
	check(flow.dock.visible and lab.campaign.wave==4 and lab.campaign.defense==24,"only two active hulls remain")
	flow.dock.execute("launch")
	check(not lab.campaign.timed_out and lab.campaign.clock_left(0)==180000,"boss clock starts with escorts")
	sink()
	lab.feedback.finish_delay = 0
	key(KEY_ENTER)
	check(lab.campaign.defense==14 and lab.campaign.wave==5 and not flow.dock.drafting and lab.campaign.ledger.awards.size()==1,"boss wave costs ten even in the escort phase, without loot")
	var run := lab.campaign
	run.wave = 14
	run.enter()
	flow.dock.execute("launch")
	group()
	group()
	var cue := flow.wave_cue
	check(lab.duel.finished and cue.auto_clear and cue.visible and lab.feedback.finish_delay>0,"actual auto finale holds the receipt")
	key(KEY_ENTER)
	check(not lab.menu and not flow.dock.visible,"Enter during the finale cannot choose endless")
	cue._process(lab.feedback.finish_delay+0.01)
	lab._process(lab.feedback.finish_delay+0.01)
	check(not cue.visible and flow.voyage_complete() and not flow.dock.visible,"endless remains a choice after the cue")
	reopen()

func survival() -> void:
	flow._choose(11)
	key(KEY_1)
	key(KEY_ENTER)
	key(KEY_ENTER)
	var r := lab.campaign
	r.stock_rng.seed = 0 # Three open factions for the first pick.
	check(r.survival!=null and not lab.pilot and not flow.dock.visible,"no dock on first wave")
	group()
	check(not lab.duel.finished and r.survival.choices.is_empty(),"no pick on batch change")
	group()
	debrief()
	var cards := r.survival.choices.duplicate(true)
	check(flow.modes.visible and cards.size()==3 and r.ledger.awards.is_empty(),"one reward per wave, no campaign score")
	var stock := r.stock_rng.state
	key(KEY_RIGHT)
	key(KEY_ESCAPE)
	check(flow.builds.visible and flow.builds.factions.is_empty(),"inspect the empty starting ship")
	key(KEY_ESCAPE)
	check(flow.modes.page==flow.modes.REWARD and flow.modes.selected==1 and r.stock_rng.state==stock and r.survival.choices==cards,"leave inspection without spending or rerolling")
	key(KEY_ESCAPE)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(not flow.modes.visible and lab.menu,"save and return from the roster")
	reopen()
	flow._choose(11)
	key(KEY_1)
	key(KEY_ENTER)
	r = lab.campaign
	check(flow.modes.visible and r.survival.choices==cards and r.stock_rng.state==stock,"restore the same three choices")
	key(KEY_1)
	check(r.p.active(cards[0].id) and S.wave(r)==2 and not lab.tap,"a single action launches the new ship")
	key(KEY_ESCAPE)
	check(lab.halted and flow.builds.visible and flow.builds.factions==[cards[0].id] and r.p.layers[cards[0].id]==0,"pause shows zero-stack pacts")
	key(KEY_ESCAPE)
	check(not lab.halted and r.stock_rng.state==stock,"resume from the roster without changing the draw")
	sink()
	debrief()
	check(flow.modes.visible and r.rescues==2,"no automatic rescue")
	key(KEY_ENTER)
	check(r.rescues==1 and S.wave(r)==2 and not lab.duel.finished and r.p.active(cards[0].id),"retry keeps the pick")
	for wave in range(2,20):
		var sector := lab.sector
		if wave<=10: r.stock_rng.seed = 6 # Exercise the full rack using combat modules.
		check(S.wave(r)==wave and not lab.pilot and not flow.dock.visible,"continued flight %d"%wave)
		for i in sector.waves.size(): group()
		debrief()
		check(flow.modes.visible and r.survival.choices.size()==3 and r.survival.cleared(r)==wave,"stop at every reward %d"%wave)
		if wave==19:
			check(r.survival.bosses(r)==5,"first post-campaign boss")
			flow.modes.choose(flow.modes.actions.find(&"retire"))
			break
		if wave<=9:
			var pick := r.survival.choices[2]
			key(KEY_3)
			check(r.has(pick.id),"auto fit a combat module")
		elif wave==10:
			var gear := r.slots.duplicate(true)
			key(KEY_3)
			check(flow.modes.page==flow.modes.SWAP and r.slots==gear,"full rack requires a choice")
			key(KEY_ESCAPE)
			check(r.slots==gear and flow.modes.page==flow.modes.REWARD,"back does not spend the card")
			var id: int = r.survival.choices[2].id
			key(KEY_3)
			key(KEY_8)
			check(r.has(id) and S.wave(r)==11,"eighth slot can be traded")
		else: flow.modes.choose(flow.modes.actions.find(&"skip"))
	reopen()
	var saved := flow.session.profile(Mode.SURVIVAL)
	check(saved.progress.is_empty() and saved.records.size()==1 and saved.records[0].cleared==19,"bank a survival run")
	flow._choose(11)
	key(KEY_1)
	key(KEY_2)
	key(KEY_RIGHT)
	key(KEY_TAB)
	check(flow.records.visible and flow.records.mode==Mode.SURVIVAL and flow.records.section==1 and flow.records.current().build.slots==r.slots.slice(0,8),"inspect the final loadout without a campaign score tab")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)

func rush() -> void:
	flow._choose(11)
	key(KEY_3)
	key(KEY_ENTER)
	var first := lab.campaign.rush.order.duplicate()
	key(KEY_ESCAPE)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(lab.menu and not lab.campaign and flow.session.profile(Mode.RUSH).records.is_empty(),"save the opener without scoring a loss")
	reopen()
	flow._choose(11)
	key(KEY_3)
	key(KEY_2)
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	var run := lab.campaign
	check(run.rush.order==first and run.voyage.boss_key==first[0],"cancel overwrite and resume the same opener")
	var visited := []
	var armor := 100.0
	for i in 8:
		var d := lab.sector
		var boss := d.boss
		check(d.units.size()>=1 and d.waves.size()==1 and run.p.pieces.count(0)==18 and run.owners.is_empty(),"stock ship and one boss")
		if i<7:
			check(boss.core.k not in visited,"unique boss in a circuit")
			visited.append(boss.core.k)
		else: check(run.rush.circuit()==2 and is_equal_approx(d.voyage.hull_scale,1.30),"second circuit")
		check(is_equal_approx(d.voyage.hit_scale,1+0.10*i),"damage follows wins across saves and shuffles")
		check(d.armor==armor and d.intro==72,"no armor refill")
		var state := [d.shield,d.charge,d.pulse,d.protected_ticks,d.safe_ticks,lab.ship.fuel,lab.ship.energy,lab.ship.boost_cd,lab.ship.fire_cd]
		for tick in 72: lab.advance(Vector2.UP,Vector2.DOWN,true,X,true)
		check(lab.tick==0 and d.intro==0 and state==[d.shield,d.charge,d.pulse,d.protected_ticks,d.safe_ticks,lab.ship.fuel,lab.ship.energy,lab.ship.boost_cd,lab.ship.fire_cd],"presentation freezes combat time")
		if i==7: break
		d.armor = 16.685
		d.shield = 6
		d.safe_ticks = 0
		boss.interrupt(d,25,boss.core.p)
		check(is_equal_approx(d.shield,17) and d.armor==16.685,"stagger recovers shield, never armor")
		lab.ship.fuel = 26.5
		lab.ship.energy = 39
		lab.ship.fire_cd = 8
		lab.ship.boost_cd = 6
		d.pulse = 141
		group()
		armor = d.armor
		debrief()
		var modes := flow.modes
		var saved := flow.session.profile(Mode.RUSH)
		check(modes.visible and modes.page==modes.INTERVAL and run.rush.cleared==i+1 and saved.progress.get("stop")=="interval","a decision after each kill")
		if i in [0,6]:
			var order := run.rush.order.duplicate()
			var resources := run.transition.duplicate(true)
			var next := run.voyage.boss_key
			var stream := run.fleet_rng.state
			key(KEY_2)
			reopen()
			flow._choose(11)
			key(KEY_3)
			if modes.page!=modes.OPTIONS:
				check(false,"missing break on disk")
				return
			key(KEY_ENTER)
			run = lab.campaign
			check(run and run.rush.order==order and run.voyage.boss_key==next and run.fleet_rng.state==stream and run.transition==resources,"resume exactly the same opponent and resources")
		else: key(KEY_ENTER)
		check(not modes.visible and flow.session.profile(Mode.RUSH).progress.cleared==i+1,"retain the latest win during combat")
		if i==6:
			lab.duel.armor = 2
			reopen()
			flow.session.resume(Mode.RUSH)
			run = lab.campaign
			check(run.rush.circuit()==2 and flow.session.profile(Mode.RUSH).records.size()==1,"mid-fight reload keeps the streak on a single row")
		check(lab.ship.energy==run.transition.energy*100 and lab.duel.pulse==140 and lab.ship.fire_cd==7 and lab.ship.boost_cd==5 and lab.duel.protected_ticks==17,"precise handover")
		check(lab.duel.armor==16.685 and lab.ship.fuel==run.transition.fuel and lab.duel.shield==run.transition.shield,"no resource top-up")
	var final_boss := run.voyage.boss_key
	sink()
	debrief()
	var score := flow.session.profile(Mode.RUSH).records.duplicate(true)
	check(flow.modes.visible and score[0].cleared==7 and score[0].previous[0].order==visited,"seven wins survive the next shuffle")
	key(KEY_2)
	check(lab.campaign.rush.practice and lab.campaign.voyage.boss_key==final_boss and lab.campaign.rush.circuit()==2,"practice the lost fight on the same round")
	group()
	debrief()
	check(flow.modes.visible and flow.modes.victory,"one practice fight")
	reopen()
	check(flow.session.profile(Mode.RUSH).records==score and flow.session.profile(Mode.RUSH).progress.is_empty(),"practice excluded")
	flow.begin_rush()
	sink()
	debrief()
	reopen()
	flow._choose(11)
	key(KEY_3)
	key(KEY_2)
	key(KEY_DOWN)
	key(KEY_TAB)
	key(KEY_PAGEUP)
	key(KEY_PAGEDOWN)
	var reports := flow.records.list()
	check(flow.records.visible and reports.size()==2 and flow.records.current().cleared==7 and flow.records.page==1 and reports[0].best[V.NORMAL]==7,"a new loss leaves the previous streak accessible")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)

func bounty_turns() -> void:
	var crew := flow.coop
	crew.lab = lab
	crew.party = crew.Party.new()
	crew.party.self_id = 1
	var room := crew.party.room
	room.create("draft",1,"North",42)
	room.add(2,"South")
	room.s.wave = 4
	room.s.draft = {"turns":[1,2],"cursor":0,"cards":[{"taken":0}]}
	room._stage("module",10000)
	crew._transition()
	check(not crew.bounty_cue.visible,"no bounty reminder for module picks")
	room._stage("bounty",20000)
	crew._transition()
	check(crew.bounty_cue.visible and crew.bounty_cue.mouse_filter==Control.MOUSE_FILTER_IGNORE,"first bounty seat sees a nonblocking reminder")
	check(lab.audio.cues.ui_bounty.get_length()>0.5,"bounty chime loaded")
	crew.execute("pick 0")
	check(not crew.bounty_cue.visible and crew.preview==0 and not crew.pick_sent,"first input previews immediately without confirming")
	room.s.draft.turns = [2,1]
	room._stage("bounty",20000)
	crew._transition()
	check(not crew.bounty_cue.visible,"no reminder for another seat")
	room.s.draft.cursor = 1
	room._stage("bounty",20000)
	crew._transition()
	check(crew.bounty_cue.visible,"later bounty seat also gets the reminder")
	crew.bounty_cue._process(1.21)
	check(not crew.bounty_cue.visible and room.remaining()==20000,"reminder expires independently of room time")
	room.s.draft.cursor = 2
	room._stage("bounty",crew.Room.REVEAL_MS)
	crew._transition()
	check(not crew.bounty_cue.visible,"no reminder during the final reveal")
	crew.party = null
	crew.serial = -1

func wave_titles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var cue := flow.wave_cue
	flow.modes.levels(Mode.STANDARD,V.NORMAL)
	key(KEY_5)
	check(flow.modes.actions.size()==5 and flow.modes.selected==V.ACE and flow.modes.box(4).end.y<flow.modes.EXIT.position.y,"five manual levels fit above Back")
	flow.modes.hide()
	for mode: int in [Mode.STANDARD,Mode.AUTO]:
		cue.enter(V.new(15,rng,"R",null,0,0,{},V.HARD,mode),mode==Mode.AUTO)
		check(cue.label=="最终决战" and cue.detail.contains("15"),"final campaign launch retains the wave")
		var span := cue.clear_field("航程完成",true,false,V.new(15,rng,"R",null,0,0,{},V.HARD,mode))
		check(cue.auto_clear==(mode==Mode.AUTO) and cue.clearing and cue.visible,"auto finale only")
		cue._process(span-0.2)
		check(cue.visible and cue.age>0,"cue precedes the scorecard")
		cue._process(0.21)
		check(not cue.visible and not cue.auto_clear,"handoff to results")
		cue.enter(V.new(15,rng,"",null,4,0,{},V.HARD,mode),false)
		check(cue.label!="最终决战","endless boss is not a campaign finale")
	cue.enter(V.new(15,rng,"R",null,0,0,{},V.HARD,Mode.SURVIVAL),false)
	check(cue.label!="最终决战","expedition continues after wave fifteen")
	cue.finish()

func _ready() -> void:
	folder = "user://modes-test-"+Crypto.new().generate_random_bytes(10).hex_encode()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	add_child(lab)
	lab.audio.muted = true
	lab.set_process(false)
	lab.set_physics_process(false)
	flow = lab.flow
	lab.preferences.tutorial_seen = false
	flow.session.open(folder)
	bounty_turns()
	wave_titles()
	routes()
	voyage()
	survival()
	rush()
	check(flow.session.profile(Mode.AUTO).progress.wave==15 and flow.session.profile(Mode.AUTO).progress.stop=="won" and flow.session.profile(Mode.STANDARD).progress.wave==14,"separate manual, auto and survival checkpoints")
	flow._choose(0)
	check(flow.dock.visible and lab.campaign.run_id=="fourteenth" and not lab.pilot,"resume manual wave fourteen")
	flow.title()
	receipt()
	var names := PackedStringArray()
	for kind: int in Mode.values():
		for i in 2: names.append(flow.session.profile(kind).path(i))
	lab.queue_free()
	await get_tree().process_frame
	for path in names:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("ModeFlow checks: ",checks," failures: ",failures)
	get_tree().quit(failures)
