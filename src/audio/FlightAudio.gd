extends Node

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
var boss := ""
var deadlines := {}
# Reserve channels so a UI click, volley or stack burst cannot steal a tell.
# channel, dB, minimum interval (ms), music duck (ms)
const SIGNALS := {
	"phase":[14,-10,200,480],"stagger":[15,-10,220,285],"collapse":[14,-8,500,740],
	"crack":[16,-15,95,0],"sever":[15,-13,110,120],"graze":[17,-17,120,0],
	"slipgate":[17,-13,100,85],"clock":[15,-12,350,260],"bloom":[16,-15,250,0],
	"fit":[18,-17,60,0],"cursor":[18,-24,75,0],"buy":[18,-17,50,0],
	"upgrade":[19,-14,100,90],"gain":[20,-23,580,0],"ping":[20,-17,125,0],
	"storm":[16,-13,375,220],
	# Separate the chart, its mechanisms and the small adjustment key.
	# None of these can cut off an incoming attack or a phase warning.
	"ui_detent":[20,-24,86,0],"ui_page":[18,-21,84,0],"ui_clasp":[18,-20,60,0],
	"freeze":[18,-14,75,0],"thaw":[18,-14,75,0],
	"ui_ratchet":[18,-19,125,0],"ui_refund":[18,-19,65,0],
	"ui_discovery":[19,-13,160,95],"ui_chart":[19,-14,220,90],"ui_launch":[19,-14,210,0],
}
const ALERTS := ["warn","pin","launch","invoke","cast","tick"]
const ALERT_DB := [-10,-8,-13,-11,-11,-12]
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
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(0.0001,gain*gain)))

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
	for row: Array in [["gate",740,1110,0.24,0.035],
			["vent",480,175,0.21,0.16],
			["hot",260,105,0.19,0.12],["reset",440,715,0.14,0.01],
			["dock",392,784,0.54,0.025],["warn",330,760,0.27,0.01],
			["launch",240,94,0.24,0.36],
			["shield",560,185,0.22,0.08],["armor",132,43,0.32,0.48],
			["ready",660,1320,0.34,0.01],["pulse",98,490,0.52,0.18],
			["cool",480,110,0.47,0.06],["loss",185,46,0.74,0.32],
			["win",330,990,0.62,0.15]]:
		cues[row[0]] = _clip(row[1],row[2],row[3],row[4])
	cues["purge"] = _pair(_clip(320,145,0.12,0.24),_clip(265,95,0.46,0.34))
	cues["precision"] = _pair(_clip(980,480,0.068,0.29),_clip(784,1175,0.32,0.04))
	cues["sling"] = _pair(_clip(494,205,0.032,0.11),_clip(370,1110,0.122,0.065))

	cues["laurel"] = _pair(_clip(587,880,0.066,0.095),_clip(1175,1173,0.32,0.008))
	cues["reprise"] = _pair(_clip(340,1070,0.055,0.14),_clip(920,465,0.175,0.08))
	cues["laser"] = _clip(800,1980,0.48,0.01)
	cues["pin"] = _pair(_clip(910,980,0.097,0.01),_clip(1280,1270,0.093,0.01))
	cues["nova"] = _pair(_clip(1200,240,0.045,0.48),_clip(155,32,0.53,0.53))
	cues["heat"] = _clip(670,1050,0.085,0.04)
	cues["burst"] = _clip(153,38,0.57,0.63)
	cues["break"] = _pair(_clip(1850,910,0.12,0.22),_clip(930,190,0.32,0.32))
	cues["freeze"] = _crystal(true)
	cues["thaw"] = _crystal(false)
	for key: String in SIGNALS:
		if not cues.has(key): _load_sound(key)
	for k: String in ["K","J","D","O"]:
		for cue_name: String in ["arrival","invoke","cast"]: _load_sound(cue_name+"_"+k)
	for k: String in ["A","R","Y"]:
		cues["arrival_"+k] = _signature(k)
		cues["invoke_"+k] = _clip(185 if k=="A" else 422,680 if k=="R" else 988,0.35,0.16 if k=="A" else 0.03)
		cues["cast_"+k] = _clip(820 if k=="R" else 562,57 if k=="A" else 222,0.34,0.28 if k=="A" else 0.07)
	for key: String in ["tick","blocked","weak"]: _load_sound(key)
	for i in 4:
		for prefix: String in ["gun","hit","pulse"]: _load_sound(prefix+str(i))
	for i in ALERTS.size():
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
	var rule: Array = [14,-10,350,530] if signature else SIGNALS[key]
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
func _signature(key: String) -> AudioStreamWAV:
	var v := PackedByteArray()
	var n := roundi(RATE*1.42)
	v.resize(2*n)
	var notes: Array = {"A":[116.5,58.27],"R":[293.66,440.0,587.33,880.0],"Y":[466.16,349.23,466.16]}[key]
	for j in notes.size():
		var start := roundi(j*RATE*(0.32 if key=="A" else 0.148))
		var f: float = notes[j]
		var phase := 0.0
		for i in range(start,n):
			var t := (i-start)/float(RATE)
			var gain := minf(1.0,t*190)*minf(1.0,(n-i)/(0.28*RATE))
			var bend := 0.92*exp(-26*t) if key=="A" else 0.0
			if key=="Y": bend = (0.47 if j==0 else -0.24)*exp(-5*t)
			phase += f*(1+bend)*TAU/RATE
			var overtone := 2.67 if key=="A" else 2.01
			var val := sin(phase)+0.39*sin(phase*overtone)+0.25*sin(phase*3.98)*exp(-7*t)
			if key=="Y": val *= 0.77+0.23*sin(t*38)
			var mix := v.decode_s16(2*i)+roundi(val*gain*exp(-3.4*t)*(11600 if key=="A" else 7960))
			v.encode_s16(2*i,clampi(mix,-32000,32000))
	return _pcm(v)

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
		var env := minf(i/120.0,1.0)*pow(1.0-t,1.7)
		var tone := sin(phase)*0.28+sin(phase*2)*0.11+sin(phase*3)*0.06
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
	var clips := {"slam":"burst","dash_hit":"hit2","parry":"hit1","warp":"reverse","turn":"laurel","nova":"nova"}
	if not clips.has(id): return
	v.stream = cues[clips[id]]
	v.pitch_scale = 0.94+0.095*chain if id in ["slam","dash_hit"] else (1.0 if id=="turn" else 1.22)
	v.volume_db = -11 if id in ["slam","nova"] else -16
	v.play()

