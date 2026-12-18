extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA

# A private transaction for the particular command under the pointer. No
# voyage, persistence, live card dictionaries or stock RNG are shared.
static func preview(r: Run) -> Run:
	var q := Run.new()
	q.p = r.p.snapshot()
	q.p.funds = r.p.funds
	q.p.free = r.p.free
	q.p.pay_this_wave = r.p.pay_this_wave
	q.wave = r.wave
	q.tier = r.tier
	q.spent = r.spent
	q.rolls = r.rolls
	q.slots = r.slots.duplicate(true)
	q.bans = r.bans.duplicate()
	q.blocked = r.blocked.duplicate()
	q.shared = r.shared.duplicate()
	q.uses = r.uses.duplicate()
	q.progress = r.progress.duplicate()
	q.income = r.income.duplicate()
	q.gains = r.gains.duplicate()
	q.config = r.config.duplicate()
	q.pool = r.pool.duplicate()
	q.keep = r.keep.duplicate()
	q.offers = r.offers.duplicate()
	q.orders = r.orders.duplicate()
	q.discounts = r.discounts.duplicate()
	q.rebuild()
	return q

static func departure(r: Run) -> Run:
	var q := preview(r)
	q.settle()
	return q

static func yard(r: Run,q: Run) -> String:
	if q.yard_target<0: return L.t("无已激活大阵营")
	if not q.yard_layers: return L.t("可用余款不足或已达上限")
	var used := Run.shipyard_count(r.p.funds-q.saved)*2
	return L.fmt("划入 %d   ·   %s +%d 层",[used,P.NAMES[q.yard_target],q.yard_layers])

static func lost_badges(r: Run,i: int) -> String:
	var names := PackedStringArray()
	for t: int in r.slots[i].get("added",[]): names.append(L.t(P.NAMES[t]))
	return L.t("无附加徽章") if names.is_empty() else L.t("不继承    ")+L.list(names)

static func rank_name(p: P,t: int) -> String:
	return L.t("进阶") if p.advanced(t) else (L.t("激活") if p.active(t) else L.t("未开"))

static func pact_changes(r: Run,q: Run) -> String:
	var lost := PackedStringArray()
	var changed := PackedStringArray()
	for t in P.NAMES.size():
		var a := rank_name(r.p,t)
		var b := rank_name(q.p,t)
		if a!=b: lost.append(L.fmt("%s→%s",[L.t(P.NAMES[t]),b]))
		elif r.p.pieces[t]!=q.p.pieces[t]: changed.append(L.fmt("%s %d→%d",[L.t(P.NAMES[t]),r.p.pieces[t],q.p.pieces[t]]))
	if not lost.is_empty(): return L.t("档位变化    ")+"    ".join(lost)
	return L.t("档位不变    ")+"    ".join(changed).strip_edges() if changed.size() else L.t("档位不变")

# The two closest distinct major pacts. Honour changes the real thresholds.
static func dual(r: Run,q: Run,first := -1) -> String:
	var order := []
	for t in 6:
		if t not in r.bans: order.append(t)
	order.sort_custom(func(a: int,b: int) -> bool:
		if a==first or b==first: return a==first and a!=b
		return q.p.pieces[a]>q.p.pieces[b] if q.p.pieces[a]!=q.p.pieces[b] else a<b)
	var text := PackedStringArray()
	for t: int in order.slice(0,2):
		var gap := maxi(0,q.p.required(t)-q.p.pieces[t])
		var status := L.t("差 %d 件")%gap if gap else rank_name(q.p,t)
		text.append(L.fmt("%s  %d→%d  %s",[L.t(P.NAMES[t]),r.p.pieces[t],q.p.pieces[t],status]))
	return L.t("双阵营    ")+"     /     ".join(text)

static func transfer(r: Run,t: int,i: int) -> Array:
	var q := preview(r)
	q.add_badge(i,t)
	var other := q.partner(q.at(i)) if q.owners.get(q.at(i),-1)==i else -1
	var mate: String = L.t(D[q.at(other)].name) if other>=0 else L.t("无有效搭档")
	var clock := L.t("栈桥加时  %.1f → %.1f 秒")%[r.p.extension_ticks/60.0,q.p.extension_ticks/60.0]
	return [L.t(D[r.at(i)].name)+"    +    "+L.t(P.NAMES[t]),dual(r,q,t),
		L.fmt("同位搭档    %s        %s        %s",[mate,clock,pact_changes(r,q)])]

