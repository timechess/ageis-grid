extends Node

const Pacts := preload("res://src/build/Pacts.gd")
const RATE := 22050
const Bank := preload("CombatBank.gd")
var bank := Bank.new()
var music := preload("FlightMusic.gd").new()
var variation := RandomNumberGenerator.new()
var music_enabled := DisplayServer.get_name()!="headless"
var spool := 0.0
var afterburn := 0.0
var onset := 0.0
var powered := false
var cues: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var motors: Array[AudioStreamPlayer] = []
var gun_variant := 0
var impact_variant := 0
var barrel := 0
var impact_origin := Vector2.ZERO
var split_hit := false
var crossing: AudioStreamPlayer2D
var accents_held := false
var last_hit := -100000
var last_gun := -300000
var burst_count := 0
var warning_until := 0
var boss := ""
var clock_arrangement := true
var cue_weight := 1.0
var deadlines := {}
# Reserve channels so a UI click, volley or stack burst cannot steal a tell.
# channel, dB, minimum interval (ms), focus time (ms)
const SIGNALS := {
	"medal_lock":[28,-9,350,0],"bow_shear":[29,-11,260,0],
	"keel_hammer":[25,-7,350,0],"etch_seal":[26,-11,190,0],"etch_press":[27,-16,76,0],
	"frost_ray":[22,-13,98,0],"trio_ray":[23,-9,260,0],"star_lance":[24,-10,110,0],
	"ember_ray":[20,-7,120,0],"nova_arm":[21,-6,120,0],"nova_burst":[21,-6,120,0],
	"phase":[14,-12,200,420],"stagger":[15,-10,220,285],"collapse":[14,-8,500,740],
	"crack":[16,-15,95,0],"sever":[15,-13,110,120],"graze":[17,-15,120,0],
	"slipgate":[17,-14,120,0],"clock":[15,-14,350,180],"bloom":[16,-16,250,0],
	"fit":[18,-17,60,0],"cursor":[18,-22,75,0],"buy":[18,-17,50,0],
	"upgrade":[19,-14,100,90],"gain":[11,-18,580,0],"ping":[11,-17,165,0],
	"storm":[16,-13,375,220],
	# Blackout borrows an idle dock voice. Drift and heat still share voice 12.
	"vent":[19,-16,0,0],
	# Separate the chart, its mechanisms and the small adjustment key.
	# None of these can cut off an incoming attack or a phase warning.
	"ui_detent":[11,-20,86,0],"ui_page":[18,-18,84,0],"ui_clasp":[18,-18,60,0],
	"freeze":[18,-14,75,0],"thaw":[18,-14,75,0],
	"ui_ratchet":[18,-17,125,0],"ui_refund":[18,-17,65,0],
	"ui_bounty":[19,-10,300,320],
	"ui_discovery":[19,-13,160,95],"ui_chart":[19,-14,220,90],"ui_launch":[19,-14,210,0],
}
const ALERTS := ["warn","pin","launch","invoke","cast","tick"]
const ALERT_DB := [-8.0,-7.0,-11.5,-7.0,-7.5,-11.5]
const STRIKE_DB := {
	"pluck_e3":-7.0,"pluck_g3":-7.5,"pluck_b3":-8.5,"pluck_e4":-9.0,
	"pluck_g4":-10.0,"pluck_b4":-11.5,"pluck_in":-8.5,"pluck_out":-8.5,
	"damp_e3":-7.0,"damp_g3":-7.5,"damp_b3":-8.5,"damp_e4":-9.0,
	"lyre_touch":-9.0,"lyre_snap":-9.5,"mirror_wake":-8.0,
	"forge_lock":-7.5,"forge_hit":-8.5,"lantern_jet":-8.5,
	"rise_K":-8.0,"rise_J":-7.5,"rise_D":-7.5,"rise_O":-7.0,"rise_A":-8.0,"rise_R":-8.0,"rise_Y":-7.0,
	"climax_K":-5.5,"climax_J":-5.0,"climax_D":-6.0,"climax_O":-6.5,"climax_A":-6.0,"climax_R":-7.0,"climax_Y":-5.5,
	"flyby":-6.8,"flyby_bank":-6.3,"flyby_dive":-6.0,"feather":-11.0,"undertow":-8.5,"silk_pull":-8.5,
	"dragon_draw":-8.0,"dragon_spit":-9.0,"escapement":-8.0,"rewind":-9.5,
	"valve":-10.5,"piston_drive":-8.5,"shatter":-9.0,"aftercut":-11.0,
}
# Three decaying strings can overlap three additional rails at wave 15.
const STRIKE_VOICES := 6
# The last two emitters are never shared with other casts.
const RISE := -2
const DOWNBEAT := -1
const ACCENTS := "Boss accents"
const PORT := "Hull left"
const STARBOARD := "Hull right"
var strike_index := 0
const VOLLEY_MS := {"warn":140,"pin":174,"laser":125,"launch":90}
# Align with the second pulse in ForgeCombat.alerts.
const LOCK_RESPONSE := 0.112
# Four groups of three. Every third note resolves higher, ending an octave
# above the first. Keep even the lowest note inside the 250 ms beat.
const TOLLS := [-3,0,4,-1,2,6,0,4,7,2,7,9]
var duck_until := 0
var hit_channel := 0
var muted := false
var voice := 0
var source_pos := Vector2.ZERO
var alerts: Array[AudioStreamPlayer2D] = []

