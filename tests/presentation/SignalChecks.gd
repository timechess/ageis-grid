extends Node

# Run with the desktop renderer and --audio-driver Dummy. Capture scalar
# levels from the mixer, never a file of the player's or machine's audio.
const Audio := preload("res://src/audio/FlightAudio.gd")
const Music := preload("res://src/audio/FlightMusic.gd")
const Moves := preload("res://tests/fixtures/BossSoundFixture.gd")
class MixClock extends Audio:
	var at := 0
	func _clock_us() -> int:
		return at if at else super._clock_us()

var sound := MixClock.new()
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

func stunned_strings() -> void:
	var recorder := Moves.new()
	for interruption: int in [57,201]:
		recorder.setup("R",1,true)
		var echo := interruption==201
		var strikes := []
		var notes := []
		for i in (370 if echo else 240):
			recorder.step()
			var d := recorder.d
			if recorder.tick==interruption: d.blackout(recorder.ship.pos,90)
			for z in d.zones:
				if z.tag!=("crown" if echo else "string") or z.age!=z.windup: continue
				strikes.append(recorder.tick)
			for cue in d.cues:
				if cue.begins_with("echo_pluck_" if echo else "pluck_"): notes.append(recorder.tick)
			if not echo and recorder.tick==86: check(d.active.is_empty(),"stun still holds back the fan")
			if not echo and recorder.tick==176: check(not d.active.is_empty(),"fan fires after recovery")
		check(strikes==([215,236,257,278] if echo else [86,112,138]),"deployed strings keep running during blackout")
		check(notes==strikes,"strings sound once at contact, never on delayed recovery "+str(interruption))

