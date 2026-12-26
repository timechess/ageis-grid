extends Node

const Voyage := preload("res://src/campaign/Voyage.gd")
enum Cue { TITLE, ROUTE, DOCK, VECTOR, WARP, GUARD, ARBITER, SINGULARITY }
const SCORES := {
	"O":"08_LastHour", "K":"09_SunKite", "J":"10_Lantern", "D":"11_SkyWyrm",
	"A":"12_ForgeCrab", "R":"13_StarLyre", "Y":"14_MirrorMoth",
}
# The two generic boss cues are also usable without a live encounter
# (e.g. for an audio preview). Reuse a first movement with no pickup.
const SONGS := [
	"01_Title", "00_Route", "02_Dock", "03_Vector", "04_Warp", "05_Guard",
	SCORES["K"]+"/1", SCORES["O"]+"/1",
]
const PARTS := ["Orbit","Keys","Drive","Pulse"]
const FADE_SECONDS := 1.0
const MENU_FADE := 1.25
const BOSS_FADE := 0.80

var grade := 0
var rhythm := 0.0
var lead := 0.0
var current := -1
var section := 0
var arrangement := ""
var active := AudioStreamPlayer.new()
var outgoing := AudioStreamPlayer.new()
var outgoing_cue := -1
var residuals: Array[AudioStreamPlayer] = []
var fade := 0.0
var fade_seconds := FADE_SECONDS
var previous_gain := 0.0
var entry_gain := 0.0
var rhythm_release := 0.0
var tail_levels := Vector2.ZERO
var duck_db := 0.0
var pulse_db := 0.0
var intensity := 0.0
var focus := 0.0

func _ready() -> void:
	for player: AudioStreamPlayer in [active,outgoing]:
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)

static func battle(stage: int, formation: String) -> int:
	if formation in Voyage.Stats.BOSSES:
		return Cue.SINGULARITY if stage==15 else Cue.ARBITER
	if stage>=13: return Cue.GUARD
	if stage>=9: return Cue.WARP
	return Cue.VECTOR

static func layers(cue: int, phase := 0, key := "") -> AudioStreamSynchronized:
	var group := AudioStreamSynchronized.new()
	group.stream_count = PARTS.size()
	var folder: String = "%s/%d"%[SCORES[key],phase] if phase else SONGS[cue]
	for i in PARTS.size():
		var path := "res://assets/audio/bgm/%s/%s.ogg"%[folder,PARTS[i]]
		var stream := load(path) as AudioStreamOggVorbis
		if not stream:
			push_error("Missing music layer "+path)
			return null
		stream.loop = true
		if phase: stream.loop_offset = Voyage.Stats.pickup(key,phase)/60.0
		group.set_sync_stream(i,stream)
	return group

var clock_held := false

func hold_clock(value: bool) -> void:
	if value==clock_held: return
	clock_held = value
	for player: AudioStreamPlayer in [active,outgoing]:
		if player.stream: player.stream_paused = value
	for player in residuals: player.stream_paused = value

func stop() -> void:
	clock_held = false
	for player in residuals:
		player.stop()
		player.queue_free()
	residuals.clear()
	for player: AudioStreamPlayer in [active,outgoing]:
		player.stream_paused = false
		player.stop()
		player.stream = null
	current = -1
	outgoing_cue = -1
	entry_gain = 0.0
	section = 0
	arrangement = ""
	rhythm_release = 0.0
	duck_db = 0.0
	pulse_db = 0.0

# A third destination can arrive while the first two still overlap. Keep the
# louder bed for the full fade and give the quieter one a short release.
func _spare_player(keep_active: bool) -> AudioStreamPlayer:
	if not outgoing.stream: return outgoing
	if not keep_active and outgoing.volume_linear>active.volume_linear:
		var swap := active
		active = outgoing
		outgoing = swap
		# Keep the identity of the audible bed for a possible quick return.
		current = outgoing_cue
		section = 0
	outgoing.stream_paused = false
	residuals.append(outgoing)
	var player := AudioStreamPlayer.new()
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.bus = active.bus
	add_child(player)
	return player

func _release_residuals(delta: float) -> void:
	for i in range(residuals.size()-1,-1,-1):
		var player := residuals[i]
		player.volume_db -= delta*120.0
		if player.volume_db<=-72.0:
			player.stop()
			player.queue_free()
			residuals.remove_at(i)

# Release the previous phrase near an eighth note while the pickup starts now.
# The orrery recording has a 10 ms lead-in and a slightly slower first section.
static func release_time(key: String, from_section: int, position: float) -> float:
	var eighth := Voyage.Stats.pickup(key,2)/480.0
	var grid := Voyage.Stats.pickup(key,from_section)/60.0
	if key=="O":
		eighth = (2.14255 if from_section==1 else 2.13309)/8.0
		grid += 0.010
	return 0.080+fposmod(grid-position-0.080,eighth)

# The field clock owns the strike, including when music is re-enabled midway.
# An overdue device buffer reports a negative time to the next mix. A seek
# before frame zero would feed the Vorbis header to the audio decoder.
static func pickup_start(key: String, phase: int, remaining: int, latency: float) -> float:
	var pickup := Voyage.Stats.pickup(key,phase)
	var recovery := Voyage.Stats.recovery(key)
	var elapsed := clampi(pickup+recovery-remaining,0,pickup)
	var offset := clampf(latency,0.0,0.080) if remaining>recovery else 0.0
	return elapsed/60.0+offset