const BUSES := ["Master","Score","Effects"]

func set_levels(levels: Array) -> void:
	for i in BUSES.size():
		var bus := AudioServer.get_bus_index(BUSES[i])
		var gain := float(levels[i])/100
		AudioServer.set_bus_mute(bus,gain==0)
		var level := linear_to_db(maxf(0.0001,gain*gain))
		AudioServer.set_bus_volume_db(bus,level)
		# A very quiet or muted effect must not pull down the soundtrack.
		if BUSES[i]=="Effects": cue_weight = smoothstep(-35.0,-12.0,level)

func _ready() -> void:
	# default_bus_layout.tres routes all three spatial sends through Effects.
	add_child(music)
	music.active.bus = "Score"
	music.outgoing.bus = "Score"
	variation.seed = 708
	for key: String in ["boost","reverse","gate","dock","loss","win","sling"]: _load_sound(key)
	for key: String in ["shield","break","armor","warn","launch","burst","nova","precision",
			"purge","heat","hot","reset","vent","ready","pulse","cool","laurel","reprise"]:
		_load_sound(key)
	for key: String in Bank.CLIPS: _load_sound(key)
	for key: String in SIGNALS:
		if not cues.has(key): _load_sound(key)
	for k: String in music.SCORES:
		for cue_name: String in ["arrival","invoke","cast"]: _load_sound(cue_name+"_"+k)
	for key: String in ["tick","blocked","pin","laser"]: _load_sound(key)
	for key: String in ["clock_invoke_O","clock_cast_O","clock_tick"]: _load_sound(key)
	for key: String in STRIKE_DB: _load_sound(key)
	for i in 4:
		for prefix: String in ["gun","hit","pulse"]: _load_sound(prefix+str(i))
	for i in ALERTS.size()+STRIKE_VOICES+2:
		var alert := AudioStreamPlayer2D.new()
		alert.max_distance = 5100
		alert.panning_strength = 0.62
		alert.attenuation = 0.5
		alerts.append(alert)
		alert.bus = ACCENTS
		add_child(alert)
	for i in Bank.LIMIT:
		var player := AudioStreamPlayer.new()
		voices.append(player)
		player.bus = "Effects"
		add_child(player)
	for i in 3:
		var layer := AudioStreamPlayer.new()
		layer.stream = _rotor(i)
		layer.volume_db = -72
		motors.append(layer)
		layer.bus = "Effects"
		add_child(layer)