func skill_sounds() -> void:
	var recorder := Moves.new()
	var traces := recorder.all()
	check(traces.size()==84,"all normal and enhanced boss moves")
	for record: Dictionary in traces:
		var stamp := "%s %s phase %d"%[record.key,record.skill,record.phase]
		var notes := []
		var times := []
		var sounds := []
		var tolls := []
		for e: Array in record.events:
			var id: String = e[1]
			sounds.append(id)
			if id.begins_with("toll_"): tolls.append(id.get_slice("_",1).to_int())
			if id.begins_with("pluck_") or id.begins_with("damp_") or id.begins_with("echo_pluck_"):
				notes.append(id)
				times.append(e[0])
				check(Audio.STRIKE_DB.has(id.trim_prefix("echo_")),stamp+" string resource")
			check(e[4] or id in Audio.ALERTS or id in Audio.SIGNALS or id.begins_with("toll_")
				or Audio.STRIKE_DB.has(id.trim_prefix("echo_")),stamp+" routed sound "+id)
		check(tolls.is_empty() or record.key=="O",stamp+" only the clock plays bells")
		if record.key=="R" and record.skill!="crown1":
			check(not sounds.has("crack") and not sounds.has("cast"),stamp+" no layered impact")
			match record.skill:
				"line":
					check(times==([86,112,138,164] if record.phase==3 else [86,112,138]),stamp+" strings")
				"coda": check(times==[62,98,134,170,206] and sounds.count("lyre_touch")==5,stamp+" touches")
				"chord": check(times==[70,132] and notes==["pluck_in","pluck_out"],stamp+" dyads")
				"invert":
					check(times==[65,84,103,122,141,160],stamp+" six contacts")
					check(notes==["pluck_g3","pluck_e4","pluck_b4","pluck_g4","pluck_b3","pluck_e3"],
						stamp+" follow rail direction")
				"crown0": check(times==[58,79,100,121],stamp+" four echoes")
			if record.has("visuals"):
				check(record.visuals.size()==times.size(),stamp+" silent flash on every string")
		if record.skill=="tamp":
			check(sounds.count("forge_hit")==4 and not sounds.has("cast"),stamp+" one contact per hammer")
			var marks := {}
			for e: Array in record.events:
				if e[1]=="forge_lock": marks[e[0]+63] = e.slice(2,4)
				if e[1]=="forge_hit":
					check(marks.get(e[0])==e.slice(2,4),stamp+" strike follows the locked die")
		if record.skill=="veil":
			check(sounds.count("lantern_jet")==2 and sounds.count("cast")==1,stamp+" lantern jets")
		if record.key=="Y" and record.has("visuals"):
			check(not sounds.has("warp") and not sounds.has("pin"),stamp+" no ship boost or false lock")
			if record.skill=="swap":
				check(record.visuals.size()==2 and sounds.count("mirror_wake")==1,stamp+" two images one wake")
		if record.skill=="midnight":
			check(tolls==range(1,13) and not sounds.has("cast"),stamp+" clock counts each toll once")
		if record.key=="O" and record.skill=="echo" and record.phase>=2:
			check(record.visuals.has([record.windup,"clock"]) and sounds.count("cast")==1
				and not sounds.has("clock"),stamp+" reverse on the release without a second click")
	for peg in 4:
		var line := recorder.move("R",3,"line",peg)
		var contacts := []
		for e: Array in line.events: contacts.append([e[0],e[1]])
		check(contacts.size()==5 and contacts[1]==[52,"lyre_snap"],"one snapped string "+str(peg))
		for i in 4:
			var beat := 86+i*26
			var note: String = ["pluck_e3","pluck_g3","pluck_b3","pluck_e4"][i]
			check(contacts.has([beat,note])==(i!=peg) and line.visuals.has([beat,"crack"])==(i!=peg),
				"broken peg cancels its own flash and pluck only")
	recorder.setup("R",3)
	recorder.d.boss.sequence = 9
	for action: String in ["chord","invert","coda"]: recorder.d.boss.last[action] = 9
	for frame in 165:
		recorder.step(0 if frame==51 else (2 if frame==71 else -1))
	var pair := []
	for e: Array in recorder.events: pair.append([e[0],e[1]])
	check(pair==[[1,"invoke"],[52,"lyre_snap"],[72,"stagger"]],"second broken peg interrupts without extra plucks")
	check(recorder.visuals==[[52,"sever"],[72,"sever"]],"two peg breaks still have two flashes")
	for key: String in ["J","D","A","Y","O"]:
		recorder.setup(key,2 if key=="O" else 1)
		for frame in 50: recorder.step()
		var part: String = {"J":"shade","D":"scale","A":"vise","Y":"twin","O":"pendulum"}[key]
		var one := key in ["Y","O"]
		for i in (1 if one else 2):
			var targets := recorder.d.live(part)
			check(not targets.is_empty(),key+" destructible part")
			if targets.is_empty(): break
			recorder.d.kill(targets[0])
			if not one and i==0: recorder.step()
		var contacts := []
		for e: Array in recorder.events:
			if e[1] in ["sever","stagger"]: contacts.append(e[1])
		check(contacts==(["stagger"] if one else ["sever","stagger"]),key+" one sound per broken part")
		check(recorder.visuals.has([recorder.tick,"sever"]),key+" fragments on the interrupting hit")

func decode(key: String) -> PackedVector2Array:
	var stream: AudioStream = sound.cues[key]
	var playback := stream.instantiate_playback()
	var rate := AudioServer.get_mix_rate()
	playback.start()
	var samples := playback.mix_audio(1.0,ceili(stream.get_length()*rate)+128)
	playback.stop()
	return samples

# Normalise first differences by energy and rate. Turning up a cue cannot
# pass the contour check. Require some body even in the falling release.
func edge_ratio(samples: PackedVector2Array, start: float, end: float) -> float:
	var rate := AudioServer.get_mix_rate()
	var energy_sum := 0.0
	var edge := 0.0
	for i in range(maxi(1,roundi(start*rate)),mini(samples.size(),roundi(end*rate))):
		energy_sum += samples[i].length_squared()
		edge += samples[i].distance_squared_to(samples[i-1])
	return edge*pow(rate/48000.0,2)/maxf(energy_sum,0.000001)

