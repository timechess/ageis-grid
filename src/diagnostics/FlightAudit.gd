extends RefCounted

# Opt-in desktop playtest. No network, playback, input stream or player ID.
# One small record per completed attempt, plus actual rescue decisions.
var audit_path := "user://flight-audit-%s.jsonl"%str(ProjectSettings.get_setting("application/config/version")).replace(".","")
const INNER_RADIUS := 40.0
var session := ""
var persist := false
var serial := 0
var row := {}
var last := {}
var start := Vector2.ZERO

func _init(save_local := false) -> void:
	persist = save_local
	session = Crypto.new().generate_random_bytes(8).hex_encode() if persist else "test"

func launch(run: Variant) -> void:
	serial += 1
	var gear := []
	var online := []
	for slot in 8:
		var badge: Array = run.tags(slot)
		gear.append([run.at(slot),int(run.slots[slot].get("elite",false)),badge])
	for t in 18:
		if run.p.active(t): online.append(t)
	row = {"wave":run.wave,"boss":run.voyage.boss_key,"gear":gear,"online":online,
		"layers":Array(run.p.layers),"rescues":run.rescues,"ticks":0,"boss_ticks":0,
		"core_damage":0,"core_trail":0,"direct_trail_hits":0,"core_open_ticks":0,
		"cannon_shield":0.0,"heat_ticks":0,"heat_shield":0.0,"heat_armor":0.0,"heat_breaks":0,
		"enemy_armor":0.0,"enemy_shield":0.0,"bare_shots":0,"edge_shots":0,
		"bare_fields":0,"edge_fields":0,"bare_phases":0,"edge_phases":0}

func step(boss: Variant) -> void:
	row.ticks += 1
	if boss and boss.core.hp>0:
		row.boss_ticks += 1
		if boss.transition==0 and boss.core.vulnerable and boss.core.guard==0:
			row.core_open_ticks += 1

func heat(shield: float, payment: float) -> void:
	row.heat_ticks += 1
	row.heat_shield += minf(shield,payment)
	row.heat_armor += maxf(0,payment-shield)
	if shield>0 and shield<=payment+0.00000001: row.heat_breaks += 1

func trail_contact(damage: int, derived: bool) -> void:
	row.core_trail += damage
	if not derived: row.direct_trail_hits += 1

# First contact is almost always at the outer edge. Measure perpendicular
# clearance on the local relative line, not distance at first contact.
# This is a tangent estimate, not a replay with a smaller collision body.
func shot(victim: Variant, stop: Vector2, repeat: Vector2) -> void:
	var relative: Vector2 = victim.previous-start
	if repeat!=Vector2.ZERO: relative -= relative.snapped(repeat)
	var travel: Vector2 = victim.pos-victim.previous-(stop-start)
	var clearance := relative.length() if travel.is_zero_approx() else absf(relative.cross(travel))/travel.length()
	row.bare_shots += 1
	if clearance-victim.radius>INNER_RADIUS: row.edge_shots += 1

func field(phase: bool, edge: bool) -> void:
	var name := "phases" if phase else "fields"
	row["bare_"+name] += 1
	if edge: row["edge_"+name] += 1

func finish(sector: Variant, outcome: String) -> void:
	if row.is_empty(): return
	# Read the final health bar to include delayed clock damage, broken
	# parts and linked scales. Only direct HP loss has a reliable source.
	if sector.boss:
		var unit: Variant = sector.boss.core
		row.core_damage = clampi(unit.cap-unit.hp,0,unit.cap)
	row.dealt = sector.dealt.duplicate()
	row.final_layers = Array(sector.pacts.layers)
	row.outcome = outcome
	commit("attempt",row)
	row = {}

func rescue(kind: String, wave: int) -> void:
	commit("rescue",{"decision":kind,"wave":wave})

func commit(event: String, data: Dictionary) -> void:
	data.session = session
	data.attempt = serial
	data.event = event
	last = data
	if not persist: return
	var file := FileAccess.open(audit_path,FileAccess.READ_WRITE if FileAccess.file_exists(audit_path) else FileAccess.WRITE)
	if not file:
		persist = false
		push_warning("Cannot open local playtest log. Logging disabled for this run.")
		return
	file.seek_end()
	file.store_line(JSON.stringify(data))
	file.close()
