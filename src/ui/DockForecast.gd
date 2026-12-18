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
	return "" if names.is_empty() else L.t("不继承    ")+L.list(names)

static func rank_name(p: P,t: int) -> String:
	return L.t("进阶") if p.advanced(t) else (L.t("激活") if p.active(t) else L.t("未开"))

static func pact_changes(r: Run,q: Run) -> String:
	var changes := PackedStringArray()
	for t in P.NAMES.size():
		var rank := rank_name(q.p,t)
		var changed := rank!=rank_name(r.p,t)
		if not changed and r.p.pieces[t]==q.p.pieces[t]: continue
		var line := L.t(P.NAMES[t])
		if r.p.pieces[t]!=q.p.pieces[t]: line += "  %d → %d"%[r.p.pieces[t],q.p.pieces[t]]
		if changed: line += "  "+rank
		changes.append(line)
	return "    ".join(changes)

static func transfer(r: Run,t: int,i: int) -> Array:
	var q := preview(r)
	q.add_badge(i,t)
	var clock := ""
	if r.p.extension_ticks!=q.p.extension_ticks:
		clock = L.t("栈桥加时  %.1f → %.1f 秒")%[r.p.extension_ticks/60.0,q.p.extension_ticks/60.0]
	return [L.t(D[r.at(i)].name)+"    +    "+L.t(P.NAMES[t]),pact_changes(r,q),clock]

static func exchange(r: Run,i: int) -> Array:
	var n := r.at(i)
	var rank := mini(6,D[n].tier+1)
	var count := mini(r.trade_candidates(i).size(),r.quality(59))
	return [L.t(D[n].name),L.t("%d 阶 → %d 阶    ·    可选 %d 件")%[D[n].tier,rank,count],lost_badges(r,i)]

static func target(r: Run,t: int) -> Array:
	var q := preview(r)
	q._return_stock(true)
	var queue := q.stock_queue(q.recast_stock())
	var available := q.eligible_cards(q.tier,-1,[t],queue)
	var count := mini(q.priority_room(queue),available.size()) if q.p.active(t) else 0
	if not count:
		return [L.t(P.NAMES[t]),L.t("待补货") if q.p.active(t) else L.t("未激活"),""]
	q.consume(82)
	var low := 99
	var high := 0
	for id: int in available:
		var cost := q.quoted(id)
		low = mini(cost,low)
		high = maxi(cost,high)
	var price := str(low) if low==high else L.t("%d 至 %d")%[low,high]
	return [L.t(P.NAMES[t]),L.t("付费刷新    ·    %d 阶    × %d")%[r.tier,count],L.t("单价    %s")%price]

static func order(r: Run,n: int,j: int) -> Array:
	var q := preview(r)
	var id := r.offers[j] if n==21 else r.at(j)
	var title := L.t(D[id].name)
	if n==21:
		if j not in q.keep: q.toggle_mark(j)
		q._return_stock(true)
		return [title,L.t("售价    %d → %d")%[r.price(j),q.price(j)],L.t("保留    %d / %d")%[q.receipts.size(),r.quality(21)]]
	if j not in r.dispatch_targets(28): return [title,L.t("等待装配"),""]
	q.config[28] = j
	q._return_stock(true)
	if not q.recast_stock() or not q.offers.has(0): return [title,L.t("待补货"),""]
	q.consume(28)
	var fee := int(not r.p.free)
	var cost := q.quoted(id)
	var supply := L.t("三连发现 %d 阶")%mini(6,r.tier+1) if r.normals(id).size()>=2 else L.t("普通件 %d / 3")%r.normals(id).size()
	return [title,supply,L.t("刷新 %d    +    购买 %d    ·    共需 %d")%[fee,cost,fee+cost]]

static func option(r: Run,n: int,key: String,j: int,offer: int) -> Array:
	if key=="transfer": return transfer(r,r.badges[offer],j)
	if key=="trade": return exchange(r,j)
	if n==82: return target(r,j)
	if n==73:
		var title := L.t(P.NAMES[j])
		if not r.p.active(j): return [title,L.t("未激活"),""]
		if not r.eligible_economy(73): return [title,L.t("下一港"),""]
		var q := preview(r)
		q.config[73] = j
		q.award(73)
		return [title,L.t("付费刷新    %d → %d 层")%[r.p.layers[j],q.p.layers[j]],L.t("本港剩余 %d 次")%(D[73].cap-int(r.uses.get(73,0)))]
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
		if r.wave>=15: return L.t("本轮为最后一港")
		if r.deposit_balance()<2: return L.t("存款还差 %d 资金")%(2-r.deposit_balance())
		return L.t("本金 2    净息 +%d    余款 %d")%[r.quality(13),r.p.funds-2]
	if n==40:
		return L.t("再实付 %d 资金可返 %d")%[6-int(r.progress.get("ledger",0)),r.quality(40)] if r.eligible_economy(40) else L.t("本港返还次数已满")
	if n==50:
		if r.uses.has(50): return L.t("本港实省 %d 点资金")%r.progress.get("50:saved",0)
		if not r.where(50,1): return L.t("装入引擎位")
		return L.t("本港首次购买引擎型最多省 %d 点")%(1+r.quality(50))
	return ""

