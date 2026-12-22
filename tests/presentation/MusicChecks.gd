extends Node

const Music := preload("res://src/audio/FlightMusic.gd")
const Cue := Music.Cue
var lab := preload("res://src/app/Game.gd").new()
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	failures += 1
	push_error(label)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	lab._input(event)

func effects_at(slider: int) -> bool:
	var level := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effects"))
	return is_equal_approx(level,linear_to_db(pow(slider/100.0,2)))

func pickup_timing() -> void:
	var music := lab.audio.music
	var stream := music.active.stream
	var coop := lab.flow.coop
	coop.show()
	lab.waiting = true
	coop.reconnecting = true
	lab._process(0.25)
	check(music.active.stream_paused and effects_at(100),"reconnect holds the phase pickup")
	coop.reconnecting = false
	lab._process(0.25)
	check(not music.active.stream_paused and music.active.stream==stream,"waiting alone does not freeze the score")
	lab.waiting = false
	coop.hide()

	# The same physical steps must reach the downbeat even if overdrive
	# requests a stop and slow motion immediately before or during the pickup.
	var field := lab.sector.boss.phase_field
	var pending := field.windup-field.age
	lab.set_steady(false)
	lab.slow_frames = 12
	lab.feedback.stop_until = Time.get_ticks_usec()+90000
	lab.duel.charge = 100
	for i in pending:
		if i==35: lab.activate = true
		lab._physics_process(1.0/60.0)
	check(lab.duel.pulse>0 and field.age==field.windup and lab.duel.cues.has("climax_O"),
		"overdrive stays active and the field strikes on the scheduled physical step")

func clock_sections() -> void:
	var fixture := preload("res://tests/fixtures/BuildFixture.gd")
	var music := lab.audio.music
	var bus := AudioServer.get_bus_index("Effects")
	fixture.launch(lab,fixture.KEYS.find("O"),1,0)
	lab.flow.gate.finish()
	lab.sector.intro = 0
	# A boss can appear on any rank. The formation picks the arrangement.
	check(lab.stage_id==4 and lab.music_cue()==Cue.ARBITER,"clock by formation")
	var previous: AudioStream
	for phase in range(1,4):
		var boss := lab.sector.boss
		if phase>1: boss.change_phase(lab.sector)
		lab.audio.duck_until = Time.get_ticks_usec()+480000
		lab._process(0.06)
		var group := music.active.stream as AudioStreamSynchronized
		check(music.section==phase and group!=previous and group.stream_count==4,"new four-part section")
		var length := group.get_sync_stream(0).get_length()
		var offset: float = [0,128,192][phase-1]/60.0
		for i in 4:
			var stream := group.get_sync_stream(i) as AudioStreamOggVorbis
			check(stream.loop and length-offset>34 and absf(stream.get_length()-length)<0.0001,"synchronous clock stems")
			check(absf(stream.loop_offset-offset)<0.0001,"one-time pickup")
			var playback := stream.instantiate_playback()
			playback.start(length-0.025)
			playback.mix_audio(1.0,8192)
			check(playback.get_loop_count()==1 and absf(playback.get_playback_position()-offset)<0.32,"loop skips pickup")
			playback.stop()
		if phase>1:
			check(music.duck_db==2 and effects_at(100),"phase leaves room for the attack")
			lab.set_halt(true)
			lab._process(0.25)
			check(music.active.stream_paused and effects_at(100),"pause freezes the pickup and frees UI audio")
			lab.set_halt(false)
			lab._process(0.25)
			check(not music.active.stream_paused and music.active.stream==group,"pickup resumes without restarting")
			lab.audio.set_levels([100,0,50])
			lab._process(0.25)
			check(is_equal_approx(AudioServer.get_bus_volume_db(bus),linear_to_db(0.25)),"muted music keeps chosen effects volume")
			lab.audio.set_levels([100,100,100])
			if phase==2: pickup_timing()
			boss.transition = 0
		lab._process(1.0)
		check(music.active.stream==group and effects_at(100),"same arrangement in combat")
		previous = group
	lab.audio.toggle_music()
	check(effects_at(100) and music.section==0,"music off keeps effects at the chosen gain")
	lab.audio.toggle_music()
	lab.flow.title()
	fixture.launch(lab,fixture.KEYS.find("K"),1,3)
	lab._process(1.0)
	check(music.section==1 and music.arrangement=="K" and music.current==Cue.SINGULARITY and effects_at(100),"final kite uses its own score")
	for i in 64:
		var pos := i*0.147
		var wait := Music.release_time("O",1,pos)
		var point := (pos+wait-.010)*8/2.14255
		check(wait>=0.08 and wait<0.35 and absf(point-roundf(point))<0.0001,"bounded musical release")

