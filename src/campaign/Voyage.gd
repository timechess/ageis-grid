extends RefCounted

const L := preload("res://src/ui/FlightText.gd")

const Stats := preload("res://src/enemies/EnemyStats.gd")
const Ordeals := preload("Ordeals.gd")
const BOSS := [4,8,14,15]
const ENDLESS_PERIOD := 4
enum Mode { STANDARD, SURVIVAL, AUTO, RUSH }
const ROUTES := ["单人航程","深空远征","自律航程","王牌试炼"]
var mode: int = Mode.STANDARD
enum { EASY, NORMAL, HARD }
const LEVELS := ["简单难度","普通难度","困难难度"]
const STRENGTH := [0.80,0.90,1.0]
const FREQUENCY := [0.70,0.85,1.0]
var difficulty := HARD

# The wave receipt multiplies hull_scale by hit_scale. Each carries
# one difficulty factor. Ordeal bonuses are applied later, once.
static func score_multiplier(level: int) -> float:
	var strength_scale: float = STRENGTH[level]
	return strength_scale*strength_scale

# Only space out attacks. Keep projectile speed, telegraphs and the
# duration of an active skill in sync with its original animation.
func interval(ticks: int) -> int:
	return roundi(ticks/FREQUENCY[difficulty])

const SIZES := [
	[],[1,2],[2,2],[2,3],[2],[3,3],[3,3],[3,4],[2],[4,4],[4,4],[4,4],[4,5],[5,5],[3],[4]]
const NAMES := ["","前哨巡防","侧翼交锋","外围防线","第一哨站","深空走廊","折跃突袭","联合舰队","第二哨站","轨道封锁","碎星海沟","精英巡防","折跃合围","终末卫队","第三哨站","终焉星域"]
# Offline tuning based on six specialist routes. Index zero is unused.
# No field here depends on the player's equipment, health or stacks.
const HULL_CURVE := [0,1.0,1.12,1.29,1.72,2.46,2.57,2.76,3.2,3.58,4.82,6.6,9.59,13.35,20.96,29.27]
const HIT_CURVE := [0,1.0,1.1,1.21,1.39,1.41,1.43,1.45,1.45,1.5,1.55,1.65,1.72,1.76,1.94,2.21]
# Deep Space receives a single reward after each fight. Smooth out the
# post-four shop jump, then keep growing after six-piece effects unlock.
const EXPEDITION_HULL := [0,1.0,1.09,1.20,1.46,1.70,1.90,2.10,2.30,2.50,2.75,3.00,3.25,3.50,3.75,4.00]
const EXPEDITION_HIT := [0,1.0,1.06,1.15,1.26,1.29,1.31,1.33,1.35,1.39,1.44,1.51,1.60,1.69,1.80,1.92]
const ELITE_CHANCE := [0,0,0,0.035,0.05,0.07,0.09,0.11,0.13,0.16,0.18,0.21,0.24,0.27,0.32,0.36]
var groups := PackedStringArray()
var hull_scale := 1.0
var hit_scale := 1.0
var bonus_hull := 1.0
var bonus_damage := 1.0
var received := 1.0
var total := 0
var id := 0
var score_rate := 1.0
var cooperative := false
var seat := 0
var core_hp := 0
var part_basis := 0
var bounty := 0
var extra := 0
var boss_key := ""
var enhanced := false
var endless := 0
var cleared := 0
var elite_chance := 0.0

# Give the two multi-part fights slightly less weight at the first stop.
# Later draws are uniform without replacement. Endless draws are independent.
static func opening_boss(rng: RandomNumberGenerator) -> String:
	var pool := Stats.BOSSES.duplicate()
	pool.append_array(Stats.BOSSES)
	for key: String in Stats.BOSSES:
		if key not in ["D","O"]: pool.append(key)
	return pool[rng.randi_range(0,pool.size()-1)]

static func draw_bosses(rng: RandomNumberGenerator) -> Array:
	var pool := Stats.BOSSES.duplicate()
	var result := [opening_boss(rng)]
	pool.erase(result[0])
	while result.size()<BOSS.size():
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

func title() -> String:
	if endless: return L.t("无尽  %02d")%endless + ("    "+L.t(Stats.ROWS[boss_key][Stats.NAME]) if boss_key!="" else "")
	if boss_key!="": return (L.t("终焉 · ") if enhanced else "")+L.t(Stats.ROWS[boss_key][Stats.NAME])
	return NAMES[id]

