extends Node

# Run with the desktop renderer and --audio-driver Dummy. Capture scalar
# levels from the mixer, never a file of the player's or machine's audio.
const Audio := preload("res://src/audio/FlightAudio.gd")
const Music := preload("res://src/audio/FlightMusic.gd")
var sound := Audio.new()
var failures := 0
var count := 0
var frames := 0
var peak := 0.0
var energy := 0.0
var over := 0
var tap := AudioEffectCapture.new()

func check(ok: bool, msg: String) -> void:
	count += 1
	if ok: return
	push_error(msg)
	failures += 1

func consume() -> void:
	var n := tap.get_frames_available()
	if n<=0: return
	var mix := tap.get_buffer(n)
	for frame in mix:
		var max_sample := maxf(absf(frame.x),absf(frame.y))
		if max_sample>=1.0: over += 1
		peak = maxf(peak,max_sample)
		energy += frame.length_squared()
		frames += 1

func _ready() -> void:
	add_child(sound)
	check(sound.voices.size()==21 and sound.motors.size()==3 and sound.alerts.size()==6,"voice reservations")
	var resources := {}
	for id: String in sound.cues:
		var stream: AudioStream = sound.cues[id]
		check(stream!=null and stream.get_length()>0.02,"audio "+id)
		if stream is AudioStreamOggVorbis:
			resources[stream.resource_path] = true
			check(not stream.loop,"single play "+id)
	check(resources.size()==43,"independent samples")
	if DisplayServer.get_name()!="headless":
		tap.buffer_length = 1.0
		AudioServer.add_bus_effect(0,tap)
		await mixed()
		AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	else: print("Signal levels require a graphical display and the Dummy audio driver.")
	sound.queue_free()
	await get_tree().process_frame
	print("Signal checks: ",count," failures: ",failures)
	get_tree().quit(failures)

func mixed() -> void:
	sound.boss = "K"
	sound.source_pos = Vector2(375,240)
	sound.music_enabled = true
	sound.notify("arrival_K")
	sound.cue("invoke")
	var inv := sound.alerts[3]
	check(inv.stream==sound.cues["invoke_K"] and inv.global_position==sound.source_pos,"spatial invocation")
	var lockout: int = sound.deadlines["arrival_K"]
	sound.notify("arrival_K")
	check(sound.deadlines["arrival_K"]==lockout,"arrival retrigger guard")
	sound.trick("stagger",0)
	sound.trick("sling",1)
	var first_sling := sound.voices[18].pitch_scale
	sound.trick("sling",5)
	check(sound.voices[18].stream==sound.cues.sling and sound.voices[18].pitch_scale>first_sling,"relaunch rises with the chain on a separate channel")
	sound.cue("toll_1")
	var first_note := sound.alerts[5].pitch_scale
	sound.cue("toll_12")
	check(is_equal_approx(sound.alerts[5].pitch_scale/first_note,2.0),"final bell resolves an octave above first")
	sound.cue("tick")
	check(sound.alerts[5].pitch_scale==1.0,"ordinary clock tick resets pitch")
	for hit in 8:
		sound.cue("gun",26,true)
		sound.cue("hit")
	check(sound.voices[14].stream==sound.cues.arrival_K and sound.voices[15].stream==sound.cues.stagger,"gun cannot steal intro or stagger")
	var origin := Time.get_ticks_msec()
	var previous := -1
	var phases := 0
	while true:
		await get_tree().process_frame
		consume()
		var time := Time.get_ticks_msec()-origin
		if time>6400: break
		var tick := floori(time*0.06)
		if tick==previous: continue
		previous = tick
		var phase := mini(3,floori(tick/90.0))
		sound.boss = ["K","J","D","O"][phase]
		sound.source_pos = get_viewport().get_visible_rect().size*0.5+Vector2.from_angle(tick*0.02)*230
		sound.music.grade = 5
		sound.music.intensity = 0.33*phase
		sound.score(Music.Cue.ARBITER if phase<3 else Music.Cue.SINGULARITY,1.0/60.0,true,false)
		sound.burn(0.8,0.94,0.78)
		if tick%4==0:
			sound.cue("gun",2,phase%2==0)
			sound.cue("weak" if tick%16==0 else "hit")
		if phases<=phase:
			phases += 1
			sound.cue("invoke")
			sound.notify("phase")
		if tick%90==49: sound.cue("cast")
		if tick%30==14: sound.cue("launch")
		if tick%28==8: sound.notify("gain")
		if tick%60==10: sound.cue("boost")
		if tick%71==54: sound.trick("sling",phase+1)
		if tick%71==42:
			sound.trick("slam",3)
			sound.cue("shield")
		if tick%90==65: sound.notify("stagger")
		if tick==65: sound.cue("slipgate")
		if tick==127: sound.cue("clock")
		if tick==225: sound.cue("storm")
		if tick>=180 and tick<360 and tick%15==0: sound.cue("toll_%d"%(1+floori((tick-180)/15.0)))
		elif tick%90==72: sound.cue("tick")
		if tick==357:
			sound.notify("collapse")
			sound.cue("win")
	var rms := sqrt(energy/maxi(1,2*frames))
	print("Mixer ",frames," frames  peak ",snappedf(linear_to_db(peak),0.01)," dBFS  RMS ",snappedf(linear_to_db(rms),0.01)," dBFS  clipped ",over," dropped ",tap.get_discarded_frames())
	check(frames>AudioServer.get_mix_rate()*4 and rms>0.006 and rms<0.32,"audible, bounded level")
	check(over==0 and peak<0.999,"headroom")
	check(sound.music.focus>0.90 and phases==4,"phase instrumentation")
	tap.clear_buffer()
	await sound.shutdown()
	var tail := tap.get_frames_available()
	var level := 0.0
	if tail>0:
		var buffer := tap.get_buffer(tail)
		for frame in buffer.slice(maxi(tail-256,0)):
			level = maxf(level,frame.length())
	check(tail>512 and level<0.0001,"mixer reaches silence before shutdown")
	sound.notify("sever")
	sound.cue("invoke")
	for voice in sound.voices: check(not voice.playing,"muted sfx")
	for motor in sound.motors: check(not motor.playing,"muted motor")
	for alert in sound.alerts: check(not alert.playing,"muted spatial")
	check(sound.music.current<0,"muted music")
