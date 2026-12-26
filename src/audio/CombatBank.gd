extends RefCounted

# The first ten slots are reserved for the existing beam / ram voices.
# Short mechanical layers use a separate pool. Neither can steal a tell.
const FIRST := 20
const POOL := 30
const LIMIT := 36
const RAM := 28
const BOW := 29
# dB, local retrigger guard (ms), priority. A high number wins.
const CLIPS := {
	"kiln_bite":[-15,520,2], "prow_wash":[-16,490,2], "escapement_pair":[-15,500,2],
	"cut_latch":[-15,240,2], "comet_ignite":[-15,510,2], "crystal_feed":[-19,365,1],
	"seam_cut":[-13,149,3], "steam_bank":[-12.5,105,2], "ripple_four":[-13,340,3],
	"coal_spit":[-14,335,3], "water_lance":[-12,365,3], "facet_turn":[-17,164,1],
	"die_print":[-13,260,3], "wing_hinge":[-16,375,1], "wing_pair":[-15,112,2],
	"trail_catch":[-17,445,2], "spark_shell":[-16,245,1], "shield_parry":[-14,93,3],
	"wheel_spin":[-16,295,1], "cord_release":[-15,340,2], "chord_return":[-14.5,300,2],
	"bubble_open":[-16,510,2], "repair_latch":[-16,223,1], "buoy_lift":[-15,155,2],
	"receipt_close":[-15,216,2], "valve_lift":[-17,295,1], "anvil_cast":[-10,410,4],
	"tide_recall":[-8.5,500,4], "frost_snap":[-13,215,3], "jet_bore":[-12,240,3],
	"arc_jump":[-14,218,2], "orbit_drop":[-13,359,3], "scorch_track":[-16,359,1],
	"tow_tension":[-16,470,1], "hush_drain":[-15,440,2], "etch_swell":[-14,361,2],
	"anneal_line":[-15,119,2], "dial_brake":[-14,230,2], "receipt_draw":[-14,450,2],
	"glass_flip":[-14,340,2], "bridge_slide":[-16,530,1], "star_load":[-14,320,2],
	"etch_thump":[-16,435,1], "arrow_return":[-15,165,2], "piston_tap":[-13,280,3],
	"arc_prime":[-14,450,2], "anneal_ready":[-15,356,2], "receipt_due":[-13.5,425,3],
}
# Only events whose creation is the audible moment. A seeker emits four
# render samples per trail, so it speaks once at launch instead.
const ON_RAY := {
	20:"shield_parry",35:"spark_shell",71:"etch_swell",76:"cord_release",81:"chord_return",
	87:"orbit_drop",89:"facet_turn",95:"hush_drain",96:"scorch_track",98:"arc_jump",
	101:"anneal_line",110:"repair_latch",112:"buoy_lift",116:"die_print",120:"trail_catch",
	146:"seam_cut",150:"frost_snap",151:"jet_bore",154:"water_lance",164:"steam_bank",
}
# Only IDs and ages cross the wire. A late join never synthesises a
# payment, a second shot, or a fake shield gain from a persistent state.
const HISTORY := 6

# Pick which attacks survive before sending a four-tick snapshot. The
# shortest authored retrigger (93 ms) already occupies six ticks at 60 Hz.
static func spacing(key: String) -> int:
	return ceili(CLIPS[key][1]*.06)

static func star_pitch(stars: int) -> float:
	return 0.86+0.13*clampi(stars,1,3)

static func encode(times: Dictionary, tick: int) -> PackedByteArray:
	var data := PackedByteArray()
	if times.is_empty(): return data
	var names := CLIPS.keys()
	for name: String in times:
		var age := tick-int(times[name])
		if age>=0 and age<HISTORY:
			data.append(names.find(name))
			data.append(age)
	return data

static func decode(data: PackedByteArray, tick: int, times: Dictionary) -> bool:
	if data.size()%2 or data.size()>CLIPS.size()*2: return false
	var names := CLIPS.keys()
	for i in range(0,data.size(),2):
		if data[i]>=names.size() or data[i+1]>=HISTORY or data[i+1]>tick: return false
		var key: String = names[data[i]]
		if times.has(key): return false
		times[key] = tick-data[i+1]
	return true