# Build seamless, band-limited loops once. Speed bends the carriers, while
# thrust and boost crossfade the load and turbine layers independently.
func _rotor(index: int) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := RATE*2
	data.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2407+index
	# Four one-pole stages form a soft band of jet turbulence. Fade only the
	# non-periodic component at the seam, leaving the tonal layers continuous.
	var low := 0.0
	var high := 0.0
	var air := 0.0
	var jet := 0.0
	var hz: float = [62.0,93.0,186.0][index]
	for i in count:
		var t := TAU*i/RATE
		var p := hz*t+0.31*sin(1.5*t)+0.13*sin(3.5*t)
		var tone: float
		if index==0:
			# A subdued idle with audible upper partials on small speakers.
			tone = 0.18*sin(p)+0.12*sin(2*p)+0.115*sin(3*p+0.24*sin(2*t))
			tone += 0.076*sin(4*p+t)+0.041*sin(6*p-1.5*t)
		else:
			var sample := rng.randf_range(-1,1)
			high += 0.26*(sample-high)
			air += 0.26*(high-air)
			jet += 0.26*(air-jet)
			low += 0.108*(jet-low)
			var wash := (jet-low)*smoothstep(0.0,0.028,minf(t,2*TAU-t))
			if index==1:
				# Offset rotors drift in and out of phase without beating to silence.
				var shaft := p+0.42*sin(p*0.5+0.45*sin(t))
				tone = 0.16*sin(shaft)+0.12*sin(2*shaft+0.4*sin(4*t))
				tone += 0.145*sin(3*p+0.6*sin(7*t))+0.071*sin(3*p+2.5*t)
				tone += 0.082*sin(4*p-1.5*t)+0.052*sin(6*p+0.8*sin(5*t))
				tone = tone*(0.93+0.07*sin(9*t))+0.86*wash
			else:
				var fan := p+0.57*sin(0.5*p+0.25*sin(2*t))
				tone = 0.15*sin(1.5*fan)+0.13*sin(2*fan+2*t)
				tone += 0.094*sin(3*p+0.7*sin(12*t))+0.069*sin(4*p-3*t)
				tone += 0.04*sin(5*p+0.5*sin(t))+1.12*wash
		data.encode_s16(i*2,roundi(clampf(tone,-1,1)*32767))
	return _pcm(data,true)

func _pcm(data: PackedByteArray, loop := false) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	if loop:
		# Give the pitch interpolator valid neighbours on both sides of the seam.
		const PAD := 8
		var padded := data.slice(-PAD*2)
		padded.append_array(data)
		padded.append_array(data.slice(0,PAD*2))
		wave.data = padded
		wave.loop_begin = PAD
		wave.loop_end = PAD+(data.size() >> 1)
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	else:
		wave.data = data
	return wave

func _load_sound(key: String) -> void:
	var suffix := ".wav" if key.begins_with("ui_") else ".ogg"
	cues[key] = load("res://assets/audio/sfx/"+key+suffix)

# All onset spacing and fades use the same monotonic clock. Replays
# can sample the recorded time even if rendering is slower than playback.
func _clock_us() -> int:
	return Time.get_ticks_usec()

