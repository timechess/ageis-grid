extends Node

const EffectText := preload("res://src/ui/EffectText.gd")
# Exercise the real canvas and hit targets at design resolution. By default
# no screenshots are written. An explicit scratch directory enables previews.
const Lab := preload("res://src/app/Game.gd")
const Run := Lab.Run
const S := Lab.Sector
const V := Run.Voyage
const Z := Vector2.ZERO
var lab := Lab.new()
var passed := 0
var faults := 0
var scratch := OS.get_environment("AGEIS_UI_QA")

func check(ok: bool, what: String) -> void:
	passed += 1
	if ok: return
	faults += 1
	if faults<12: push_error(what)

func paint(label: String) -> void:
	lab.flow.queue_redraw()
	lab.instruments.queue_redraw()
	lab.flow.dock.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)>0,"canvas "+label)
	if scratch.is_empty() or label.is_empty(): return
	var img := get_viewport().get_texture().get_image()
	img.resize(672,378,Image.INTERPOLATE_LANCZOS)
	check(img.save_png(scratch.path_join(label+".png"))==OK,"preview "+label)

func click(at: Vector2) -> void:
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.pressed = down
		e.button_index = MOUSE_BUTTON_LEFT
		lab.flow.handle(e)

func tap(target: String) -> void:
	var dock := lab.flow.dock
	for zone: Array in dock.zones:
		if zone[1]!=target: continue
		var pt: Vector2 = zone[0].get_center()
		if dock.key_at(pt)!=target: continue
		click(pt+dock.offset)
		return
	check(false,"missing interactive target "+target)

func offer_widths() -> void:
	var dock := lab.flow.dock
	var records := lab.flow.records
	var tags := PackedStringArray()
	for title: String in Run.P.NAMES: tags.append("+"+title)
	var dense := records.tag_layout(tags)
	for i in tags.size():
		var pos: Vector2 = dense.points[i]
		check(pos.y<=21 and pos.x+EffectText.text_width(tags[i],dense.size)<=489,"record emblem %d stays whole"%i)
	for t in 6:
		check(EffectText.text_width(Run.P.NAMES[t]+"  999 层",20)<=154,"maximum archived layers %d"%t)
	for i in range(1,Run.DATA.size()):
		var data: Dictionary = Run.DATA[i]
		check(EffectText.text_width(data.name,20)<=161,"%d: cargo name"%i)
		check(EffectText.text_width(data.name+" + "+Run.P.NAMES[0],20)<=313,"%d: badge recipient"%i)
		if data.tier not in [3,5,6]: continue
		var limit := dock.effect_text(0,543,422,data,false,20,true)
		check(limit<=664,"%d: reward text %.1f"%[i,limit])
		check(EffectText.text_width(EffectText.limits(data),18)<=422,"%d: reward limits"%i)
		check(EffectText.text_width(data.name,33)<=455,"%d: reward title"%i)
		for mask: int in (1<<data.tags.size()):
			var list := []
			for j: int in data.tags.size():
				if mask & (1<<j): list.append(data.tags[j])
			var line := dock.reward_affiliations(data.tags,list)
			check(EffectText.text_width(line,20)<=464,"%d: long affiliations (%d)"%[i,EffectText.text_width(line,20)])

	for kind in 3:
		var contract := V.Ordeals.new()
		for grade in 3:
			var choice := {"kind":kind,"percent":V.Ordeals.SIZE[kind][grade]}
			check(EffectText.text_width(contract.text(choice),25)<=470,"ordeal card copy fits")
		contract.history = [{"kind":kind}]
		contract.hull = 1.14
		contract.received = 0.86
		contract.power = 1.13
		check(EffectText.text_width(contract.summary(),17)<=354,"ordeal inspector fits, width %d"%EffectText.text_width(contract.summary(),17))

func prepare() -> Run:
	var r := Run.new()
	r.fleet_rng.seed = 610135
	r.stock_rng.seed = 700502
	r.tier = 6
	r.set_bans([1,2,3,8,13,16,14])
	return r

