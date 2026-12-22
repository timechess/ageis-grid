extends Node
const CampaignText := preload("res://src/ui/CampaignText.gd")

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
	for i: int in Run.DATA:
		var data: Dictionary = Run.DATA[i]
		check(EffectText.text_width(data.name,20)<=161,"%d: cargo name"%i)
		check(EffectText.text_width(data.name+" + "+Run.P.NAMES[0],20)<=313,"%d: badge recipient"%i)
		if data.tier not in [3,5,6]: continue
		var limit := dock.effect_text(0,543,422,i,false,20,true)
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
			check(EffectText.text_width(CampaignText.ordeal(choice),25)<=470,"ordeal card copy fits")
		contract.history = [{"kind":kind}]
		contract.hull = 1.14
		contract.received = 0.86
		contract.power = 1.13
		check(EffectText.text_width(CampaignText.summary(contract),17)<=354,"ordeal inspector fits, width %d"%EffectText.text_width(CampaignText.summary(contract),17))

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
	var notes: Variant = f.notes
	check(notes.visible and not f.hero.visible and notes.VERSION==ProjectSettings.get_setting("application/config/version"),"current release")
	var bilingual := true
	for item: Array in notes.HISTORY:
		bilingual = bilingual and Lab.L.EN.has(item[1]) and Lab.L.EN.has(item[2])
	check(bilingual,"all archived gameplay changes have English copy")
	click(notes.EXIT.get_center()+notes.offset)
	check(not notes.visible and f.hero.visible,"dismiss log")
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
		var n: int = [1,85,19,46,68,72,86,96,35,98,89,12,60][i]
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
	lab._process(lab.feedback.finish_delay)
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
	var shown_bosses := []
	for portrait in records.route:
		if portrait.visible: shown_bosses.append(portrait.preview)
	check(shown_bosses==r.schedule,"visible boss portraits match the saved schedule in order")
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

