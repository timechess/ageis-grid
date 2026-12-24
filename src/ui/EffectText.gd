extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# Common typography for the dock, handbook, training and archive.
# Cache only values derived from immutable card data and font metrics.
const P := preload("res://src/build/Pacts.gd")
const FONT := preload("res://assets/fonts/Dock.otf")
# Six fleets, then the independent guilds, in Pacts.NAMES order.
const ACCENT := ["ff8266","7cbcff","ffda81","c19bff","ffac61","63e3e6","8ddfcb","efad86","b9dc8a","ff9276","94ddff","9eb9ff","8dddc2","efca84","7acfc7","f1b79c","c0b4ef","eba5d6"]

# Shared between the inspector, discoveries and the archive.
# Keep measurements, faction names and short action terms on one line. A
# short last line is more expensive than a break at a clause boundary.
const PHRASES := ["连续停火","停火计时","满热","搭档","已激活","追加","转职","消耗后","解锁","计入","改扣","免除","回盾等待","消耗","积热","延长","等待","额外提高","Shift","超频能量","过热锁定","热能过载","尾迹聚爆","基础伤害","附加伤害","持续伤害","护甲上限","自然回盾","普通漂移","完美漂移","同一敌舰","以下","不足","每秒","最多","至少","每次","当前","副弹","暴击","护甲","能量","焰流","定向弹射","成功弹射","精准冲撞","弹射","星弹","范围","标记","生效","普通弹","主炮伤害","热量上限","护盾上限","引擎位","护盾位","核心位","武器位","主炮","命中","获得","触发","超频","过载","刻痕","敌舰","伤害","尾迹","冲刺","冲撞","撞击","恢复","护盾","燃料","额外","穿屏","漂移","点火","光束","资金","免费刷新","手动刷新","刷新","抵港","离港","装配","插件","同部位","大阵营","小阵营","同一","目标","累计","持续","降低","提高","释放","发射","热量","首次","发现","精锐","普通","优先","冷却"]
static var text_cache := {}
static var token_cache := {}

static func text_width(s: String,sz: int) -> float:
	return FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x

static func words(body: String) -> PackedStringArray:
	var pos := 0
	var tokens := PackedStringArray()
	if L.english:
		for word in body.split(" ",false):
			tokens.append((" " if tokens.size() else "")+word)
		return tokens
	while pos<body.length():
		var begin := pos
		# Keep opening marks, signs and multipliers with their operand.
		while pos<body.length() and body[pos] in " （“+×": pos += 1
		if pos>=body.length():
			if begin<pos: tokens.append(body.substr(begin))
			break
		var quote_end := body.find("」",pos) if body[pos]=="「" else -1
		if quote_end>=0 and quote_end-pos<10:
			pos = quote_end+1
		elif body[pos] in "0123456789":
			while pos<body.length() and body[pos] in "0123456789.%": pos += 1
			var unit := pos+1 if body.substr(pos,1)==" " else pos
			if body.substr(unit,3)=="点/秒": pos = unit+3
			elif unit<body.length() and body[unit] in "次秒层枚件款发颗个艘道种倍点组段": pos = unit+1
		else:
			var length := 1
			for group: Array in [P.NAMES,PHRASES]:
				for term: String in group:
					if body.substr(pos,term.length())==term:
						length = term.length()
						break
				if length>1: break
			pos += length
		while pos<body.length() and body[pos] in "，。、！？）；：”」": pos += 1
		tokens.append(body.substr(begin,pos-begin))
	return tokens