func cue(id: String, energy := 100.0, rapid := false) -> void:
	if muted or DisplayServer.get_name()=="headless": return
	if id in ["storm","slipgate"]:
		notify(id)
		return
	var now := Time.get_ticks_usec()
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
		var source := alerts[alert]
		source.global_position = source_pos
		var key := id+"_"+boss if id in ["invoke","cast"] else id
		if not cues.has(key): return
		source.stream = cues[key]
		source.volume_db = ALERT_DB[alert]
		source.pitch_scale = 1.10 if id=="laser" else 1.0
		if beat:
			source.pitch_scale = pow(2,TOLLS[beat-1]/12.0)
			source.volume_db = -10 if beat%3==0 else -13
		source.play()
		if id in ["pin","laser","invoke"]: duck_until = maxi(duck_until,now+238000)
		return
	var channel := voice
	var loudness := -9.0
	var clip_id := id
	match id:
		"hit","weak","blocked":
			if now-last_hit<35000: return
			if voices[7+hit_channel].playing: return
			last_hit = now
			channel = 7+hit_channel
			hit_channel = (hit_channel+1)%4
			clip_id = "hit%d"%impact_variant if id=="hit" else id
			impact_variant = (impact_variant+3)%4
			loudness = -18.0 if id!="weak" else -15.0
		"gun":
			channel = 2+gun_variant%2
			clip_id = ("pulse%d" if rapid else "gun%d")%gun_variant
			gun_variant = (gun_variant+1)%4
			loudness = -15.3 if rapid else -13.0
		"purge","precision":
			channel = 13
			loudness = -7.0 if id=="precision" else -10.0
		"reprise":
			channel = 18
			loudness = -17.5
		"vent","hot","reset":
			channel = 12
			loudness = -16.0 if id=="vent" else -12.0
		"shield","break","armor":
			channel = 4
			duck_until = maxi(duck_until,now+350000)
			for i in range(7,11): voices[i].volume_db = -20
		"pulse","cool","ready": channel = 5
		"loss","win": channel = 6
		_:
			voice = (voice+1)%2
			if id=="boost": loudness = -10.0
			elif id=="reverse": loudness = -14.0
	var v := voices[channel]
	v.stream = cues[clip_id]
	v.volume_db = loudness-(5.0 if now<duck_until and channel not in [4,5,6] else 0.0)
	v.pitch_scale = 1.0
	if id in ["gun","hit","weak","blocked"]:
		v.volume_db += variation.randf_range(-1.5,1.5)
		v.pitch_scale = variation.randf_range(0.95,1.05)
		if id=="gun":
			var heat := 1.0-energy/100.0
			v.pitch_scale *= 1.07 if rapid else 0.97+0.18*smoothstep(0.60,1.0,heat)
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
	if not music_enabled: music.stop()

func score(cue: int, delta: float, pulse: bool, quiet: bool) -> void:
	if muted or not music_enabled:
		if music.current>=0: music.stop()
		return
	music.update_mix(cue,delta,pulse,Time.get_ticks_usec()<duck_until,quiet)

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
	stop_engines()
	if muted: music.stop()
	duck_until = 0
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
