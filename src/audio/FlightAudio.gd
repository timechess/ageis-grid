extends Node

const Pacts := preload("res://src/build/Pacts.gd")
const RATE := 22050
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
var last_hit := -100000
var last_weak := -300000
var last_gun := -300000
var burst_count := 0
var warning_until := 0
var boss := ""
var clock_arrangement := true
var effects_db := 0.0
var foreground_db := 0.0
var deadlines := {}
# Reserve channels so a UI click, volley or stack burst cannot steal a tell.
# channel, dB, minimum interval (ms), music duck (ms)
const SIGNALS := {
	"phase":[14,-10,200,480],"stagger":[15,-10,220,285],"collapse":[14,-8,500,740],
	"crack":[16,-15,95,0],"sever":[15,-13,110,120],"graze":[17,-17,120,0],
	"slipgate":[17,-14,120,0],"clock":[15,-14,350,180],"bloom":[16,-16,250,0],
	"fit":[18,-17,60,0],"cursor":[18,-24,75,0],"buy":[18,-17,50,0],
	"upgrade":[19,-14,100,90],"gain":[20,-22,580,0],"ping":[20,-19,165,0],
	"storm":[16,-13,375,220],
	# Blackout borrows an idle dock voice. Drift and heat still share voice 12.
	"vent":[19,-16,0,0],
	# Separate the chart, its mechanisms and the small adjustment key.
	# None of these can cut off an incoming attack or a phase warning.
	"ui_detent":[20,-24,86,0],"ui_page":[18,-21,84,0],"ui_clasp":[18,-20,60,0],
	"freeze":[18,-14,75,0],"thaw":[18,-14,75,0],
	"ui_ratchet":[18,-19,125,0],"ui_refund":[18,-19,65,0],
	"ui_discovery":[19,-13,160,95],"ui_chart":[19,-14,220,90],"ui_launch":[19,-14,210,0],
}
const ALERTS := ["warn","pin","launch","invoke","cast","tick"]
const ALERT_DB := [-9,-9,-14,-7.5,-8.5,-12]
const STRIKE_DB := {
	"pluck_e3":-7.0,"pluck_g3":-7.5,"pluck_b3":-8.5,"pluck_e4":-9.0,
	"pluck_g4":-10.0,"pluck_b4":-11.5,"pluck_in":-8.5,"pluck_out":-8.5,
	"damp_e3":-7.0,"damp_g3":-7.5,"damp_b3":-8.5,"damp_e4":-9.0,
	"lyre_touch":-13.5,"lyre_snap":-11.0,"mirror_wake":-12.5,
	"forge_lock":-9.0,"forge_hit":-9.5,"lantern_jet":-12.0,
}
# Three decaying strings can overlap three additional rails at wave 15.
const STRIKE_VOICES := 6
var strike_index := 0
const VOLLEY_MS := {"warn":94,"pin":96,"laser":118,"launch":68}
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
		if BUSES[i]=="Effects":
			effects_db = level
			level -= foreground_db
		AudioServer.set_bus_volume_db(bus,level)

func _ready() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	add_child(music)
	music.active.bus = "Score"
	music.outgoing.bus = "Score"
	variation.seed = 708
	cues["boost"] = _ignition(true)
	cues["reverse"] = _ignition(false)
	cues["gate"] = _clip(296,444,0.29,0.065)
	cues["dock"] = _clip(392,784,0.54,0.025)
	cues["loss"] = _clip(185,46,0.74,0.32)
	cues["win"] = _clip(330,990,0.62,0.15)
	cues["sling"] = _pair(_clip(346,182,0.041,0.11),_clip(212,528,0.145,0.085))
	for key: String in ["shield","break","armor","warn","launch","burst","nova","precision",
			"purge","heat","hot","reset","vent","ready","pulse","cool","laurel","reprise"]:
		_load_sound(key)
	cues["freeze"] = _crystal(true)
	cues["thaw"] = _crystal(false)
	for key: String in SIGNALS:
		if not cues.has(key): _load_sound(key)
	for k: String in music.SCORES:
		for cue_name: String in ["arrival","invoke","cast"]: _load_sound(cue_name+"_"+k)
	for key: String in ["tick","blocked","weak","pin","laser"]: _load_sound(key)
	for key: String in ["clock_invoke_O","clock_cast_O","clock_tick"]: _load_sound(key)
	for key: String in STRIKE_DB: _load_sound(key)
	for i in 4:
		for prefix: String in ["gun","hit","pulse"]: _load_sound(prefix+str(i))
	for i in ALERTS.size()+STRIKE_VOICES:
		var alert := AudioStreamPlayer2D.new()
		alert.max_distance = 5100
		alert.panning_strength = 0.62
		alert.attenuation = 0.5
		alerts.append(alert)
		alert.bus = "Effects"
		add_child(alert)
	for i in 21:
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
	var hz: float = [64.0,96.0,192.0][index]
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