func scaled(base: float) -> int:
	return maxi(1,roundi(base*hull_scale*bonus_hull))

func hp(k: String) -> int:
	if cooperative and k==boss_key: return core_hp
	return scaled(Stats.ROWS[k][Stats.HP])

func damage(k: String) -> float:
	return Stats.ROWS[k][Stats.DAMAGE]*hit_scale*bonus_damage

func strength(group: String) -> int:
	var result := 0
	for k in group: result += hp(k)
	return result

func _init(stage: int, rng: RandomNumberGenerator, head := "", burden: Ordeals=null, number := 0, kills := 0, lane: Dictionary = {},level := HARD, game_mode: int = Mode.STANDARD) -> void:
	id = stage
	mode = game_mode
	if mode==Mode.RUSH:
		# One base-strength boss. "kills" counts full circuits, not individual fights.
		assert(head in Stats.BOSSES and stage==4)
		difficulty = NORMAL
		boss_key = head
		hit_scale = 1.0+0.05*kills
		groups.append(head)
		total = hp(head)
		return
	if not lane.is_empty():
		cooperative = true
		seat = lane.seat
		score_rate = 0.0
		boss_key = head
		enhanced = stage==15
		hull_scale = lane.hull
		hit_scale = lane.hit
		core_hp = lane.cap
		part_basis = lane.basis
		bounty = lane.get("bounty",0)
		extra = lane.get("extra",0)
		groups = PackedStringArray(lane.groups)
		for group in groups: total += strength(group)
		return
	difficulty = clampi(level,EASY,HARD)
	endless = number
	cleared = kills
	if burden:
		score_rate = burden.score_rate
		bonus_hull = burden.hull
		bonus_damage = burden.power
		received = burden.received
	var expedition := mode==Mode.SURVIVAL
	hull_scale = (EXPEDITION_HULL[stage] if expedition else HULL_CURVE[stage])*STRENGTH[difficulty]
	hit_scale = (EXPEDITION_HIT[stage] if expedition else HIT_CURVE[stage])*STRENGTH[difficulty]
	elite_chance = ELITE_CHANCE[stage]
	if endless:
		# Scaling advances only after a boss dies. No hidden wave timer.
		hull_scale *= 1.0+0.18*kills+0.012*kills*kills
		hit_scale *= 1.0+0.10*kills
		elite_chance = minf(0.6,elite_chance+0.025*kills)
		if number%ENDLESS_PERIOD==0:
			boss_key = Stats.BOSSES[rng.randi_range(0,Stats.BOSSES.size()-1)]
			enhanced = kills>=2
		else:
			groups.append(formation(rng.randi_range(4,6),rng))
	else:
		if stage in BOSS:
			if head in Stats.BOSSES: boss_key = head
			elif stage==BOSS[0]: boss_key = opening_boss(rng)
			else: boss_key = Stats.BOSSES[rng.randi_range(0,Stats.BOSSES.size()-1)]
			enhanced = stage==15
		var previous := ""
		for count: int in SIZES[stage]:
			var group := formation(count,rng)
			for attempt in 6:
				if group!=previous: break
				group = formation(count,rng)
			groups.append(group)
			previous = group
	if boss_key!="": groups.append(boss_key)
	for group in groups: total += strength(group)

func formation(count: int, rng: RandomNumberGenerator) -> String:
	var normals := "SCV" if id==1 else ("SCBTLV" if id==2 else Stats.NORMAL)
	var elites := Stats.ELITE
	var result := ""
	var max_elites := 1 if id<8 else (2 if not endless else 3)
	var rare := 0
	for i in count:
		var elite := rare<max_elites and rng.randf()<elite_chance
		var pool := elites if elite else normals
		# The repair ship always has a partner. Avoid identical overlapping
		# telegraphs by drawing distinct roles within one formation.
		if count==1: pool = pool.replace("H","")
		if count==1 and elite: pool = pool.replace("r","")
		var k := pool[rng.randi_range(0,pool.length()-1)]
		if elite:
			rare += 1
			elites = elites.replace(k,"")
		else: normals = normals.replace(k,"")
		result += k
	return result