func update_mix(cue: int, delta: float, pulse: bool, dip_db: float, quiet: bool, phase := 0, remaining := 0, key := "") -> void:
	if clock_held: return
	if cue!=current or section!=phase or arrangement!=key:
		# Reopening a menu mid-fade should continue its phrase at the same gain.
		var resume := phase==0 and cue==outgoing_cue and outgoing.playing
		var group := (outgoing.stream as AudioStreamSynchronized) if resume else layers(cue,phase,key)
		if not group: return
		fade_seconds = FADE_SECONDS
		if current>=0 and maxi(cue,current)<=Cue.DOCK: fade_seconds = MENU_FADE
		if cue>=Cue.ARBITER: fade_seconds = BOSS_FADE
		rhythm_release = 0.0
		if arrangement==key and section>0 and phase==section+1 and remaining>0 and active.playing:
			var position := active.get_playback_position()+AudioServer.get_time_since_last_mix()
			# Avoid colliding drum patterns. Let the two pitched parts carry
			# the end of the old phrase beneath the new pickup for one beat.
			rhythm_release = release_time(key,section,position)
			fade_seconds = Voyage.Stats.pickup(key,2)/240.0
			var tail := active.stream as AudioStreamSynchronized
			tail_levels = Vector2(tail.get_sync_stream_volume(2),tail.get_sync_stream_volume(3))
		var next := outgoing if resume else _spare_player(rhythm_release>0)
		next.stream_paused = false
		outgoing = active
		outgoing_cue = current if section==0 else -1
		outgoing.stream_paused = false
		previous_gain = outgoing.volume_linear
		active = next
		entry_gain = active.volume_linear if resume else 0.0
		if not resume:
			active.stream = group
			active.volume_db = -80
		var start := 0.0
		if phase>1:
			var latency := 0.0 if quiet else AudioServer.get_time_to_next_mix()+AudioServer.get_output_latency()
			start = pickup_start(key,phase,remaining,latency)
		if not resume: active.play(start)
		current = cue
		section = phase
		arrangement = key
		fade = 0.0
		pulse_db = 0.0
	_release_residuals(delta)
	# Pausing during a pickup must not allow the score to reach the strike first.
	var hold := remaining>0 and quiet
	if active.stream_paused!=hold: active.stream_paused = hold
	if outgoing.stream and outgoing.stream_paused!=hold: outgoing.stream_paused = hold
	if hold: return
	# Equal-power crossfade, including reversals from a partially faded cue.
	fade = minf(1.0,fade+delta/fade_seconds)
	if outgoing.stream:
		if rhythm_release>0:
			var tail := outgoing.stream as AudioStreamSynchronized
			var release := minf(1.0,fade*fade_seconds/rhythm_release)
			var rhythm_db := linear_to_db(maxf(0.0001,cos(release*PI/2)))
			tail.set_sync_stream_volume(2,tail_levels.x+rhythm_db)
			tail.set_sync_stream_volume(3,tail_levels.y+rhythm_db)
		outgoing.volume_linear = previous_gain*cos(fade*PI/2)
		if fade>=1:
			outgoing.stop()
			outgoing.stream = null
	var attenuation := 10.0 if quiet else dip_db
	duck_db = move_toward(duck_db,attenuation,delta*(60.0 if attenuation>duck_db else 12.5))
	# The full melody and groove remain in the mix at rest.
	var lift := 4.5 if cue>=Cue.VECTOR else 3.0
	pulse_db = move_toward(pulse_db,lift if pulse else 0.0,delta*(14 if pulse else 5))
	var group := active.stream as AudioStreamSynchronized
	var combat := cue>=Cue.VECTOR
	rhythm = move_toward(rhythm,2.0 if combat and (grade>=3 or pulse) else 0.0,delta*4)
	lead = move_toward(lead,2.3 if combat and (grade>=4 or pulse) else 0.0,delta*4)
	focus = move_toward(focus,intensity if cue>=Cue.ARBITER else 0.0,delta*1.4)
	# Lift the pitched parts above the cannon without adding the same gain
	# to the bass and kick on Drive and Pulse.
	group.set_sync_stream_volume(0,(1.75 if combat else 0.0)-0.78*focus)
	group.set_sync_stream_volume(1,(2.25 if combat else 0.0)+lead)
	group.set_sync_stream_volume(2,rhythm+1.6*focus)
	group.set_sync_stream_volume(3,pulse_db+1.3*focus)
	var level := -9.75 if combat else -8.0
	# Offset part of the added stem energy at high grades and in overdrive.
	# The melodic lift stays audible without drowning the fast cannon.
	if combat: level -= 0.20*(lead+rhythm)+0.25*pulse_db
	var incoming := db_to_linear(level-duck_db)*sin(fade*PI/2)
	var returning := entry_gain*cos(fade*PI/2)
	active.volume_linear = sqrt(incoming*incoming+returning*returning)