func arrangements() -> void:
	var fixture := preload("res://tests/fixtures/BuildFixture.gd")
	var music := lab.audio.music
	var previous: AudioStream
	for key_: String in fixture.KEYS:
		lab.flow.title()
		fixture.launch(lab,fixture.KEYS.find(key_),1,0)
		lab.flow.gate.finish()
		lab.sector.intro = 0
		var boss := lab.sector.boss
		for phase in range(1,boss.thresholds.size()+2):
			if phase>1: boss.change_phase(lab.sector)
			lab._process(0.08)
			var group := music.active.stream as AudioStreamSynchronized
			check(group!=previous and music.section==phase and music.arrangement==key_,"distinct score "+key_+str(phase))
			var offset := Music.Voyage.Stats.pickup(key_,phase)/60.0
			var length := group.get_sync_stream(0).get_length()
			for i in 4:
				var stem := group.get_sync_stream(i) as AudioStreamOggVorbis
				check(stem.resource_path.contains(Music.SCORES[key_]+"/"+str(phase)+"/"),"correct stage resource")
				check(stem.loop and absf(stem.loop_offset-offset)<0.0001 and absf(stem.get_length()-length)<0.0001 and length-offset>34,"aligned loop")
				var reader := stem.instantiate_playback()
				reader.start(length-0.031)
				reader.mix_audio(1.0,8192)
				check(reader.get_loop_count()==1 and absf(reader.get_playback_position()-offset)<0.28,"skip pickup on repeat "+stem.resource_path)
				reader.stop()
			if phase>1:
				check(effects_at(100) and music.duck_db<=2,"clear pickup "+key_)
				var windup := Music.Voyage.Stats.pickup(key_,phase)
				var total := windup+Music.Voyage.Stats.recovery(key_)
				var start := Music.pickup_start(key_,phase,total,-0.003)
				check(start==0.0 and Music.pickup_start(key_,phase,total,0.35)==0.080,
					"bound delayed and oversized device buffers "+key_)
				check(is_equal_approx(Music.pickup_start(key_,phase,total-30,-0.012),0.5)
					and is_equal_approx(Music.pickup_start(key_,phase,0,0.035),windup/60.0),
					"resume from the field clock or loop point "+key_)
				var delayed := group.instantiate_playback()
				delayed.start(start)
				delayed.mix_audio(1.0,4096)
				check(delayed.is_playing(),"delayed mixer can decode the opening "+key_)
				delayed.stop()
				check(music.rhythm_release>=0.08 and music.rhythm_release<music.fade_seconds,
					"drums release before the pitched tail "+key_)
				var prior := music.outgoing.stream as AudioStreamSynchronized
				var harmony := prior.get_sync_stream_volume(0)
				lab._process(music.rhythm_release)
				check(music.outgoing.playing and prior.get_sync_stream_volume(2)< -50
					and prior.get_sync_stream_volume(3)< -50 and prior.get_sync_stream_volume(0)==harmony,
					"pitched parts continue while rhythm clears "+key_)
				lab.audio.set_levels([100,0,65])
				lab._process(0.05)
				check(effects_at(65),"no attenuation without music")
				lab.audio.set_levels([100,100,100])
				boss.transition = 0
			lab._process(0.8)
			check(music.active.stream==group and effects_at(100),"enter loop without replacing it")
			previous = group