static func target_name(r: Run,n: int) -> String:
	if n==21: return L.t("已保留 %d 件")%r.keep.size() if r.keep.size() else ""
	var pick: int = r.config.get(n,-1)
	if pick<0: return ""
	if n==28: return L.t(D[r.at(pick)].name) if r.at(pick) else ""
	return L.t(P.NAMES[pick]) if pick<P.NAMES.size() else ""

static func dispatch_status(r: Run,n: int) -> String:
	var target := target_name(r,n)
	if not r.eligible_economy(n):
		if n==73 and r.can_assign(n): return L.t("下港委托    ·    %s")%(target if target else L.t("待指定"))
		return L.t("本港次数已用完")
	if target.is_empty():
		var count := r.dispatch_targets(n).size()
		if not count:
			match n:
				21: return L.t("货架上暂无商品")
				28:
					var tier := 7
					for i in (8 if r.quality(n)==2 else 2):
						var id := r.at(i)
						if id and id!=28 and not r.slots[i].elite: tier = mini(tier,D[id].tier)
					if tier<=6: return L.t("商店升至 %d 阶")%tier
					return L.t("请在武器槽装配普通件") if r.quality(n)==1 else L.t("装配一件普通插件")
				59:
					for i in range(8,18):
						if r.trade_input(i): return L.t("同阵营暂无可置换的库存")
					return L.t("货舱缺少其他普通件")
				73: return L.t("激活一个可叠层的小阵营")
				82: return L.t("激活一个大阵营")
		if n in [73,82]: return L.t("可选阵营    %d 个")%count
		return (L.t("可保留商品    %d 件") if n==21 else L.t("可选原件    %d 件"))%count
	if n in [73,82]:
		if not r.p.active(r.config[n]): return target+"    ·    "+L.t("未激活")
	elif n==28 and r.config[n] not in r.dispatch_targets(n): return target+"    ·    "+L.t("等待装配")
	return target

static func roll_hint(r: Run) -> String:
	var parts := [L.t("免费刷新") if r.p.free else L.t("刷新花费 1")]
	if r.keep.size(): parts.append(target_name(r,21))
	if r.config.is_empty() and r.orders.is_empty(): return "    ·    ".join(parts)
	# A paid roll grants stacks before held goods are redeemed. Returning stock
	# can free the last copy, and earlier reservations take shelf space first.
	var q := preview(r)
	if not q.p.free and q.config.has(73):
		var t: int = q.config[73]
		q.award(73)
		var gain := q.p.layers[t]-r.p.layers[t]
		if gain>0: parts.append(target_name(r,73)+L.t(" +%d 层")%gain)
	q._return_stock(true)
	var copy := q.recast_stock()
	var queue := q.stock_queue(copy)
	if not q.p.free and q.config.has(82) and q.priority_room(queue):
		var t: int = q.config[82]
		if t in q.dispatch_targets(82) and not q.eligible_cards(q.tier,-1,[t],queue).is_empty():
			parts.append(target_name(r,82)+L.t(" 定向上架"))
	if copy and queue.size():
		queue.pop_front()
		parts.append(L.t("复铸  ")+target_name(r,28))
	if queue.size()==1: parts.append(L.t("预订")+"  "+L.t(D[queue[0]].name))
	elif queue.size()>1: parts.append(L.t("预订 %d 件")%queue.size())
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
			return L.t("折盾附伤常驻强化") if r.p.prism>1 else L.t("绕侧 35° 后夹射 3 秒")
		41:
			if not r.where(41,1): return L.t("装入引擎位")
			return L.t("另一槽空    完美漂移后首秒加力多耗 12") if r.alone(41,1) else L.t("两槽皆满    仅完美漂移加弹 1 秒")
		56:
			return L.t("核心搭档    满能量超频延长 %.1f 秒")%(r.p.extension_ticks/60.0)
		63:
			return L.t("撞击新目标返还燃料") if r.p.active(P.RAM) else L.t("擦弹或格挡后冲刺返燃料")
		72:
			return spark_preview(r,elite)
		87:
			return L.t("精准搭档    直击改标，失锁威力减半") if r.where(n,1) and r.partner(n)>=0 and P.AIM in r.tags(r.partner(n)) else L.t("回圈轰击最近本体")
		88:
			if not r.where(n,0) or r.p.duration<360: return L.t("前 4 秒命中施加易伤")
			return L.t("直击强化    超频 %.1f → %.1f 秒")%[r.p.duration/60.0,r.p.duration/60.0-2]
		102:
			if r.where(n,0): return L.t("贯穿    ·    普通弹扣盾 +25%")
			return L.t("擦弹或格挡    +%d 外盾")%(8 if elite else 5)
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