static func effect_lines(body: String,w: float,sz: int,exact := false) -> PackedStringArray:
	body = L.t(body)
	if "\n" in body:
		var paragraphs := PackedStringArray()
		for line in body.split("\n",false): paragraphs.append_array(effect_lines(line,w,sz,exact))
		return paragraphs
	body = body.strip_edges()
	var key := str(sz)+"/"+str(roundi(w*10))+"/"+body
	if text_cache.has(key): return text_cache[key]
	if text_width(body,sz)<=w:
		text_cache[key] = PackedStringArray([body])
		return text_cache[key]
	if not token_cache.has(body): token_cache[body] = words(body)
	var tokens: PackedStringArray = token_cache[body]
	var total := tokens.size()
	# Shape individual terms once. Verify the actual final lines below so
	# kerning never clips a word or causes a hidden line on a narrow card.
	var widths := PackedFloat32Array()
	var first := PackedFloat32Array()
	for item in tokens:
		var advance := text_width(item,sz)
		widths.append(advance)
		first.append(text_width(item.strip_edges(),sz) if item.begins_with(" ") else advance)
	var best := PackedFloat64Array()
	var stop := PackedInt32Array()
	best.resize(total+1)
	stop.resize(total)
	for i in range(total-1,-1,-1):
		var used := 0.0
		best[i] = INF
		for j in range(i,total):
			used += first[j] if i==j else widths[j]
			if exact: used = text_width("".join(tokens.slice(i,j+1)).strip_edges(),sz)
			if j>i and used>w: break
			var slack := 1.0-used/w
			var cost := best[j+1]+4.0+2.4*slack*slack
			if j+1<total:
				if tokens[j][-1] in "，。；：": cost -= 0.46
				elif tokens[j+1].strip_edges().begins_with("（"): cost -= 0.25
				elif tokens[j][-1] in "不未" or tokens[j].strip_edges() in ["（最多","最多","至少","额外","每秒","消耗","本次"]: cost += 0.65
				elif tokens[j][-1] in "第为每于与在的和将该本仅使或有从按至可对": cost += 0.72
				if tokens[j+1].strip_edges().left(1) in "，。的时后前内中和或倍次": cost += 0.64
			if cost<best[i]:
				best[i] = cost
				stop[i] = j+1
	var lines := PackedStringArray()
	var start := 0
	while start<total:
		var end := stop[start]
		var line := "".join(tokens.slice(start,end)).strip_edges()
		if not exact and text_width(line,sz)>w: return effect_lines(body,w,sz,true)
		lines.append(line)
		start = end
	text_cache[key] = lines
	return lines

# Work from the measured, wrapped line. Prefix widths keep the underlying
# layout unchanged when an amount is printed in a second colour.
static func amounts(canvas: Control,at: Vector2,body: String,sz: int,text: Color,accent: Color) -> void:
	var i := 0
	while i<body.length():
		var start := i
		var numeric := body[i] in "0123456789"
		var close := body.find("」",i) if body[i]=="「" else -1
		if close>=0:
			numeric = true
			i = close+1
		elif numeric:
			while i<body.length() and body[i] in "0123456789.%": i += 1
		else:
			i += 1
			while i<body.length() and body[i] not in "0123456789「": i += 1
		var p := at+Vector2(text_width(body.left(start),sz),0)
		canvas.draw_string(FONT,p,body.substr(start,i-start),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,accent if numeric else text)

# Only label exceptions to normal fitting. Instant goods never enter the hold.
static func usage(d: Dictionary, compact := false) -> String:
	if d.get("stored",false): return L.t("货舱使用")
	if d.get("instant",false): return L.t("即时" if compact else "即时使用")
	if d.cargo: return L.t("货舱" if compact else "货舱有效")
	return ""

static func copy_rule(d: Dictionary) -> String:
	if d.get("stored",false): return L.t("没有精锐效果的消耗品不能三连。")
	if d.get("instant",false): return L.t("每件单独结算，购买后立即使用。")
	if d.get("when","")=="obtain": return L.t("每次获得均生效，换槽不触发。")
	return L.t("同款只生效一件。优先装配中的插件，再看精锐，最后按槽位顺序。")

static func limits(d: Dictionary, actual := -1,elite := false) -> String:
	var cap: int = d.get("elite_cap",d.cap) if elite else d.cap
	if actual>=0: cap = actual
	if d.get("on_triple",false): return L.t("每次三连消耗 1 件")
	if d.get("consume",false): return L.t("一次性" if d.get("instant",false) or d.get("stored",false) else "每港限用 1 件")
	if d.get("when","")=="obtain": return L.t("每次获得均生效")
	if d.get("hybrid",false): return L.t("港内外共用 %d 次")%cap
	if d.has("relay"): return L.t("仅作用于同部位的搭档")
	var timer := ""
	if d.cd:
		var label := L.t("单目标冷却 ") if d.get("per_target_cd",false) else L.t("冷却 ")
		timer = label+String.num((d.get("elite_cd",d.cd) if elite else d.cd)/60.0,2).trim_suffix(".0")+L.t(" 秒")
	if d.has("target"):
		if not cap: return L.t("每次符合条件均生效")
		if d.has("when"): return L.t("每港最多 %d 次")%cap
		if timer: return L.t("每波 %d 次")%cap+"  "+timer
		return L.t("每波最多 %d 次")%cap
	if d.kind in ["经济","调度"] and cap: return L.t("同款每港共用 %d 次")%cap
	return timer

