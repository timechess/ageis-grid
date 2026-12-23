extends "res://src/ui/Dock.gd"

# Only public display fields cross the wire. Never load another player's
# checkpoint, inventory objects, input state, or random generators.
var last := []
var change := ""
var changed_until := 0
var choice_until := 0

static func snapshot(run: Run) -> Array:
	var slots := []
	for i in 18:
		var item := run.slots[i]
		slots.append([run.at(i),item.get("elite",false),[item.badge] if item.has("badge") else item.get("added",[]).duplicate()])
	var choices := []
	if not run.pending.is_empty() and run.pending[0].type==0:
		choices = [run.pending[0].choices.duplicate(),run.pending[0].left]
	var market := []
	for j in run.offers.size():
		market.append([run.offers[j],run.badges.get(j,-1),run.discounts.get(j,0),j in run.keep,run.receipts.get(j,0)])
	var waiting := []
	for item in run.waiting: waiting.append(item.id)
	return [slots,market,choices,Array(run.p.layers),run.p.funds,run.p.free,run.tier,run.cost,
		run.frozen,run.upgraded,waiting,run.last_discovery,run.config.get(73,-1),run.config.get(82,-1),
		run.uses.get(73,0),run.progress.get("ledger",0),int(run.progress.get("7:",0))]

static func numbers(items: Variant, low: int, high: int, limit: int) -> bool:
	if not items is Array or items.size()>limit: return false
	for v: Variant in items:
		if not v is int or v<low or v>high: return false
	return true

static func model(n: Variant) -> bool:
	return n is int and (n==0 or D.has(n))

static func models(ids: Variant,cap: int) -> bool:
	if not ids is Array or ids.size()>cap: return false
	for n: Variant in ids:
		if n is not int or not D.has(n): return false
	return true

static func valid(a: Array) -> bool:
	if a.size()!=17 or not a[0] is Array or a[0].size()!=18: return false
	for slot: Variant in a[0]:
		if not slot is Array or slot.size()!=3 or not model(slot[0]): return false
		if not slot[1] is bool or not numbers(slot[2],0,17,18): return false
	if not a[1] is Array or a[1].size()<4 or a[1].size()>6: return false
	for item: Variant in a[1]:
		if not item is Array or item.size()!=5 or not model(item[0]): return false
		if not numbers([item[1]],-1,17,1) or not numbers([item[2]],0,99,1) or not item[3] is bool: return false
		if not item[4] is int or item[4] not in [0,4,9,21,28,82]: return false
	if not a[2] is Array: return false
	if not a[2].is_empty():
		if a[2].size()!=2 or not models(a[2][0],3) or not numbers([a[2][1]],1,a[2][0].size(),1): return false
	if not numbers(a[3],0,10000000,18) or a[3].size()!=18 or not numbers(a.slice(4,8),0,1000000,4): return false
	return a[6]>=1 and a[6]<=6 and a[8] is bool and a[9] is bool and models(a[10],D.size()) \
		and model(a[11]) and numbers(a.slice(12,14),-1,17,2) and numbers(a.slice(14),0,1000000,3)

func clear_view() -> void:
	hide()
	last = []
	r = null
	selected = -1
	offer = -1
	show_all = false
	change = ""
	choice_until = 0
	pointer = Vector2.INF
	zones.clear()

func accept(a: Array, state: Dictionary, target := 0) -> void:
	if a==last or not valid(a): return
	if not r:
		read_only = true
		r = Run.new()
		r.cooperative = true
		var pilot: Dictionary = state.get("pilots",{}).get(target,{})
		if Run.Strategy.valid(pilot.get("strategy",0)):
			r.choose_strategy(pilot.strategy)
			r.tactics.frame = pilot.get("frame",0)
			r.defense = pilot.get("life",r.defense)
		r.set_bans(state.bans)
		r.wave = state.wave
		ship.set_process(false)
		lights.begin(false,false)
		radar.hide()
		drag_badge.hide()
	elif a[11] and (a[11]!=last[11] or a[2]!=last[2]) and not last[2].is_empty():
		change = L.t("三连发现")+"   ·   "+L.t(D[a[11]].name)
		changed_until = Time.get_ticks_msec()+2500
	for i in 18:
		var item: Array = a[0][i]
		if selected==i and r.at(i)!=item[0]: selected = -1
		r.slots[i] = r.card(item[0],item[1]) if item[0] else {}
		if item[0]==Run.TRANSFER and item[2].size(): r.slots[i].badge = item[2][0]
		elif item[0] and item[2].size(): r.slots[i].added = item[2]
	r.badges.clear()
	r.discounts.clear()
	r.receipts.clear()
	r.keep.clear()
	r.offers.clear()
	for j: int in a[1].size():
		var item: Array = a[1][j]
		r.offers.append(item[0])
		if item[1]>=0: r.badges[j] = item[1]
		if item[2]: r.discounts[j] = item[2]
		if item[3]: r.keep.append(j)
		if item[4]: r.receipts[j] = item[4]
	if offer>=0 and (offer>=r.offers.size() or last[1][offer][0]!=r.offers[offer]): offer = -1
	r.pending.clear()
	if a[2].size():
		if last.is_empty() or last[2]!=a[2]: choice_until = Time.get_ticks_msec()+350
		r.pending.append({"type":0,"choices":a[2][0],"left":a[2][1]})
	r.p.layers = PackedInt32Array(a[3])
	r.p.funds = a[4]
	r.p.free = a[5]
	r.tier = a[6]
	r.cost = a[7]
	r.frozen = a[8]
	r.upgraded = a[9]
	r.waiting.clear()
	for n: int in a[10]: r.waiting.append({"id":n})
	r.config.clear()
	if a[12]>=0: r.config[73] = a[12]
	if a[13]>=0: r.config[82] = a[13]
	r.uses[73] = a[14]
	r.progress = {"ledger":a[15],"7:":a[16]}
	r.rebuild()
	last = a
	queue_redraw()

func inspect_at(pt: Vector2) -> void:
	if not r or not r.pending.is_empty(): return
	var key := key_at(pt)
	if key=="all": show_all = not show_all
	else:
		var i := key.get_slice(" ",1).to_int()
		selected = i if key.begins_with("slot ") and r.at(i) else -1
		offer = i if key.begins_with("offer ") and i<r.offers.size() and r.offers[i] else -1
	queue_redraw()

func _draw() -> void:
	if not visible or not r: return
	zones.clear()
	hangar.c = self
	if not r.pending.is_empty():
		ship.hide()
		popup()
		return
	hangar.bridge(Rect2(Vector2.ZERO,size))
	lights.market.reset(r.frozen)
	lights.elite.clear()
	label(89,60,L.t("休整港")+"    /    "+L.t("第 %d 波")%r.wave,30,AQUA)
	orders.header(self)
	faction_rows()
	shelf()
	fittings()
	if selected>=0 or offer>=0: inspector()
	else:
		label(1508,148,"插件档案",25,TEXT)
		label(1508,204,"Click a module to inspect" if L.english else "点击装配、货舱或商店插件查看效果",20,DIM,354)
	if change and Time.get_ticks_msec()<changed_until: label(1050,60,change,24,YELLOW,812,HORIZONTAL_ALIGNMENT_RIGHT)