func strategy_key(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	lab.flow.handle(e)

func strategy_controls() -> void:
	const Sg := Run.Strategy
	var flow := lab.flow
	var b := flow.bans
	var dock := flow.dock
	var samples := {
		Sg.TRAIN:[2,[24,12,30]],Sg.RELAUNCH:[3,[3,33]],Sg.RETEST:[2,[16]],
		Sg.VETERANS:[2,[24,12]],Sg.MATCH:[2,[3,103,82]],Sg.FOCUS:[3,[24,12,30]],
		Sg.REQUISITION:[14,[24,12,30]],Sg.RELIEF:[4,[37,90,149,51,0,0,0,0,147]],
		Sg.REMOTE:[2,[37,3,90,149,15]],Sg.GRADUATE:[3,[90,149]],
		Sg.COPY:[5,[16,3,33,103,24,12,30,6,149,90,51]],Sg.PRISM:[3,[0,0,0,0,3]]}
	var original := Lab.L.english
	for lang: bool in [false,true]:
		Lab.L.english = lang
		for id in range(1,Sg.CARDS.size()):
			var card: Dictionary = Sg.CARDS[id]
			check(samples.has(id)==card.active,"all active strategies have input coverage")
			if lang:
				for source: String in [card.name,card.effect,card.upgrade,b.plans.note(id)]:
					check(source.is_empty() or Lab.L.t(source)!=source,"localized strategy %d"%id)
			flow.title()
			var r := Run.new()
			r.set_bans([0,1,4,6,10,12,13])
			r.mode = Run.Mode.AUTO
			r.stock_rng.seed = 580+id
			r.fleet_rng.seed = 35
			lab.campaign = r
			flow.session.start(r)
			flow.hero.hide()
			b.open(r)
			strategy_key(KEY_ENTER)
			check(b.visible and b.selecting and not r.defense,"strategy before defense")
			if id==13:
				var move := InputEventMouseMotion.new()
				move.position = b.plans.cell(id).get_center()+b.offset
				flow.handle(move)
				check(b.plans.hovered==id and b.plans.focus!=id,"hover previews without changing the selection")
				strategy_key(KEY_ENTER)
				check(b.plans.focus==id and b.selecting and not r.strategy and not r.defense,"Enter on another preview cannot commit the previous choice")
			click(b.plans.cell(id).get_center()+b.offset)
			check(b.plans.focus==id and not r.strategy and not r.defense,"highlight is not commitment")
			if id==Sg.TRAIN:
				strategy_key(KEY_TAB)
				check(not b.selecting,"view pool mid-pick")
				strategy_key(KEY_ENTER)
				check(b.selecting and b.plans.focus==id,"return to the same strategy")
			await paint("strategy_%d_%d"%[id,int(lang)] if id in [1,24] else "")
			click(b.plans.OK.get_center()+b.offset)
			dock.arrival.finish()
			check(not b.visible and dock.visible and r.strategy==id and r.defense==card.defense and r.wave==1,"first dock and selected defense %d"%id)
			if not card.active and id not in [2,19,21]: continue
			if card.active:
				r.tier = 6
				r.wave = samples[id][0]
				r.p.funds = 12
				var ids: Array = samples[id][1]
				for i in ids.size():
					if not ids[i]: continue
					r.slots[i] = r.card(ids[i])
					r.slots[i].sortie = r.wave-1
					r.slots[i].position = i
					r.pool[ids[i]] -= 1
				r.rebuild()
			await paint("")
			var rng := r.stock_rng.state
			var balance := r.p.funds
			var stock := r.pool.duplicate()
			tap("strategy")
			await paint("")
			check(dock.modal=="局前策略","flag opens dock strategy")
			if not card.active:
				strategy_key(KEY_ESCAPE)
				check(dock.modal.is_empty(),"close passive strategy")
				continue
			var options := r.actions.options()
			check(options.size()>0,"legal order %d"%id)
			if options.is_empty(): continue
			if id==Sg.TRAIN: strategy_key(KEY_RIGHT)
			else: tap("order_pick 0")
			await paint("")
			if id in dock.orders.DOUBLE:
				check(dock.orders.pick.is_empty() and dock.orders.first>=0,"second choice required")
				tap("order_pick 0")
				await paint("order_%d_%d"%[id,int(lang)])
			if id==Sg.COPY:
				tap("order_page 1")
				await paint("")
				check(dock.orders.pick.is_empty() and dock.orders.page==1,"page hides previous choice")
				tap("order_page -1")
				await paint("")
				tap("order_pick 0")
				await paint("")
			check(r.stock_rng.state==rng and stock==r.pool and balance==r.p.funds and dock.orders.pick==options[0],"preview preserves stock, credits and selection %d"%id)
			if id==Sg.REMOTE:
				check(Lab.L.t("余烬") in dock.orders.preview and Lab.L.t("连珠") in dock.orders.preview,"new partner preview names both active factions")
			if id==Sg.TRAIN: strategy_key(KEY_ENTER)
			else: tap("order_apply")
			await paint("")
			check(dock.modal.is_empty() and r.note.contains(Lab.L.t(card.name)),"apply on the real canvas %d"%id)
			check(r.p.funds==balance-int(id in [Sg.RETEST,Sg.PRISM,Sg.REQUISITION]),"only instant paid orders cost a credit")
			if id in Run.Orders.INSTANT or id==Sg.GRADUATE:
				check(not r.actions.available() and not r.use_strategy(options[0]),"no repeat after confirmation")
			else:
				check(r.actions.eligible()==options[0],"legal assignment retained")
				tap("strategy")
				await paint("")
				tap("order_clear")
				check(r.actions.assignment().is_empty() and dock.modal.is_empty(),"clear target")
	flow.title()
	Lab.L.english = original

func passage() -> void:
	var f := lab.flow
	var dock := f.dock
	var gate := f.gate
	var cue := f.wave_cue
	var was_steady := lab.steady
	var original := Lab.L.english
	Lab.L.english = false
	lab.manual = true
	lab.steady = false
	lab.set_process(false)
	f.rest(true)
	dock.arrival.finish()
	var r := lab.campaign
	r.slots[0] = r.card(1)
	r.rebuild()
	await paint("departure")
	dock.execute("launch")
	gate.set_process(false)
	cue.set_process(false)
	check(gate.mode==gate.LAUNCH and gate.previous and gate.hull==lab.hull,"departure carries the last dock frame and follows the pilot")
	check(cue.visible and cue.age<0 and not cue.clearing,"independent delayed battle crest")
	gate._process(0.38)
	cue._process(0.38)
	check(not gate.previous and cue.visible and cue.modulate.a>0.9,"scene changes before the crest fades")
	await paint("opening-crest")
	gate._process(0.38)
	check(not gate.visible and lab.hull.modulate.a==1 and cue.visible,"restore combat hull independently")
	cue._process(0.76)
	check(not cue.visible and cue.age+0.21<lab.sector.intro/60.0,"crest clears before first action")
	r.apply_layers(1,{0:3})
	r.uses[1] = 2
	lab.duel.finished = true
	lab._finish_combat()
	cue.set_process(false)
	check(cue.clearing and cue.visible and lab.feedback.finish_delay>0 and f.last_report.combat==3,"victory captures a local receipt")
	strategy_key(KEY_ESCAPE)
	check(not dock.visible and lab.duel.finished,"Escape cannot skip the unseen receipt")
	cue._process(0.5)
	await paint("victory-crest")
	cue._process(0.63)
	lab._process(lab.feedback.finish_delay+0.01)
	check(not cue.visible and gate.mode==gate.BLEND and lab.instruments.report.data==f.last_report,"crossfade into original solo receipt")
	gate.finish()
	await paint("solo-receipt")
	strategy_key(KEY_TAB)
	await paint("solo-sources")
	strategy_key(KEY_ENTER)
	dock.arrival.finish()
	gate.finish()
	await paint("dock-review")
	tap("receipt")
	await paint("previous-sources")
	check(dock.modal=="战斗回顾" and f.last_report.wave==1 and f.last_report.modules[0].total==2,"review survives next port, with trigger count")
	strategy_key(KEY_ESCAPE)
	check(dock.visible and not dock.modal_open(),"review closes without leaving port")
	f.title()
	check(not f.last_report and not cue.visible,"no previous-run receipt or crest")
	for mode: int in [Run.Mode.STANDARD,Run.Mode.AUTO]:
		r.mode = mode
		r.wave = 14
		check(f.Report.shown(r,false),"earlier boss defeat still reports combat stacks")
		r.wave = 15
		check(f.Report.shown(r,true) and not f.Report.shown(r,false),"only the final defeat omits the stack breakdown")
	var extra := V.new(15,r.fleet_rng,"",null,2)
	cue.enter(extra,false,true)
	check(cue.compact and cue.label=="本波肃清" and cue.duration<52.0/60 and cue.detail.contains("02"),"continuous endless combines the clear and the next wave")
	cue.enter(extra,true)
	check(cue.steady and cue.duration-cue.age<52.0/60,"resumed endless reveal fits a short formation")
	cue.enter(V.new(15,r.fleet_rng,"",null,4,0,{},V.NORMAL,V.Mode.SURVIVAL),false)
	check(cue.detail.begins_with("第 19 波") and cue.tint==cue.Chart.GOLD,"expedition continues numbering through endless bosses")
	cue.enter(V.new(4,r.fleet_rng,"D",null,0,0,{},V.NORMAL,V.Mode.RUSH),false)
	check(cue.label=="首领战" and cue.detail=="衔尾天龙","practice names the target instead of the campaign wave")
	Lab.L.english = true
	var finale := cue.clear_field("首领击破",true,false)
	check(cue.label=="Boss defeated" and roundi(finale*1000)==f.coop.Room.BREAK_MS,"boss crest and standings agree on timing in both modes")
	var lane := cue.clear_field("防区肃清",false,false)
	check(cue.label=="Lane clear" and roundi(lane*1000)<f.coop.Room.INTRO_MS,"show the last lane clear before control transfers")
	cue.finish()
	lab.steady = was_steady
	Lab.L.english = original
	lab.manual = false
	lab.set_process(true)

func crew_controls() -> void:
	var f := lab.flow
	var ui := f.coop
	var dock := f.dock
	f.title()
	f.hero.hide()
	ui.lab = lab
	ui._fields(false)
	ui.party = ui.Party.new()
	var room := ui.party.room
	room.create("test",1,"North",546)
	room.add(2,"South")
	for id: int in room.s.order: room.apply(id,room.s.seq,1,"ready",[true])
	room.apply(1,room.s.seq,2,"start",[])
	while room.strategy_turn():
		var id := room.strategy_turn()
		room.apply(id,room.s.seq,room.s.pilots[id].ack+1,"strategy",[id])
	ui.party.self_id = 1
	ui.party.serial = 20
	ui.show()
	ui.set_process(false)
	ui._transition()
	dock.arrival.finish()
	var r := lab.campaign
	r.slots[0] = r.card(1)
	r.rebuild()
	room.now = room.due-10001
	ui._port_clock()
	check(not f.gate.visible,"no port warning before ten seconds")
	room.now += 1
	ui._port_clock()
	check(f.gate.mode==f.gate.PORT and not ui.port_locked(),"warning still permits shopping")
	ui.queue_redraw()
	await paint("warning")
	var press := InputEventMouseButton.new()
	press.position = dock.offset+dock.slot_rect(0).get_center()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	f.handle(press)
	var drag := InputEventMouseMotion.new()
	drag.position = dock.offset+dock.slot_rect(8).get_center()
	f.handle(drag)
	check(dock.drag_from==0,"begin fitting before seal")
	room.now = room.due-1000
	press.pressed = false
	press.position = drag.position
	f.handle(press)
	ui._port_clock()
	check(ui.port_locked() and not dock.pressed and dock.drag_from==-1 and r.at(0)==1,"a release at exactly one second cannot move a module")
	var funds := r.p.funds
	var frozen := r.frozen
	strategy_key(KEY_ESCAPE)
	strategy_key(KEY_R)
	dock.execute("lock")
	dock.execute("strategy")
	ui.toggle_ready()
	check(r.p.funds==funds and r.frozen==frozen and not room.s.pilots[1].ready and not dock.modal_open() and not f.builds.visible,"seal applies to keys, strategy, shop and ready")
	room.now = room.due-235
	ui._port_clock()
	ui.queue_redraw()
	await paint("shop-closed")
	room.step(room.due)
	ui._transition()
	ui._port_clock()
	check(not f.gate.visible and not ui.port_locked() and not dock.visible,"release the seal on launch")
	r.apply_layers(1,{0:3})
	r.uses[1] = 2
	room._resolve("clear")
	ui._transition()
	ui.queue_redraw()
	await paint("crew-results")
	check(ui.receipt and ui.receipt.combat==3 and ui.receipt.modules[0].total==2,"timed out lane still gets a receipt")
	room._port()
	ui._transition()
	dock.arrival.finish()
	ui.queue_redraw()
	await paint("crew-dock")
	tap("receipt")
	check(dock.modal=="战斗回顾","time-limited team result can be reopened at port")
	strategy_key(KEY_ESCAPE)
	dock.hide()
	room.s.wave = 4
	for kind: String in ["module","bounty"]:
		room._draft(kind)
		room.s.draft.turns.assign([1,2])
		ui._transition()
		ui.queue_redraw()
		await paint("choose-"+kind)
		var first: Rect2 = ui.zones["pick 0"]
		click(first.get_center()+ui.offset)
		check(ui.preview==0 and not ui.pick_sent and room.s.draft.cursor==0,"initial click only inspects "+kind)
		var hover := InputEventMouseMotion.new()
		hover.position = ui.offset+ui.zones["pick 1"].get_center()
		f.handle(hover)
		check(ui.preview==0,"hover does not replace detail")
		strategy_key(KEY_2)
		check(ui.preview==1 and not ui.pick_sent and room.s.draft.cursor==0,"change the preview without committing "+kind)
		await paint("inspect-"+kind)
		if kind=="module": click(hover.position)
		else: strategy_key(KEY_ENTER)
		check(ui.pick_sent and room.s.draft.cursor==1 and room.s.draft.cards[1].taken==1,"second action confirms "+kind)
		ui._transition()
		ui.queue_redraw()
		await paint("claimed-"+kind)
		check(ui.preview==-1 and not ui.pick_sent,"reset the preview on turn change")
		ui.execute("inspect 1")
		ui.execute("inspect 1")
		check(ui.preview==1 and not ui.pick_sent and room.current_pick()==2,"taken cards remain readable outside your turn")
		room.step(room.due)
		ui._transition()
		check(room.s.draft.cursor==2 and not ui.pick_sent and ui.preview==-1,"expiry discards local preview")
	# A personal result may already be visible before the last ship falls.
	check(ui.receipt!=null and f.last_report!=null,"a prior receipt survives into port")
	room.s.wave = 14
	room._port()
	room._launch()
	r.wave = 15
	room._resolve("boss_lost")
	ui._transition()
	ui.queue_redraw()
	await paint("final-loss")
	check(not ui.receipt and not f.last_report and not ui.defeating and ui.zones.has("exit"),"final defeat shows standings without stacks or a clear animation")
	ui.defeating = true
	strategy_key(KEY_ESCAPE)
	check(ui.visible and ui.party and not ui.party.closing,"Escape during the final collapse cannot dismiss unread standings")
	ui.defeating = false
	ui.party = null
	ui.hide()
	ui.receipt = null
	f.title()

func _ready() -> void:
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	lab.audio.muted = true
	offer_widths()
	await play_through()
	await new_shapes()
	await range_display()
	await strategy_controls()
	await passage()
	await crew_controls()
	lab.queue_free()
	await get_tree().process_frame
	print("Interface checks: ",passed," failures: ",faults)
	get_tree().quit(int(faults>0))