func warning_bank() -> void:
	var answer := decode("pin_reply")
	var original: AudioStream = sound.cues.pin
	var repeat: AudioStream = sound.cues.pin_reply
	check(absf(original.get_length()-.112-repeat.get_length())<.002, "one answer in the second pulse slot")
	var front := 0.0
	var tail := 0.0
	for i in answer.size():
		if i<.09*AudioServer.get_mix_rate(): front += answer[i].length_squared()
		else: tail += answer[i].length_squared()
	check(front>0.1 and tail<.012*front, "no phantom second beat in the lock answer")
	var pair := decode("pin")
	var previous := 0.0
	for i in range(roundi(.112*AudioServer.get_mix_rate()),pair.size()):
		previous += pair[i].length_squared()
	check(front+tail<previous and front+tail>.45*previous, "single lock answer keeps a quieter energy budget")
	for key: String in ["warn","launch"]:
		var release := key=="launch"
		var samples := decode(key)
		var power := 0.0
		var crest := 0.0
		for sample in samples:
			power += sample.length_squared()
			crest = maxf(crest,maxf(absf(sample.x),absf(sample.y)))
		var duration: float = sound.cues[key].get_length()
		var level := linear_to_db(sqrt(power/(2.0*duration*AudioServer.get_mix_rate())))
		check(absf(duration-(.220 if release else .286))<.002,"original alert duration "+key)
		check(crest<.41 and level> -28.0 and level<(-22.5 if release else -24.2),
				"positional alert level budget "+key)
		var body := edge_ratio(samples,.026,.049)
		if release:
			var fade := edge_ratio(samples,.070,.090)
			check(body>.05 and body<.10 and fade>.012 and fade<.66*body,"descending muzzle release")
		else:
			var attack := edge_ratio(samples,0,.011)
			check(attack>.005 and body>1.45*attack and body<.055,"scanner narrows into a rising warning")

# The energy of the first difference exposes a noisy high end even when
# the peak and overall level look normal.
func check_contact_energy(key: String) -> void:
	var samples := decode(key)
	var rate := AudioServer.get_mix_rate()
	var total := 0.0
	var edge := 0.0
	var prior := Vector2.ZERO
	for sample in samples:
		total += sample.length_squared()
		edge += sample.distance_squared_to(prior)
		prior = sample
	check(total>0.1 and edge*pow(rate/44100.0,2)<total*0.09,"short clean contact "+key)

func contact_bank() -> void:
	for i in 4:
		var hit := "hit%d"%i
		check_contact_energy(hit)
		check(sound.cues[hit].get_length()<0.065,"brief contact "+hit)
	check(not sound.cues.has("weak"),"weak points need no separate tone")
	check(sound.cues.blocked.get_length()<0.10,"deflections leave a gap")

func _ready() -> void:
	add_child(sound)
	skill_sounds()
	stunned_strings()
	check(Audio.SIGNALS.has("vent") and sound.cues.has("vent"),"blackout vent is available to notify")
	check(sound.voices.size()==36 and sound.motors.size()==3 and sound.alerts.size()==14,"voice reservations")
	var resources := {}
	for id: String in sound.cues:
		var stream: AudioStream = sound.cues[id]
		check(stream!=null and stream.get_length()>0.02,"audio "+id)
		if stream is AudioStreamOggVorbis:
			resources[stream.resource_path] = true
			check(not stream.loop,"single play "+id)
	check(resources.size()==189,"independent positional tells, weapon impacts and clock variants")
	contact_bank()
	warning_bank()
	for i in 4:
		for group: String in ["hit","gun","pulse"]:
			var one_shot: AudioStream = sound.cues[group+str(i)]
			check(one_shot.get_length()<0.125,"short contact "+group+str(i))
	for id: String in ["warn","pin","laser","launch","shield","break","armor","pulse","cool"]:
		check(sound.cues[id] is AudioStreamOggVorbis,"flight bank "+id)
	var first := sound._fire_level(1000000,false)
	for shot in range(1,7): sound._fire_level(1000000+shot*160000,false)
	check(sound._fire_level(2120000,false)<first-2,"sustained fire gives other cues room")
	check(sound._fire_level(2420000,false)==first,"trigger recovers between bursts")
	sound.silence()
	for key: String in Music.SCORES:
		for kind: String in ["arrival_","invoke_","cast_","rise_","climax_"]:
			var tell: AudioStream = sound.cues[kind+key]
			check(tell is AudioStreamOggVorbis and tell.get_length()>=0.4,"dedicated tell "+kind+key)
	if DisplayServer.get_name()!="headless":
		combat_layers()
		tap.buffer_length = 1.0
		var slot := AudioServer.get_bus_effect_count(0)
		check(slot>0 and AudioServer.get_bus_effect(0,0) is AudioEffectHardLimiter,"master peak protection")
		AudioServer.add_bus_effect(0,tap)
		await mixed()
		AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	else: print("Signal levels require a graphical display and the Dummy audio driver.")
	sound.queue_free()
	await get_tree().process_frame
	print("Signal checks: ",count," failures: ",failures)
	get_tree().quit(failures)

