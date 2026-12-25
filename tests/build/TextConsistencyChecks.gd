extends Node

const S := preload("res://src/build/Strategies.gd")
const M := preload("res://src/build/Modules.gd")
const EN := preload("res://src/ui/locale/English.gd").MESSAGES
const CARDS := preload("res://src/ui/locale/ModulesEN.gd").CARDS
# Per-card exceptions for amounts implemented inline in orders and combat controllers.
const INLINE := {
	S.TRAIN:[1], S.RELAUNCH:[3], S.RETEST:[1], S.VETERANS:[1], S.CROSS:[20],
	S.FIREPOWER:[2,10], S.FOCUS:[5], S.REQUISITION:[3,1], S.RELIEF:[4,8,12],
	S.GRADUATE:[3], S.COPY:[5,10], S.BARRIER:[3,15], S.SALVAGE:[50],
	S.FURNACE:[1,25], S.DELIVERY:[2], S.ANALYSIS:[1,2], S.FORECAST:[50], S.PRISM:[1,6,4]
}
# English spells out the ordinal, or expresses a fraction as a percentage.
const TRANSLATED := {S.FIREPOWER:[10,2]}
# Distances, thresholds and timings not stored in the module catalogue.
const NOTES := {
	4:[1],35:[260],39:[1],41:[40],46:[60],47:[2,4],50:[1],52:[0.2,12,60,9,48,10],
	59:[6],60:[2],62:[1,2],72:[12,0.25],74:[3,0.2],79:[1],81:[220],85:[6,44,240],87:[140,290],
	88:[4],89:[360],90:[10,180],91:[0,240,160,400,18,54,328,688],96:[1],97:[165],98:[0.4],99:[0.4,0.2,6,36,240],
	101:[4],104:[0.25],106:[400,800],107:[220],109:[230],112:[232,92],115:[0.4,1,6,9],
	118:[4],119:[1],120:[0.3],125:[5],126:[12,58,240],128:[75],148:[120,360,1,240,600],150:[2,1,180],
	151:[2,1,540],154:[12],164:[3]
}
var number := RegEx.new()
var grant := RegEx.new()
var percent := RegEx.new()
var count := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func numbers(line: String) -> Array:
	var result := []
	for hit: RegExMatch in number.search_all(line):
		var token := hit.get_string()
		result.append(token.to_float() if "." in token else token.to_int())
	return result

func percentages(line: String) -> Array:
	var values := []
	for hit: RegExMatch in percent.search_all(line): values.append(hit.get_string(1).to_float())
	values.sort()
	return values

func contains_unit(line: String, value: float, unit: String) -> bool:
	for hit: RegExMatch in number.search_all(line):
		if is_equal_approx(hit.get_string().to_float(),value) and line.substr(hit.get_end()).begins_with(unit):
			return true
	return false

func grade(id: int, card: Dictionary, rank: int) -> void:
	var line: String = card.normal if rank==1 else card.elite
	var english: String = CARDS[id][rank]
	var label := "%d rank %d / %s" % [id,rank,line]
	check("倍" not in line and percentages(line)==percentages(english),label+" percentages")
	if card.get("amount",0)>0:
		var amount: int = card.amount if rank==1 else card.get("elite_amount",card.amount+1)
		var awards := grant.search_all(line)
		# 79 lists its departure bonus before its in-flight award.
		check(not awards.is_empty() and awards[-1 if id==79 else 0].get_string(1).to_int()==amount,label+" grant")
	if id==71:
		var seconds := float(card.cd)/60.0
		check(card.per_target_cd and contains_unit(line,seconds," 秒") and contains_unit(english,seconds,"s"),label+" cooldown")
		check("同一目标" in line and "per target" in english,label+" per target")
	if not card.has("power"): return
	var scale := 100 if id in [52,85,87,101,104,106,126] else 1
	var unit := " 枚" if id==41 else (" 秒" if id==86 else "%")
	check(contains_unit(line,card.power[rank-1]*scale,unit),label+" power")
	if card.has("per_layer"):
		check(contains_unit(line,card.per_layer[rank-1]*scale," 个百分点"),label+" per layer")

func _ready() -> void:
	grant.compile("[+]([0-9]+)")
	percent.compile("([0-9]+(?:[.][0-9]+)?)%")
	number.compile("[0-9]+(?:[.][0-9]+)?")
	var names := {}
	for id: int in S.candidates([]):
		var card: Dictionary = S.CARDS[id]
		var english := ""
		for key: String in ["name","effect","upgrade"]:
			var line: String = card[key]
			if line.is_empty(): continue
			check(not EN.get(line,"").is_empty(),"Missing translation " + line)
			if key=="name": names[EN.get(line,"")] = id
			else: english += " " + EN.get(line,"")
		var expected: Array = INLINE.get(id,[])
		check("倍" not in card.effect+card.upgrade,card.name+" percentages")
		check(numbers(card.effect+" "+card.upgrade)==expected,card.name)
		check(numbers(english)==TRANSLATED.get(id,expected),english)
	check(names.size()==S.candidates([]).size(),"Strategy IDs")
	check(CARDS.size()==M.DATA.size(),"Module count")
	for id: int in NOTES: check(M.DATA.has(id),"Retired module %d"%id)
	for id: int in M.DATA:
		check(CARDS.has(id) and CARDS[id].size()==5,"English module %d" % id)
		if not CARDS.has(id): continue
		var card: Dictionary = M.DATA[id]
		grade(id,card,1)
		grade(id,card,2)
		check("倍" not in card.note,card.name+" notes")
		var values: Array = NOTES.get(id,[]).duplicate()
		for key: String in ["amount","elite_amount","every","cap","elite_cap","power","per_layer"]:
			if not card.has(key): continue
			if card[key] is Array: values.append_array(card[key])
			elif card[key]>0: values.append(card[key])
		for key: String in ["cd","duration"]:
			if card.get(key,0)>0: values.append(card[key]/60.0)
		if id==16: values.append_array([3,card.amount+3,card.elite_amount+6])
		if id==92:
			values.append(3.1)
			for percent: int in card.power: values.append(3.1*(1-percent/100.0))
		for line: String in [card.note,CARDS[id][3]]:
			for n: Variant in numbers(line):
				check(values.any(func(v: Variant) -> bool: return is_equal_approx(v,n)),"%d / %s" % [id,line])
	print("TextConsistency checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