func mix_priorities() -> void:
	var audio := lab.audio
	var music := audio.music
	audio.silence()
	audio.set_levels([100,100,100])
	music.grade = 0
	music.intensity = 0.0
	audio.score(Cue.ARBITER,1.5,false,false,1,0,"K")
	var base := music.active.volume_db
	var stems := music.active.stream as AudioStreamSynchronized
	check(is_equal_approx(base,-9.75) and effects_at(100),"steady combat music reference")
	check(is_equal_approx(base+stems.get_sync_stream_volume(0),-8.0)
		and is_equal_approx(base+stems.get_sync_stream_volume(1),-7.5),"melody clears the low rhythm section")
	audio.warning_until = Time.get_ticks_usec()+400000
	audio.score(Cue.ARBITER,0.04,false,false,1,0,"K")
	check(is_equal_approx(music.active.volume_db,base-1.0) and effects_at(100),"warning dips music alone")
	audio.warning_until = 0
	audio.score(Cue.ARBITER,0.05,false,false,1,0,"K")
	check(music.duck_db>0 and music.duck_db<1,"smooth return after a tell")
	audio.score(Cue.ARBITER,0.04,false,false,1,0,"K")
	check(is_equal_approx(music.active.volume_db,base),"recover within 90 ms of a warning")
	audio.duck_until = Time.get_ticks_usec()+400000
	audio.warning_until = audio.duck_until
	audio.score(Cue.ARBITER,0.1,false,false,1,0,"K")
	check(is_equal_approx(music.active.volume_db,base-2.0),"overlapping warnings never stack")
	audio.duck_until = 0
	audio.warning_until = 0
	audio.score(Cue.ARBITER,0.17,false,false,1,0,"K")
	check(is_equal_approx(music.active.volume_db,base),"melody recovers before the next attack")
	audio.score(Cue.ARBITER,1.0,true,false,1,0,"K")
	check(music.active.volume_db<base-1.5 and music.pulse_db>4,"reserve headroom as stems rise")
	audio.score(Cue.ARBITER,1.0,false,false,1,0,"K")
	audio.set_levels([100,100,0])
	audio.duck_until = Time.get_ticks_usec()+400000
	audio.score(Cue.ARBITER,0.4,false,false,1,0,"K")
	check(music.duck_db==0 and is_equal_approx(music.active.volume_db,base),"silent effects never duck music")
	audio.set_levels([100,70,80])
	audio.score(Cue.ARBITER,0.1,false,false,2,120,"K")
	check(effects_at(80) and is_equal_approx(AudioServer.get_bus_volume_db(
		AudioServer.get_bus_index("Score")),linear_to_db(0.49)),"pickup respects both sliders")
	audio.silence()
	audio.set_levels([100,100,100])
	music.stop()

func scene_fades() -> void:
	var music := lab.audio.music
	music.stop()
	music.update_mix(Cue.TITLE,1.0,false,0.0,false)
	var title := music.active.stream
	var gain := music.active.volume_linear
	music.update_mix(Cue.ROUTE,Music.MENU_FADE/2,false,0.0,false)
	var route := music.active.stream
	var mid := music.active.volume_linear
	check(music.outgoing.stream==title and is_equal_approx(mid,music.outgoing.volume_linear),
		"menu overlap at half time")
	check(is_equal_approx(2*mid*mid,gain*gain),"equal power at midpoint")
	music.update_mix(Cue.TITLE,0.0,false,0.0,false)
	check(music.active.stream==title and music.outgoing.stream==route and
		is_equal_approx(music.active.volume_linear,mid) and is_equal_approx(music.outgoing.volume_linear,mid),
		"reverse the crossfade without a restart or a jump")
	music.update_mix(Cue.DOCK,0.01,false,0.0,false)
	check(music.residuals.size()==1 and music.residuals[0].playing and music.residuals[0].bus=="Score",
		"third scene releases both tails on the music bus")
	music.update_mix(Cue.DOCK,Music.MENU_FADE,false,0.0,false)
	check(music.residuals.is_empty() and not music.outgoing.stream and music.active.playing,
		"tails return to silence")
	music.update_mix(Cue.VECTOR,0.1,false,0.0,false)
	music.update_mix(Cue.ARBITER,0.02,false,0.0,false,1,0,"K")
	check(music.arrangement=="K" and music.section==1 and music.fade_seconds==Music.BOSS_FADE and
		music.outgoing.playing and music.residuals.size()==1,"immediate boss entrance during departure")
	music.stop()
	check(music.residuals.is_empty() and not music.active.playing and not music.outgoing.playing,
		"mute all tails")