func play_through() -> void:
	var f := lab.flow
	var dock := f.dock
	f.title()
	await paint("title")
	f._choose(6)
	await paint("notes")
	check(f.updates and not f.hero.visible and f.notes_page==0,"show log")
	check(f.NOTES[0].version==ProjectSettings.get_setting("application/config/version"),"notes match current version")
	for entry: Dictionary in f.NOTES:
		check(entry.sections.size()==4 and entry.icons.size()==4,"four release highlights per version")
		check(Lab.L.EN.has(entry.title),"translated release title: "+entry.version)
		for line: String in entry.sections:
			check(not line.is_empty() and line.length()<=16 and Lab.L.EN.has(line),"short bilingual highlight: "+line)
	for prior in range(1,f.NOTES.size()):
		click(f.log_switch().get_center())
		if prior==1: await paint("prior_notes")
		check(f.updates and f.notes_page==prior and not f.hero.visible,"version %s remains accessible"%f.NOTES[prior].version)
	click(f.log_switch().get_center())
	check(f.updates and f.notes_page==0,"current version restored")
	click(f.log_close().get_center())
	check(not f.updates and f.hero.visible,"dismiss log")
	f.show_enemies()
	var enemies := f.enemies
	await paint("locked")
	check(not enemies.display.visible and not enemies.hits.has("tactics 1"),"unseen contacts hide the schematic and comparison")
	click(enemies.offset+enemies.hits["section 2"].get_center())
	await paint("")
	check(enemies.current=="K" and enemies.picture.material!=null and enemies.content_bottom==0,"undiscovered boss shows silhouette only")
	for key: String in V.Stats.ROWS: f.session.archive.discover(key)
	for chapter in 3:
		for i: int in enemies.SECTIONS[chapter].length():
			enemies.browse(chapter,i)
			var key: String = enemies.current
			var art_rect: Rect2 = enemies.FOOTPRINT[key]
			var small: Vector2 = art_rect.size*enemies.view_scale(key,true)
			var large: Vector2 = art_rect.size*enemies.view_scale(key,false)
			check(small.x<=176.1 and small.y<=112.1,"thumbnail fits above caption "+key)
			check(large.x<=502.1 and large.y<=502.1,"portrait fits scope "+key)
			for j: int in enemies.INFO[key].size():
				var body: String = enemies.INFO[key][j][1]
				var points: bool = chapter==2 and (j==1 or enemies.INFO[key][j][0].begins_with("第三相"))
				var lines := enemies.skill_lines(body,22 if j<2 else 20,points)
				if points:
					check(lines.size()>=body.count("。"),"one sentence per boss counter "+key)
				check(lines.size()>=body.count("。「")+1,"separate named moves "+key)
				for line in lines:
					check(not line.begins_with("」") and not line.ends_with("「") and line.count("「")==line.count("」"),"keep quoted attack together "+key)
			await paint("archive"+enemies.current if enemies.current in ["B","p","D","Y"] else "")
			check(enemies.picture.material==null and enemies.content_bottom>0 and enemies.content_bottom<998,"portrait and text %s > %d"%[key,enemies.content_bottom])
			if chapter<2:
				check(enemies.display.visible and enemies.content_bottom<702,"tactic diagram clears the text "+key)
				check(not enemies.Files.cue(key).is_empty(),"missing tactical cue "+key)
				if i==0:
					click(enemies.offset+enemies.hits["tactics 1"].get_center())
					await paint("compare" if chapter==1 else "")
					check(enemies.comparison and not enemies.display.visible,"switch to class comparison "+key)
					check(enemies.hits["unit 0"]==enemies.tile(0) and enemies.hits.has("compare 1"),"chart keeps separate list and graph targets "+key)
					click(enemies.offset+enemies.hits["compare 1"].get_center())
					await paint("")
					check(enemies.index==1 and enemies.comparison,"click comparison bar "+key)
					click(enemies.offset+enemies.tile(0).get_center())
					await paint("")
					check(enemies.current==key,"browse by name while comparing "+key)
					enemies.key_pressed(KEY_SPACE)
					enemies.queue_redraw()
					await paint("")
					check(not enemies.comparison and enemies.display.visible,"return to route "+key)
			else:
				check(not enemies.display.visible,"no schematic over boss skills "+key)
				check(EffectText.text_width(enemies.COUNTER[key],22)<544,"single line counter "+key)
				click(enemies.offset+enemies.hits["page 1"].get_center())
				await paint("archiveO" if enemies.current=="O" else "")
				check(enemies.page==1 and enemies.content_bottom<993,"phase text %s > %d"%[enemies.current,enemies.content_bottom])
	enemies.close()
	var book := f.book
	book.open(false)
	book.action("modules")
	book.flip(-1)
	await paint("certificate")
	var tags := {}
	for zone: Array in book.zones:
		if not zone[1].begins_with("tag "): continue
		var tag: int = zone[1].get_slice(" ",1).to_int()
		for other: Rect2 in tags.values(): check(not other.intersects(zone[0]),"transfer targets separated")
		tags[tag] = zone[0]
	check(tags.keys()==Run.new().transfer_pool(),"only potentially transferable pacts appear")
	if not tags.is_empty():
		click(book.offset+tags[Run.P.FLAME].get_center())
		check(not book.modules and book.faction==Run.P.FLAME,"open pact from transfer certificate")
	book.action("tag %d"%Run.P.FLAME)
	book.action("related")
	book.selected = book.items.back()
	book.flip(1)
	await paint("")
	check(book.items.size()<=book.PER_PAGE and book.selected==book.items.back(),"single-page scroll keeps the selected module")
	for zone: Array in book.zones:
		check(zone[1] not in ["prev","next"],"no inactive page controls for one filtered page")
	f.title()
	f.show_records()
	await paint("empty_records")
	f.records.close()
	f.title()
	var r := prepare()
	lab.campaign = r
	for i in 13:
		var n: int = [1,85,19,46,68,72,25,96,35,98,89,12,60][i]
		r.slots[i] = r.card(n)
		r.pool[n] -= 1
	r.rebuild()
	r.p.layers[0] = 260
	for w: int in [4,8]:
		r.wave = w
		check(r.burden.offer(r) and r.burden.accept(r,0),"early rewards")
		while r.pending.size(): r.choose(0)
	r.wave = 13
	f.rest()
	dock.arrival.finish()
	await paint("port")
	var contacts := 0
	for group: String in r.voyage.groups: contacts += group.length()
	check(dock.radar.visible and dock.radar.used==contacts,"one preview per scheduled ship")
	dock.pointer = Vector2(dock.radar.LEFT+65,540)
	await paint("intel")
	check(dock.radar.used==contacts+1 and dock.radar.contacts[contacts].preview==r.voyage.groups[0][0],"hover exposes only the selected target")
	dock.pointer = Vector2.ZERO
	dock.selected = 3
	await paint("receivers")
	check(not dock.radar.visible,"hide enemy art while inspecting gear")
	check(dock.receivers(46)=="赤线重工","live beneficiaries don't name inactive Volley")
	dock.selected = -1
	tap("launch")
	check(r.wave==14 and not dock.visible,"wave 14 launch")
	lab.waiting = false
	lab.duel.finished = true
	f._choose(0)
	for i in 80:
		if r.burden.choices.any(func(c: Dictionary) -> bool: return c.id==Run.TRANSFER): break
		r.burden.choices.clear()
		r.burden.offer(r)
	await paint("draft")
	check(dock.drafting and r.burden.choices.size()==3,"third draft")
	var index := -1
	for j in 3:
		if r.burden.choices[j].id==Run.TRANSFER: index = j
	check(index!=-1,"found credential fixture")
	if index<0: return
	tap("reward %d"%index)
	await paint("archive")
	check(dock.modal=="插件档案","inspect credential")
	dock.execute("close")
	await paint("")
	var target: int = r.burden.targets(r,index)[0]
	tap("claim %d"%index)
	await paint("target")
	check(dock.modal_open(),"select equipped card")
	tap("take %d"%target)
	dock.arrival.finish()
	await paint("lastport")
	check(r.burden.history.size()==3 and not dock.drafting and r.wave==15,"start last port")
	tap("launch")
	lab.waiting = false
	lab.duel.finished = true
	lab.duel.armor = 58.7
	lab.duel.shield = 19.6
	lab.ship.fuel = 34.7
	r.ledger.bosses = 4
	r.run_id = "test-e2e"
	for wave in range(1,16):
		var plan := V.new(wave,r.fleet_rng)
		plan.score_rate = (1.0 if wave<5 else (1.05 if wave<9 else (1.155 if wave<15 else r.burden.score_rate)))
		r.ledger.award(plan)
	f.session.finish(r,lab.duel,lab.ship)
	lab.feedback.finish_delay = 0
	await paint("victory")
	f._choose(0)
	await paint("fit")
	check(r.fitting and dock.visible and dock.ship.visible,"last fit")
	for zone: Array in dock.zones:
		var key: String = zone[1].get_slice(" ",0)
		check(key not in ["offer","up","lock","roll","sell","dispatch","ledger"],"market action in fit "+zone[1])
	tap("slot 0")
	await paint("fitpreview")
	tap("launch")
	check(r.endless and not dock.visible and r.rescues==0,"seal")
	lab.waiting = false
	lab.sector.intro = 0
	for i in 9: lab.advance(Z,Vector2.RIGHT,false,Z)
	await paint("onslaught")
	var d := lab.sector
	for i in 3:
		for u: S.Unit in d.units.duplicate(): d.kill(u)
		d.intro = 0
		lab.advance(Z,Vector2.RIGHT,false,Z)
	check(d.boss!=null and r.voyage.endless==4,"fourth wave boss")
	for tick in 292:
		d.protected_ticks = 83
		lab.advance(Z,Vector2.RIGHT,false,Z)
		if tick==156: await paint("reinforcement")
	check(d.units.size()>2,"adds on screen")
	await paint("mixed")
	d.ledger.damage(9876543,true)
	d.kill(d.boss.core)
	lab.advance(Z,Vector2.RIGHT,false,Z)
	check(d.finished and d.escorts()==0 and d.voyage.endless==4,"all escorts depart with the boss")
	await paint("overtime-finale")
	check(not dock.visible and lab.feedback.finish_delay>0,"endless finale renders without the picker")
	lab._process(lab.feedback.COLLAPSE_TIME)
	await paint("overtime")
	check(dock.visible and dock.drafting and r.burden.choices.size()==3,"three score, damage and stack options")
	tap("claim 2")
	d = lab.sector
	lab.waiting = false
	d.intro = 0
	check(d.voyage.endless==5 and r.burden.history.size()==4,"choice enters endless wave five")
	d.ledger.loss(2322.28,true)
	d.armor = 0.0
	lab.advance(Z,Vector2.RIGHT,false,Z)
	check(d.finished and lab.threat_layer.layer==0,"final damage lowers the enemy projectile layer")
	lab.feedback.finish_delay = 0
	await paint("result")
	check(f.exhausted() and not f.can_refit(),"end instead of rescue")
	f.title()
	f.show_records()
	var records := f.records
	await paint("clears")
	check(records.list().size()==1 and records.current().score==r.ledger.campaign_score,"clear archived before refit")
	for i in records.route.size():
		check(records.route[i].visible and records.route[i].preview==r.schedule[i],"boss route follows saved schedule %d"%i)
	check(not records.hits.has("select 0") and not records.hits.has("page 1"),"single clear has no false navigation")
	for j in range(1,4):
		click(records.offset+records.hits["panel %d"%j].get_center())
		await paint("review"+str(j))
		check(records.section==j,"read record panel %d"%j)
	click(records.offset+records.hits["page 1"].get_center())
	await paint("review15")
	check(records.page==1 and not records.hits.has("page 1") and records.hits.has("page -1"),"last seven waves")
	records.key_pressed(KEY_DOWN)
	records.key_pressed(KEY_PAGEDOWN)
	records.choose("panel 3")
	records.choose("mode 0")
	check(records.section==3 and records.page==1,"same record and repeated actions retain the last page")
	click(records.offset+records.hits["mode 1"].get_center())
	await paint("review_endless")
	check(records.extra and records.current().score==r.ledger.score and records.current().ended,"separate final endless record")
	records.close()
	for i in 7:
		var snapshot: Dictionary = f.session.archive.records[0].duplicate(true)
		snapshot.run_id = "independent-%d"%i
		snapshot.endless = {}
		snapshot.bosses = ["K","A","R","Y"]
		f.session.archive.records.append(snapshot)
	f.show_records()
	await paint("")
	click(records.offset+records.hits["select 6"].get_center())
	await paint("")
	check(records.selected==6 and records.hits.has("select 7"),"multiple pages of completed voyages")
	check(records.hits.has("select 0") and not records.hits.has("mode 1"),"last group links to previous clears only")
	check(records.route[3].preview=="Y","moving groups updates the selected finale")
	records.choose("panel 3")
	records.key_pressed(KEY_PAGEDOWN)
	records.key_pressed(KEY_TAB)
	check(records.page==1 and not records.extra,"no endless record cannot reset the current page")
	records.close()
	f.begin_voyage()
	f.bans.close(true)
	f.dock.arrival.finish()
	f.title()
	await paint("resume")
	f._choose(7)
	await paint("overwrite")
	check(f.session.prompt=="new","do not overwrite progress silently")
	f.session.decide(0)
	f.title()