static func exchange(r: Run,i: int) -> Array:
	var q := preview(r)
	var n := r.at(i)
	var rank := mini(6,D[n].tier+1)
	var available := r.trade_candidates(i).size()
	q.consume(59)
	q.slots[i] = {}
	q.rebuild()
	return [L.fmt("%s    %d 阶 → %d 阶    ·    可选 %d 件",[L.t(D[n].name),D[n].tier,rank,mini(available,r.quality(59))]),
		dual(r,q)+L.t("    ·    移除后，未计入新件"),lost_badges(r,i)+L.t("    ·    提交后锁定候选")]

static func target(r: Run,t: int) -> Array:
	var q := preview(r)
	q.config[82] = t
	q._return_stock(true)
	q._queue_copy(true)
	var available := q.eligible_cards(q.tier,-1,[t],q.orders)
	var count := mini(q.priority_room(),available.size()) if q.p.active(t) else 0
	var low := 99
	var total := 0
	for item: int in available:
		for other: int in available if count==2 else [0]:
			if item==other: continue
			# A single licence only discounts the first eligible purchase.
			var price := q.quoted(item)
			if other:
				price += q.base_price(other) if price<q.base_price(item) else q.quoted(other)
			low = mini(low,price)
			total = maxi(total,price)
	var bill := str(total+1) if low==total else L.t("%d 至 %d")%[low+1,total+1]
	var receipt := L.fmt("已付件价 %d    ·    付费刷新 1    ·    全购预计再付 %s",[int(r.slots[r.owners[82]].get("paid",0)),bill])
	if not count: receipt = L.t("本次无合格货位或库存，凭证保留")
	if r.p.free: receipt = L.t("下次免费刷新不触发    ·    ")+receipt
	if count: q.consume(82)
	return [L.fmt("%s    %d 阶库存 %d 款    ·    最多上架 %d 款",[L.t(P.NAMES[t]),r.tier,available.size(),count]),receipt,pact_changes(r,q)]

static func order(r: Run,n: int,j: int) -> Array:
	var q := preview(r)
	var fee := int(not r.p.free)
	var id := r.offers[j] if n==21 else r.at(j)
	var cost := 0
	var extra := ""
	if n==21:
		if j not in q.keep:
			if q.keep.size()>=q.quality(21): return [L.t("保留夹已满"),L.t("再次选择已保留商品可解除保留。"),L.t("当前不会消耗泊位留痕。")]
			q.keep.append(j)
		q._return_stock(true)
		for k: int in q.receipts: cost += q.price(k)
		extra = L.t("共保留 %d 件    ·    本件实价 %d")%[q.receipts.size(),q.price(j)]
	else:
		q._return_stock(true)
		var ready: bool = q.pool[id]>0 and q.offers.has(0)
		if not ready: return [L.t(D[id].name)+L.t("    暂无库存或空位"),L.t("复铸令保留，不会扣除本件。"),L.t("刷新仍按原价结算。")]
		if j not in q.dispatch_targets(28): return [L.t("原件将在本次刷新中消耗"),L.t("请改选另一件普通插件。"),L.t("复铸令保留。")]
		q.consume(28)
		cost = q.quoted(id)
		extra = L.t("三连发现 %d 阶")%mini(6,r.tier+1) if r.normals(id).size()>=2 else L.t("普通件 %d / 3")%r.normals(id).size()
	var payment := L.t("刷新 %d    +    购买 %d    ·    共需 %d")%[fee,cost,fee+cost]
	if r.p.funds<fee+cost: payment += L.t("    ·    余额不足，尚未支付")
	return [L.t(D[id].name)+"    /    "+extra,payment,pact_changes(r,q)]

