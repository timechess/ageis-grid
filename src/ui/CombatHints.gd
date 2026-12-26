extends RefCounted

const L := preload("FlightText.gd")
const Field := preload("res://src/combat/Sector.gd")
const ClockBoss := preload("res://src/enemies/bosses/LastHour.gd")

# A boss chooses the current tell. Only the display formats clocks and captions.
static func boss_hint(boss: Field.Boss) -> String:
	var key := boss.hint()
	match key:
		Field.Boss.STUN_HINT: return L.t(key)%(boss.stun/60.0)
		ClockBoss.MIRROR_HINT: return L.t(key)+L.t(boss.advice)
		ClockBoss.BELL_HINT: return L.t(key)%(boss as ClockBoss).toll+L.t(boss.advice)
	return L.t(key)

const Drills := preload("res://src/training/DrillBook.gd")

static func describe(field: Field) -> String:
	if field.boss: return boss_hint(field.boss)
	if field.waves.size() and not field.waves[0].is_empty() and field.waves[0][0] in Field.Stats.DRILLS:
		return Drills.description("".join(field.waves))
	if field.intro>0:
		var names := PackedStringArray()
		for k in field.waves[field.wave]: names.append(L.t(Field.Stats.caption(k)))
		return "    ·    ".join(names)
	for z in field.zones:
		if z.spent or z.expired() or z.age>=z.windup+z.duration: continue
		match z.tag:
			"wire": return "击破任一端，切断雷索"
			"seam": return "离开折跃裂隙，或击毁施术舰"
			"recoil": return "从盾后青色缺口穿过反击波"
			"pincer": return "钳卫正在合围，转向离开夹击线"
			"glass": return "击碎镜片，切断折射"
			"tide": return "从青色缺口逆向穿过潮环"
			"needle": return "锁定后横穿射线"
			"choir": return "击破共鸣浮标，瓦解回声"
	if field.stream:
		for b in field.active:
			if b.seeking: return "红光追踪，用尾迹拦截或穿屏诱弹撞墙"
	for u in field.units:
		if u.jump>0: return "占据折跃信标可阻止敌舰折跃"
		if u.k=="V" and u.alarm>0: return "高速穿过金环，回收燃料并打断飞梭"
		if u.k=="knot": return "击破两枚网结，截断光网"
		if u.k=="mote": return "摧毁螺壳周围的弹仓，打断齐射"
	if field.live("C").size()>1: return "引诱冲锋舰聚集，击破一艘引发连锁"
	if field.live("H").size(): return "连击修补舰三次，或高速穿过修复线"
	if field.live("M").size() and field.live("pod").size(): return "击破雷舱削弱布雷艇，再歼灭本体"
	if field.live("B").size(): return "绕至盾后，或正面连击引出反击与破绽"
	if field.live("L").size(): return "摧毁等离子球可打断光束"
	if field.live("g").size(): return "从青色豁口穿过引力波"
	if field.live("T").size(): return "热蚀环命中时增加热量"
	return "消灭本批敌舰"
