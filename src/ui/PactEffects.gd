extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const P := preload("res://src/build/Pacts.gd")
# Displayed values are calculated from the current pact definitions.
const TEXT := [
	["每发积热 5%。达到 {4}% 时进入过载，每发积热 4 点，射速 +{0}%，主炮伤害 +{1}%。满热后可继续射击 {2} 秒，每秒消耗 {3} 点护盾并暂停回盾，盾尽消耗护甲，保留最后 1 点。", "满热时可持续开火。停火时每秒消耗降至 {1} 点，连续停火 {0} 秒后开始散热。"],
	["带盾撞击造成（护盾上限 40% + 当前护盾 60%）× {0}% 伤害，自身撞伤降低 {1}%。冲刺撞击免受撞伤，回盾 {2}%，精准冲撞回盾 {3}%，冷却 0.8 秒。弹开后 0.6 秒内再按 {dash} 定向弹射，最多 5 连撞。", "护盾上限增加 {0} 点，相当于护甲上限的 25%。"],
	["主炮命中积累 3 点超频能量。满能量超频持续 8 秒，射速额外提高 {0}%，主炮伤害提高 {1}%。", "25 点能量即可启动，提前结束返还剩余能量。能量耗尽后每秒消耗 10 点护盾续时，最多 3 秒。盾尽消耗护甲，保留最后 1 点。每次消耗暂停回盾 1 秒。"],
	["主炮命中叠加 1 层刻痕，上限 {1} 层。每层每 0.5 秒造成 {0} 点伤害，再次命中刷新 10 秒持续时间。", "尾迹命中也能叠加刻痕。刻痕伤害提高 30%，每层每 0.5 秒造成 {0} 点伤害。"],
	["漂移释放扩张的焰流，基础伤害为尾迹的 {0}%。普通漂移增伤 25%，完美漂移增伤 55%。1.6 秒内烧中同一敌舰 4 次引发聚爆，追加 240% 尾迹伤害，周围敌舰受到一半伤害。", "焰流伤害提高 5%。每次冲刺点火也会释放焰流。"],
	["护盾上限 +{0}。主炮每发消耗 1 点护盾，命中附加 {1} 点伤害。超频期间免除消耗。", "护盾低于 50% 时，主炮保留附伤并免除护盾消耗。"],
	["主炮伤害提高 {0}%。", "主炮直击有 {0}% 的概率暴击，造成双倍直击伤害。"],
	["主炮射速提高 {0}%。", "每 30 层连珠多发 1 枚副弹，最多 4 枚，每枚造成 40% 基础主炮伤害。当前每炮附带 {0} 枚。"],
	["护甲上限提高 {0}%。", "战斗中每秒修复 {0} 点护甲。"],
	["尾迹伤害提高 {0}%，每段尾迹的耐久增加 {1} 点。", "普通尾迹持续时间延长 {0}%。"],
	["热量上限提高 {0}%。", "主炮开火有 {0}% 的概率免除本次积热。"],
	["燃料上限提高 {0}%。", "冲刺点火和持续加力的燃料消耗降低 {0}%。"],
	["刷新后有 {0}% 的概率再获 1 次免费刷新，上限 65%。货舱也计件。", ""],
	["每满 10 层获得 2 点资金，每波最多积累 40 层。进度跨波保留，货舱也计件。", ""],
	["护盾上限提高 {0}%，每秒自然回盾增加 {1} 点。", "带盾受击时，有 {0}% 的概率免疫伤害。"],
	["装配后，所有大阵营的组件数各加 1。全舰最多计 1 件。", ""],
	["每波各阵营首次叠层时额外获得 {0} 层。每 10 层共研多加 1 层，最多额外 4 层。货舱也计件。", ""],
	["舰体上只有一种独行插件时，主炮与尾迹的基础伤害提高 25%。", ""]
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
			first = [pct(p.fire_rate(false,true)-1),pct(p.shot(false,true)/p.base-1),P.HEAT_WINDOW/60,int(P.HEAT_DRAIN),pct(P.heat_threshold(build.fuse_rank))]
			second = [P.HEAT_RELEASE/60,points(P.HEAT_IDLE_DRAIN)]
		P.RAM:
			first = [pct(p.ram(p.shield)/p.shield),pct(p.ram_resistance()),pct(P.RAM_REPAIR),pct(P.PRECISE_REPAIR)]
			second = [points(build.armor*0.25)]
		P.TIME:
			first = [pct(p.time_rate_bonus()),pct(p.shot(true,false)/p.base-1)]
		P.ETCH:
			p.base = build.base
			first = [points(p.tick_damage()),build.etch_limit()]
			p.promoted = t
			second = [points(p.tick_damage())]
		P.FLAME: first = [pct(p.trail/p.base)]
		P.FOLD:
			# Include additional max shield from other active factions in the readout.
			var other := build.shield-50 if not build.active(t) else build.shield-p.shield
			first = [points(p.shield-50),points(p.attached+0.10*other)]
		P.AIM: first = [pct(p.bonus)]
		P.VOLLEY: first = [pct(p.rate-1)]
		P.REPAIR: first = [pct(p.armor/100-1)]
		P.ASH: first = [pct(p.trail/p.base-1),p.durability-60]
		P.COOL: first = [pct(p.heat/100-1)]
		P.FUEL: first = [pct(p.fuel/100-1)]
		P.LUCK: first = [pct(p.refresh_chance())]
		P.WAVE: first = [pct(p.shield/50-1),points(p.shield_regen-10)]
		P.SHARE: first = [p.gift_layers()]
	if P.SECOND[t]:
		p.promoted = t
		p.compile_stats()
		match t:
			P.AIM: second = [pct(p.crit)]
			P.VOLLEY: second = [p.extra]
			P.REPAIR: second = [points(p.armor_regen)]
			P.ASH: second = [pct(p.trail_extension())]
			P.COOL: second = [pct(p.no_heat)]
			P.FUEL: second = [pct(1-p.cost)]
			P.WAVE: second = [pct(p.immune)]
	return [L.t(TEXT[t][0]).format(first),L.t(TEXT[t][1]).format(second)]