static func option(r: Run,n: int,key: String,j: int,offer: int) -> Array:
	if key=="transfer": return transfer(r,r.badges[offer],j)
	if key=="trade": return exchange(r,j)
	if key=="set" and r.config.get(n,-1)==j:
		return [target_name(r,n)+L.t("    ·    已指定"),L.t("再次点选可取消指定。"),L.t("本次操作不消耗插件或资金。")]
	if key=="keep" and j in r.keep:
		return [L.t(D[r.offers[j]].name)+L.t("    ·    已保留"),L.t("再次点选可取消保留。"),L.t("取消后，该商品将随下一次刷新离开货架。")]
	if n==82: return target(r,j)
	if n==73:
		var q := preview(r)
		q.config[73] = j
		q.award(73)
		return [L.t(P.NAMES[j])+L.t("    ·    联营委托"),L.t("下次实付刷新  +%d 层    ·    本港剩余 %d 次")%[q.p.layers[j]-r.p.layers[j],D[73].cap-int(r.uses.get(73,0))],
			L.t("下次为免费刷新，不触发委托。") if r.p.free else L.t("只在指定阵营已激活时生效。")]
	return order(r,n,j)

static func sale(r: Run,i: int) -> Array:
	var sources := r.sale_sources(i)
	var items := [L.t("售价  %d")%r.resale(i)]
	for n: int in sources: items.append(L.fmt("%s +%d",[L.t(D[n].name),sources[n]]))
	var t := r.stack_target(70)
	var q := preview(r)
	q.sell(i)
	var award := int(q.gains.get(70,0))-int(r.gains.get(70,0))
	var result := L.fmt("清仓委托    %s +%d 层",[L.t(P.NAMES[t]),award]) if award>0 else L.t("出售后余额    %d")%q.p.funds
	return ["    ".join(items),result,pact_changes(r,q)]

static func economy(r: Run,n: int) -> String:
	if n==7:
		if not r.eligible_economy(7): return L.t("本港赠送次数已满")
		return L.t("再实付刷新 %d 次送 1 次")%(3-r.quality(7)-int(r.progress.get("7:",0)))
	if n==8:
		if r.wave>=15: return L.t("本轮为最后一港")
		return L.t("下港预计到账 +%d")%r.quality(8) if r.has(8) and r.full(2) else L.t("下港需同时装满两处护盾槽")
	if n==13:
		if r.wave>=15: return L.t("最终港不再存款")
		if r.deposit_balance()<2: return L.t("苦难奖励不能计入本金") if r.temporary_balance() else L.t("可存余款不足 2 点")
		return L.t("本金 2    净息 +%d    余款 %d")%[r.quality(13),r.p.funds-2]
	if n==40:
		return L.t("再实付 %d 资金可返 %d")%[6-int(r.progress.get("ledger",0)),r.quality(40)] if r.eligible_economy(40) else L.t("本港返还次数已满")
	if n==50:
		if r.uses.has(50): return L.t("本港实省 %d 点资金")%r.progress.get("50:saved",0)
		if not r.where(50,1): return L.t("尚未生效    需装入引擎位")
		return L.t("本港首次购买引擎型最多省 %d 点")%(1+r.quality(50))
	return L.t("本港额外收入已领取") if r.uses.has(n) else L.t("选中待售件，悬停在出售查看明细")

static func target_name(r: Run,n: int) -> String:
	if n==21: return L.t("已保留 %d 件")%r.keep.size() if r.keep.size() else ""
	var pick: int = r.config.get(n,-1)
	if pick<0: return ""
	if n==28: return L.t(D[r.at(pick)].name) if r.at(pick) else ""
	return L.t(P.NAMES[pick]) if pick<P.NAMES.size() else ""

static func dispatch_status(r: Run,n: int) -> String:
	if not r.eligible_economy(n): return L.t("本港次数已用完")
	var target := target_name(r,n)
	if target.is_empty():
		var count := r.dispatch_targets(n).size()
		if not count:
			match n:
				21: return L.t("货架上暂无商品")
				28: return L.t("武器槽缺少合格普通件") if r.quality(n)==1 else L.t("请先装配一件合格普通件")
				59:
					for i in range(8,18):
						if r.trade_input(i): return L.t("同阵营暂无可置换的库存")
					return L.t("货舱缺少其他普通件")
				73: return L.t("需先激活可叠层的小阵营")
				82: return L.t("需先激活一个大阵营")
		if n in [73,82]: return L.t("可选阵营    %d 个")%count
		return (L.t("可保留商品    %d 件") if n==21 else L.t("可选原件    %d 件"))%count
	if n in [73,82]:
		if r.config[n] not in r.dispatch_targets(n): return target+L.t("    ·    未激活，暂停")
		return target+(L.t("    ·    下次免费，暂缓") if r.p.free else L.t("    ·    付费刷新生效"))
	return target+L.t("    ·    下次刷新生效")