# A phrase starts with the unmodified attack. Following shots breathe
# at the cadence of that mechanism, independently of the hit/weapon RNG.
# Subsequent (pitch ratio, dB) offsets repeat until there is a break.
const PHRASES := {
	"wing_pair":[Vector2(1.047,-2.5),Vector2(.974,-1.6),Vector2(1.028,-3.4),
		Vector2(.961,-.85),Vector2(1.013,-2.9),Vector2(1.055,-1.8),
		Vector2(.988,-3.2),Vector2(1.019,-.6)],
	"steam_bank":[Vector2(.941,-1.1),Vector2(.893,-2.)],
	"anneal_line":[Vector2(1.028,-.9),Vector2(1.054,-1.6),Vector2(.982,-.7),Vector2(1.015,-1.2)],
	"facet_turn":[Vector2(1.046,-1.1),Vector2(.974,-2.1)],
	"arc_jump":[Vector2(1.038,-1.4),Vector2(.959,-.7),Vector2(1.017,-1.2)],
	"seam_cut":[Vector2(.971,-1.),Vector2(1.034,-1.8)],
	"etch_press":[Vector2(.954,-2.),Vector2(1.035,-1.),Vector2(.993,-2.5)],
}
# Only these layered attacks overlap a sustained primary weapon.
# Lower the muzzle briefly to let air, steel and glass speak in turn.
const FOREGROUND := ["anvil_cast","chord_return","anneal_line","steam_bank"]
const MUZZLE_DB := 3.75
var muzzle_until := 0
var last_note := {}
var phase := {}

func inflect(key: String, now: int) -> Vector2:
	if not PHRASES.has(key): return Vector2(1,0)
	var gap := now-int(last_note.get(key,-1000000))
	last_note[key] = now
	if gap>360000 or gap<0:
		phase[key] = 0
		return Vector2(1,0)
	var pattern: Array = PHRASES[key]
	var index: int = phase[key]
	phase[key] = (index+1)%pattern.size()
	return pattern[index]

var start := PackedInt64Array()
var rank := PackedByteArray()
var base := PackedFloat32Array()
var slam_at := -1000000
var covered_until := 0
var priority_until := 0

func _init() -> void:
	start.resize(LIMIT)
	rank.resize(LIMIT)
	base.resize(LIMIT)
	clear()

func clear() -> void:
	muzzle_until = 0
	last_note.clear()
	phase.clear()
	start.fill(-1000000)
	rank.fill(0)
	base.fill(-80)
	slam_at = -1000000
	covered_until = 0
	priority_until = 0

func slot(players: Array[AudioStreamPlayer], now: int, priority: int) -> int:
	var attacks := 0
	var weakest := -1
	var free := -1
	for i in range(POOL,LIMIT):
		if not players[i].playing:
			if free<0: free = i
			continue
		if now-start[i]<56000: attacks += 1
		if weakest<0 or rank[i]<rank[weakest] or (rank[i]==rank[weakest] and start[i]<start[weakest]):
			weakest = i
	# Keep at most three new onsets in a tight cluster. A heavy impact
	# replaces a small click instead of adding a fourth attack.
	if attacks<3 and free>=0: return free
	if attacks>=3:
		weakest = -1
		for i in range(POOL,LIMIT):
			if now-start[i]<56000 and players[i].playing and (weakest<0 or rank[i]<rank[weakest]): weakest = i
	return weakest if weakest>=0 and rank[weakest]<priority else -1

# Only compensate for attacks already in the mix. A later friendly
# layer will be attenuated by accent() before its first sample.
func recent_attacks(now: int) -> int:
	var count := 0
	for i in range(FIRST,LIMIT):
		if now-start[i]<140000:
			count += 1
			if count==2: break
	return count

func duck(players: Array[AudioStreamPlayer], until: int, strong: bool) -> void:
	covered_until = maxi(covered_until,until)
	if strong: priority_until = maxi(priority_until,until)
	for i in range(FIRST,LIMIT):
		if players[i].playing:
			# Cap from the original trigger level. Repeated locks don't
			# ratchet an already quiet tail down another 5 dB each time.
			players[i].volume_db = minf(players[i].volume_db,base[i]-attenuation(i,strong))

func attenuation(i: int, strong: bool) -> float:
	var focus := 4.5 if strong else 3.0
	return focus+(2.5 if i>=POOL and rank[i]<3 else 0.0)

func _trim(players: Array[AudioStreamPlayer], i: int, amount: float) -> void:
	base[i] -= amount
	players[i].volume_db -= amount

func accent(players: Array[AudioStreamPlayer], i: int, now: int, gain: float, priority: int) -> float:
	start[i] = now
	rank[i] = priority
	if i>=POOL:
		for j in range(POOL,LIMIT):
			if i==j or not players[j].playing or now-start[j]>=90000: continue
			if rank[j]>=priority: gain -= 1.75
			else: players[j].volume_db = minf(players[j].volume_db,base[j]-3.0)
	# The ship impact supplies the low end. Only one contact gets to
	# own it, regardless of the order of physics and style callbacks.
	if i==RAM and now-slam_at<70000: gain -= 2.5
	if i==BOW and now-start[RAM]<70000: gain -= 3.0
	if i==RAM and now-start[BOW]<70000 and players[BOW].playing: _trim(players,BOW,3.0)
	base[i] = gain
	if now<covered_until: gain -= attenuation(i,now<priority_until)
	return gain

func slam(players: Array[AudioStreamPlayer], now: int) -> void:
	if now-start[RAM]<70000 and start[RAM]-slam_at>=70000 and players[RAM].playing:
		_trim(players,RAM,2.5)
	slam_at = now