func notify(key: String, pitch := 1.0, sampled := false) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	var signature := key.begins_with("arrival_")
	var layer := Bank.CLIPS.has(key)
	if not layer and not signature and not SIGNALS.has(key): return
	var now := _clock_us()
	# A sampled layer has already passed its game-tick guard. Allow one
	# frame of presentation jitter, but never dump a stalled queue at once.
	var slack := 16667 if layer and sampled else 0
	if now+slack<int(deadlines.get(key,0)): return
	var rule: Array = Bank.CLIPS[key] if layer else ([14,-8,350,270] if signature else SIGNALS[key])
	var channel: int = bank.slot(voices,now,rule[2]) if layer else rule[0]
	if channel<0: return
	deadlines[key] = now+int(rule[1 if layer else 2])*1000
	if not layer and int(rule[3])>0:
		duck_until = maxi(duck_until,now+int(rule[3])*1000)
		bank.duck(voices,duck_until,false)
	var v := voices[channel]
	v.stream = cues[key]
	var gain: float = rule[0] if layer else rule[1]
	if channel>=Bank.FIRST:
		if key in Bank.FOREGROUND:
			# Contact and fire callbacks can arrive in either order. If
			# fire came first, the previous barrel owns today's onset.
			if last_gun>=bank.muzzle_until and now-last_gun<22000:
				voices[3-barrel].volume_db -= Bank.MUZZLE_DB
			bank.muzzle_until = now+132000
		var shape := bank.inflect(key,now)
		pitch *= shape.x
		gain = bank.accent(voices,channel,now,gain+shape.y,rule[2] if layer else 4)
	v.volume_db = gain
	v.pitch_scale = pitch
	v.play()

func trick(id: String, chain: int) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	if id=="sling":
		# This port channel is idle in flight. Never interrupt an enemy tell.
		var snap := voices[18]
		snap.stream = cues[id]
		snap.volume_db = -16
		snap.pitch_scale = 0.90+0.078*chain
		snap.play()
		return
	if Bank.CLIPS.has(id):
		notify(id,Bank.star_pitch(chain) if id=="star_load" else 1.0,true)
		return
	if id.begins_with("arrival_") or SIGNALS.has(id):
		notify(id,variation.randf_range(0.965,1.035) if id in ["crack","sever","graze"] else 1.0)
		return
	var v := voices[13]
	if id.begins_with("heat"):
		v.stream = cues["heat"]
		v.pitch_scale = 0.72+0.21*id.right(1).to_int()
		v.volume_db = -17
		v.play()
		return
	if id=="nova": v = voices[0]
	if id=="slam": bank.slam(voices,_clock_us())
	var clips := {"slam":"burst","dash_hit":"hit2","parry":"hit1","warp":"reverse","emerge":"reverse","turn":"laurel","nova":"nova"}
	if not clips.has(id): return
	v.stream = cues[clips[id]]
	v.pitch_scale = 0.94+0.095*chain if id in ["slam","dash_hit"] else (1.0 if id=="turn" else 1.22)
	v.volume_db = -11 if id in ["slam","nova"] else -16
	v.play()

# Repeated fire settles behind the initial discharge. A break in fire lets
# the next trigger pull speak immediately. All timing here is local to audio.
func _fire_level(now: int, rapid: bool) -> float:
	var gap := now-last_gun
	last_gun = now
	burst_count = 0 if gap>246000 else mini(6,burst_count+1)
	var bed := -8.5 if rapid else -7.6
	var depth := 2.4 if rapid or gap<112000 else 2.1
	return bed-depth*smoothstep(0,6,burst_count)

# Match stereo motion to the actual head, including diagonal crossings.
# Keep the source just inside the border during the exit tail.
func pan_pass(zones: Array, half: Vector2, blend: float) -> void:
	if not crossing: return
	for z: RefCounted in zones:
		if z.flight and z.active() and (z.rail_cue.begins_with("flyby") or z.rail_cue=="climax_K"):
			var p: Vector2 = z.point(z.age-1.0+blend)
			crossing.global_position = p.clamp(-half*0.86,half*0.86)
			return
	crossing = null