# Explanations are opt-in. Match the live description so the handbook,
# in-port dossier and issued badges never require a separate ID list.
const TERMS := {
	"完美漂移":"入弯速度达 400，0.2 秒内瞄准转 70°、航向转 24° 即触发。",
	"弹射":"激活破阵后，带盾撞开，瞄准并在 0.6 秒内再按 {dash}。",
	"加力":"按住 {dash} 持续推进，燃料耗尽时中止。",
	"有效连撞":"激活破阵，带盾冲撞间隔不超过 1.75 秒。同舰须弹射。",
	"破盾":"舰体自身的护盾降到 0。",
	"擦弹":"速度超过 260，从普通弹旁掠过且未被击中。",
	"格挡":"带盾冲刺时挡住普通弹。破阵挡正面，贯潮锥能挡任意方向。",
	"外盾":"临时防护层，先于舰体护盾吸收伤害。",
	"搭档":"通常指同部位另一槽中生效的插件。策略可指定其他搭档。",
	"原搭档":"上波出战时的搭档，必须留在原位。",
	"高热":"热量达到上限的 75%，未满热且未过热锁定。",
	"叠层":"增加阵营层数。换下插件后保留，激活阵营后生效。",
	"直击":"主炮弹体直接击中目标。",
	"本体":"敌舰的主舰体，通常位于炮台等部件之间。",
	"刻痕":"蚀刻学会的持续伤害。基础上限 10 层，再次施加刷新时长。",
	"超频":"能量满且未满热时按{overdrive}。借时者进阶后 25 点即可启动。",
	"过载":"赤线主炮的伤害和射速达到峰值。通常需要 75% 热量。",
	"满热":"热量达到上限。赤线进阶后可继续开火。",
	"过热锁定":"主炮过热后暂停射击，冷却后即可开火。",
	"普通弹":"尾迹可以拦截的敌弹。",
	"易伤":"目标受到的伤害提高，重复施加只刷新持续时间。",
	"破招":"在敌舰出招时满足打断条件，使招式中止。",
	"精准冲撞":"激活破阵后，带盾冲刺点火 0.15 秒内撞中敌舰。",
	"尾迹耐久":"同段尾迹共用耐久，拦弹和命中都会消耗。耗尽后不再拦弹。",
	"透支":"冲刺时最多借 5 点燃料。下次点火前须先还清。",
	"换批":"同一波中上一批敌舰被清空，下一批入场。",
	"大阵营":"赤线、破阵、借时、蚀刻、彗尾、折盾，决定作战方式。",
	"小阵营":"六大阵营之外的徽章。荣誉席位与独行按件数生效。",
	"战斗小阵营":"精准、连珠、活甲、余烬、冷凝、长燃、回澜。",
	"战斗阵营":"六个大阵营，以及精准、连珠、活甲、余烬、冷凝、长燃、回澜。",
	"手动刷新":"按 {roll} 刷新。优先用免费次数，用完后每次花 1 点资金。",
	"付费刷新":"花费 1 点资金刷新商店。",
	"免费刷新":"可累积并跨港保留。仅限本港的次数优先使用，离港失效。",
	"转职":"为插件增加一个阵营徽章，原有阵营和效果保留。",
	"本港":"从抵港到下一次出击。",
	"点火":"按 {dash} 启动冲刺的瞬间。",
	"副弹":"随主炮射出，造成本次主炮伤害的 40%。",
	"基础撞击":"连撞、精准冲撞和插件加成前的伤害。",
	"带盾":"舰体自身还有护盾。",
	"三连":"3 件同款普通插件合成精锐并触发发现，限有精锐效果的型号。",
	"精锐":"同款普通插件集齐 3 件自动合成，并触发一次发现。",
	"发现":"合成精锐后免费选一件奖励，比商店高一阶，最高六阶。"
}

static func terms(d: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var body: String = d.normal+d.elite+d.note
	for term: String in TERMS:
		if term=="精锐" and (term not in d.normal or "三连" in body): continue
		if term=="小阵营" and "战斗小阵营" in body: continue
		if term=="搭档" and "原搭档" in body: continue
		if term in body or (term=="叠层" and d.kind=="叠层"): result.append(term)
	return result

static func rule_text(id: int) -> String:
	var d: Dictionary = L.DATA[id]
	var text := L.module_text(id,"note")
	if d.kind in ["经济","调度"] or d.get("when","") in ["refresh","sale"]:
		text += " "+copy_rule(d)
	return text
