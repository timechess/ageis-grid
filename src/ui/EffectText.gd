extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

# Common typography for the dock, handbook, training and archive.
# Cache only values derived from immutable card data and font metrics.
const P := preload("res://src/build/Pacts.gd")
const D := preload("res://src/build/Modules.gd").DATA
const FONT := preload("res://assets/fonts/Dock.otf")
# Six fleets, then the independent guilds, in Pacts.NAMES order.
const ACCENT := ["ff8266","7cbcff","ffda81","c19bff","ffac61","63e3e6","8ddfcb","efad86","b9dc8a","ff9276","94ddff","9eb9ff","8dddc2","efca84","7acfc7","f1b79c","c0b4ef","eba5d6"]
static var face_cache := {}

# Shared between the inspector, discoveries and the archive.
# Keep measurements, faction names and short action terms on one line. A
# short last line is more expensive than a break at a clause boundary.
const PHRASES := ["连续停火","停火计时","满热","搭档","已激活","追加","转职","消耗后","解锁","计入","改扣","免除","回盾等待","消耗","积热","延长","等待","额外提高","Shift","超频能量","过热锁定","热能过载","尾迹聚爆","基础伤害","附加伤害","持续伤害","护甲上限","自然回盾","普通漂移","完美漂移","同一敌舰","以下","不足","每秒","最多","至少","每次","当前","副弹","暴击","护甲","能量","焰流","定向弹射","成功弹射","精准冲撞","弹射","星弹","范围","标记","生效","普通敌弹","主炮伤害","热量上限","护盾上限","引擎位","护盾位","核心位","武器位","主炮","命中","获得","触发","超频","过载","刻痕","敌舰","伤害","尾迹","冲刺","冲撞","撞击","恢复","护盾","燃料","额外","穿屏","漂移","点火","光束","资金","手动刷新","刷新","抵港","离港","装配","插件","同部位","大阵营","小阵营","同一","目标","累计","持续","降低","提高","释放","发射","热量","首次","发现","精锐","普通","优先","冷却"]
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

static func face_lines(n: int,w: float) -> Dictionary:
	var key := (n*2+int(L.english))*1024+roundi(w)
	if face_cache.has(key): return face_cache[key]
	var d: Dictionary = D[n]
	# The shelf has its own copy. Never shorten or parse a rules sentence.
	var lines: PackedStringArray = L.brief(d).split("\n")
	var sz := 21
	for line: String in lines:
		while sz>(15 if L.english else 19) and text_width(line,sz)>w: sz -= 1
	if lines.size()==1 and text_width(lines[0],sz)>w:
		lines = effect_lines(L.brief(d),w,sz)
	var pitch := 30
	var top := 369-roundi((lines.size()-1)*pitch*0.5)
	var face := {"lines":lines,"font":sz,"pitch":pitch,"top":top}
	face_cache[key] = face
	return face

# Compare the same figures in otherwise identical rules. Do not present
# a changed trigger or target as a numeric bonus. Fallback to the full text
# for an unknown template instead of guessing at a new module's semantics.
static var quantity := RegEx.create_from_string(r"(\d+(?:\.\d+)?%?)( (?:个百分点|像素|点(?:资金|超频能量|护盾和燃料|护盾|燃料|外盾|护甲|伤害)?|外盾|燃料|枚瓣片|[层发次件枚款秒倍盾束遍弹]))?")
static var change_cache := {}

static func promotion(n: int) -> String:
	var key := 2*n+int(L.english)
	if change_cache.has(key): return change_cache[key]
	var d: Dictionary = D[n]
	var result := ""
	if n==7: result = "每 2 次付费刷新  →  每次付费刷新"
	elif n==21: result = "保留 1 件  →  最多 2 件"
	elif n==82: result = "上架 1 款  →  最多 2 款"
	elif n==28: result = "武器槽  →  任一已装配件"
	elif n==59: result = "候选 1 款  →  至多 2 款"
	elif n==42: result = "重抽 1 次  →  2 次，可保留 1 件"
	elif d.normal!=d.elite and quantity.sub(d.normal,"#",true)==quantity.sub(d.elite,"#",true):
		var normal := quantity.search_all(d.normal)
		var elite := quantity.search_all(d.elite)
		var spans := PackedStringArray()
		for i in normal.size():
			if normal[i].get_string()==elite[i].get_string(): continue
			var a := normal[i].get_string(1)
			var b := elite[i].get_string(1)
			var unit := elite[i].get_string(2)
			if normal[i].get_string(2)!=unit: return ""
			if unit==" 点" and d.kind=="经济": unit = " 点资金"
			if unit==" 个百分点":
				a += "%"
				b += "%"
				unit = ""
			if unit.is_empty() and not b.ends_with("%") and d.elite.left(elite[i].get_start()).ends_with("半径 "):
				a = L.t("半径 ")+a
			if L.english and unit in [" 秒"," 倍"]: a += L.t(unit)
			spans.append(a+" → "+b+L.t(unit))
		result = (" · " if spans.size()>2 else "    ·    ").join(spans)
	result = L.t(result)
	change_cache[key] = result
	return result