func _strike(id: String, echo: bool, now: int) -> void:
	var index := ALERTS.size()+strike_index
	if id.begins_with("rise_"):
		index = RISE
	elif id.begins_with("climax_"):
		index = DOWNBEAT
	else:
		strike_index = (strike_index+1)%STRIKE_VOICES
	var source := alerts[index]
	source.global_position = source_pos
	source.stream = cues[id]
	source.pitch_scale = 1.0
	source.volume_db = float(STRIKE_DB[id])-(4.5 if echo else 0.0)
	if id.begins_with("flyby") or id=="climax_K":
		crossing = source
		source.panning_strength = 0.90
	else:
		source.panning_strength = 0.62
		if id in ["feather","dragon_spit","forge_hit","shatter","aftercut","valve"]:
			source.pitch_scale = variation.randf_range(0.93,1.07)
	source.play()
	if id in ["lyre_touch","forge_lock","dragon_draw","valve"] or index==RISE:
		warning_until = maxi(warning_until,now+185000)
	elif not echo:
		warning_until = maxi(warning_until,now+128000)
	if now<warning_until: bank.duck(voices,warning_until,false)

func _impact_bus() -> String:
	var view := get_viewport()
	var point := view.get_canvas_transform()*source_pos
	var x := point.x/maxf(1,view.get_visible_rect().size.x)
	if x<0.34: return PORT
	if x>0.66: return STARBOARD
	return "Effects"

static func strike_key(id: String) -> String:
	return id.trim_prefix("echo_") if id.begins_with("echo_pluck_") else id