func combat_layers() -> void:
	var bank := sound.bank
	var pool := Audio.Bank.POOL
	var ram := sound.voices[Audio.Bank.RAM]
	var bow := sound.voices[Audio.Bank.BOW]
	sound.at = 10000000
	for key: String in Audio.Bank.CLIPS:
		var rule: Array = Audio.Bank.CLIPS[key]
		check(rule.size()==3 and rule[0]<0 and rule[1]>=80 and rule[2] in [1,2,3,4],"mix rule "+key)
		check(sound.cues[key] is AudioStreamOggVorbis and sound.cues[key].get_length()<.75,"trimmed layer "+key)
		check(not Audio.SIGNALS.has(key),"isolated from reserved channels "+key)
		check(Audio.Bank.spacing(key)>=Audio.Bank.HISTORY,"one sampled event per history window "+key)
	for kind: int in Audio.Bank.ON_RAY:
		check(Audio.Bank.CLIPS.has(Audio.Bank.ON_RAY[kind]),"mapped ray "+str(kind))
	for order: String in ["smh","shm","msh","mhs","hsm","hms"]:
		sound.silence()
		for step in order:
			match step:
				"s": sound.trick("slam",1)
				"m": sound.notify("medal_lock")
				"h": sound.cue("break")
		check(ram.playing and ram.volume_db==-16 and sound.voices[4].stream==sound.cues["break"],
				"shield loss and slam protect the hit regardless of order "+order)
		sound.trick("slam",1)
		sound.cue("armor")
		check(ram.volume_db==-16,"repeated contacts cannot ratchet down the same tail")
	for reversed_: bool in [true,false]:
		sound.silence()
		sound.notify("bow_shear" if reversed_ else "medal_lock")
		sound.notify("medal_lock" if reversed_ else "bow_shear")
		check(bow.playing and bow.volume_db==-14 and ram.volume_db==-9,"only one low impact when the bow launches")
		sound.cue("pin")
		check(bow.volume_db==-17 and ram.volume_db==-12,"both ram tails yield to a lock")
	sound.silence()
	sound.notify("crystal_feed")
	sound.notify("wing_pair")
	sound.notify("jet_bore")
	sound.notify("valve_lift")
	check(not sound.voices[pool+3].playing and not sound.deadlines.has("valve_lift"),"limit simultaneous attacks without reserving a silent trigger")
	sound.notify("tide_recall")
	check(sound.voices[pool].stream==sound.cues.tide_recall and bank.rank[pool]==4
		and not sound.voices[pool+3].playing,"recall replaces the smallest click")
	sound.at += 56000
	sound.notify("valve_lift")
	check(sound.voices[pool+3].playing,"a new onset window can overlap the tail")
	sound.cue("break")
	check(sound.voices[pool].volume_db<=-13 and sound.voices[pool+3].volume_db<=-24,"prioritise the crack over both water layers")
	sound.at += 100000
	sound.notify("piston_tap")
	check(sound.voices[pool+4].volume_db<=-17.5,"a late layer also yields to damage")
	sound.clear_combat()
	check(sound.voices[4].playing and not sound.voices[pool].playing and not sound.deadlines.has("jet_bore")
		and bank.covered_until==0 and bank.priority_until==0,"handoff stops combat accents and keeps pilot feedback")
	sound.silence()
	sound.notify("steam_bank")
	var at: int = sound.deadlines.steam_bank
	sound.at = at-1
	sound.notify("steam_bank")
	check(sound.deadlines.steam_bank==at and not sound.voices[pool+1].playing,"combine dense steam pulses")
	sound.at = at
	sound.notify("steam_bank")
	check(sound.deadlines.steam_bank==at+105000 and sound.voices[pool+1].playing,"allow a new valve opening exactly at the boundary")
	sound.silence()
	sound.trick("wing_pair",1)
	sound.at+=100000
	sound.trick("wing_pair",1)
	check(sound.voices[pool+1].playing,"one frame of delivery jitter does not remove a scheduled twin shot")
	sound.at+=12000
	sound.trick("wing_pair",1)
	check(not sound.voices[pool+2].playing,"do not play a backlog after a stall")
	check(sound.voices[pool+1].pitch_scale>1.0 and sound.voices[pool+1].volume_db<sound.voices[pool].volume_db,
		"subsequent twin shots vary behind the first")
	var random_state := sound.variation.state
	sound.at+=120000
	sound.trick("wing_pair",1)
	check(sound.voices[pool+2].pitch_scale<1.0 and sound.variation.state==random_state,"rejected shots consume neither a step nor RNG")
	sound.at+=400000
	sound.trick("wing_pair",1)
	check(sound.voices[pool+3].pitch_scale==1. and sound.voices[pool+3].volume_db==-15,"a rest restores the full attack")
	for id: String in Audio.Bank.PHRASES:
		check(Audio.Bank.CLIPS.has(id) or Audio.SIGNALS.has(id),"phrase has a playable voice "+id)
		bank.clear()
		check(bank.inflect(id,0)==Vector2(1,0),"unmodified first note "+id)
		for i in range(1,26):
			var shape := bank.inflect(id,i*180000)
			check(shape.x>=.88 and shape.x<1.09 and shape.y<0 and shape.y>-4,"bounded repeat "+id)
		check(bank.inflect(id,5100000)==Vector2(1,0),"phrase recovers "+id)
		bank.clear()
		check(bank.inflect(id,5100200)==Vector2(1,0),"handoff forgets the last phrase "+id)
	for order: String in ["gsa","sga","asg"]:
		sound.silence()
		sound.variation.state = random_state
		for key in order:
			match key:
				"g": sound.cue("gun")
				"s": sound.trick("steam_bank",1)
				"a": sound.trick("anneal_line",1)
		var soft := sound.voices[2].volume_db
		sound.silence()
		sound.variation.state = random_state
		sound.cue("gun")
		check(is_equal_approx(sound.voices[2].volume_db-soft,Audio.Bank.MUZZLE_DB),"trim only the overlapping muzzle once "+order)
	# Keep quiet rooms quiet. Give the spatial tell just the headroom
	# it needs between a burst and fresh valve attacks, never a lock.
	for key: String in ["warn","launch"]:
		var index := Audio.ALERTS.find(key)
		for attacks in 4:
			sound.silence()
			for i in attacks: sound.notify(["comet_ignite","nova_burst","trail_catch"][i])
			sound.at += 139999
			sound.cue(key)
			check(is_equal_approx(sound.alerts[index].volume_db,Audio.ALERT_DB[index]+1.25*mini(attacks,2)),
				"bounded response to recent layers "+key+str(attacks))
			check((bank.priority_until>sound.at)==(attacks>=2),"strong dip only for overlapping attacks")
			check(sound.warning_until==0 and sound.duck_until==0,"avoid pumping music at low warning levels")
			sound.at += 1
			check(bank.recent_attacks(sound.at)==0,"the 140 ms boundary excludes old tails")
			sound.notify("wing_pair")
			sound.cue("pin")
			check(sound.alerts[1].volume_db==Audio.ALERT_DB[1],"no extra gain on lock")
	sound.silence()
	sound.cue("warn")
	sound.notify("steam_bank")
	check(sound.voices[pool].volume_db==-18,"late steam yields to warning at its onset")
	var pitch := 0.
	for charge in range(1,4):
		sound.silence()
		sound.trick("star_load",charge)
		check(sound.voices[pool].pitch_scale>pitch,"star chambers rise by charge")
		pitch = sound.voices[pool].pitch_scale
	sound.silence()
	check(bank.slam_at<0 and sound.deadlines.is_empty() and not sound.voices[pool].playing,"pause resets all layers")
	sound.at = 0