func _ignition(boost: bool) -> AudioStreamWAV:
	var count := roundi(RATE*(0.37 if boost else 0.21))
	var data := PackedByteArray()
	data.resize(count*2)
	var bass := 0.0
	var rotor := 0.0
	for i in count:
		var t := i/float(RATE)
		var u := i/float(count)
		bass += TAU*(63.0+84.0*exp(-36*t))/RATE
		var rise := 1.0-exp(-10*t)
		rotor += TAU*(108.0+134.0*rise if boost else 180.0-85.0*rise)/RATE
		var body := (sin(bass)+0.28*sin(3*bass))*exp(-9*t)*(0.44 if boost else 0.27)
		var spin := sin(rotor+0.55*sin(rotor*0.5))+0.64*sin(2*rotor)+0.32*sin(3*rotor)
		var amp := smoothstep(0,0.006,t)*(1.0-smoothstep(0.08,1.0,u))
		data.encode_s16(i*2,roundi((body+spin*0.165)*amp*28000))
	return _pcm(data)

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

func notify(key: String, pitch := 1.0) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	var signature := key.begins_with("arrival_")
	if not signature and not SIGNALS.has(key): return
	var rule: Array = [14,-11,350,270] if signature else SIGNALS[key]
	var now := Time.get_ticks_usec()
	if now<int(deadlines.get(key,0)): return
	deadlines[key] = now+int(rule[2])*1000
	if int(rule[3])>0: duck_until = maxi(duck_until,now+int(rule[3])*1000)
	var v := voices[rule[0]]
	v.stream = cues[key]
	v.volume_db = rule[1]
	v.pitch_scale = pitch
	v.play()

