extends RefCounted

# Stable identifiers are shared by saves, the local selection panel and
# the authoritative team draft. Zero is reserved for pre-strategy saves.
enum {
	NONE, TRAIN, TRADE, RELAUNCH, RETEST, SUPPLY, VETERANS,
	CROSS, MATCH, FIREPOWER, FOCUS, REQUISITION, RELIEF,
	REMOTE, LISTENER, GRADUATE, COPY, TURRET, BARRIER,
	FURNACE, SALVAGE, DELIVERY, ANALYSIS, FORECAST, PRISM
}
const CARDS := [
	{},
	{"id": TRAIN, "targets": &"slot", "hook": &"train", "cost": 0,
		"note": "选有战斗叠层次数的插件。", "name": "加训名额", "active": true, "defense": 29, "effect": "每波选一件插件，战斗叠层次数上限加 1。", "upgrade": ""},
	{"id": TRADE, "targets": &"shelf", "hook": &"trade", "cost": 0,
		"note": "可选舰体或货舱中的插件。即时商品不能交换。", "name": "以旧换新", "active": true, "defense": 27, "effect": "每港可将一件持有的插件与商店的一件插件互换。", "upgrade": ""},
	{"id": RELAUNCH, "targets": &"slot", "hook": &"relaunch", "cost": 0,
		"note": "离港时，所选插件须能正常叠层。", "name": "再次离港", "active": true, "defense": 27, "effect": "从第 3 港起，每逢奇数港，额外触发一件插件的离港叠层。", "upgrade": ""},
	{"id": RETEST, "targets": &"owned", "hook": &"retest", "cost": 1,
		"note": "可以选择货舱里的插件。", "name": "复验", "active": true, "defense": 25, "effect": "每逢偶数港，可花 1 点资金再触发一件插件的「获得时」叠层。", "upgrade": ""},
	{"id": SUPPLY, "targets": &"none", "hook": &"supply", "cost": 0,
		"note": "本策略赠送的免费刷新仅限本港，优先使用。", "name": "顺风补给", "active": false, "defense": 26, "effect": "每港首次付费刷新，送一次免费刷新。", "upgrade": ""},
	{"id": VETERANS, "targets": &"slot", "hook": &"veterans", "cost": 1,
		"note": "不会永久变为精锐。", "name": "临战授勋", "active": true, "defense": 24, "effect": "每港可花 1 点资金，选一件已装配的普通插件。下次战斗中，它视为精锐。", "upgrade": ""},
	{"id": CROSS, "targets": &"none", "hook": &"cross", "cost": 0,
		"note": "同一部位的两件插件互为搭档。", "name": "交叉编队", "active": false, "defense": 29, "effect": "每有一对搭档分属两个已激活的大阵营，基础主炮伤害提高 20%。", "upgrade": ""},
	{},
	{"id": FIREPOWER, "targets": &"none", "hook": &"firepower", "cost": 0,
		"note": "共研、幸运签、分红、独行和荣誉席位不计入。", "name": "联合火力", "active": false, "defense": 26, "effect": "每激活 2 个战斗阵营，基础主炮伤害提高 10%。", "upgrade": ""},
	{"id": FOCUS, "targets": &"slot", "hook": &"focus", "cost": 0,
		"note": "离港前可改选，只结算最后选定的插件。", "name": "重点培养", "active": true, "defense": 29, "effect": "每港选一件已装配的插件，离港时为它已激活的战斗阵营各叠 5 层。", "upgrade": ""},
	{"id": REQUISITION, "targets": &"procure", "hook": &"requisition", "cost": 1,
		"note": "须有空货舱。插件不超过商店阶位，没有匹配阵营时从其余战力插件中抽取。", "name": "备战采购", "active": true, "defense": 25, "effect": "每 3 港可花 1 点资金，随机获得一件战力插件，优先从已激活的阵营中抽取。", "upgrade": ""},
	{"id": RELIEF, "targets": &"none", "hook": &"relief", "cost": 0,
		"note": "凭证存入货舱，使用时再选择已装配的插件。", "name": "转职补给", "active": false, "defense": 28, "effect": "第 4、8、12 港各获得一张随机阵营的转职凭证。", "upgrade": ""},
	{"id": REMOTE, "targets": &"partner", "hook": &"remote", "cost": 0,
		"note": "双方保留原搭档，可在休整港随时调整。", "name": "隔舱接线", "active": true, "defense": 23, "effect": "让两件不同部位的已装配插件额外成为搭档。", "upgrade": ""},
	{},
	{"id": GRADUATE, "targets": &"slot", "hook": &"graduate", "cost": 0,
		"note": "训练期间不能改选。卸下后进度清零，需重新指定。", "name": "结业考核", "active": true, "defense": 27, "effect": "指定一件已装配的普通插件，随舰完成 3 波战斗后升为精锐。", "upgrade": ""},
	{"id": COPY, "targets": &"none", "hook": &"copy", "cost": 0,
		"note": "存入货舱，不占用商店库存。", "name": "双份样品", "active": false, "defense": 25, "effect": "第 5、10 港各获得一枚复铸令。", "upgrade": ""},
	{},
	{"id": BARRIER, "targets": &"none", "hook": &"barrier", "cost": 0,
		"note": "护甲和护盾的加成与同类加成相加，不改变基础值。", "name": "精锐骨干", "active": false, "defense": 32, "effect": "每装配一件 3 阶及以下的精锐插件，基础主炮伤害、护甲上限和护盾上限各提高 15%。", "upgrade": ""},
	{"id": FURNACE, "targets": &"none", "hook": &"furnace", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "炉前学徒", "active": false, "defense": 26, "effect": "每港首次购买赤线重工插件时，售价降低 1 点。", "upgrade": "过载时主炮直击伤害提高 25%。"},
	{"id": SALVAGE, "targets": &"none", "hook": &"salvage", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "拆船回扣", "active": false, "defense": 27, "effect": "每港首次卖出上波出战的插件，送一次免费刷新，优先上架一件破阵舰团插件。", "upgrade": "精准冲撞额外造成 50% 冲撞伤害。"},
	{"id": DELIVERY, "targets": &"none", "hook": &"delivery", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "定时到货", "active": false, "defense": 25, "effect": "商店每次升阶，都补一件借时者插件。", "upgrade": "超频时间额外延长 2 秒。"},
	{"id": ANALYSIS, "targets": &"none", "hook": &"analysis", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "留样分析", "active": false, "defense": 26, "effect": "每港首次买入蚀刻学会插件，原货位补一件同阶插件，售价降低 1 点。", "upgrade": "主炮直击刻痕已满的敌舰，额外结算 2 次刻痕伤害。"},
	{"id": FORECAST, "targets": &"none", "hook": &"forecast", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "追星预报", "active": false, "defense": 27, "effect": "整排冻结后，下港首次手动刷新优先上架一件彗尾航社插件。", "upgrade": "完美漂移留下的焰流伤害提高 50%。"},
	{"id": PRISM, "targets": &"owned", "hook": &"prism", "cost": 1,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "棱镜置换", "active": true, "defense": 24, "effect": "每港可花 1 点资金，将一件普通插件随机换成同阶折盾工坊插件。", "upgrade": "带盾时主炮每直击 6 次，追加一次折盾工坊附伤，恢复 4 点护盾。"}
]
const DRAFT_MS := 30000
const MAX_DEFENSE := 32
const CLEAR_GOALS := [1,3,5]
const FRAME_BITS := 2

static func frame(wins: int) -> int:
	var grade := 0
	for n: int in CLEAR_GOALS:
		if wins>=n: grade += 1
	return grade

# Lobby packets carry two bits per design. Raw counts and scores stay local.
static func ribbons(wins: PackedInt32Array) -> int:
	var code := 0
	for id in range(1,mini(wins.size(),CARDS.size())):
		code |= frame(wins[id]) << ((id-1)*FRAME_BITS)
	return code

static func valid_ribbons(code: int) -> bool:
	return code>=0 and code < (1 << ((CARDS.size()-1)*FRAME_BITS))

static func ribbon(code: int,id: int) -> int:
	return (code >> ((id-1)*FRAME_BITS)) & 3 if valid(id) else 0

static func valid(id: int) -> bool:
	return id>NONE and id<CARDS.size() and not CARDS[id].is_empty()

static func limit(id: int) -> int:
	return CARDS[id].defense if valid(id) else 30

static func candidates(taken: Array) -> Array:
	return range(1,CARDS.size()).filter(func(n: int) -> bool: return valid(n) and n not in taken)

static func faction(id: int) -> int:
	return id-FURNACE if id>=FURNACE else -1