func priorities() -> void:
	sound.music_enabled = false
	sound.cue("hot")
	sound.notify("vent",0.81)
	check(sound.voices[12].stream==sound.cues.hot and sound.voices[19].stream==sound.cues.vent
		and is_equal_approx(sound.voices[19].pitch_scale,0.81),"blackout has its own pitch without cutting off heat")
	var base := Audio.ALERTS.size()
	sound.source_pos = Vector2(380,255)
	sound.cue("pluck_e3")
	var note := sound.alerts[base]
	sound.source_pos = Vector2(751,321)
	sound.cue("echo_pluck_e3")
	var echo := sound.alerts[base+1]
	check(note.stream==sound.cues.pluck_e3 and echo.stream==note.stream
		and note.global_position==Vector2(380,255) and echo.global_position==sound.source_pos,
		"overlapping rails keep their own emitters")
	check(is_equal_approx(note.volume_db-echo.volume_db,4.5),"quieter crown response")
	sound.cue("pin")
	check(sound.alerts[1].stream==sound.cues.pin and note.stream==sound.cues.pluck_e3,
		"lock and musical contact use different emitters")
	sound.silence()
	# Rewind the variation sequence so we can compare like for like.
	var state := sound.variation.state
	var variant := sound.impact_variant
	sound.cue("hit")
	var contact := sound.voices[7]
	var stream := contact.stream
	var level := contact.volume_db
	var pitch := contact.pitch_scale
	sound.cue("weak")
	check(sound.hit_channel==1 and contact.volume_db==level,"no accent or duck on a mixed volley")
	sound.silence()
	sound.variation.state = state
	sound.impact_variant = variant
	sound.cue("weak")
	check(contact.stream==stream and contact.stream==sound.cues["hit%d"%variant]
		and contact.volume_db==level and contact.pitch_scale==pitch,"same impact on a weak point")
	sound.cue("hit")
	check(sound.hit_channel==1,"weak point first also merges nearby hits")
	sound.source_pos = Vector2(430,230)
	sound.cue("pin")
	var origin := sound.source_pos
	sound.source_pos = Vector2(980,390)
	sound.cue("pin")
	sound.cue("laser")
	check(sound.alerts[1].stream==sound.cues.pin and sound.alerts[1].global_position==origin,
		"coalesce simultaneous locks without interrupting their second pulse")
	check(sound.duck_until==0 and sound.warning_until>0,"lock uses the warning envelope")
	sound.cue("gun")
	check(sound.voices[2].volume_db< -8.2 and sound.voices[2].volume_db> -10,
		"lock makes room without burying the cannon")
	var initial := sound.alerts[1].volume_db
	sound.deadlines["pin"] = Time.get_ticks_usec()-1000
	sound.cue("pin")
	check(sound.alerts[1].stream==sound.cues.pin_reply and sound.alerts[1].global_position==sound.source_pos
			and is_equal_approx(sound.alerts[1].volume_db,initial-2.5),
		"follow-up lock keeps the latest position at lower gain")
	sound.cue("laser")
	check(sound.alerts[1].stream==sound.cues.pin_reply, "same volley cannot replace the lock answer")
	sound.deadlines["pin"] = Time.get_ticks_usec()-250000
	sound.cue("pin")
	check(sound.alerts[1].stream==sound.cues.pin and is_equal_approx(sound.alerts[1].volume_db,initial),
		"a separate lock after a gap plays both pulses")
	sound.boss = "K"
	sound.deadlines["pin"] = Time.get_ticks_usec()-1000
	sound.cue("pin")
	check(sound.alerts[1].stream==sound.cues.pin and is_equal_approx(sound.alerts[1].volume_db,initial),
		"boss lock retains its full attack")
	sound.boss = ""
	sound.deadlines["pin"] = 0
	sound.cue("laser")
	check(sound.alerts[1].stream==sound.cues.laser,"next beam remains audible")
	sound.notify("gain")
	sound.cue("armor")
	check(sound.voices[4].stream==sound.cues.armor and contact.volume_db<=-22,
		"pilot damage has priority over repeated contact")
	check(sound.voices[11].stream==sound.cues.gain and sound.voices[11].volume_db==-18
		and sound.voices[11].bus=="Effects","pickup stays out of impact panning and attenuation")
	sound.silence()
	check(sound.warning_until==0 and sound.burst_count==0 and sound.deadlines.is_empty(),
		"no suppression carried across scenes")
	await accents()

