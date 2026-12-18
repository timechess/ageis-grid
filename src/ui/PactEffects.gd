extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const P := preload("res://src/build/Pacts.gd")
# Displayed values are calculated from the current pact definitions.
const TEXT := [
	["每次积热增加热量上限的 5%，达到 75% 后每次增加 4 点，并进入过载，主炮射速提高 {0}%，伤害提高 {1}%。满热后可继续开火 {2} 秒，随后锁定并冷却。满热期间无法散热，每秒消耗 {3} 点护盾，不足时消耗护甲，至少保留 1 点。消耗会重置回盾等待，无法支付时立即锁定。", "满热时可持续开火。停火期间每秒消耗降至 {1} 点，连续停火 {0} 秒后解除满热并开始散热。重新开火会重置计时并恢复原消耗。"],
	["有盾撞击造成（护盾上限 40% + 撞击前护盾 60%）× {0}% 的伤害，受到的撞击伤害降低 {1}%。冲刺撞击免疫撞伤并回复护盾上限 8% 的护盾（精准冲撞改为回复 12%，回盾冷却 0.8 秒）。弹开后 0.6 秒内再按 {dash} 可满速定向弹射，连续冲撞最多 5 段。", "护盾上限增加 {0} 点，相当于护甲上限的 25%。"],
	["非超频期间主炮命中获得 3 点超频能量。超频能量充满后启动超频持续 8 秒，期间主炮射速额外提高 {0}%，伤害提高 {1}%（同类加成相加）。", "超频能量达到 25 点即可提前启动，主动结束时按剩余时间折算返还超频能量。能量耗尽后每秒消耗 10 点护盾维持超频（不足时改扣护甲，至少保留 1 点护甲），最多续时 3 秒；支付后 1 秒内暂停自然回盾。"],
	["主炮命中时对目标施加 1 层刻痕，每层每 0.5 秒造成 {0} 点持续伤害，持续 10 秒，最多叠加 10 层。再次施加刻痕时刷新所有层数的持续时间。", "尾迹每次造成伤害也会施加 1 层刻痕。每层刻痕伤害提高 30%（已计入数值，每 0.5 秒造成 {0} 点伤害）。"],
	["漂移尾迹变为向外扩张的焰流，每次造成尾迹伤害 {0}% 的基础伤害，直至耐久耗尽或飞出屏幕。普通漂移产生的焰流最终伤害提高 25%，完美漂移改为提高 55%（二者不叠加）。同一敌舰在 1.6 秒内受到 4 次焰流伤害时触发尾迹聚爆，对该目标额外造成 240% 尾迹伤害，对周围敌舰造成一半伤害。", "焰流伤害提高 5%。冲刺点火也会释放焰流，但不会触发漂移相关效果。"],
	["护盾上限增加 {0} 点。主炮每发消耗 1 点护盾（会重置回盾等待），命中时附加相当于护盾上限 {1}% 的伤害。附加伤害不受主炮增伤影响且无法暴击；超频期间免除护盾消耗。", "射击前护盾严格低于上限的 50%（不含 50%）时，主炮开火不再消耗护盾，仍可造成附加伤害。"],
	["主炮伤害提高 {0}%。", "主炮直接命中时有 {0}% 的概率暴击，使本次主炮直接伤害变为 200%（附加伤害不参与暴击）。"],
	["主炮射速提高 {0}%。", "每有 30 层连珠，主炮每次开火额外发射 1 枚副弹（最多 4 枚）。每枚副弹造成主炮基础倍率 40% 的伤害，不暴击且不触发附加伤害与命中效果。当前每次开火额外发射 {0} 枚副弹。"],
	["护甲上限提高 {0}%。", "战斗中每秒修复 {0} 点护甲（不超过护甲上限）。"],
	["尾迹伤害提高 {0}%，每段尾迹的耐久增加 {1} 点。", "普通尾迹的持续时间延长 {0}%（不延长彗尾航社焰流的持续时间）。"],
	["热量上限提高 {0}%。", "主炮每次开火有 {0}% 的概率免除本次积热（不增加也不降低当前热量）。"],
	["燃料上限提高 {0}%。", "冲刺点火和持续加力的燃料消耗降低 {0}%。"],
	["每次刷新商店后，有 {0}% 的概率获得 1 次免费刷新（仅限本轮使用，概率上限 65%，免费刷新也可触发）。货舱中的插件同样计入本阵营激活件数。", ""],
	["激活状态下，分红每累计获得 10 层立即获得 2 点资金（未激活前累计的层数不补发奖励）。每波最多获得 40 层分红，未满 10 层的进度保留至下一波。货舱中的插件同样计入本阵营激活件数。", ""],
	["护盾上限提高 {0}%，自然回盾速度额外提高 {1} 点/秒（仍需经过回盾等待后生效）。", "受击前仍有护盾时，每次受击有 {0}% 的概率完全免疫本次伤害。"],
	["所有大阵营的激活和进阶要求各减少 1 件，改为 2 件激活、5 件进阶。", ""],
	["每波各阵营首次获得层数时，额外获得 {0} 层。初始额外 1 层，每 10 层共研再加 1 层，最多额外 4 层。货舱中的插件也计入共研件数。", ""],
	["仅在舰体恰好装配 1 种有效独行插件（同型号重复装配只计 1 种，货舱不计入）时生效。主炮和尾迹的基础伤害各提高 25%，再计算其他伤害加成。", ""]
]

static func pct(ratio: float) -> String:
	return String.num(ratio*100,1).trim_suffix(".0")

static func points(value: float) -> String:
	return String.num(value,2).trim_suffix(".0")

# The port shows sustained natural ticks on a neutral target. A hit proc
# (e.g. transcription) and temporary target modifiers are separate events.
static func etch_readout(build: P) -> String:
	if not build.active(P.ETCH): return ""
	var tick := roundi(build.tick_damage()*P.ETCH_LIMIT)
	var rate := roundi(60.0/P.BASE_INTERVAL)
	var text := L.t("%d 层刻痕    每次 %d    每秒 %d")%[P.ETCH_LIMIT,tick,tick*rate]
	if build.etch_interval<P.BASE_INTERVAL:
		var full := roundi(60.0/build.etch_interval)
		text += L.t("    ·    满盾时每秒 %d（%d 次）")%[tick*full,full]
	return text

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
			first = [pct(p.fire_rate(false,true)-1),pct(p.shot(false,true)/p.base-1),P.HEAT_WINDOW/60,int(P.HEAT_DRAIN)]
			second = [P.HEAT_RELEASE/60,points(P.HEAT_IDLE_DRAIN)]
		P.RAM:
			first = [pct(p.ram(p.shield)/p.shield),pct(0.30+0.45*p.q(t))]
			second = [points(build.armor*0.25)]
		P.TIME:
			first = [pct(p.time_rate_bonus()),pct(p.shot(true,false)/p.base-1)]
		P.ETCH:
			p.base = build.base
			first = [points(p.tick_damage())]
			p.promoted = t
			second = [points(p.tick_damage())]
		P.FLAME: first = [pct(p.trail/p.base)]
		P.FOLD: first = [points(p.shield-50),pct(p.attached/p.shield)]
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