static func limits(d: Dictionary) -> String:
	if d.get("consume",false): return L.t("一次性" if d.get("instant",false) else "一次性 · 每港 1 次")
	if d.kind=="叠层": return L.t("每港最多 %d 次" if d.get("target",0)==-3 else "每波最多 %d 次")%d.cap
	if d.kind=="经济": return L.t("每轮最多 %d 次")%d.cap
	if d.cd: return L.t("冷却 ")+String.num(d.cd/60.0,2).trim_suffix(".0")+L.t(" 秒")
	return L.t(str(d.get("limit","")))

# Explanations are opt-in. Match the live description so the handbook,
# in-port dossier and issued badges never require a separate ID list.
const TERMS := {
	"完美漂移":"速度达 400，0.2 秒内点火，鼠标转 70°、航向转 24°。",
	"弹射":"激活破阵，带盾撞开后瞄准方向，松开再按 {dash}。",
	"加力":"按住 {dash} 持续推进，燃料耗尽时中止。",
	"有效连撞":"激活破阵，带盾冲撞间隔不超过 1.75 秒。同舰须弹射。",
	"破盾":"舰体自身的护盾降到 0。",
	"擦弹":"速度超过 260，从普通敌弹旁掠过且未被击中。",
	"格挡":"激活破阵或装上贯潮锥，带盾冲刺时挡住正面普通弹。",
	"外盾":"临时防护层，先于舰体护盾吸收伤害。",
	"搭档":"同部位另一槽里生效的插件。",
	"直击":"主炮弹体直接击中目标。",
	"本体":"敌舰的主舰体，通常位于炮台等部件之间。",
	"刻痕":"蚀刻学会的持续伤害。最多 10 层，再次施加会刷新时长。",
	"超频":"能量充满且主炮未锁定时按{overdrive}启动，开火不积热。",
	"过载":"激活赤线重工后，热量达到 75% 时主炮增伤、提速。",
	"满热":"热量达到上限。激活赤线后，可消耗护盾或护甲继续射击。",
	"过热锁定":"主炮过热后暂停射击，冷却后即可开火。",
	"普通弹":"尾迹可以拦截的敌弹。",
	"易伤":"目标受到的伤害提高，重复施加只刷新持续时间。",
	"破招":"在首领出招期间达成该招的打断条件。",
	"精准冲撞":"激活破阵后，带盾冲刺点火 0.15 秒内撞中敌舰。",
	"尾迹耐久":"同一次漂移的尾迹共用耐久，拦弹时消耗，耗尽即消散。",
	"透支":"冲刺时最多借 5 点燃料。下次点火前须先还清。",
	"换批":"同一波中上一批敌舰被清空，下一批入场。",
	"大阵营":"赤线、破阵、借时、蚀刻、彗尾、折盾，决定作战方式。",
	"小阵营":"六大阵营之外的徽章。荣誉席位与独行按件数生效。",
	"重抽":"免费换一组发现奖励。",
	"手动刷新":"按 {roll} 刷新，先用免费次数，用完后每次花 1 点资金。",
	"付费刷新":"花费 1 点资金刷新商店。",
	"转职":"为插件增加一个阵营徽章，原有阵营和效果保留。",
	"本港":"从抵港到下一次出击。",
	"点火":"按 {dash} 启动冲刺的瞬间。",
	"副弹":"随主炮同时射出的小型弹体。",
	"基础撞击":"连撞、精准冲撞和插件加成前的伤害。",
	"带盾":"舰体自身还有护盾。",
	"精锐":"同款普通插件集齐 3 件自动合成，并触发一次发现。",
	"发现":"合成精锐后免费选一件奖励，比商店高一阶，最高六阶。"
}

static func terms(d: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var body: String = d.name+d.brief+d.normal+d.elite+d.get("note","")
	for term: String in TERMS:
		if term=="精锐" and term not in d.normal: continue
		if term in body: result.append(term)
	return result

static func rule_text(d: Dictionary) -> String:
	return d.get("note","同一型号只生效一件。卸下插件保留已有层数。")