func accents() -> void:
	var half := get_viewport().get_visible_rect().size*0.5
	sound.source_pos = half*Vector2(0.16,1)
	sound.cue("hit")
	sound.source_pos.x += 16
	sound.cue("hit")
	check(sound.hit_channel==1 and sound.voices[7].bus==Audio.PORT,"merge nearby pellets")
	sound.source_pos = half*Vector2(1.87,1)
	sound.cue("hit")
	sound.source_pos.x += 782
	sound.cue("hit")
	check(sound.hit_channel==2 and sound.voices[8].bus==Audio.STARBOARD,"one extra separated hit")
	sound.silence()
	sound.cue("rise_K")
	sound.cue("climax_K")
	for i in 11: sound.cue("feather")
	var accent := sound.alerts[Audio.DOWNBEAT]
	check(accent.stream==sound.cues.climax_K and sound.alerts[Audio.RISE].stream==sound.cues.rise_K,"casts cannot steal either phase voice")
	var bank := AudioServer.get_bus_index(Audio.ACCENTS)
	check(AudioServer.get_bus_send(bank)=="Effects","accent honors Effects slider")
	check(is_equal_approx(AudioServer.get_bus_volume_db(bank),3.0),"consistent attack presence")
	for player in sound.alerts: check(player.bus==Audio.ACCENTS,"every tell follows the same bus")
	sound.set_levels([100,100,0])
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")),"muting Effects includes accents")
	sound.set_levels([100,100,100])
	sound._hold_accents(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	sound._hold_accents(true)
	check(accent.stream_paused,"pause freezes accent tail")
	sound._hold_accents(false)
	check(not accent.stream_paused,"resume accent")
	var line := Moves.Sector.Zone.new("phase_K",null,0,Vector2.LEFT*700,Vector2.RIGHT*700,82,10,12)
	line.rail_cue = "climax_K"
	line.flight = true
	line.age = 11
	sound.pan_pass([line],Vector2(1000,500),1)
	check(accent.global_position.x<0,"sound enters from marked edge")
	line.age = 19
	sound.pan_pass([line],Vector2(1000,500),1)
	check(accent.global_position.x>0,"sound follows the opposite exit")
	sound.silence()
	check(not sound.crossing and AudioServer.get_bus_volume_db(bank)==3,"scene releases pan without changing attack gain")

func volleys() -> void:
	for rapid: bool in [false,true]:
		sound.silence()
		for i in 12:
			# Same-frame point-blank hit with the burst attenuation fully engaged.
			sound.last_gun -= 92000
			sound.last_hit -= 92000
			var gun := sound.voices[2+sound.barrel]
			var hit := sound.voices[7+sound.hit_channel]
			sound.cue("gun",50,rapid)
			sound.cue("weak" if i%2 else "hit")
			check(gun.volume_db>=-11.5 and gun.volume_db-hit.volume_db>4.0,
				"muzzle above impact, shot "+str(i))
			check(sound.duck_until==0 and sound.warning_until==0,"no music pumping during fire")
			await get_tree().create_timer(0.022).timeout
	sound.silence()

func mixed() -> void:
	await volleys()
	await priorities()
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
	check(sound.alerts[5].stream==sound.cues.tick,"ordinary tick remains independent")
	sound.boss = "O"
	sound.cue("invoke")
	sound.cue("cast")
	sound.cue("toll_1")
	check(inv.stream==sound.cues.clock_invoke_O and sound.alerts[4].stream==sound.cues.clock_cast_O and sound.alerts[5].stream==sound.cues.clock_tick,"orrery has its own warning, strike and bell")
	sound.boss = "K"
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
		# Enter a late pickup so this short stress test exercises the handoff
		# to the actual looping score, including the effects-bus recovery.
		var section := 2 if phase<2 else 3
		var remaining := maxi(0,Music.Voyage.Stats.recovery(sound.boss)+21-(tick-phase*90))
		sound.score(Music.Cue.ARBITER if phase<3 else Music.Cue.SINGULARITY,
			1.0/60.0,true,false,section,remaining,sound.boss)
		sound.burn(0.8,0.94,0.78)
		if tick%4==0:
			sound.cue("gun",2,phase%2==0)
			sound.cue("weak" if tick%16==0 else "hit")
		if phases<=phase:
			phases += 1
			sound.cue("invoke")
			sound.cue("rise_"+sound.boss)
			sound.notify("phase")
		if tick%90==21:
			sound.cue("cast")
			sound.cue("climax_"+sound.boss)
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
	check(over==0 and peak<db_to_linear(-1.35),"headroom")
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
