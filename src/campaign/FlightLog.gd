extends RefCounted

# One per run, retained across retries. Actual HP changes only. Heal, fuel,
# armour spent on overheat/borrowed time and overkill are not incoming damage.
const Audit := preload("res://src/diagnostics/FlightAudit.gd")
var audit: Audit
var bosses := 0
var dealt := 0
var taken := 0.0
var extra_bosses := 0
var extra_dealt := 0
var extra_taken := 0.0
var extra_wave := 0
var score := 0
var campaign_score := 0
var awards: Array[Dictionary] = []

# A completed campaign wave or an endless boss has one immutable receipt.
# Never feed the HP/damage penalties back into the score formula.
func award(plan: Variant) -> int:
	var overtime: int = plan.endless
	if overtime and plan.boss_key=="": return 0
	if not awards.is_empty():
		var previous := awards.back() as Dictionary
		if overtime:
			if previous.endless>=overtime: return 0
		elif previous.endless or previous.wave>=plan.id: return 0
	var base: float = 100.0*plan.hull_scale*plan.hit_scale
	if plan.difficulty>plan.HARD:
		var factor: float = plan.wave_strength(plan.difficulty,plan.id)
		base = base/(factor*plan.wave_damage(plan.difficulty,plan.id))*plan.score_multiplier(plan.difficulty)
	var value := roundi(base*plan.score_rate)
	if value<=0 or value>9223372036854775807-score: return 0
	awards.append({"wave":plan.id,"endless":overtime,"boss":plan.boss_key,
		"base":base,"rate":plan.score_rate,"points":value})
	score += value
	if not overtime: campaign_score = score
	return value

# Keep all six decimal places a campaign multiplier may require. Extra
# precision in a long endless run is retained in the unrounded receipt.
static func multiplier(value: float) -> String:
	return String.num(value,6)

func last_award() -> int:
	return 0 if awards.is_empty() else awards[-1].points


func record_boss(overtime: bool) -> void:
	bosses += 1
	if overtime: extra_bosses += 1

func damage(points: int, overtime: bool) -> void:
	if points<=0: return
	dealt += points
	if overtime: extra_dealt += points

func loss(amount: float, overtime: bool) -> void:
	if amount<=0: return
	taken += amount
	if overtime: extra_taken += amount
