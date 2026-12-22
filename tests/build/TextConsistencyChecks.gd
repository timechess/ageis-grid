extends Node

const S := preload("res://src/build/Strategies.gd")
const M := preload("res://src/build/Modules.gd")
const EN := preload("res://src/ui/locale/English.gd").MESSAGES
const CARDS := preload("res://src/ui/locale/ModulesEN.gd").CARDS
# Per-card exceptions for amounts implemented inline in orders and combat controllers.
const INLINE := {
	S.TRAIN:[1], S.TRADE:[2], S.RELAUNCH:[3], S.RETEST:[1], S.CROSS:[10], S.MATCH:[2],
	S.FIREPOWER:[3,6,18], S.FOCUS:[3,3], S.REQUISITION:[1], S.LISTENER:[3],
	S.GRADUATE:[3], S.COPY:[5,10], S.TURRET:[2], S.BARRIER:[15,10,8],
	S.FURNACE:[1,25], S.DELIVERY:[2], S.ANALYSIS:[1,2], S.FORECAST:[50], S.PRISM:[1,6,4]
}
# English spells out the ordinal, or expresses a fraction as a percentage.
const TRANSLATED := {S.FIREPOWER:[6,18], S.FOCUS:[3], S.SALVAGE:[50]}
# Distances, thresholds and timings not stored in the module catalogue.
const NOTES := {
	4:[1],12:[0.25],21:[1],35:[260],39:[1],41:[40],46:[60],47:[2,4],50:[1],52:[10],
	59:[6],60:[2],62:[1,2],72:[12,0.25],74:[3,0.2,0.25],79:[1],81:[220],87:[140,290],
	88:[4],89:[360],90:[10,180],91:[260],96:[1],97:[165],98:[0.4],99:[0.4,0.2],
	101:[4,0.25,3],104:[0.75],107:[220],109:[230],112:[232,92],115:[0.4,1,6,9],
	118:[4],119:[1],120:[0.3],125:[5],128:[75],148:[120,360],150:[2,1,180],
	151:[2,1,540],154:[12],159:[2],164:[3]
}
var number := RegEx.new()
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

func _ready() -> void:
	number.compile("[0-9]+(?:[.][0-9]+)?")
	var names := {}
	for id in range(1,S.CARDS.size()):
		var card: Dictionary = S.CARDS[id]
		var english := ""
		for key: String in ["name","effect","upgrade"]:
			var line: String = card[key]
			if line.is_empty(): continue
			check(not EN.get(line,"").is_empty(),"Missing translation " + line)
			if key=="name": names[EN.get(line,"")] = id
			else: english += " " + EN.get(line,"")
		var expected: Array = INLINE.get(id,[])
		check(numbers(card.effect+" "+card.upgrade)==expected,card.name)
		check(numbers(english)==TRANSLATED.get(id,expected),english)
	check(names.size()==S.CARDS.size()-1,"Strategy IDs")
	check(CARDS.size()==M.DATA.size(),"Module count")
	for id: int in M.DATA:
		check(CARDS.has(id) and CARDS[id].size()==5,"English module %d" % id)
		if not CARDS.has(id): continue
		var card: Dictionary = M.DATA[id]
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
