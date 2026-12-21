extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const FX := preload("res://src/build/ModuleFX.gd")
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
	q.waiting = r.waiting.duplicate(true)
	q.stock_rng.state = r.stock_rng.state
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
	var used := r.shipyard_count(r.p.funds-q.saved)*2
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
		if not changed and r.p.count_for(t)==q.p.count_for(t): continue
		var line := L.t(P.NAMES[t])
		if r.p.count_for(t)!=q.p.count_for(t): line += "  %d → %d"%[r.p.count_for(t),q.p.count_for(t)]
		if changed: line += "  "+rank
		changes.append(line)
	return "    ".join(changes)

static func transfer(r: Run,t: int,i: int) -> Array:
	var q := preview(r)
	q.add_badge(i,t)

	return [L.t(D[r.at(i)].name)+"    +    "+L.t(P.NAMES[t]),pact_changes(r,q),""]

static func exchange(r: Run,i: int) -> Array:
	var n := r.at(i)
	var rank := mini(6,D[n].tier+1)
	var count := mini(r.trade_candidates(i).size(),r.quality(59))
	return [L.t(D[n].name),L.t("%d 阶 → %d 阶    ·    可选 %d 件")%[D[n].tier,rank,count],lost_badges(r,i)]

static func target(r: Run,t: int) -> Array:
	var q := preview(r)
	q._return_stock(true)
	var queue := q.stock_queue()
	var available := q.eligible_cards(q.tier,[t],queue)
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
	var triple := r.normals(id).size()>=2
	var supply := L.t("三连发现 %d 阶")%mini(6,r.tier+1) if triple else L.t("普通件 %d / 3")%(r.normals(id).size()+1)
	return [title,supply,L.t("货舱已满") if r.space()<8 and not triple else L.t("获得一件同款普通插件")]

static func option(r: Run,n: int,key: String,j: int,offer: int) -> Array:
	if key=="transfer": return transfer(r,r.badges[offer],j)
	if key in ["recast","legacy"]: return order(r,28,j)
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
		return L.t("下港额外获得 %d 点资金")%((2+r.quality(13))*r.deposits())
	if n==40:
		return L.t("再实付 %d 资金可返 %d")%[6-int(r.progress.get("ledger",0)),r.quality(40)] if r.eligible_economy(40) else L.t("本港返还次数已满")
	if n==50:
		return L.t("已省 %d 点    还可优惠 %d 次")%[r.progress.get("50:saved",0),maxi(0,2-int(r.uses.get(50,0)))]
	if n in [14,26]: return L.t("本港剩余 %d 次")%r.triggers_left(n)
	return ""

static func target_name(r: Run,n: int) -> String:
	if n==21: return L.t("已保留 %d 件")%r.keep.size() if r.keep.size() else ""
	var pick: int = r.config.get(n,-1)
	if pick<0: return ""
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
				28: return L.t("没有可复制的普通插件")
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
	var queue := q.stock_queue()
	if not q.p.free and q.config.has(82) and q.priority_room(queue):
		var t: int = q.config[82]
		if t in q.dispatch_targets(82) and not q.eligible_cards(q.tier,[t],queue).is_empty():
			parts.append(target_name(r,82)+L.t(" 定向上架"))
	if queue.size()==1: parts.append(L.t("预订")+"  "+L.t(D[queue[0]].name))
	elif queue.size()>1: parts.append(L.t("预订 %d 件")%queue.size())
	return "    ·    ".join(parts)

static func spark_preview(r: Run,elite: bool) -> String:
	var gap := maxi(0,r.p.required(P.HEAT)-r.p.count_for(P.HEAT))
	var lanes := mini(6,1+floori(r.p.layers[P.HEAT]/(45.0 if elite else 60.0)))
	# A purchase normally goes to cargo. Only an actual refit can tell us
	# which badge would be replaced on a full hull.
	if gap: return L.t("当前差 %d 件赤线    激活后 %d 枚火星")%[gap,lanes]
	return (L.t("过载每炮") if r.has(72) else L.t("装配后过载每炮"))+L.t("    %d 枚火星")%lanes

static func mode(r: Run,n: int) -> String:
	if not r.has(n): return ""
	var elite := r.quality(n)==2
	if D[n].has("relay"):
		var id := r.at(r.partner(n))
		if not id: return L.t("同部位另一槽需要生效的搭档")
		if n==123:
			if D[id].get("when","")!="obtain": return L.t("搭档没有获得时效果")
			return L.fmt("抵港时触发 %s ×%d",[D[id].name,r.quality(n)])
		if not r.bonus_triggers(id):
			return L.t("搭档没有离港效果" if n==124 else "搭档没有战斗叠层效果")
		return L.fmt("%s    次数上限 %d → %d",[D[id].name,D[id].cap,r.trigger_limit(id)])
	match n:
		12:
			return L.t("绕侧 35° 后夹射 3 秒" if r.effect_enabled(12) else "需装入武器槽")
		41:
			return L.t("漂移后每炮多发 %d 枚副弹")%(r.quality(41)+1) if r.effect_enabled(41) else L.t("装入引擎位")
		51:
			if not r.p.active(P.FOLD): return L.t("需要激活折盾工坊")
			return L.t("含盈月井，每炮附伤 %.2f 点，零盾有效")%(r.p.attached*(1.0+FX.Guns.well_bonus(r)))
		56:
			return L.t("超频    主炮 +%.1f%%    射速 +%.1f%%")%[r.p.bridge_power()*100,r.p.bridge_rate()*100]
		72:
			return spark_preview(r,elite)
		128:
			if not r.p.active(P.HEAT): return L.t("需要激活赤线重工")
			return L.t("当前热量上限 %.1f 点，%.1f 点时达到峰值")%[r.p.heat,r.p.heat*P.heat_threshold(2 if elite else 1)]
		129:
			if not r.p.active(P.FLAME): return L.t("需要激活彗尾航社")
			return L.t("耐久归零后仍能引发聚爆")
		126:
			return L.t("当前激光    %.0f%% 基础主炮伤害")%(FX.lance_ratio(r)*100)
	return ""

static func refit(r: Run,source: int,dest: int) -> String:
	if dest<0 or source==dest: return ""
	var q := preview(r)
	q.exchange(source,dest)
	return pact_changes(r,q)