func new_shapes() -> void:
	var f := lab.flow
	for key: String in ["A","R","Y"]:
		f.title()
		preload("res://tests/fixtures/BuildFixture.gd").launch(lab,V.Stats.BOSSES.find(key),0)
		lab.waiting = false
		var d := lab.sector
		d.intro = 0
		for i in 199:
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if i==57: await paint("portrait"+key)
		await paint("crown"+key)
		check(d.boss.regalia.casts==1,"visible signature "+key)
		d.kill(d.boss.core)
		lab.advance(Z,Vector2.RIGHT,false,Z)
		for j in 6:
			lab.feedback.advance_fx(0.08,lab.ship.pos)
			await RenderingServer.frame_post_draw
		check(d.finished,"finish "+key)
	for group: String in ["pcv","srS"]:
		f.title()
		f.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(13))
		lab.waiting = false
		var d := lab.sector
		var plan := V.new(13,d.fleet_rng)
		plan.groups = PackedStringArray([group])
		plan.total = plan.strength(group)
		d.setup(plan)
		d.intro = 0
		for u in d.units: u.cd = 75
		for i in 141:
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if i==43 or i==80: await paint("elite"+group+str(i))
		check(d.units.size()>=3,"elite formation "+group)

func range_display() -> void:
	lab.flow.title()
	var r := Run.new()
	r.wave = 5
	r.voyage = V.new(5,r.fleet_rng)
	r.voyage.groups = PackedStringArray(["SS"])
	r.voyage.total = r.voyage.strength("SS")
	for i in 3:
		var n: int = [24,106,81][i]
		r.slots[i] = r.card(n)
		r.pool[n] -= 1
	r.rebuild()
	r.leave()
	lab.campaign = r
	lab.flow.launch(lab.campaign.voyage)
	lab.waiting = false
	lab.manual = true
	lab.sector.intro = 0
	lab.ship.pos = Vector2(-450,0)
	lab.ship.vel = Vector2(340,0)
	lab.ship.gun = Vector2.RIGHT
	lab.ship.heading = Vector2.RIGHT
	lab.duel.shield = 0
	var u := lab.sector.units[0]
	u.p = Vector2(375,0)
	u.prev = u.p
	var round_info := {"start":lab.ship.pos,"dir":Vector2.RIGHT}
	lab.fx.guns.stamp(round_info)
	lab._sync(true)
	lab.ordnance.queue_redraw()
	await paint("guided")
	check(round_info.get("guide")==u,"guided gun tracks the selected ship")
	lab.manual = false
	lab.flow.title()

func _ready() -> void:
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	lab.audio.muted = true
	offer_widths()
	await play_through()
	await new_shapes()
	await range_display()
	lab.queue_free()
	await get_tree().process_frame
	print("Interface checks: ",passed," failures: ",faults)
	get_tree().quit(int(faults>0))