func cue(id: String, energy := 100.0, rapid := false, cap := 0.0) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	if id in ["storm","slipgate"]:
		notify(id)
		return
	var now := _clock_us()
	var strike := strike_key(id)
	if STRIKE_DB.has(strike):
		_strike(strike,strike!=id,now)
		return
	var beat := 0
	if id.begins_with("toll_"):
		beat = clampi(id.get_slice("_",1).to_int(),1,12)
		id = "tick"
	var alert := ALERTS.find(id)
	if id in ["win","loss"]:
		voices[0].stream = cues["burst"]
		voices[0].volume_db = -8.0
		voices[0].play()
	if id=="laser": alert = 1
	if alert>=0:
		# Keep a single tell for a simultaneous volley. Once the lock sounds,
		# a new beam charge cannot overwrite the second pulse of that lock.
		var clustered := false
		if VOLLEY_MS.has(id):
			var next := int(deadlines.get(id,0))
			if now<next: return
			if id=="laser" and now<int(deadlines.get("pin",0)): return
			clustered = next>0 and now-next<240000 and boss==""
			deadlines[id] = now+int(VOLLEY_MS[id])*1000
		var source := alerts[alert]
		source.global_position = source_pos
		var key := id+"_"+boss if id in ["invoke","cast"] else id
		if boss=="O" and clock_arrangement and id in ["invoke","cast","tick"]:
			key = "clock_"+key
		if not cues.has(key): return
		source.stream = cues[key]
		# A fresh comet burst or multiple vent attacks can cover the
		# spatial tell. Preserve the quiet mix and the lock's two pulses.
		var overlap := bank.recent_attacks(now) if id in ["warn","launch"] else 0
		source.volume_db = ALERT_DB[alert]-(2.5 if clustered else 0.0)+overlap*1.25
		source.pitch_scale = 1.0
		if beat:
			source.pitch_scale = pow(2,TOLLS[beat-1]/12.0)
			source.volume_db = -9.5 if beat%3==0 else -12.5
		# Multiple locks still report their own direction. Play the answer
		# alone for the follow-ups so two ships cannot start a wall of beeps.
		source.play(LOCK_RESPONSE if clustered and id=="pin" else 0.0)
		if id in ["pin","laser","invoke","cast"]:
			warning_until = maxi(warning_until,now+(310000 if id=="invoke" else 221000))
		bank.duck(voices,maxi(warning_until,now+138000),overlap==2)
		return
	# Weak points keep their amber marker but share the same impact and volley limit.
	if id=="weak": id = "hit"
	var channel := voice
	var loudness := -9.0
	var clip_id := id
	match id:
		"hit","blocked":
			# Two well separated impacts may share one volley. Collapse
			# neighbouring pellets and cap the volley at two audible hits.
			var gap := now-last_hit
			var simultaneous := gap<(108000 if id=="blocked" else 72000)
			if simultaneous and (split_hit or impact_origin.distance_squared_to(source_pos)<650*650): return
			if voices[7+hit_channel].playing: return
			split_hit = simultaneous
			if not simultaneous:
				last_hit = now
				impact_origin = source_pos
			channel = 7+hit_channel
			voices[channel].bus = _impact_bus()
			hit_channel = (hit_channel+1)%4
			clip_id = "hit%d"%impact_variant if id=="hit" else id
			impact_variant = (impact_variant+variation.randi_range(1,3))%4
			loudness = -17.0 if id=="blocked" else (-13.6 if gap>215000 else -15.2)
			# Give the muzzle the front of the transient, including at point blank.
			if now-last_gun<36000: loudness -= 1.8
			if simultaneous: loudness -= 5.0
		"gun":
			if now-last_gun<38000: return
			channel = 2+barrel
			barrel = 1-barrel
			clip_id = ("pulse%d" if rapid else "gun%d")%gun_variant
			gun_variant = (gun_variant+variation.randi_range(1,3))%4
			loudness = _fire_level(now,rapid)
			if now<bank.muzzle_until: loudness -= Bank.MUZZLE_DB
		"purge","precision":
			channel = 13
			loudness = -11.0 if id=="precision" else -10.0
		"reprise":
			channel = 18
			loudness = -17.5
		"vent","hot","reset":
			channel = 12
			loudness = -16.0 if id=="vent" else -12.0
		"shield","break","armor":
			channel = 4
			duck_until = maxi(duck_until,now+350000)
			bank.duck(voices,now+350000,true)
			for i in range(7,11): voices[i].volume_db = minf(-22,voices[i].volume_db)
		"pulse","cool","ready": channel = 5
		"loss","win": channel = 6
		_:
			voice = (voice+1)%2
			if id=="boost": loudness = -10.0
			elif id=="reverse": loudness = -14.0
	var v := voices[channel]
	v.stream = cues[clip_id]
	v.volume_db = loudness
	# Clear space around warnings without losing the player's own trigger.
	# Neither a boss pickup nor background music can turn down Effects.
	if now<duck_until and channel not in [4,5,6]:
		v.volume_db -= 2.0 if id=="gun" else 3.5
	elif now<warning_until and id in ["gun","hit","blocked"]:
		v.volume_db -= 1.25 if id=="gun" else 2.5
	v.pitch_scale = 1.0
	if id in ["gun","hit","blocked"]:
		v.volume_db += variation.randf_range(-0.5,0.5)
		v.pitch_scale = variation.randf_range(0.966,1.034)
		if id=="gun":
			var heat := 1.0-energy/100.0
			var rise := Pacts.heat_power(heat,cap) if cap>0 else smoothstep(0.60,1.0,heat)
			v.pitch_scale *= 1.07 if rapid else 0.97+0.18*rise
	v.play()

func _mix(index: int, level: float, pitch: float, duck: float) -> void:
	var layer := motors[index]
	var target := -72.0 if level<=0.001 else linear_to_db(level)-duck
	# A short attack and a slightly longer coast, even on single-tick taps.
	layer.pitch_scale = lerpf(layer.pitch_scale,pitch,0.105) if layer.playing else pitch
	var gain := layer.volume_linear
	var goal := db_to_linear(target)
	layer.volume_linear = lerpf(gain,goal,0.35 if goal>gain else 0.18)
	if not layer.playing and level>0.001: layer.play()
	if layer.playing and layer.volume_db< -69 and level<=0.001: layer.stop()

func toggle_music() -> void:
	music_enabled = not music_enabled
	if not music_enabled:
		music.stop()