func _ready() -> void:
	add_child(lab)
	lab.audio.music_enabled = true
	lab.set_physics_process(false)
	lab.set_process(false)
	var music := lab.audio.music
	var flow := lab.flow
	check(lab.music_cue()==Cue.TITLE,"title")
	flow.show_enemies()
	check(lab.music_cue()==Cue.ROUTE,"bestiary plays the full theme")
	flow.title()
	flow.show_records()
	check(lab.music_cue()==Cue.ROUTE,"records play the full theme")
	flow.title()
	check(lab.music_cue()==Cue.TITLE,"back from the archives to the title arrangement")
	flow.book.open(false)
	check(lab.music_cue()==Cue.TITLE,"codex")
	flow.book.open(true)
	check(lab.music_cue()==Cue.DOCK,"tutorial guide")
	flow.title()
	flow._start(1,true)
	check(lab.music_cue()==Cue.DOCK,"tutorial demo")
	flow._start(1,false)
	check(lab.music_cue()==Cue.VECTOR,"tutorial flight")
	flow.title()
	flow.desk.open()
	check(lab.music_cue()==Cue.DOCK,"training setup")
	flow.desk.run(2)
	check(lab.music_cue()==Cue.DOCK,"training flight")
	flow.title()
	flow.begin_voyage()
	check(lab.music_cue()==Cue.TITLE,"factions")
	flow.bans.close(true)
	check(flow.bans.selecting and lab.music_cue()==Cue.TITLE,"strategy")
	flow.bans.plans._commit(flow.bans)
	check(lab.music_cue()==Cue.DOCK,"dock")
	flow.title()
	for stage in range(1,16):
		flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(stage))
		var normal := Cue.GUARD if stage>=13 else (Cue.WARP if stage>=9 else Cue.VECTOR)
		var expected := normal
		if stage in [4,8,14]: expected = Cue.ARBITER
		if stage==15: expected = Cue.SINGULARITY
		check(lab.music_cue()==expected,"stage %d"%stage)
		check(Music.battle(stage,"SS")==normal,"escort %d"%stage)
	flow.title()
	for cue in Music.SONGS.size():
		music.update_mix(cue,0.1,false,0.0,false)
		var group := music.active.stream as AudioStreamSynchronized
		check(group!=null and group.stream_count==4,"layer group")
		if group==null: continue
		if cue>0: check(music.outgoing.playing,"crossfade")
		if cue>=Cue.ARBITER: check(music.fade>0 and music.fade<0.2,"gradual boss entrance")
		if cue>=Cue.VECTOR:
			var keys := group.get_sync_stream_volume(1)
			music.grade = 3
			music.update_mix(cue,1.0,false,0.0,false)
			check(group.get_sync_stream_volume(2)>0 and group.get_sync_stream_volume(1)==keys,"A rhythm")
			music.grade = 4
			music.update_mix(cue,1.0,false,0.0,false)
			check(group.get_sync_stream_volume(1)>keys,"S lead")
			music.grade = 0
			music.update_mix(cue,1.0,false,0.0,false)
			check(group.get_sync_stream_volume(2)==0 and group.get_sync_stream_volume(1)==keys,"fade to original")
		var length := group.get_sync_stream(0).get_length()
		if cue>=Cue.ARBITER:
			var fallback := Music.layers(cue,1,"K" if cue==Cue.ARBITER else "O")
			check(length>34 and group.get_sync_stream(0)==fallback.get_sync_stream(0),"reuse first movement for a preview without a boss")
		else: check(length>55,"scene loop length")
		for i in 4:
			var stream := group.get_sync_stream(i) as AudioStreamOggVorbis
			check(stream.resource_path.contains("/"+Music.SONGS[cue]+"/"),"route layer "+str(cue))
			check(stream.loop and stream.loop_offset==0 and absf(stream.get_length()-length)<0.001,"loop length and origin")
			var playback := stream.instantiate_playback()
			playback.start(length-0.025)
			playback.mix_audio(1.0,8192)
			check(playback.is_playing() and playback.get_loop_count()>0,"wrap "+stream.resource_path)
			playback.stop()
		var combined := group.instantiate_playback()
		combined.start(length-0.04)
		var frames := combined.mix_audio(1.0,8192)
		var peak := 0.0
		for frame in frames.slice(4096):
			peak = maxf(peak,frame.length())
		check(combined.is_playing() and peak>0.0001,"audible group after wrap "+Music.SONGS[cue])
		combined.stop()
		music.update_mix(cue,Music.MENU_FADE,false,0.0,false)
		check(music.outgoing.stream==null and music.active.playing,"complete fade")
		music.update_mix(cue,1.0,true,0.0,false)
		var lift := 4.5 if cue>=Cue.VECTOR else 3.0
		check(music.active.stream==group and is_equal_approx(group.get_sync_stream_volume(3),lift),"pulse")
		music.update_mix(cue,1.0,false,2.0,false)
		check(group.get_sync_stream_volume(3)==0 and music.duck_db==2,"duck")
		await get_tree().process_frame
	lab._process(1.0)
	key(KEY_B)
	check(not music.active.playing and not music.outgoing.playing,"music off in menu")
	key(KEY_B)
	lab._process(1.0)
	check(music.active.playing,"music on")
	key(KEY_M)
	check(lab.audio.muted and not music.active.playing,"all off")
	key(KEY_M)
	lab._process(1.0)
	check(not lab.audio.muted and music.active.playing,"all on")
	flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(1))
	lab._process(1.0)
	var stream_before_pause := music.active.stream
	lab.set_halt(true)
	lab._process(0.4)
	check(music.duck_db==10 and music.active.playing,"pause attenuation")
	lab.set_halt(false)
	lab._process(1.0)
	check(music.duck_db==0 and stream_before_pause==music.active.stream,"resume without restart")
	mix_priorities()
	scene_fades()
	clock_sections()
	arrangements()
	music.stop()
	await get_tree().create_timer(0.25).timeout
	print("Music checks ",count," failures ",failures)
	get_tree().quit(int(failures>0))
