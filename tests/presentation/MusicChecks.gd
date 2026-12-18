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

func _ready() -> void:
	add_child(lab)
	lab.audio.music_enabled = true
	lab.set_physics_process(false)
	lab.set_process(false)
	var music := lab.audio.music
	var flow := lab.flow
	check(lab.music_cue()==Cue.TITLE,"title")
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
		music.update_mix(cue,0.1,false,false,false)
		var group := music.active.stream as AudioStreamSynchronized
		check(group!=null and group.stream_count==4,"layer group")
		if group==null: continue
		if cue>0: check(music.outgoing.playing,"crossfade")
		if cue>=Cue.ARBITER: check(music.fade>0.3,"boss entrance")
		if cue>=Cue.VECTOR:
			music.grade = 3
			music.update_mix(cue,1.0,false,false,false)
			check(group.get_sync_stream_volume(2)>0 and group.get_sync_stream_volume(1)==0,"A rhythm")
			music.grade = 4
			music.update_mix(cue,1.0,false,false,false)
			check(group.get_sync_stream_volume(1)>0,"S lead")
			music.grade = 0
			music.update_mix(cue,1.0,false,false,false)
			check(group.get_sync_stream_volume(2)==0 and group.get_sync_stream_volume(1)==0,"fade to original")
		var length := group.get_sync_stream(0).get_length()
		for i in 4:
			var stream := group.get_sync_stream(i) as AudioStreamOggVorbis
			check(stream.loop and length>55 and absf(stream.get_length()-length)<0.001,"loop length")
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
		music.update_mix(cue,1.0,false,false,false)
		check(music.outgoing.stream==null and music.active.playing,"complete fade")
		music.update_mix(cue,1.0,true,false,false)
		var lift := 4.5 if cue>=Cue.VECTOR else 3.0
		check(music.active.stream==group and is_equal_approx(group.get_sync_stream_volume(3),lift),"pulse")
		music.update_mix(cue,1.0,false,true,false)
		check(group.get_sync_stream_volume(3)==0 and music.duck_db==5,"duck")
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
	music.stop()
	await get_tree().create_timer(0.25).timeout
	print("Music checks ",count," failures ",failures)
	get_tree().quit(int(failures>0))
