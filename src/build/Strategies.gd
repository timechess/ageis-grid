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
	{"id": TRADE, "targets": &"none", "hook": &"trade", "cost": 0,
		"note": "卖出上波出战的那一件才生效。", "name": "以旧换新", "active": false, "defense": 27, "effect": "每港首次卖出上波出战的插件后，下一件不同款插件售价降低 2 点。", "upgrade": ""},
	{"id": RELAUNCH, "targets": &"slot", "hook": &"relaunch", "cost": 0,
		"note": "离港时，所选插件须能正常叠层。", "name": "再次离港", "active": true, "defense": 27, "effect": "从第 3 港起，每逢奇数港，额外触发一件插件的离港叠层。", "upgrade": ""},
	{"id": RETEST, "targets": &"owned", "hook": &"retest", "cost": 1,
		"note": "可以选择货舱里的插件。", "name": "复验", "active": true, "defense": 25, "effect": "每逢偶数港，可花 1 点资金再触发一件插件的「获得时」叠层。", "upgrade": ""},
	{"id": SUPPLY, "targets": &"none", "hook": &"supply", "cost": 0,
		"note": "免费刷新不会带到下港。", "name": "顺风补给", "active": false, "defense": 26, "effect": "每港首次付费刷新，送一次免费刷新。", "upgrade": ""},
	{"id": VETERANS, "targets": &"pair", "hook": &"veterans", "cost": 0,
		"note": "选上波一起出战且位置不变的一对搭档。", "name": "熟练搭档", "active": true, "defense": 24, "effect": "选一对上波出战且位置不变的搭档，本波战斗中两件都视为精锐。每局两次。", "upgrade": ""},
	{"id": CROSS, "targets": &"none", "hook": &"cross", "cost": 0,
		"note": "同一部位的两件插件互为搭档。", "name": "交叉编队", "active": false, "defense": 29, "effect": "搭档分属两个已激活的大阵营时，每对提供 10 点初始超频能量。", "upgrade": ""},
	{"id": MATCH, "targets": &"pair", "hook": &"match", "cost": 0,
		"note": "从左到右，按各自的徽章顺序结算。", "name": "并行校准", "active": true, "defense": 26, "effect": "每港选一对同阶搭档。离港时，各为自己首个已激活的小阵营叠 2 层。", "upgrade": ""},
	{"id": FIREPOWER, "targets": &"none", "hook": &"firepower", "cost": 0,
		"note": "经济阵营不计入战斗阵营。", "name": "联合火力", "active": false, "defense": 26, "effect": "从第 3 种战斗阵营起，每多激活一种，主炮直击伤害提高 6%，最多提高 18%。", "upgrade": ""},
	{"id": FOCUS, "targets": &"slot", "hook": &"focus", "cost": 0,
		"note": "第 3、6、9、12、15 港可用。", "name": "重点培养", "active": true, "defense": 29, "effect": "每 3 港选一件在舰插件，它已激活的战斗阵营各叠 3 层。", "upgrade": ""},
	{"id": REQUISITION, "targets": &"shelf", "hook": &"requisition", "cost": 1,
		"note": "选要替换的货位。上架后仍需购买。", "name": "备战采购", "active": true, "defense": 25, "effect": "最后两港可花 1 点资金，指定已激活的战斗阵营，上架一件战力插件。每局一次。", "upgrade": ""},
	{"id": RELIEF, "targets": &"reserve", "hook": &"relief", "cost": 0,
		"note": "替补来自货舱，换班不能让战斗阵营掉档。返港后归位。", "name": "临阵换班", "active": true, "defense": 28, "effect": "首领战前，选一件插件。它离港叠层后，换上货舱中同阵营的战力插件。", "upgrade": ""},
	{"id": REMOTE, "targets": &"partner", "hook": &"remote", "cost": 0,
		"note": "先选依靠搭档叠层的插件，再选一件远处的搭档。", "name": "隔舱接线", "active": true, "defense": 26, "effect": "每波可让一件叠层插件与其他部位的插件搭档。", "upgrade": ""},
	{"id": LISTENER, "targets": &"none", "hook": &"listener", "cost": 0,
		"note": "只给受助插件的其他战斗阵营叠层。", "name": "旁听席", "active": false, "defense": 29, "effect": "帮其他插件叠层时，也为它其余已激活的战斗阵营各叠 3 层。每港一次。", "upgrade": ""},
	{"id": GRADUATE, "targets": &"slot", "hook": &"graduate", "cost": 0,
		"note": "每港最多记一次。改选会清空进度。", "name": "结业考核", "active": true, "defense": 27, "effect": "选一件普通战力插件。它在 3 个不同港口获得其他插件的叠层后，升为精锐。", "upgrade": ""},
	{"id": COPY, "targets": &"owned", "hook": &"copy", "cost": 0,
		"note": "从卡池取一件同款，能参与三连。", "name": "双份样品", "active": true, "defense": 25, "effect": "第 5、10 港，各复制一件持有的普通插件。", "upgrade": ""},
	{"id": TURRET, "targets": &"none", "hook": &"turret", "cost": 0,
		"note": "每次漂移各有一次补射机会。", "name": "随行炮台", "active": false, "defense": 28, "effect": "每次漂移的尾迹首次命中敌舰本体时，向它补射一发主炮。冷却 2 秒。", "upgrade": ""},
	{"id": BARRIER, "targets": &"none", "hook": &"barrier", "cost": 0,
		"note": "外盾先于护盾抵挡伤害。", "name": "护航屏障", "active": false, "defense": 32, "effect": "首领战开始时和之后每 15 秒，获得 10 点外盾，持续 8 秒。", "upgrade": ""},
	{"id": FURNACE, "targets": &"none", "hook": &"furnace", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "炉前学徒", "active": false, "defense": 26, "effect": "每港首次购买赤线重工插件时，售价降低 1 点。", "upgrade": "过载时主炮直击伤害提高 25%。"},
	{"id": SALVAGE, "targets": &"none", "hook": &"salvage", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "拆船回扣", "active": false, "defense": 27, "effect": "每港首次卖出上波出战的插件，送一次免费刷新，优先上架一件破阵舰团插件。", "upgrade": "精准冲撞额外造成一半冲撞伤害。"},
	{"id": DELIVERY, "targets": &"none", "hook": &"delivery", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "定时到货", "active": false, "defense": 25, "effect": "商店每次升阶，都补一件借时者插件。", "upgrade": "每战前两次超频各延长 2 秒。"},
	{"id": ANALYSIS, "targets": &"none", "hook": &"analysis", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "留样分析", "active": false, "defense": 26, "effect": "每港首次买入蚀刻学会插件，原货位补一件同阶插件，售价降低 1 点。", "upgrade": "主炮直击刻痕已满的敌舰，额外结算 2 次刻痕伤害。"},
	{"id": FORECAST, "targets": &"none", "hook": &"forecast", "cost": 0,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "追星预报", "active": false, "defense": 27, "effect": "整排冻结后，下港首次手动刷新优先上架一件彗尾航社插件。", "upgrade": "完美漂移留下的焰流伤害提高 50%。"},
	{"id": PRISM, "targets": &"shield", "hook": &"prism", "cost": 1,
		"note": "战斗效果取代初始效果。少于 6 件时暂停生效。", "name": "棱镜置换", "active": true, "defense": 24, "effect": "每港可花 1 点资金，将护盾位的一件普通插件随机换成同阶折盾工坊插件。", "upgrade": "带盾时主炮每直击 6 次，追加一次折盾工坊附伤，恢复 4 点护盾。"}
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
	return id>NONE and id<CARDS.size()

static func limit(id: int) -> int:
	return CARDS[id].defense if valid(id) else 30

static func candidates(taken: Array) -> Array:
	return range(1,CARDS.size()).filter(func(n: int) -> bool: return n not in taken)

static func faction(id: int) -> int:
	return id-FURNACE if id>=FURNACE else -1