func _hold_accents(hold: bool) -> void:
	if not hold and not accents_held: return
	accents_held = hold
	# A 2D sound starts at the next physics boundary. Recheck pending
	# voices while paused, including a pause on the very tick of a hit.
	for i in range(ALERTS.size(),alerts.size()):
		if alerts[i].stream_paused!=hold: alerts[i].stream_paused = hold

func score(cue: int, delta: float, pulse: bool, quiet: bool, phase := 0, remaining := 0, key := "") -> void:
	_hold_accents(quiet and remaining>0)
	if muted or not music_enabled:
		if music.current>=0: music.stop()
		return
	# Hits and continuous fire never retrigger the music envelope.
	var now := _clock_us()
	var dip := 2.0 if now<duck_until else (1.0 if now<warning_until else 0.0)
	music.update_mix(cue,delta,pulse,dip*cue_weight,quiet,phase,remaining,key)

func burn(force: float, speed: float, boost := 0.0) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	var duck := 5.0 if _clock_us()<duck_until else 0.0
	# Independent pressure envelopes let a quick thrust register before the
	# ship gains speed. The high layer follows actual fuel burn, even in reverse.
	spool = lerpf(spool,force,0.34 if force>spool else 0.14)
	afterburn = lerpf(afterburn,boost,0.22 if boost>afterburn else 0.105)
	# A small spin-up accent follows the first thrust. Rearm only after
	# release so changing direction or holding against an edge won't retrigger it.
	if force>0.12 and not powered:
		powered = true
		onset = 1.0
	elif force<0.03:
		powered = false
	onset *= 0.87
	var pitch := 0.84+0.15*spool+0.24*speed+0.09*afterburn-0.105*onset
	var turbine := 0.32*smoothstep(0.28,0.95,speed)*spool+0.68*afterburn
	if _clock_us()<warning_until: duck = maxf(duck,2.5)
	_mix(0,0.038+0.036*spool,0.96+0.13*speed+0.10*spool,duck)
	_mix(1,0.120*spool*(1-0.18*afterburn+0.62*onset),pitch,duck)
	_mix(2,0.138*turbine,pitch*1.018,duck)

func stop_engines() -> void:
	spool = 0.0
	afterburn = 0.0
	onset = 0.0
	powered = false
	for layer in motors:
		layer.stop()
		layer.volume_db = -72

func clear_combat() -> void:
	bank.clear()
	for i in range(Bank.FIRST,voices.size()):
		voices[i].stop()
	for id: String in Bank.CLIPS: deadlines.erase(id)
	for id: String in SIGNALS:
		if SIGNALS[id][0]>=Bank.FIRST: deadlines.erase(id)

func silence() -> void:
	bank.clear()
	_hold_accents(false)
	stop_engines()
	if muted: music.stop()
	duck_until = 0
	warning_until = 0
	last_gun = -300000
	burst_count = 0
	barrel = 0
	hit_channel = 0
	crossing = null
	split_hit = false
	strike_index = 0
	deadlines.clear()
	last_hit = -100000
	for v in voices: v.stop()
	for alert in alerts: alert.stop()

func shutdown() -> void:
	muted = true
	silence()
	if DisplayServer.get_name()=="headless": return
	# stop() queues the last mix fade on the audio thread. The OGG
	# playback objects are still owned by that thread until it drains.
	var period := AudioServer.get_time_since_last_mix()+AudioServer.get_time_to_next_mix()
	# A fixed simulation step can run faster than the device mixer.
	var drain_until := Time.get_ticks_usec()+ceili(clampf(4.0*period,0.10,0.18)*1e6)
	while Time.get_ticks_usec()<drain_until:
		await get_tree().process_frame

func _exit_tree() -> void:
	# Forced tree teardown (including --quit-after) skips shutdown().
	# No process frames remain. Allow the desktop audio thread to drain.
	var pending := music.current >= 0 and DisplayServer.get_name() != "headless" and not OS.has_feature("web")
	music.stop()
	silence()
	if pending:
		OS.delay_msec(120)