static func roll_hint(r: Run) -> String:
	var parts := [L.t("免费刷新") if r.p.free else L.t("刷新花费 1")]
	if r.keep.size(): parts.append(target_name(r,21))
	if r.config.has(28): parts.append(L.t("复铸  ")+target_name(r,28))
	for n: int in [73,82]:
		if not r.eligible_economy(n): continue
		var target := target_name(r,n)
		if not target: parts.append(L.t(D[n].name)+(" " if L.english else "")+L.t("待指定"))
		elif r.config[n] not in r.dispatch_targets(n): parts.append(target+(" " if L.english else "")+L.t("未激活"))
		elif r.p.free: parts.append(L.t(D[n].name)+(" " if L.english else "")+L.t("暂缓"))
		else: parts.append(target+(L.t(" +%d 层")%r.stack_value(73) if n==73 else L.t(" 定向上架")))
	if r.orders.size(): parts.append(L.t("预订 %d 件")%r.orders.size())
	return "    ·    ".join(parts)

static func spark_preview(r: Run,elite: bool) -> String:
	var gap := maxi(0,r.p.required(P.HEAT)-r.p.pieces[P.HEAT])
	var lanes := mini(6,1+floori(r.p.layers[P.HEAT]/(45.0 if elite else 60.0)))
	# A purchase normally goes to cargo. Only an actual refit can tell us
	# which badge would be replaced on a full hull.
	if gap: return L.t("当前差 %d 件赤线    激活后 %d 枚火星")%[gap,lanes]
	return (L.t("过载每炮") if r.has(72) else L.t("装配后过载每炮"))+L.t("    %d 枚火星")%lanes

static func mode(r: Run,n: int) -> String:
	if not r.has(n): return ""
	var elite := r.quality(n)==2
	match n:
		12:
			if not r.where(12,0): return L.t("需装入武器槽")
			return L.t("折盾常驻增伤，不再夹射") if r.p.prism>1 else L.t("绕侧 35° 后夹射 3 秒")
		41:
			if not r.where(41,1): return L.t("离开引擎槽，漂移不再加弹")
			return L.t("另一槽空    完美漂移后首秒加力多耗 12") if r.alone(41,1) else L.t("两槽皆满    仅完美漂移加弹 1 秒")
		56:
			return L.t("核心搭档    满能量超频延长 %.1f 秒")%(r.p.extension_ticks/60.0)
		63:
			return L.t("带盾冲刺    首次接触后撞新目标回油") if r.p.active(P.RAM) else L.t("未激活破阵    擦弹后再冲刺返燃料")
		72:
			return spark_preview(r,elite)
		87:
			return L.t("精准搭档    直击改标，失锁威力减半") if r.where(n,1) and r.partner(n)>=0 and P.AIM in r.tags(r.partner(n)) else L.t("回圈轰击最近本体")
		88:
			if not r.where(n,0) or r.p.duration<360: return L.t("前 4 秒命中施加易伤")
			return L.t("满能量超频 %.1f→%.1f 秒，不再易伤")%[r.p.duration/60.0,r.p.duration/60.0-2]
		102:
			if r.where(n,0): return L.t("不再给外盾，普通弹扣盾多 25%")
			return L.t("擦弹或格挡 +%d 外盾，不再穿透")%(8 if elite else 5)
	return ""

static func refit(r: Run,source: int,dest: int) -> String:
	if dest<0 or source==dest: return ""
	var q := preview(r)
	q.exchange(source,dest)
	var changes := PackedStringArray()
	for n: int in [102,88,41,12,56,87,63,72]:
		var old := mode(r,n)
		var new := mode(q,n)
		if old==new: continue
		changes.append(L.t(D[n].name)+"    "+(L.t("卸下") if not new else new))
	return "      ".join(changes.slice(0,2))
