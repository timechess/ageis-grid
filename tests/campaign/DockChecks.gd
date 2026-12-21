extends Node

const EffectText := preload("res://src/ui/EffectText.gd")
const Book := preload("res://src/ui/Handbook.gd")
const Bans := preload("res://src/ui/BanPanel.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
var lab := Lab.new()
var failures := 0
var count := 0

func check(ok: bool, msg: String) -> void:
	count += 1
	if not ok:
		push_error(msg)
		failures += 1

func snap(_id: String) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw

func mouse(ui: Control, pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = pos+ui.offset
	ui.handle(event)

func drag(ui: Control, a: Vector2,b: Vector2) -> void:
	mouse(ui,a,true)
	var motion := InputEventMouseMotion.new()
	motion.position = b+ui.offset
	ui.handle(motion)
	check(ui.drag_from>=0 and ui.inspect_slot()==ui.drag_from,"drag keeps inspector on the carried card")
	mouse(ui,b,false)
	check(ui.drag_from<0 and ui.inspect_slot()==ui.selected,"drop restores inspection")

func combinations(start: int, stop: int, size_: int) -> Array:
	if not size_: return [[]]
	var groups := []
	for first in range(start,stop-size_+1):
		for rest: Array in combinations(first+1,stop,size_-1):
			groups.append([first]+rest)
	return groups

func check_advice() -> void:
	var invalid := 0
	var cases := 0
	var largest := 0
	# Every legal ban set, including the densest lists of pure minor modules.
	var minors := combinations(6,18,4)
	for major: Array in combinations(0,6,3):
		for minor: Array in minors:
			var r := Run.new()
			r.set_bans(major+minor)
			cases += 1
			for n in range(1,Run.DATA.size()):
				var tags: Array = Run.DATA[n].tags
				var valid: bool = n==Run.TRANSFER or (tags[0] not in major if tags[0]<6 else tags.any(func(t: int) -> bool: return t not in minor))
				if valid!=(n not in r.blocked) or (valid and r.available_tags(n)!=tags): invalid += 1
			for t in r.bans:
				var count_: int = r.excluded[t].size()
				if t<6 and count_!=(11 if t==Run.P.ETCH else 12): invalid += 1
				if t>=6: largest = maxi(largest,count_)
	check(cases==9900 and not invalid,"whole-card supply for all 9900 ban sets")
	check(411.0/12>=34 and largest<=12 and 360.0/largest>=30,"ban panel fits the largest list at readable spacing")
	for n in range(1,Run.DATA.size()):
		check(Bans.FONT.get_string_size(Run.DATA[n].name,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<=110,"banned item label %d"%n)

func check_bans() -> void:
	var example := Run.new()
	example.set_bans([1,4,5,6,7,8,16])
	check(2 in example.blocked and 2 in example.excluded[1],"major ban overrides an open minor")
	check(103 not in example.blocked and example.available_tags(103)==[2,7,10],"all remaining tags survive")
	check(83 in example.blocked and 83 in example.excluded[7] and 83 in example.excluded[16],"all-minor card with no open tags")
	check(example.available_tags(25)==[8,10],"pure minor keeps restricted tag when another remains open")
	check(4 in example.blocked and example.available_tags(10)==[3,9,11],"minor-only order is banned but an open Etch chassis remains available")
	check(11 in example.excluded[4],"major alone blocked")
	check(example.available_tags(85)==[0,6] and 13 not in example.blocked,"major permits its only minor")
	var stock := example.faction_stock(8)
	check(25 in stock[Run.DATA[25].tier-1] and 121 not in stock[5],"restricted secondary keeps dual-tag stock but not transfers")
	example.pool[85] = 0
	check(85 not in example.faction_stock(0)[Run.DATA[85].tier-1] and 121 in example.faction_stock(0)[5],"exhausted models drop out, allowed random transfer is listed")
	example.offers.append(85)
	check(85 in example.faction_stock(0)[Run.DATA[85].tier-1],"the shelf can return its last copy")
	for i in 4: example.slots[i] = example.card([49,85,1,2][i])
	example.rebuild()
	example.award(49)
	check(example.p.pieces[1]==0 and example.p.advanced(6) and example.p.layers[6]==3,"restricted minor counts, promotes, gains its printed layers")
	# MarketChecks covers all 9,900 ban sets. Exercise one live roll and
	# representative thin, broad and mixed shelves across the six ranks.
	for bans: Array in [[],[2,4,5,7,8,10,11],[0,1,2,6,8,13,15],[3,4,5,7,11,12,14],[2,3,4,8,9,16,17]]:
		var run := Run.new()
		run.stock_rng.seed = 739
		if bans.is_empty(): run.roll_bans()
		else: run.set_bans(bans)
		var initial := run.bans.duplicate()
		check(initial.size()==7 and initial[2]<6 and initial[3]>=6 and run.excluded.size()==7,"ban counts")
		var invalid := 0
		for n in range(1,Run.DATA.size()):
			var tags: Array = Run.DATA[n].tags
			var allowed: bool = n==Run.TRANSFER or (tags[0] not in initial if tags[0]<6 else tags.any(func(t: int) -> bool: return t not in initial))
			if (n not in run.blocked)!=allowed: invalid += 1
		check(invalid==0,"eligibility")
		for tier in range(1,7):
			run.tier = tier
			run.enter()
			check(run.bans==initial and run.offers.size()>=4 and 0 not in run.offers,"same bans and full shop")
			run.orders.append_array(run.blocked.keys())
			run.refill(true)
			check(run.common(run.offers,run.blocked.keys()).is_empty(),"restock and order exclusions")
			run.discover()
			check(run.pending.size()==1 and run.pending[0].choices.size()==3 and run.common(run.pending[0].choices,run.blocked.keys()).is_empty(),"discovery exclusions")
			while run.pending.size(): run.choose(0)

func check_pact_lines(ui: Control) -> void:
	var units := RegEx.create_from_string(r"[+×]? *[0-9]+(?:\.[0-9]+)?(?:%| *(?:点/秒|[秒层点发段次枚件种倍]))?|Shift")
	for level: int in [0,25,250,999]:
		for t in 18:
			var p := Run.P.new()
			p.layers[t] = level
			p.pieces[t] = Run.P.FIRST[t]
			p.compile_stats()
			for body: String in ui.Effects.describe(p,t):
				if body.is_empty(): continue
				for width: int in [681,710]:
					var sz := Book.pact_font(body) if width==681 else 24
					var lines: PackedStringArray = EffectText.effect_lines(body,width,sz)
					var valid := "".join(lines).replace(" ","")==body.replace(" ","")
					if width==681 and ceili(ui.FONT.get_height(sz))*lines.size()>164: valid = false
					var cursor := 0
					var matches := units.search_all(body)
					for line in lines:
						if EffectText.text_width(line,sz)>width or line[0] in "，。；：）%": valid = false
						cursor = body.find(line,cursor)+line.length()
						for token in matches:
							if token.get_start()<cursor and cursor<token.get_end(): valid = false
					check(valid,"pact %d at %d layers, width %d: %s"%[t,level,width,lines])

func check_etch_preview(ui: Control) -> void:
	var p := Run.P.new()
	check(ui.Effects.etch_readout(p).is_empty(),"no preview until etching activates")
	p.pieces[p.ETCH] = 6
	p.layers[p.ETCH] = 350
	p.compile_stats()
	check(ui.Effects.etch_readout(p)=="10 层刻痕    每次 237    每秒 474","unmodified ten stacks")
	p.lens_rank = 1
	p.compile_stats()
	check(ui.Effects.etch_readout(p)=="14 层刻痕    每次 401    每秒 802","lens extends the cap and increases damage")
	p.lens_rank = 2
	p.pieces[p.AIM] = 2
	p.layers[p.AIM] = 60
	p.pieces[p.SOLO] = 1
	p.layers[p.ETCH] = 999
	p.compile_stats()
	var text: String = ui.Effects.etch_readout(p)
	check(text.begins_with("16 层刻痕") and EffectText.text_width(text,22)<870,"max lens cap and width")

func _ready() -> void:
	check_bans()
	check_advice()
	# A player comparing ranks should be able to read either effect on its own.
	var digits := RegEx.create_from_string("[0-9]+(?:\\.[0-9]+)?")
	seed(45)
	add_child(lab)
	lab.audio.muted = true
	lab.set_physics_process(false)
	var f := lab.flow
	f.rest(true)
	var ui := f.dock
	check_pact_lines(ui)
	check_etch_preview(ui)
	var r := lab.campaign
	check(ui.arrival.visible and ui.arrival.funds==r.p.funds,"initial arrival")
	check(ui.ship.get_script()==f.hero.get_script() and ui.ship.showroom,"dock uses the detailed menu starfighter")
	var mooring := ui.PortFX.CENTER+Vector2(0,8)
	var span := ui.ship.scale*Vector2(46,46)
	check(mooring.x-span.x>ui.slot_rect(1).end.x and mooring.x+span.x<ui.slot_rect(2).position.x,"wing tips clear both pairs of mounts")
	check(mooring.y-span.y>95 and mooring.y+span.y<445,"hull fits between the header and hold")
	for i in 18:
		var socket := ui.slot_rect(i)
		for j in i: check(not socket.intersects(ui.slot_rect(j)),"mounts have independent hit targets")
		for count_: int in [4,5,6]:
			for col in count_:
				check(not socket.intersects(ui.offer_rect(col,count_)),"working across the supply rail must not trigger refits")
	ui.arrival.finish()
	await snap("open")
	var statement := Run.new()
	ui.r = statement
	for name_: String in ["拨款","利息","本金","出售","分红","苦难奖励"]: statement.credit(name_,2)
	for n: int in [8,14,26,40]: statement.cash(n,2)
	statement.p.funds += 3
	statement.pay(7)
	var sources := ui.income_sources()
	check(sources.size()==11 and sources["本轮分红"]==3 and sources["分红"]==2,"separate carried and current dividends")
	check(statement.income.size()==10 and statement.p.funds==16,"reading a receipt must not change the budget")
	for t in Run.P.NAMES.size():
		check(EffectText.text_width(Run.P.NAMES[t]+" +999",20)<=175,"layer receipt width %d"%t)
	for n: int in ui.DIRECTED:
		var protocol: Dictionary = Run.DATA[n]
		check(ui.unavailable(n)=="未持有","absent protocol %d"%n)
		for body: String in [protocol.normal,protocol.elite]:
			check(EffectText.effect_lines(body,704,21).size()<=3,"dispatch effect height %d"%n)
		var pos := 10
		statement.rolls = 1
		statement.slots[pos] = statement.card(n)
		statement.rebuild()
		check(ui.unavailable(n).is_empty(),"enabled protocol %d"%n)
		statement.uses[n] = protocol.cap
		if n==73:
			check(ui.unavailable(n).is_empty() and not statement.eligible_economy(n),"can edit the next order without refreshing this dock's allowance")
			check("下港" in ui.Forecast.dispatch_status(statement,n),"the assignment is marked for the next visit")
			statement.wave = 15
			check(not ui.unavailable(n).is_empty(),"no future orders at the final dock")
			statement.wave = 0
		elif n==28: check(ui.unavailable(n).is_empty(),"a second legacy order can still be used")
		else: check(not ui.unavailable(n).is_empty(),"spent protocol %d"%n)
		statement.rolls = 0
		statement.uses.clear()
		statement.slots[pos] = {}
		statement.rebuild()
	ui.r = r
	for ids: Array in [[38,36,29],[85,86,87,88],[85,86,87,88,89]]:
		r.pending.append({"type":0 if ids.size()==3 else 9,"choices":ids,"left":1})
		ui.queue_redraw()
		await snap("choices%d"%ids.size())
		r.pending.clear()
	ui.queue_redraw()
	var missing := ""
	var chs := "全部收起未激活当前效果再次点击购买拖动货舱插件装入舰体首档效果"
	# Baseline clearance depends only on font size, not card, locale or count.
	for sz in range(16,26):
		check(ui.choice_baseline(sz)-ui.FONT.get_ascent(sz)>=ui.CHOICE_BADGE_Y+ui.CHOICE_BADGE_SIZE+20,"badge gap at %d pt"%sz)
	check(ui.choice_hit(0,1).size==ui.choice_hit(0,2).size and ui.choice_inset(1)==ui.choice_inset(2),"single and paired choices share a width")
	for id in range(1,Run.DATA.size()):
		var d: Dictionary = Run.DATA[id]
		chs += d.brief+d.normal+d.elite+EffectText.rule_text(d)+EffectText.limits(d)
		var glossary := EffectText.terms(d)
		check(glossary.size()<=4,"module glossary rows %d"%id)
		check(EffectText.text_width(EffectText.limits(d),21)<=352,"dock limit fits %d"%id)
		if id==28:
			check(d.tier==4 and d.instant and "普通插件" in d.normal and "货舱" in d.normal,"Recast is an instant ordinary-model purchase")
		elif id==42:
			check("两件" in d.normal and "全部" in d.elite,"Second Look grants multiple claims")
		elif id==59:
			check("直接随机" in d.normal and "两件" in d.elite,"Cradle explicitly distinguishes random and choice")
		else:
			check(digits.sub(d.normal,"#",true)==digits.sub(d.elite,"#",true),"both ranks use the complete effect %d"%id)
		check(EffectText.effect_lines(EffectText.rule_text(d),680,22).size()<=3,"limitations fit %d"%id)
		check(EffectText.effect_lines(d.story,675,19).size()<=2,"logbook text fits %d"%id)
		check(not d.normal.is_empty() and not d.elite.is_empty(),"effect and upgrade %d"%id)
		check(not d.brief.is_empty() and d.brief!=d.normal and d.brief!=d.elite,"separate shelf copy %d"%id)
		check((d.has("target") or id==125)==("叠层" in d.brief or "成长" in d.brief),"stacking summary %d"%id)
		for width: int in [156,193,248]:
			var face := EffectText.face_lines(id,width)
			var ok: bool = face.font>=19 and face.lines.size()<=2
			var bottom: int = face.top+(face.lines.size()-1)*face.pitch
			if face.top-ui.FONT.get_ascent(face.font)<325 or bottom+ui.FONT.get_descent(face.font)>410: ok = false
			if "".join(face.lines)!=d.brief.replace("\n",""): ok = false
			for line: String in face.lines:
				if line=="" or EffectText.text_width(line,face.font)>width: ok = false
			check(ok,"market width %d card %d at %d pt %s"%[width,id,face.font,face.lines])
		check(EffectText.text_width(EffectText.limits(d),16)<=166,"limit number %d"%id)
		for elite: bool in [false,true]:
			check(ui.effect_text(0,383,354,d,elite,19,true)-36+ui.FONT.get_descent(19)<493-ui.FONT.get_ascent(18),"inspector %d"%id)
			check(ui.effect_text(0,579,354,d,elite,19,true)-36+ui.FONT.get_descent(19)<682-ui.FONT.get_ascent(17),"compare %d"%id)
			var body: String = d.elite if elite else d.normal
			check(EffectText.effect_lines(body,680,23).size()<=3 and EffectText.effect_lines(body,815,22).size()<=3,"handbook and inventory %d"%id)
			check(ui.effect_text(0,0,970,d,elite,23,true)<=200,"archive %d"%id)
		for cols in range(2,6):
			var span_x := ui.choice_hit(0,cols).size.x-2*ui.choice_inset(cols)
			for english: bool in [false,true]:
				Lab.L.english = english
				var sz := ui.choice_size(cols,d)
				var baseline := ui.choice_baseline(sz)
				var end := ui.effect_text(0,baseline,span_x,d,false,sz,true)
				check(end-sz-17+ui.FONT.get_descent(sz)<=684,"choice %d columns %d EN %s"%[id,cols,english])
			Lab.L.english = false
	for term: String in EffectText.TERMS:
		check(EffectText.text_width(term,19)<99 and EffectText.text_width(EffectText.TERMS[term],19)<=580,"module glossary fits "+term)
	for t in 18:
		var demo := Run.P.new()
		demo.pieces[t] = Run.P.FIRST[t]
		demo.layers[t] = 250
		demo.compile_stats()
		var text := ui.Effects.describe(demo,t)
		chs += text[0]+text[1]
		check("{" not in text[0]+text[1] and not text[0].is_empty() and bool(Run.P.SECOND[t])==(not text[1].is_empty()),"effect tiers %d"%t)
		if t==0: check("111.2%" in text[0] and "308.2%" in text[0] and "75%" in text[0] and "5 点" in text[1] and "冷却" in text[1],"heat tiers")
		if t==3: check("13.2" in text[0] and "17.16" in text[1],"etch tiers")
		if t==16: check("4 层" in text[0],"share gift")
	for ch in chs:
		if ch.strip_edges()!="" and not ui.FONT.has_char(ch.unicode_at(0)) and ch not in missing: missing += ch
	check(missing=="","missing glyphs: "+missing)
	ui.execute("all")
	check(ui.faction_order().size()==18,"all factions")
	await snap("all")
	ui.execute("all")
	check(r.wave==1 and r.p.funds==4 and r.offers.size()==4,"initial")
	# This interaction specifically exercises a draggable module.
	r.replace_offer(0,1)
	if DisplayServer.get_name()=="headless":
		ui.zones = [[ui.offer_rect(0,4),"offer 0"],[ui.offer_rect(1,4),"offer 1"]]
	for pt: Vector2 in [ui.offer_rect(1,4).get_center(),ui.offer_rect(0,4).get_center()]:
		mouse(ui,pt,true)
		mouse(ui,pt,false)
	check(r.p.funds==4 and r.at(8)==0 and ui.armed_id==r.offers[0],"preview only")
	await snap("preview")
	mouse(ui,ui.offer_center(0,4),true)
	mouse(ui,ui.offer_center(0,4),false)
	if r.pending.size(): ui.execute("choice 0")
	check(r.at(8)>0 and r.offers[0]==0,"second click buys")
	ui.execute("slot 8")
	ui.execute("slot 0")
	check(r.at(8)>0 and not r.at(0),"slot clicks never move items")
	var dest := 0
	if DisplayServer.get_name()=="headless":
		ui.zones = [[ui.slot_rect(8),"slot 8"],[ui.slot_rect(dest),"slot %d"%dest]]
	var target := ui.slot_rect(dest).get_center()
	drag(ui,ui.slot_rect(8).get_center(),Vector2(10,10))
	check(r.at(8)>0,"cancel drag")
	drag(ui,ui.slot_rect(8).get_center(),target)
	check(r.space()==8 and r.at(dest)>0,"drag equip")
	await snap("partial")
	ui.execute("offer 1")
	ui.execute("roll")
	check(ui.armed_id==0 and ui.offer==-1,"refresh cancels purchase")
	ui.execute("offer 1")
	check(ui.armed_id>0 and r.at(8)==0,"refreshed stock needs confirmation")
	ui.execute("launch")
	check(lab.fx!=null and lab.stage_id==1,"launch")
	for i in 240: lab.advance(Z,R,true,Z)
	for u in lab.sector.units: lab.sector.kill(u)
	lab.advance(Z,R,false,Z)
	for u in lab.sector.units: lab.sector.kill(u)
	for i in 75: lab.advance(Z,R,false,Z)
	check(lab.duel.finished,"clear")
	f._choose(0)
	check(ui.arrival.visible and ui.arrival.funds==r.p.funds,"next arrival")
	ui.arrival._process(2.0)
	check(not ui.arrival.visible,"automatic transition")
	check(ui.visible and r.wave==2,"return")
	# A merge can finish in a fitted slot even if the other card is in cargo.
	ui.r = Run.new()
	ui.drag_from = 17
	for n in range(1,Run.DATA.size()):
		ui.r.slots[17] = ui.r.card(n)
		if n in Run.EFFECT_SLOT:
			check(ui.placement()==Run.EFFECT_SLOT[n] and Run.DATA[n].normal.begins_with("装在"+Run.PART[ui.placement()]+"位"),"placement advice for "+Run.DATA[n].name)
		else:
			check(ui.placement()==-1 and not Run.DATA[n].normal.begins_with("装在"),"no implied fitting restriction for "+Run.DATA[n].name)
	ui.drag_from = -1
	ui.r = r
	r.replace_offer(0,1)
	r.slots[0] = r.card(1)
	r.slots[8] = r.card(1)
	r.rebuild()
	ui.execute("offer 0")
	check(ui.delivery_slot()==0 and ui.placement()==-1,"unrestricted triple shows merge destination only")
	ui.execute("offer 0")
	check(r.triples==1 and ui.promotion_slot==0 and ui.lights.promoted==ui.slot_rect(0) and ui.lights.reveal==0,"mark the precise merged slot")
	check(not r.pending.is_empty() and r.slots[0].elite,"show discovery before the new elite")
	ui.lights.hide()
	ui.lights._process(1.5)
	check(ui.lights.reveal==0,"do not play the reveal behind discovery")
	if r.pending.size():
		var chosen: int = r.pending.front().choices[0]
		var key := InputEventKey.new()
		key.pressed = true
		ui.pointer = Vector2.ZERO
		key.keycode = KEY_ENTER
		ui.handle(key)
		check(ui.keyboard_choice==-1 and r.pending.size()==1,"an unprimed Enter never claims a reward")
		key.keycode = KEY_LEFT
		ui.handle(key)
		check(ui.keyboard_choice==2 and r.pending.size()==1,"left previews the last item without submitting")
		key.keycode = KEY_RIGHT
		ui.handle(key)
		check(ui.keyboard_choice==0 and r.pending.size()==1,"right wraps across the recovery bay")
		key.keycode = KEY_ENTER
		ui.handle(key)
		check(ui.keyboard_choice==-1 and not r.pending.size(),"confirm once and release the keyboard selector")
		check(r.at(8)==chosen and ui.lights.delivered==ui.slot_rect(8) and ui.lights.delivery_time==0,"trace the claimed item separately from the merged slot")
		check(r.note.is_empty(),"merge and claim use slot glints, no persistent banner")
		check(ui.berth(7)=="核心 2" and ui.berth(17)=="货舱 10","end positions use their physical labels")
		ui.lights.pulse(ui.slot_rect(2),Color.WHITE)
		check(ui.lights.delivery_time>1.4,"cancel the claim glint on equipment change")
	r.slots[8] = {}
	r.tier = 6
	r.wave = 11
	r.enter()
	for i in 8: r.slots[i] = r.card([46,85,1,52,68,19,96,62][i],i%3==0)
	for i in 5: r.slots[i+8] = r.card([10,75,91,84,42][i])
	r.rebuild()
	r.p.layers[0] = 275
	r.p.layers[10] = 144
	ui.execute("slot 1")
	await snap("full")
	ui.execute("exit")
	await snap("exit")
	var cancel := InputEventKey.new()
	cancel.pressed = true
	cancel.keycode = KEY_ENTER
	ui.handle(cancel)
	check(ui.visible and not ui.modal_open() and lab.campaign==r,"cancel exit")
	check(ui.faction_order().slice(0,2)==[0,10],"active layers descending")
	ui.execute("tag 0")
	await snap("active")
	ui.execute("model 1")
	ui.execute("close")
	check(ui.focus==0 and ui.modal=="阵营羁绊","model archive returns to the same pact")
	ui.execute("close")
	ui.execute("tag 2")
	var old := r.p.layers[2]
	r.p.layers[2] = 123
	var summary := ui.faction_summary(2)
	check(r.p.layers[2]==123 and not r.p.active(2),"preview preserves inactive state")
	r.p.layers[2] = 0
	check(summary!=ui.faction_summary(2) and "121.5%" in summary[0],"inactive preview uses actual layers")
	r.p.layers[2] = 123
	await snap("inactive")
	r.p.layers[2] = old
	ui.execute("close")
	ui.execute("tag 10")
	await snap("cooling")
	var pieces := r.p.pieces[10]
	r.p.pieces[10] = 2
	ui.queue_redraw()
	await snap("first")
	r.p.pieces[10] = pieces
	ui.execute("close")
	ui.execute("info")
	await snap("info")
	ui.execute("close")
	ui.execute("launch")
	var snapshot := r.p.layers[0]
	var captured := false
	for i in 900:
		lab.duel.protected_ticks = 120
		var aim := lab.ship.pos.direction_to(lab.sector.units[0].p) if not lab.sector.units.is_empty() else R
		lab.ship.heading = aim
		lab.advance(Z,aim,true,Z)
		if not captured and r.p.layers[0]>snapshot:
			check(lab.fx.gains.has(0) and lab.fx.gains[0].tick==lab.tick,"combat gain on trigger tick")
			captured = true
			await snap("gain")
	check(r.p.layers[0]>snapshot,"growth")
	lab.restart()
	check(r.p.layers[0]==snapshot,"restart restores snapshot")
	f.title()
	f.rest(true)
	r = lab.campaign
	r.slots[2] = r.card(5)
	r.rebuild()
	ui.execute("launch")
	for i in 2: lab.fx.drift(false)
	check(r.p.layers[4]==0,"ordinary drifts do not count")
	lab.ship.perfect_turn = true
	lab.fx.drift(false)
	check(r.p.layers[4]==2 and r.p.layers[9]==0 and r.p.layers[11]==0,"one recipient per stacker")
	check(not r.p.active(4) and r.p.trail==10 and lab.fx.gains.size()==1,"stored layers do not activate stats")
	for i in 3: lab.fx.drift(false)
	check(lab.fx.gains[4].amount==6,"same tick gains merge")
	lab.restart()
	check(r.p.layers[4]==0 and lab.fx.gains.is_empty(),"no stale gain after restart")
	r.p.layers[4] = 998
	r.award(5,2)
	check(r.p.layers[4]==999 and lab.fx.gains[4].amount==1,"feedback uses actual gain")
	r.award(5)
	check(lab.fx.gains[4].amount==1,"cap gives no feedback")
	f.title()
	var gate := Run.new()
	gate.enter()
	gate.slots[0] = gate.card(65)
	gate.rebuild()
	gate.award(65,6)
	check(gate.p.layers[3]==10 and gate.p.layers[9]==0,"capped to two stack awards")
	gate.p.pieces[3] = 3
	gate.p.compile_stats()
	check(gate.p.active(3) and gate.p.layers[3]==10,"stored layers activate")
	var funds := gate.p.funds
	gate.p.grant(13,10,true)
	check(gate.p.layers[13]==10 and gate.p.funds==funds,"inactive dividend stores without payout")
	gate.enter()
	gate.slots[1] = gate.card(43)
	gate.slots[2] = gate.card(16)
	gate.rebuild()
	gate.p.pieces[Run.P.SHARE] = 2
	gate.award(43,2)
	check(gate.gains[43]==6+gate.p.gift_layers() and not gate.p.layers[Run.P.SHARE],"share amplifies actual events")
	gate.award(43)
	check(gate.gains[43]==9+gate.p.gift_layers(),"share triggers once per recipient")
	for n in range(1,Run.DATA.size()):
		if Run.DATA[n].get("instant",false): continue
		for elite: bool in [false,true]:
			var run := Run.new()
			run.enter()
			var slot := 8 if Run.DATA[n].cargo else 2*int(Run.EFFECT_SLOT.get(n,n%4))
			run.slots[slot] = run.card(n,elite)
			run.rebuild()
			check(run.has(n),"owner %d"%n)
			run.leave()
			check(run.before.size()>0,"depart %d"%n)
	for batch in 2:
		f.rest(true)
		r = lab.campaign
		for i in 8: r.slots[i] = r.card(85+8*batch+i,true)
		r.rebuild()
		ui.execute("launch")
		for i in 900:
			lab.duel.protected_ticks = 50
			lab.duel.charge = 100
			lab.activate = i==89
			if lab.sector.units.size():
				var u := lab.sector.units[0]
				lab.ship.heading = lab.ship.pos.direction_to(u.p)
				lab.advance(Z,lab.ship.heading,true,Z)
		f.title()
	for wave in range(1,16):
		for elite: bool in [false,true]:
			var run := Run.new()
			run.wave = wave
			run.slots[0] = run.card(1,elite)
			run.rebuild()
			run.p.pieces[0] = 3
			run.award(1)
			check(run.p.layers[0]==(2 if elite else 1),"fixed stacks wave %d elite %s"%[wave,elite])
	var packed := Run.new()
	packed.enter()
	for i in range(8,18):
		packed.slots[i] = packed.card(100+i-8)
		packed.pool[packed.at(i)] -= 1
	packed.rebuild()
	packed.replace_offer(0,1)
	packed.buy(0)
	check(packed.p.funds==4 and packed.offers[0]==1 and not packed.at(0),"full cargo cannot auto-equip")
	for id: int in [4,9]:
		packed.replace_offer(0,id)
		var cash := packed.p.funds
		packed.buy(0)
		check(packed.p.funds==cash-1 and not packed.at(0) and packed.pending.size()==1,"instant item needs no cargo slot")
		packed.choose(0)
		check(not packed.has(id) and packed.pending.is_empty() and packed.at(8)==100,"instant order does not displace a physical card")
	var market := Run.new()
	market.enter()
	market.acquire(1,2,0,true)
	market.acquire(1,2,8,true)
	market.acquire(1,2,9,true)
	check(market.slots[0].elite and market.pending[0].choices.size()==3,"triple")
	market.choose(0)
	check(market.pending.is_empty() and market.at(8)>0,"discover")
	lab.queue_free()
	await get_tree().process_frame
	print("Dock checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