# Four offset strikes on the metal lip. The latch rises and rings,
# releasing it drops through a short, granular ice fracture.
func _crystal(locking: bool) -> AudioStreamWAV:
	var notes := [587.33,880.0,1174.66,1760.0] if locking else [1567.98,1174.66,783.99,392.0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 172
	var length := roundi(RATE*0.54)
	var data := PackedByteArray()
	data.resize(2*length)
	for j in notes.size():
		var start := roundi(RATE*j*(0.059 if locking else 0.033))
		var phase := 0.0
		for i in range(start,length):
			var t := (i-start)/float(RATE)
			var snap := exp(-t*114)
			phase += TAU*notes[j]*(1.0+0.12*snap)/RATE
			var ring := (sin(phase)+0.32*sin(phase*2.73))*exp(-t*(12 if locking else 19))
			var crack := rng.randf_range(-1,1)*snap*(0.44 if locking else 1.55)
			var gain := minf(1,t*1200)*minf(1,(length-i)/(RATE*0.068))
			var sample := roundi((ring+crack)*gain*(5640-j*520))
			data.encode_s16(i*2,clampi(data.decode_s16(i*2)+sample,-31900,31900))
	return _pcm(data)

func _pair(one: AudioStreamWAV, two: AudioStreamWAV) -> AudioStreamWAV:
	var data := one.data
	data.append_array(two.data)
	one.data = data
	return one

# The foundry rings twice, the lyre rolls an open chord, the reflection
# answers a falling glissando. Generated at load time.
func _clip(hz: float, end: float, seconds: float, hiss: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 233
	var count := roundi(RATE*seconds)
	var buf := PackedByteArray()
	buf.resize(count*2)
	var phase := 0.0
	var air := 0.0
	for i in count:
		var t := float(i)/count
		phase += TAU*lerpf(hz,end,t*(2-t))/RATE
		air = lerpf(air,rng.randf_range(-1,1),0.38)
		var env := smoothstep(0,0.009,i/float(RATE))*pow(1.0-t,1.56)
		var tone := sin(phase)*0.28+sin(phase*2.003)*0.083+sin(phase*3.012)*0.037
		buf.encode_s16(i*2,roundi((tone+air*hiss*1.45)*env*18600))
	return _pcm(buf)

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
	var bed := -14.0 if rapid else -11.8
	var depth := 3.4 if rapid or gap<112000 else 2.4
	return bed-depth*smoothstep(0,6,burst_count)

func cue(id: String, energy := 100.0, rapid := false, cap := 0.0) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	if id in ["storm","slipgate"]:
		notify(id)
		return
	var now := Time.get_ticks_usec()
	var echo := id.begins_with("echo_pluck_")
	if echo: id = id.trim_prefix("echo_")
	if STRIKE_DB.has(id):
		var source := alerts[ALERTS.size()+strike_index]
		strike_index = (strike_index+1)%STRIKE_VOICES
		source.global_position = source_pos
		source.stream = cues[id]
		source.pitch_scale = 1.0
		source.volume_db = float(STRIKE_DB[id])-(4.5 if echo else 0.0)
		source.play()
		if id in ["lyre_touch","forge_lock"]:
			warning_until = maxi(warning_until,now+185000)
		elif not echo and (id.begins_with("pluck_") or id.begins_with("damp_")):
			warning_until = maxi(warning_until,now+128000)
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
		if VOLLEY_MS.has(id):
			if now<int(deadlines.get(id,0)): return
			if id=="laser" and now<int(deadlines.get("pin",-74000))+74000: return
			deadlines[id] = now+int(VOLLEY_MS[id])*1000
		var source := alerts[alert]
		source.global_position = source_pos
		var key := id+"_"+boss if id in ["invoke","cast"] else id
		if boss=="O" and clock_arrangement and id in ["invoke","cast","tick"]:
			key = "clock_"+key
		if not cues.has(key): return
		source.stream = cues[key]
		source.volume_db = ALERT_DB[alert]
		# Keep the short positional contact audible underneath the score.
		if id=="cast": source.volume_db += maxf(0.0,foreground_db-10.0)
		source.pitch_scale = 1.0
		if beat:
			source.pitch_scale = pow(2,TOLLS[beat-1]/12.0)
			source.volume_db = -12 if beat%3==0 else -15
		source.play()
		if id in ["pin","laser","invoke","cast"]:
			warning_until = maxi(warning_until,now+(310000 if id=="invoke" else 221000))
		return
	var channel := voice
	var loudness := -9.0
	var clip_id := id
	match id:
		"weak":
			# A pellet striking armour in the same volley cannot hide a weak point.
			var gap := now-last_weak
			if gap<93000: return
			last_weak = now
			channel = 11
			loudness = -15.8 if gap>=245000 else -19.0
			for i in range(7,11): voices[i].volume_db = minf(-22,voices[i].volume_db)
		"hit","blocked":
			if now-last_hit<62000 or now-last_weak<68000: return
			if voices[7+hit_channel].playing: return
			last_hit = now
			channel = 7+hit_channel
			hit_channel = (hit_channel+1)%4
			clip_id = "hit%d"%impact_variant if id=="hit" else id
			impact_variant = (impact_variant+3)%4
			loudness = -18.8 if id=="hit" else -17.8
		"gun":
			if now-last_gun<38000: return
			channel = 2+gun_variant%2
			clip_id = ("pulse%d" if rapid else "gun%d")%gun_variant
			gun_variant = (gun_variant+1)%4
			loudness = _fire_level(now,rapid)
			if foreground_db>0: loudness -= 1.25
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
			for i in range(7,12): voices[i].volume_db = minf(-22,voices[i].volume_db)
		"pulse","cool","ready": channel = 5
		"loss","win": channel = 6
		_:
			voice = (voice+1)%2
			if id=="boost": loudness = -10.0
			elif id=="reverse": loudness = -14.0
	var v := voices[channel]
	v.stream = cues[clip_id]
	v.volume_db = loudness-(5.0 if now<duck_until and channel not in [4,5,6] else 0.0)
	if now<warning_until and now>=duck_until and id in ["gun","hit","blocked","weak"]:
		v.volume_db -= 1.5 if id=="weak" else 3.5
	if channel==4: v.volume_db += maxf(0.0,foreground_db-8.0)
	v.pitch_scale = 1.0
	if id in ["gun","hit","weak","blocked"]:
		v.volume_db += variation.randf_range(-0.85,0.85)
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
		_foreground(0.0)

func _foreground(db: float) -> void:
	if is_equal_approx(foreground_db,db): return
	foreground_db = db
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Effects"),effects_db-db)

func score(cue: int, delta: float, pulse: bool, quiet: bool, phase := 0, remaining := 0, key := "") -> void:
	if muted or not music_enabled:
		if music.current>=0: music.stop()
		_foreground(0.0)
		return
	# Lower the effects bus once, including voices already playing. Leave the
	# player's volume controls intact and keep full cues when the score is off.
	var score_bus := AudioServer.get_bus_index("Score")
	var audible := phase>0 and not quiet and not AudioServer.is_bus_mute(score_bus)
	if audible:
		var target := (16.0 if remaining>0 else 3.0)*smoothstep(-36.0,-12.0,AudioServer.get_bus_volume_db(score_bus))
		_foreground(move_toward(foreground_db,target,delta*(340.0 if remaining>0 else 32.0)))
	else:
		_foreground(0.0)
	var duck := phase==0 and Time.get_ticks_usec()<duck_until
	music.update_mix(cue,delta,pulse,duck,quiet,phase,remaining,key)

func burn(force: float, speed: float, boost := 0.0) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	var duck := 5.0 if Time.get_ticks_usec()<duck_until else 0.0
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
	_mix(0,0.061+0.055*spool,0.95+0.13*speed+0.10*spool,duck)
	_mix(1,0.205*spool*(1-0.13*afterburn+0.53*onset),pitch,duck)
	_mix(2,0.198*turbine,pitch*1.018,duck)

func stop_engines() -> void:
	spool = 0.0
	afterburn = 0.0
	onset = 0.0
	powered = false
	for layer in motors:
		layer.stop()
		layer.volume_db = -72

func silence() -> void:
	_foreground(0.0)
	stop_engines()
	if muted: music.stop()
	duck_until = 0
	warning_until = 0
	last_weak = -300000
	last_gun = -300000
	burst_count = 0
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
	music.stop()
	silence()
