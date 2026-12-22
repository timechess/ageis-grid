extends RefCounted

const L := preload("FlightText.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Voyage := Run.Voyage
const Ordeals := Voyage.Ordeals

static func reserve(r: Run) -> String:
	if r.uses_defense():
		if not r.defense_limit(): return L.t("防线强度由局前策略决定")
		return L.t("防线强度 %d/%d")%[r.defense,r.defense_limit()]
	return L.t("剩余救援 %d 次")%r.rescues

static func trigger_status(r: Run,n: int) -> String:
	if r.unlimited(n):
		return L.t("已触发 %d 次     合计 %d 层")%[r.uses.get(n,0),r.gains.get(n,0)]
	return L.t("已触发 %d / %d 次     合计 %d 层")%[r.uses.get(n,0),r.trigger_limit(n),r.gains.get(n,0)]

static func stage_name(r: Run,id: int) -> String:
	var slot := Voyage.BOSS.find(id)
	if slot<0 or slot>=r.schedule.size(): return Voyage.NAMES[id]
	return (L.t("终焉 · ") if id==15 else "")+L.t(Voyage.Stats.ROWS[r.schedule[slot]][Voyage.Stats.NAME])

static func title(plan: Voyage) -> String:
	if plan.endless: return L.t("无尽  %02d")%plan.endless + ("    "+L.t(Voyage.Stats.ROWS[plan.boss_key][Voyage.Stats.NAME]) if plan.boss_key!="" else "")
	if plan.boss_key!="": return (L.t("终焉 · ") if plan.enhanced else "")+L.t(Voyage.Stats.ROWS[plan.boss_key][Voyage.Stats.NAME])
	return Voyage.NAMES[plan.id]

const TERMS := ["耐久","伤害","非暴露时受到的伤害"]
static func ordeal(choice: Dictionary) -> String:
	var k: int = choice.kind
	if L.english and k==2: return L.t("敌方非暴露时受到的伤害降低 %d%%")%choice.percent
	return L.fmt("敌方%s%s %d%%",[TERMS[k],"降低" if k==2 else "提高",choice.percent])

static func summary(contract: Ordeals) -> String:
	if contract.history.is_empty(): return "尚无苦难"
	var effects := PackedStringArray()
	if contract.hull>1: effects.append(L.t("耐久+%.1f%%")%[(contract.hull-1)*100])
	if contract.power>1: effects.append(L.t("伤害+%.1f%%")%[(contract.power-1)*100])
	if contract.received<1: effects.append(L.t("非暴露减伤%.1f%%")%[(1-contract.received)*100])
	return "   ".join(effects)
