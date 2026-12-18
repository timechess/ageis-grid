extends Node

const Voyage := preload("res://src/campaign/Voyage.gd")
enum Cue { TITLE, DOCK, VECTOR, WARP, GUARD, ARBITER, SINGULARITY }
const SONGS := ["01_Title","02_Dock","03_Vector","04_Warp","05_Guard","06_Arbiter","07_Singularity"]
const PARTS := ["Orbit","Keys","Drive","Pulse"]
const FADE_SECONDS := 0.75

var grade := 0
var rhythm := 0.0
var lead := 0.0
var current := -1
var active := AudioStreamPlayer.new()
var outgoing := AudioStreamPlayer.new()
var fade := 0.0
var previous_gain := 0.0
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

static func layers(cue: int) -> AudioStreamSynchronized:
	var group := AudioStreamSynchronized.new()
	group.stream_count = PARTS.size()
	for i in PARTS.size():
		var path := "res://assets/audio/bgm/%s/%s.ogg"%[SONGS[cue],PARTS[i]]
		var stream := load(path) as AudioStreamOggVorbis
		if not stream:
			push_error("Missing music layer "+path)
			return null
		stream.loop = true
		group.set_sync_stream(i,stream)
	return group

func stop() -> void:
	for player: AudioStreamPlayer in [active,outgoing]:
		player.stop()
		player.stream = null
	current = -1
	duck_db = 0.0
	pulse_db = 0.0

func update_mix(cue: int, delta: float, pulse: bool, duck: bool, quiet: bool) -> void:
	if cue!=current:
		var group := layers(cue)
		if not group: return
		var next := outgoing
		next.stop()
		outgoing = active
		previous_gain = outgoing.volume_linear
		active = next
		active.stream = group
		active.volume_db = -80
		active.play()
		current = cue
		fade = 0.0
		pulse_db = 0.0
	# Let the opening attacks land while the escort music clears.
	var fade_seconds := 0.28 if cue>=Cue.ARBITER else FADE_SECONDS
	fade = minf(1.0,fade+delta/fade_seconds)
	if outgoing.stream:
		outgoing.volume_linear = previous_gain*cos(fade*PI/2)
		if fade>=1:
			outgoing.stop()
			outgoing.stream = null
	var attenuation := 10.0 if quiet else (5.0 if duck else 0.0)
	duck_db = move_toward(duck_db,attenuation,delta*(95 if attenuation>duck_db else 15))
	# The full melody and groove remain in the mix at rest.
	var lift := 4.5 if cue>=Cue.VECTOR else 3.0
	pulse_db = move_toward(pulse_db,lift if pulse else 0.0,delta*(14 if pulse else 5))
	var group := active.stream as AudioStreamSynchronized
	var combat := cue>=Cue.VECTOR
	rhythm = move_toward(rhythm,2.0 if combat and (grade>=3 or pulse) else 0.0,delta*4)
	lead = move_toward(lead,2.3 if combat and (grade>=4 or pulse) else 0.0,delta*4)
	focus = move_toward(focus,intensity if cue>=Cue.ARBITER else 0.0,delta*1.4)
	group.set_sync_stream_volume(0,-0.78*focus)
	group.set_sync_stream_volume(2,rhythm+1.6*focus)
	group.set_sync_stream_volume(1,lead)
	group.set_sync_stream_volume(3,pulse_db+1.3*focus)
	var level := -7.0 if cue<=Cue.DOCK else -8.0
	active.volume_linear = db_to_linear(level-duck_db)*sin(fade*PI/2)
