extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const P := preload("res://src/build/Pacts.gd")
# Displayed values are calculated from the current pact definitions.
const TEXT := [
	["热量越高，主炮越强。{2}% 时过载，伤害 +{1}%，射速 +{0}%。超频锁定热量。", "过热后可持续开火，每秒消耗 {0} 点护盾，盾尽改扣护甲。松开扳机，停止消耗并冷却。"],
	["带盾撞击造成（护盾上限 40% + 当前护盾 60%）× {0}% 伤害，自身撞伤降低 {1}%。冲刺撞击免受撞伤，回盾 {2}%，精准冲撞回盾 {3}%，冷却 0.8 秒。弹开后 0.6 秒内再按 {dash} 定向弹射，最多 5 连撞。", "护盾上限增加 {0} 点，相当于护甲上限的 {1}%。"],
	["主炮命中积累 3 点超频能量。满能量超频持续 8 秒，射速额外提高 {0}%，主炮伤害提高 {1}%。", "25 点能量即可超频，提前结束可返还剩余能量。能量耗尽后每秒消耗 10 点护盾续时，最多 3 秒。护盾不足则消耗护甲，保留最后 1 点。每次消耗暂停回盾 1 秒。"],
	["主炮命中叠加 1 层刻痕，上限 {1} 层。每层每 0.5 秒造成 {0} 点伤害，再次命中刷新 10 秒持续时间。", "尾迹命中也能叠加刻痕。刻痕伤害提高 30%，每层每 0.5 秒造成 {0} 点伤害。"],
	["漂移回复 5 点燃料并喷出焰流，基础伤害为尾迹的 {0}%。普通漂移增伤 25%，完美漂移增伤 55%。2 秒内烧中同一敌舰 3 次引发聚爆，追加 240% 尾迹伤害，周围敌舰受到一半伤害。", "焰流伤害提高 30%。每次冲刺点火也会释放焰流。"],
	["护盾上限 +{0}。主炮每发消耗 {2} 点护盾，命中附加 {1} 点伤害。超频期间免除消耗。", "护盾低于 {0}% 时，主炮保留附伤并免除护盾消耗。"],
	["主炮伤害提高 {0}%。", "主炮直击有 {0}% 的概率暴击，造成 200% 直击伤害。"],
	["主炮射速提高 {0}%。", "每 {1} 层连珠多发 1 枚副弹，最多 {2} 枚，每枚造成本次主炮伤害的 {3}%。当前每炮附带 {0} 枚。"],
	["护甲上限提高 {0}%。", "战斗中每秒修复 {0} 点护甲。"],
	["尾迹伤害提高 {0}%，每段尾迹的耐久增加 {1} 点。", "普通尾迹持续时间延长 {0}%。"],
	["热量上限提高 {0}%。", "主炮开火有 {0}% 的概率免除本次积热。"],
	["燃料上限提高 {0}%。", "冲刺点火和持续加力的燃料消耗降低 {0}%。"],
	["刷新后有 {0}% 的概率再获 1 次免费刷新，上限 75%。达到 100 层后，每次刷新至少上架 1 件与商店同阶的插件。货舱也计件。", ""],
	["每满 10 层获得 2 点资金。达到 150 层后，所有插件降价 1 点，最低 1 点。货舱也计件。", ""],
	["护盾上限提高 {0}%，每秒自然回盾增加 {1} 点。", "带盾受击时，有 {0}% 的概率免疫伤害。"],
	["装配后，所有大阵营的组件数各加 1。全舰最多计 1 件。", ""],
	["离港时，所有已激活的可叠层阵营各 +{0}。每 {1} 层共研再多加 1 层。货舱也计件。", ""],
	["舰体上只有一种独行插件时，主炮与尾迹的基础伤害提高 40%。", ""]
]

static func pct(ratio: float) -> String:
	return String.num(ratio*100,1).trim_suffix(".0")

static func points(value: float) -> String:
	return String.num(value,2).trim_suffix(".0")

# The port shows sustained natural ticks on a neutral target. A hit proc
# (e.g. transcription) and temporary target modifiers are separate events.
static func etch_readout(build: P) -> String:
	if not build.active(P.ETCH): return ""
	var limit := build.etch_limit()
	var tick := roundi(build.tick_damage()*limit*build.mark_multiplier(limit))
	return L.t("%d 层刻痕    每次 %d    每秒 %d")%[limit,tick,tick*2]

static func describe(build: P,t: int) -> Array[String]:
	# Evaluate the two tiers separately so a promotion never changes the first line.
	var p := P.new()
	p.layers[t] = build.layers[t]
	p.pieces[t] = P.FIRST[t]
	p.compile_stats()
	var first := []
	var second := []
	match t:
		P.HEAT:
			first = [pct(p.fire_rate(false,1.0)-1),pct(p.shot(false,1.0)/p.base-1),pct(P.heat_threshold(build.fuse_rank))]
			second = [int(P.HEAT_DRAIN)]
		P.RAM:
			first = [pct(p.ram(p.shield)/p.shield),pct(p.ram_resistance()),pct(P.RAM_REPAIR),pct(P.PRECISE_REPAIR)]
			second = [points(build.armor*P.RAM_SHIELD),pct(P.RAM_SHIELD)]
		P.TIME:
			first = [pct(p.time_rate_bonus()),pct(p.shot(true)/p.base-1)]
		P.ETCH:
			p.base = build.base
			first = [points(p.tick_damage()),build.etch_limit()]
			p.promoted = t
			second = [points(p.tick_damage())]
		P.FLAME: first = [pct(p.trail/p.base)]
		P.FOLD:
			# Include additional max shield from other active factions in the readout.
			var other := build.shield-P.SHIELD if not build.active(t) else build.shield-p.shield
			first = [points(p.shield-P.SHIELD),points(p.attached+P.FOLD_RATIO*other),points(P.FOLD_COST)]
		P.AIM: first = [pct(p.bonus)]
		P.VOLLEY: first = [pct(p.rate-1)]
		P.REPAIR: first = [pct(p.armor/P.ARMOR-1)]
		P.ASH: first = [pct(p.trail/p.base-1),p.durability-P.TRAIL_HP]
		P.COOL: first = [pct(p.heat/P.HEAT_CAPACITY-1)]
		P.FUEL: first = [pct(p.fuel/P.TANK-1)]
		P.LUCK: first = [pct(p.refresh_chance())]
		P.WAVE: first = [pct(p.shield/P.SHIELD-1),points(p.shield_regen-P.REGEN)]
		P.SHARE: first = [p.gift_layers(),P.SHARE_STEP]
	if P.SECOND[t]:
		p.promoted = t
		p.compile_stats()
		match t:
			P.AIM: second = [pct(p.crit)]
			P.FOLD: second = [pct(P.FOLD_FREE_BELOW)]
			P.VOLLEY: second = [p.extra,P.VOLLEY_STEP,P.VOLLEY_MAX,pct(P.SIDE_RATIO)]
			P.REPAIR: second = [points(p.armor_regen)]
			P.ASH: second = [pct(p.trail_extension())]
			P.COOL: second = [pct(p.no_heat)]
			P.FUEL: second = [pct(1-p.cost)]
			P.WAVE: second = [pct(p.immune)]
	return [L.t(TEXT[t][0]).format(first),L.t(TEXT[t][1]).format(second)]
