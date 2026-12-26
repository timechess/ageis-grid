extends Node

# Exercise the real rendering samples, including subassemblies and casts
# that appear well after the start of each encounter.
const Game := preload("res://src/app/Game.gd")
const Live := preload("res://src/coop/LiveView.gd")
const Radio := preload("res://src/coop/Radio.gd")
const Rules := Radio.Routes
const Voyage := Game.Sector.Voyage
const Z := Vector2.ZERO
var lab := Game.new()
var view := Live.new()
var checks := 0
var failures := 0
var maximum := 0
var frames := 0
var graphical := false

class SoundProbe extends Node:
	var played := []
	var source_pos := Vector2.ZERO

	func cue(kind: String) -> void:
		played.append(kind)

	func trick(kind: String, chain: int) -> void:
		played.append([kind,chain])

func impact_sounds() -> void:
	var probe := SoundProbe.new()
	view.audio = probe
	view.reset(2)
	var frame := Live.Frame.new()
	for kind: String in ["hit","slam","slam"]:
		var flash := Live.Feedback.Flash.new()
		flash.kind = kind
		flash.life = 0.33
		flash.age = 0.1 if frame.flashes.size()==2 else 0.09
		frame.flashes[flash.get_instance_id()] = flash
	view._events(frame)
	view._events(frame)
	check(probe.played==["hit",["slam",1]],"one fresh ram uses the trick bank, no late or repeated audio")
	frame.beams = [{"kind":93,"first":false,"life":13,"end":13},
		{"kind":93,"first":true,"life":13,"end":13},
		{"kind":97,"radius":0,"life":36,"end":36},
		{"kind":97,"radius":165,"life":17,"end":53}]
	view._events(frame)
	view._events(frame)
	check(probe.played.slice(2)==[["ember_ray",1],["nova_arm",1]],"silent interception and no repeated or early discharge")
	view.play_tick = 37
	view._events(frame)
	check(probe.played.size()==5 and probe.played.back()==["nova_burst",1],"one delayed nova cue")
	frame.beams.clear()
	for id: int in [85,99,99,99,126]:
		frame.beams.append({"kind":id,"life":16,"end":53})
	view._events(frame)
	view._events(frame)
	check(probe.played.slice(5)==[["frost_ray",1],["trio_ray",1],["star_lance",1]],"one cue per beam weapon, including a simultaneous chord")
	frame.beams = [{"kind":148,"life":30,"end":67},{"kind":104,"life":36,"end":73,"slots":1}]
	view._events(frame)
	view._events(frame)
	view.play_tick += 15
	frame.beams.append({"kind":104,"life":36,"end":88,"slots":2})
	view._events(frame)
	check(probe.played.slice(8)==[["keel_hammer",1],["etch_seal",1],["etch_press",1]],"hammer and stamp sounds follow their own ticks once")
	frame.beams = [{"kind":75,"life":24,"end":76},{"kind":91,"life":48,"end":100}]
	view._events(frame)
	view._events(frame)
	check(probe.played.slice(11)==[["medal_lock",1],["bow_shear",1]],"simultaneous ram cues play once")
	var z := frame.sector.zone("phase_K",null,0,Vector2.LEFT*740,Vector2.RIGHT*740,85,24,14)
	frame.zones[1] = z
	z.rail_cue = "climax_K"
	z.voice_at = Vector2(132,67)
	z.age = 23
	view._strikes(frame)
	z.age = 26
	view._strikes(frame)
	view._strikes(frame)
	check(probe.played.count("climax_K")==1 and probe.source_pos==z.voice_at,"sound once when a sample skips across the downbeat")
	z.age = 32
	view.seen.clear()
	view._strikes(frame)
	check(probe.played.count("climax_K")==1,"joining later cannot replay the final accent")
	frame.beams.clear()
	frame.flashes.clear()
	probe.played.clear()
	view.play_tick = 61
	frame.panel[Live.Frame.DisplayState.STAR] = 144
	frame.accents = {"dial_brake":56,"steam_bank":55,"star_load":61,"tide_recall":62}
	view._events(frame)
	view._events(frame)
	check(probe.played==[["dial_brake",1],["star_load",3]],"no duplicate, early or stale events in a sparse anchor")
	view.play_tick = 62
	view._events(frame)
	check(probe.played.size()==3 and probe.played.back()==["tide_recall",1],"deferred water accent at its own tick")
	view.reset(3)
	check(view.seen.is_empty(),"pilot switch clears event stamps")
	view.audio = null
	probe.free()

func check(ok: bool, detail: String) -> void:
	checks += 1
	if ok: return
	if failures<6: push_error(detail)
	failures += 1

func sky_warning() -> void:
	var flight := Game.Sector.new()
	flight.armor = 34.9 # The rounded readout can already be 35.
	flight.hit_fx = 17
	flight.armor_struck = true
	view.steady = true
	view.update_sky(flight,flight,125)
	var status: Vector3 = view.sky.get_shader_parameter("status")
	check(is_equal_approx(status.x,-0.44) and is_equal_approx(status.z,0.32),"steady armor warning")
	check(is_equal_approx(view.hull.skin.get_shader_parameter("alarm"),status.z),"hull and background agree")
	view.steady = false
	view.update_sky(flight,null,126)
	status = view.sky.get_shader_parameter("status")
	check(status.x==0.0 and status.z==0.0 and view.hull.skin.get_shader_parameter("alarm")==0.0,"no warning during collapse")

func sample(key: String, epoch: int) -> void:
	var source := lab.sector
	var stamp := roundi(lab.tick*1000.0/60.0)
	var frame := Live.capture(lab,epoch,stamp)
	maximum = maxi(maximum,frame.size())
	check(not frame.is_empty() and frame.size()<=Radio.MAX_VIEW,"frame size "+key)
	var now := stamp+7000
	var viewport := get_viewport().get_visible_rect().size
	var first := view.latest==null
	if first: check(not view.accept(frame,epoch+1,now,viewport),"old battle dropped before any baseline")
	var received := view.accept(frame,epoch,now,viewport)
	check(received,"sample %s step %d"%[key,lab.tick])
	if not received: return
	frames += 1
	if first: check(not view.accept(frame,epoch,now,viewport),"duplicate dropped")
	view.set_process(false)
	view.present(now)
	if graphical and first:
		lab._sky()
		var local: Vector4 = lab.sky.get_shader_parameter("encounter")
		var remote: Vector4 = view.sky.get_shader_parameter("encounter")
		check(local.is_equal_approx(remote),"same flight and spectator backdrop "+key)
	var d := view.latest.sector
	var impact := impact_issue()
	check(impact.is_empty(),"%s step %d %s"%[key,lab.tick,impact])
	check(source!=d and d.units.size()==source.units.size(),"independent ships")
	check(d.active.size()==source.active.size() and d.zones.size()==source.zones.size(),"live hazards")
	if source.boss and not d.boss:
		check(false,"missing boss "+key)
	elif d.boss:
		check(d.boss.phase==source.boss.phase and d.boss.action==source.boss.action,"boss pose "+key)
		check(d.boss.regalia.enabled and d.boss.regalia.left==source.boss.regalia.left,"final phase "+key)
		match key:
			"D": check(d.boss.joints.size()==10 and d.boss.spine==source.boss.spine,"dragon joints")
			"A": check(d.boss.jaws.size()==source.boss.jaws.size(),"crab pincers")
			"R": check(d.boss.pegs.size()==source.boss.pegs.size(),"lyre pegs")
			"Y": check((d.boss.twin==null)==(source.boss.twin==null),"moth twin")
	else:
		var inbound := source.relief.flights.size() if source.relief else 0
		check(inbound==(d.relief.flights.size() if d.relief else 0),"personal approaches visible in spectator feed")
		if inbound and d.relief:
			for i in mini(inbound,d.relief.flights.size()):
				var lead := source.relief.flights[i].entering[0]
				var copy := d.relief.flights[i].entering[0]
				check(lead.fleet_id==copy.fleet_id and lead.p==copy.p and lead.prize==copy.prize,"personal flight and bounty in sync")
		if source.wave==1 and not source.relief:
			check(d.units.any(func(u: Game.Sector.Unit) -> bool: return u.prize==3),"bounty markers")

func hear_passage(key: String, phase: int, beat: int, epoch: int) -> void:
	var f := Live.Frame.new()
	if not f.decode(Live.Wire.unpack(Live.capture(lab,epoch,42000),true),epoch):
		check(false,"cannot replay "+key)
		return
	var probe := SoundProbe.new()
	view.audio = probe
	# The four-tick sampling period can skip attacks. Render each sample
	# twice to also exercise a display faster than the physics clock.
	for tick in range(2,beat+5,Live.PERIOD):
		for z: Game.Sector.Zone in f.zones.values(): z.age = tick
		view._strikes(f)
		view._strikes(f)
	check(probe.played.count("rise_"+key)==1 and probe.played.count("climax_"+key)==1,key+" hear both ends once")
	match key:
		"K": check(probe.played==["rise_K","flyby","flyby_bank","flyby_dive","climax_K"],"hear every pass in order")
		"J": check(probe.played.count("lantern_jet")==2,"two bubble pickups")
		"D": check(probe.played.count("dragon_draw")==1,"one intake before the flame")
		"O": check(probe.played.count("escapement")==(6 if phase==3 else 3),"every hammer once")
	view.audio = null
	probe.free()

func phase_samples(key: String, epoch: int) -> void:
	var d := lab.sector
	var b := d.boss
	for phase in range(2,b.titles.size()+1):
		b.phase = phase-1
		b.core.hp = floori(b.thresholds[phase-2]*b.core.cap)
		b.change_phase(d)
		var label := key+str(phase)
		var beat := b.phase_field.windup
		for step in range(1,beat+1):
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if step%19!=2 and step!=beat: continue
			sample(key,epoch)
			if failures>0: return
			var snap := view.latest
			check(snap.sector.boss.phase_field!=null,label+" downbeat lost")
			for original: Game.Sector.Zone in d.zones:
				var copy: Game.Sector.Zone = snap.zones.get(original.get_instance_id())
				if not copy:
					check(false,label+" lost hazard "+original.tag)
					return
				check(copy.flight==original.flight and copy.passage==original.passage and copy.carried==original.carried
					and copy.age==original.age and copy.a==original.a and copy.b==original.b
					and copy.slide==original.slide and is_equal_approx(copy.spin,original.spin) and copy.pivot==original.pivot,
					label+" pose "+original.tag)
				check(copy.rail_cue==original.rail_cue and copy.voice_position().is_equal_approx(original.voice_position()),
					label+" positional strike "+original.tag)
			if step==2: hear_passage(key,phase,beat,epoch)
			if step==2 and key=="K":
				var packet := Live.Wire.unpack(Live.capture(lab,epoch,42000),true)
				var zone: Array = packet[10][0]
				zone[14][6] = "unknown"
				check(not Live.Frame.new().decode(packet,epoch),"reject an unrecognised area sound")
				zone[14][6] = "echo_flyby"
				check(not Live.Frame.new().decode(packet,epoch),"only a plucked string has an echo variant")
				zone[14][6] = "echo_pluck_e4"
				check(Live.Frame.new().decode(packet,epoch),"accept a quiet answering note")
				zone.resize(14)
				check(Live.Frame.new().decode(packet,epoch),"accept an old stationary area")
			if graphical: await RenderingServer.frame_post_draw

func impact_issue() -> String:
	if view.latest.flashes.size()!=lab.feedback.events.size(): return "missing or duplicate visual impact"
	for event in lab.feedback.events:
		var replica: Live.Feedback.Flash = view.latest.flashes.get(event.get_instance_id())
		if not replica or replica.kind!=event.kind or replica.origin.distance_to(event.origin)>=0.19:
			return "impact %s expected %s, got %s"%[event.kind,event.origin,replica.origin if replica else null]
		if replica.encounter!=event.encounter or replica.anchors!=event.anchors: return "boss break pose"
	return ""

# Separate epochs, controller pulses, shield contacts, curved volleys,
# wrap-around, reordering, duplicates and a two-datagram burst loss.
func network_flight() -> void:
	view.reset(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1034
	var hp := Rules.boss_hp("K",15,2)
	var lane := {"seat":1,"groups":["K"],"hull":1.0,"hit":1.0,
		"basis":Rules.boss_hp("K",15,1),"cap":hp,"extra":0,"bounty":0}
	lab.flow.launch(Voyage.new(15,rng,"K",null,0,0,lane))
	lab.waiting = false
	var d := lab.sector
	var viewport := Vector2(1920,1080)
	var transit := []
	var track := {}
	var last := -1.0
	var dropped := 0
	var stale := 0
	var fast := 0
	var rounds := 0
	var maximum_error := 0.0
	var total_error := 0.0
	var worst_lag := 0
	var total_bytes := 0
	var sent := 0
	var count := 0
	var previous_ship := Vector2.ZERO
	var active_bullets := 0
	var crossings := 0
	var clock_fault := -1
	var peak_buffer := 0
	var longest_wake := 0.0
	var detached := -1
	var missing_rounds := -1
	for i in 720:
		d.protected_ticks = 100
		var look := Vector2.from_angle(0.29+0.014*i)
		var drive := Vector2(-1 if i%144<64 else 1,-1)
		var push := look if i%76==8 else Z
		lab.advance(drive,look,i%37<23,push,i%76<14)
		lab.feedback.advance_fx(1.0/60,lab.ship.pos)
		var at := roundi(i*1000.0/60)
		track[lab.tick] = lab.ship.pos
		if i%Live.PERIOD==0:
			var slot := int(i/float(Live.PERIOD))
			var packet := Live.capture(lab,501,1000+at)
			if slot%11==7 or slot in [32,33]:
				dropped += 1
			else:
				var wait := 28+(13*slot)%32
				if slot%31==10: wait += 105
				transit.append([at+wait,packet])
				if slot%19==9: transit.append([at+wait+16,packet])
				sent += 1
				total_bytes += packet.size()
		for msg: Array in transit.duplicate():
			if msg[0]>at: continue
			transit.erase(msg)
			var prior := view.number
			if not view.accept(msg[1],501,at+8000,viewport):
				stale += 1
				check(view.number==prior,"stale packet changed timeline")
			else:
				view.set_process(false)
				check(view.number>prior,"accepted a duplicate")
		if not view.visible: continue
		view.present(at+8000)
		var pos := view.play_tick
		if clock_fault<0 and not (pos>=last and pos<=view.number): clock_fault = i
		peak_buffer = maxi(peak_buffer,view.frames.size())
		if pos!=last and view.ship.pos!=previous_ship: fast += 1
		if last>0 and previous_ship.distance_to(view.ship.pos)>500: crossings += 1
		previous_ship = view.ship.pos
		if view.wake.samples>1:
			var head := view.wake.head
			var before := posmod(head-1,view.wake.MAX_POINTS)
			var link := view.wake.paths[0][head]-view.wake.paths[0][before]
			var period := lab.Tuning.flight_span(view.sector.arena_size)
			longest_wake = maxf(longest_wake,(link-(link/period).round()*period).length())
		last = pos
		var k := floori(pos)
		var p: Vector2 = track[k]
		var q: Vector2 = track.get(k+1,p)
		var delta := q-p
		var span := lab.Tuning.flight_span(d.arena_size)
		delta -= (delta/span).round()*span
		var distance := view.ship.pos-(p+delta*(pos-k))
		distance -= (distance/span).round()*span
		maximum_error = maxf(maximum_error,distance.length())
		total_error += distance.length()
		worst_lag = maxi(worst_lag,lab.tick-k)
		count += 1
		if detached<0 and view.hull.position!=view.ship.pos: detached = i
		var visible_rounds := 0
		var rect := Rect2(-view.background.size/2,view.background.size).grow(110)
		for shot in view.sector.active:
			if shot.kind==d.Kind.FIELD or shot.radius==35: continue
			if shot.radius>12 or rect.has_point(shot.pos): visible_rounds += 1
		if missing_rounds<0 and view.incoming.multimesh.visible_instance_count!=visible_rounds: missing_rounds = i
		rounds = maxi(rounds,visible_rounds)
		for bullet: Dictionary in view.span.shots.values():
			if pos>=bullet.start and pos<bullet.stop: active_bullets += 1
	print("Flight 720 ticks, samples ",sent," lost ",dropped," stale ",stale," motion ",fast,
		" wraps ",crossings," replayed ",view.replayed," lag ticks ",worst_lag," threats ",rounds," shots ",active_bullets,
		" position mean/max %.4f / %.4f"%( [total_error/count,maximum_error] )," bytes ",total_bytes)
	check(clock_fault<0,"spectator clock out of bounds at tick %d"%clock_fault)
	check(peak_buffer<=Live.BUFFER,"jitter buffer reached %d"%peak_buffer)
	check(longest_wake<150,"wake crossed arena, longest link %f"%longest_wake)
	check(detached<0,"hull and controls disagree at tick %d"%detached)
	check(missing_rounds<0,"missing enemy bullet layer at tick %d"%missing_rounds)
	check(view.replayed>620 and fast>610 and stale>=8,"insufficient input reconstruction")
	check(crossings>0 and rounds>1 and active_bullets>0 and view.wake.samples>1,"incomplete flight layers")
	check(worst_lag<=18 and total_error/count<1 and maximum_error<12,"excessive spectator drift")
	# Do not invent motion or damage during a stall. Catch up from one new
	# anchor, then clear every layer when a different defender takes over.
	view.present(25000)
	var frozen := view.ship.pos
	view.present(27000)
	check(view.ship.pos==frozen and view.play_tick==view.number,"prediction after stall")
	check(view.accept(Live.capture(lab,501,21000),501,28000,viewport),"failed to resume")
	check(view.play_tick==lab.tick and view.frames.size()==1,"stale trail after stall")
	view.reset(3)
	check(not view.visible and view.incoming.multimesh.visible_instance_count==0 and view.frames.is_empty() and view.feedback.events.is_empty(),"pilot switch left old geometry")

func warning_anchor() -> void:
	const Sight := preload("res://src/render/AttackSight.gd")
	var saved := lab.sector
	var d := Game.Sector.new()
	d.arena_size = saved.arena_size
	d.setup(Voyage.new(3,RandomNumberGenerator.new()))
	d.units.clear()
	lab.sector = d
	lab.duel = d
	var tender := d.make("H",Z,100)
	var gun := d.make("L",Vector2(340,160),110)
	var orb := d.attachment("orb",Vector2(233,80),gun,false)
	gun.link = orb
	var shepherd := d.make("r",Vector2(125,352),230)
	var buoy := d.attachment("buoy",Vector2(253,90),shepherd)
	buoy.solid = false
	tender.cd = -242
	d.voyage.difficulty = Voyage.NORMAL
	tender.age = d.interval(178)-42
	for linked: bool in [false,true]:
		tender.link = gun if linked else null
		shepherd.link = gun if linked else null
		var frame := Live.Frame.new()
		var ok := frame.decode(Live.Wire.unpack(Live.capture(lab,706,22600),true),706)
		check(ok,"decode telegraph anchor")
		if not ok: continue
		var copy := frame.sector
		check(Sight.delay(copy,copy.units[0])==(-1 if linked else 17),"repair and self-defence match the pilot")
		check(copy.units[1].link==copy.units[2] and not copy.units[2].owner,"independent orbital lens keeps its gun link")
		check(copy.units[4].owner==copy.units[3],"relay keeps its shepherd")
		check(copy.units[3].link==(copy.units[1] if linked else null),"pictured support route matches live target")
		check(tender.cd==-242,"capturing a timer cannot alter pilot state")
	lab.sector = saved
	lab.duel = saved

func inbound_anchor() -> void:
	const Front := preload("res://src/coop/Front.gd")
	const Span := preload("res://src/coop/ViewSpan.gd")
	var front := Front.new()
	var lane := {"seat":3,"groups":["SC","HT"],"hull":2.0,"hit":1.0,"basis":0,"cap":0,"extra":0,"bounty":0}
	lab.flow.launch(Voyage.new(9,RandomNumberGenerator.new(),"",null,0,0,lane))
	var d := lab.sector
	var state := {"seq":732,"field":[],"ships":{},"wounds":{}}
	for i in 10:
		state.field.append(100+i)
		state.ships[100+i] = {"owner":1,"k":"gMESNvBLsT"[i],"prize":3 if i==0 else 0}
	front.enter(d,lab.ship,state)
	var anchor: Live.Frame
	var middle := Vector2.ZERO
	var max_size := 0
	view.reset(3)
	for step in range(1,271):
		d.protected_ticks = 120
		lab.advance(Z,Vector2.RIGHT,false,Z)
		if step==40: middle = d.relief.flights[0].entering[0].p
		if step%6: continue
		var packed := Live.capture(lab,state.seq,1000+step*17,front.tally(d,state))
		max_size = maxi(max_size,packed.size())
		check(view.accept(packed,state.seq,6000+step*17,Vector2(1280,720)),"relay frame accepted")
		view.set_process(false)
		view.present(6000+step*17)
		var data := Live.Wire.unpack(packed,true)
		var decoded := Live.Frame.new()
		check(decoded.decode(data,state.seq) and decoded.tally==PackedByteArray([10,0,0,0]),"all remaining enemies in the tally")
		var copy := decoded.sector
		check(copy.escorts()==d.escorts() and copy.escorts()<=Rules.LIMIT,"observer counts actual combatants")
		if not d.relief.flights.is_empty():
			check(copy.relief and copy.relief.flights.size()==d.relief.flights.size(),"all arrivals reached the viewer")
			if not copy.relief: return
			for j in copy.relief.flights.size():
				var observed := copy.relief.flights[j]
				var real := d.relief.flights[j]
				check(observed.state()==real.state() and observed.marker==real.marker,"same lane and progress")
				check(observed.entering.size()==real.entering.size(),"visible props stay with their hull")
				for i in observed.entering.size():
					var a := observed.entering[i]
					var b := real.entering[i]
					check(a.p==b.p and a.prev==b.prev and a.face==b.face and a.prize==b.prize,"live approach pose")
		if step==36: anchor = decoded
		if step==42:
			var span := Span.new(anchor,decoded)
			span.sample(4.0/6)
			check(anchor.sector.relief.flights[0].entering[0].p==middle,"exact bank between independent samples")
			span.sample(4.0/6)
			check(anchor.sector.relief.flights[0].entering[0].p==middle,"resampling a flight does not run its clock twice")
			var row: Array = data[26][0]
			for invalid: Variant in [[0,-1,1],[0,1,54],[8,0,0],[0,0],null]:
				row[3] = invalid
				check(not Live.Frame.new().decode(data,state.seq),"reject invalid relay route")
			row[3] = [0,0,42]
			row[1] = "K"
			check(not Live.Frame.new().decode(data,state.seq),"no inbound boss in relay")
			row[1] = "g"
			data[26].append(row)
			check(not Live.Frame.new().decode(data,state.seq),"no duplicate inbound ID")
	check(max_size<=Radio.MAX_VIEW and d.escorts()==8 and not view.latest.sector.relief,"all eight delivered without ghost approaches")
	maximum = maxi(maximum,max_size)
	view.reset(4)
	check(not view.sector.relief and not view.span,"handoff clears pilot-specific states")

func sonic_anchor() -> void:
	var p := lab.ship.pacts
	var saved := p.pieces.duplicate()
	var layers := p.layers.duplicate()
	var ram := Game.Model.Pacts.RAM
	p.pieces[ram] = 6
	p.pieces[Game.Model.Pacts.HEAT] = 6
	p.layers[ram] = 240
	p.layers[Game.Model.Pacts.HEAT] = 177
	var frame := Live.Frame.new()
	var data := Live.Wire.unpack(Live.capture(lab,704,22100),true)
	check(frame.decode(data,704),"sonic view anchor")
	check(((frame.options>>Live.Frame.HEAT_SHIFT)&255)==177,"radiator growth survives simultaneous sonic wake")
	var logbook := Live.Frame.FlightLog.new()
	logbook.launch(19,Vector2.ZERO,Vector2.RIGHT,0)
	var shots := Live.Frame.Ordnance.shots(logbook,19,[{"white_core":true,"hot":true,"rail":true}])
	var index := {}
	check(Live.Frame.Ordnance.restore_shots(shots,19,index) and index[1].info.has("white_core") and index[1].info.has("hot") and index[1].info.has("rail"),"white core preserves other casing flags")
	var code := frame.sonic_state()
	check((code&255)==241 and (code&Live.Sonic.MIXED)!=0 and (code&Live.Sonic.ADVANCED)!=0,"preserve sonic layers and mixed build across wire")
	p.pieces[ram] = 0
	check(Live.Sonic.state(p,true,0)==0,"boost without ram has no pressure front")
	p.pieces = saved
	p.layers = layers

func faction_anchor() -> void:
	var p := lab.ship.pacts
	for id in 6:
		p.pieces[id] = 6
		p.layers[id] = 240
	var d := lab.sector
	var unit := d.units[0]
	unit.etch.apply(Vector2.UP)
	unit.etch.contact(1)
	unit.scorch.times.assign([d.style.now-100,d.style.now-2])
	d.pulse = 1
	d.sustaining_time = true
	lab.factions.read(p,d.pulse,true,0,lab.tick)
	lab.factions.payment = lab.tick-5
	lab.feedback.clear()
	lab.feedback.receive("hit",unit.p,Vector2.UP,lab.tick,lab.ship.tune,true,false,true,7)
	d.explosions.clear()
	d.explosions.append({"p":unit.p,"r":unit.radius,"life":14,"axis":Vector2.LEFT,"etched":Vector2.UP})
	var packet := Live.capture(lab,705,22400)
	var data := Live.Wire.unpack(packet,true)
	var frame := Live.Frame.new()
	check(frame.decode(data,705),"six-faction capture")
	check(frame.sector.explosions[0].etched==Vector2.UP,"etched debris follows the original seam")
	view.reset(2)
	check(view.accept(packet,705,29400,Vector2(1920,1080)),"late join into mixed effects")
	view.set_process(false)
	if graphical: await RenderingServer.frame_post_draw
	var paint := view.factions
	check(paint.advanced==63 and paint.mixed and paint.sustaining and paint.free and paint.payment==lab.tick-5,"coincident overdrive, Fold and debt")
	var copy := frame.sector.units[0]
	check(copy.etch.stacks==unit.etch.stacks and copy.etch.pulse==6 and copy.etch.axis.dot(Vector2.UP)>0.99,"etch belongs to the hit component")
	check(copy.scorch.times==[frame.tick-100,frame.tick-2] and unit.scorch.times.size()==2,"both jet hits preserved without retiring local timers")
	check(frame.flashes.values()[0].facets==7,"crystal and echo share the hit")
	data[17][-1][9] = 255
	check(not Live.Frame.new().decode(data,705),"unknown marked component rejected")
	view.reset(3)
	check(not paint.mixed and paint.fold==0 and paint.chrono==0,"no old armour or echoes on spectator switch")

func relay_show() -> void:
	view.audio = lab.audio
	lab.fx = Game.ModuleFX.new(lab,Game.ModuleFX.Run.new())
	lab.fx.now = lab.tick
	for kind: int in [52,107,127]:
		lab.fx.rays.clear()
		lab.fx.glow(lab.ship.pos,lab.ship.pos+Vector2.RIGHT*260,"ffffff",24,20,kind)
		lab.fx.rays.back().merge({"slots":1,"threads":10,"contacts":[lab.ship.pos],"first":kind!=52})
		var packet := Live.capture(lab,709,22500)
		check(view.accept(packet,709,29500,Vector2(1920,1080)),"relay show accepted")
		view.set_process(false)
		view.present(29501)
		if graphical: await RenderingServer.frame_post_draw
		var show_fx := view.spectacle
		if kind==52:
			check(show_fx!=null and show_fx.active and show_fx.stage.full and not show_fx.hold_world(),"relay visual only")
			if show_fx:
				check(show_fx.stage.rays.size()==1,"single replay of pilot event")
				check(show_fx.veil.get_canvas_layer_node()==view.get_canvas_layer_node() and show_fx.veil.size==view.sector.arena_size,"time stop covers the viewed arena")
		else:
			check(view.latest.beams[0].first,"signature streamed on the triggering ray")
			check((not show_fx or not show_fx.active) and not lab.audio.music.clock_held,"only Chrono stops time")
		view.reset(4)
		check(not lab.audio.music.clock_held and (not show_fx or not show_fx.active),"release on relay handoff")
	var fx := lab.fx
	fx.r.slots[0] = fx.r.card(52,true)
	fx.r.rebuild()
	fx.pulse_age = 420
	fx.rays.clear()
	fx.heat.thunder_end = lab.tick+150
	fx.heat.thunder_at = lab.tick+5
	fx.heat.arc = lab.tick+40
	fx.flight.bubbles.append({"pos":Vector2(155,-2),"expires":lab.tick+175})
	fx.flight.bubble_until = lab.tick+100
	fx.flight.owed = 5
	fx.flight.due = lab.tick+100
	fx.hull.wedge_end = lab.tick+14
	fx.hull.blocks = 2
	fx.wheel_at = lab.tick-2
	fx.terminal.reserve = 40
	fx.terminal.frost = 60
	fx.r.progress["107:"] = 9.0
	fx.hull.tether = lab.ship.pos+Vector2(122,76)
	fx.hull.anchor_until = lab.tick+60
	fx.exhaust.rings.append({"pos":lab.ship.pos,"left":lab.tick-1,"end":lab.tick+90})
	check(view.accept(Live.capture(lab,710,22600),710,29600,Vector2(1920,1080)),"relay equipment anchor")
	view.set_process(false)
	if graphical: await RenderingServer.frame_post_draw
	check(view.spectacle.charging_remote and view.spectacle.stage.stored==7 and not view.spectacle.active,"seven stored beams do not fire during relay")
	check(view.fx.hull.blocks==2 and view.fx.flight.bubbles.size()==1 and view.fx.heat.thunder_at==lab.tick+5,"relay shield attachments")
	check(view.fx.flight.due==lab.tick+100 and view.fx.wheel_at==lab.tick-2,"relay ship timers")
	view.reset(5)
	check(not view.spectacle.charging_remote,"charge cleared on handoff")
	lab.fx = null
	view.audio = null

func module_anchor() -> void:
	const M := Live.Frame.DisplayState
	const B := Live.Frame.Audio.Bank
	var r := Game.ModuleFX.Run.new()
	for i in 4: r.slots[i] = r.card([74,88,115,119][i],true)
	r.rebuild()
	lab.fx = Game.ModuleFX.new(lab,r)
	var f := lab.fx
	f.now = lab.tick
	f.guns.stars = 2
	f.guns.star_ticks = 17
	f.flight.owed = 16.
	f.flight.receipts = 1
	f.flight.due = lab.tick+114
	f.flight.sand = 9
	f.flight.sand_end = lab.tick+420
	var target := lab.sector.units[0]
	f.dials[target] = {"end":lab.tick+173,"bonus":.1}
	f.accent("glass_flip")
	f.accent("glass_flip")
	f.sound_ticks.star_load = lab.tick-5
	f.sound_ticks.wing_pair = lab.tick-6
	f.sound_ticks.steam_bank = lab.tick+1
	var path := Live.Frame.Trail.new()
	var wake := Live.Frame.Trail.Segment.new()
	wake.jet = true
	wake.track = 10
	wake.target = target
	path.segments.append(wake)
	var cloud := Live.Frame.Trail.Cloud.new()
	cloud.segment = wake
	cloud.velocity = Vector2.RIGHT*200
	path.clouds.append(cloud)
	var data := Live.Wire.unpack(Live.capture(lab,724,23100),true)
	data[13] = Live.Frame._trail(path,lab.sector.units)
	path.free()
	var frame := Live.Frame.new()
	check(frame.decode(data,724),"equipment anchor with an in-flight target")
	var marks := Live.Frame.HULL_FIELDS.size()
	var show := frame.panel
	check(M.MAXIMA.size()==M.SIZE and show.size()==M.SIZE and show[M.STAR]==113
			and show[M.SAND]==9 and show[M.SAND_LEFT]==140,"partial magazine and full seven-second hourglass")
	check(show[M.BILL_GRADE]==2 and show[M.BILL_LEVEL]==80,"two unpaid eight-point stubs after one clearance")
	check(frame.accents=={"glass_flip":lab.tick,"star_load":lab.tick-5},"sparse recent audio only, even for a muted pilot")
	check(frame.dials.size()==1 and frame.dials.get(frame.sector.units[0],{}).get("end",0)==lab.tick+173,"remaining vulnerability follows the sampled component")
	frame.show_trail(view.trail)
	check(view.trail.clouds.size()==1 and view.trail.clouds[0].segment.target==frame.sector.units[0]
			and view.trail.clouds[0].segment.track==10,"guided wake retains its own target and time left")
	var old := data.duplicate(true)
	old[13].pop_back()
	old[17].remove_at(marks)
	var legacy := Live.Frame.new()
	check(legacy.decode(old,724) and legacy.panel==M.blank() and legacy.accents.is_empty(),"frames without optional instruments still decode")
	for bytes: PackedByteArray in [PackedByteArray([0]),PackedByteArray([B.CLIPS.size(),0]),
			PackedByteArray([0,B.HISTORY]),PackedByteArray([0,1,0,2])]:
		var bad := data.duplicate(true)
		bad[17][marks][1] = bytes
		check(not Live.Frame.new().decode(bad,724),"bad accent age, code, duplicate or truncation")
	for bytes: PackedByteArray in [PackedByteArray([0,241]),PackedByteArray([0,0]),
			PackedByteArray([0,1,0,1]),PackedByteArray([255,2]),PackedByteArray([1])]:
		var bad := data.duplicate(true)
		bad[17][marks][2] = bytes
		check(not Live.Frame.new().decode(bad,724),"bad dial range or duration")
	for bytes: PackedByteArray in [PackedByteArray(),PackedByteArray([255]),PackedByteArray([255,1]),
			PackedByteArray([0,1]),PackedByteArray([1,0]),PackedByteArray([1,91])]:
		var bad := data.duplicate(true)
		bad[13][5] = bytes
		check(not Live.Frame.new().decode(bad,724),"invalid guided target or missing segment")
	var broken := data.duplicate(true)
	broken[17][marks][0][M.SAND] = 10
	check(not Live.Frame.new().decode(broken,724),"impossible number of sand grains")
	broken[17][marks][0] = M.blank().slice(1)
	check(not Live.Frame.new().decode(broken,724),"incomplete instruments")
	view.reset(2)
	view.audio = lab.audio
	view.fx.panel = show
	view.fx.dials = frame.dials.duplicate()
	view.latest = frame
	lab.audio.deadlines.steam_bank = 4321
	view.reset(2)
	check(view.fx.panel==M.blank() and view.fx.dials.is_empty() and view.trail.clouds.is_empty()
			and not lab.audio.deadlines.has("steam_bank"),"reanchoring the same seat cannot keep the old layer")
	view.audio = null
	f.reset_batch()
	check(f.dials.is_empty() and f.sound_ticks.is_empty(),"no transient state leaks into the next batch")
	lab.fx = null

func anchors() -> void:
	# A fresh anchor, without an earlier baseline, must restore upgraded
	# controls, the last leak counter and the detached boss part pose.
	lab.ship.tune.turn = 720.0
	lab.ship.tune.gimbal = not Game.Sector.Model.Tuning.BASE.gimbal
	var effect := Live.Feedback.Flash.new()
	effect.kind = "collapse"
	effect.encounter = "D"
	effect.anchors.append(Vector2(140,210))
	effect.radius = 86
	effect.life = 1.18
	lab.feedback.clear()
	lab.feedback.events.append(effect)
	var counts := PackedByteArray([0,2,0,1])
	var data := Live.Wire.unpack(Live.capture(lab,702,22000,counts),true)
	var snap := Live.Frame.new()
	check(snap.decode(data,702),"independent view anchor")
	check(snap.tally==counts and snap.craft.tune.turn==720.0 and snap.craft.tune.gimbal==lab.ship.tune.gimbal,"restore per-seat counters and tuning")
	var pose: Live.Feedback.Flash = snap.flashes.get(effect.get_instance_id())
	check(pose!=null and pose.anchors==effect.anchors and pose.radius==86 and pose.encounter=="D","restore collapse")
	data[21][0][24] = 255
	check(not Live.Frame.new().decode(data,702),"unknown impact kind")
	data[21][0] = data[21][0].slice(2)
	check(not Live.Frame.new().decode(data,702),"truncated impact record")

func dock_packets() -> void:
	var port := preload("res://src/coop/PortView.gd").new()
	add_child(port)
	var sender := preload("res://src/coop/Party.gd").new()
	var run := port.Run.new()
	run.stock_rng.seed = 987
	run.roll_bans()
	run.enter()
	run.progress["7:"] = 1.0000001
	var sample := port.snapshot(run)
	var packet := sender.Wire.pack(["dock_view",5,sample])
	var decoded := sender.Wire.unpack(packet)
	check(port.valid(decoded[2]),"round trip dock fields")
	var invalid := sample.duplicate(true)
	invalid[0][0][0] = 165
	check(not port.valid(invalid),"unknown plugin rejected")
	invalid = sample.duplicate(true)
	invalid[2] = [[0],1]
	check(not port.valid(invalid),"empty discovery card rejected")
	sender.room.create("test",1,"A",123)
	sender.room.add(2,"B")
	sender.self_id = 1
	sender.room.s.stage = "dock"
	for id: int in [1,2]:
		sender.room.s.pilots[id].strategy = id
		sender.room.s.pilots[id].life = sender.room.Plans.limit(id)
	sender.room.s.seq = 5
	sender.watching = 2
	sender._message(2,decoded)
	check(sender.dock_inbox.is_empty(),"living pilot cannot spectate dock")
	sender.room.s.pilots[1].life = 0
	sender._message(1,decoded)
	sender._message(2,["dock_view",4,sample])
	check(sender.dock_inbox.is_empty(),"unselected pilot or old wave rejected")
	sender._message(2,decoded)
	check(sender.dock_inbox.size()==1,"selected pilot accepted")
	port.free()

func drift_replay() -> void:
	var logbook := Live.Span.Logbook.new()
	var a := Live.Frame.new()
	var b := Live.Frame.new()
	var pilot := b.craft
	pilot.vel = Vector2.RIGHT*450
	var bend := Vector2.RIGHT.rotated(deg_to_rad(60))
	for t in 4:
		var aim := bend if t<2 else Vector2.DOWN
		var push := aim if t==0 else Z
		pilot.step(Z,aim,false,push)
		logbook.command(pilot,Z,aim,false,push,false,false,false,INF,false)
	b.controls = logbook.controls
	b.tick = 4
	var span := Live.Span.new(a,b)
	var observer := Live.Frame.Model.new()
	check(span.pilot(observer,1)==6 and not observer.drift_ready,"spectator sees windup before a trail")
	check(span.pilot(observer,3)==31 and observer.drift_ready,"spectator sees immediate gold release")
	check(span.pilot(observer,4)==30,"anchor retains the fading gold flare")
	check(b.controls.size()==4*logbook.STRIDE,"drift lights fit the existing input history")

func hunter_rounds() -> void:
	var source := Game.Sector.new()
	var viewer := Game.Sector.new()
	var b := source.spawn(Game.Sector.Kind.DIRECT,Z,Vector2(300,20),10,1,360)
	b.seeking = true
	b.wake = PackedVector2Array([Vector2(-10,0),Vector2(-5,0)])
	source.spawn(Game.Sector.Kind.DIRECT,Z,Vector2.RIGHT,10,1,360)
	var packet := Live.Frame.Ordnance.threats(source)
	check(packet.size()==2*Live.Frame.Ordnance.THREAT and Live.Frame.Ordnance.restore_threats(packet,viewer,{}),"fixed-width seeker sample")
	check(viewer.active.size()==2 and viewer.active[0].seeking and viewer.active[0].curve>0 and not viewer.active[1].seeking,"viewer distinguishes hunter fire from ordinary rounds")

func _ready() -> void:
	hunter_rounds()
	drift_replay()
	dock_packets()
	graphical = DisplayServer.get_name()!="headless"
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	lab.audio.muted = true
	var overlay := CanvasLayer.new()
	overlay.layer = 11
	add_child(overlay)
	overlay.add_child(view)
	if graphical: sky_warning()
	impact_sounds()
	var rng := RandomNumberGenerator.new()
	rng.seed = 327
	var epoch := 0
	for key: String in ["","K","J","D","O","A","R","Y"]:
		epoch += 1
		view.reset(2)
		var hp := Rules.boss_hp(key,15,4) if key!="" else 0
		var lane := {"seat":2,"groups":[key] if hp else ["SV","HMLgEv"],"hull":2.0,"hit":1.0,
			"basis":Rules.boss_hp(key,15,1) if hp else 0,"cap":hp,"extra":2,"bounty":3}
		var plan := Voyage.new(15 if hp else 9,rng,key,null,0,0,lane)
		lab.flow.launch(plan)
		var d := lab.sector
		lab.waiting = false
		if d.boss:
			d.boss.phase = d.boss.titles.size()
			d.boss.core.hp = floori(d.boss.core.cap*0.26)
		else:
			lab.ship.pacts.pieces[Game.Model.Pacts.RAM] = 6
			lab.ship.pacts.layers[Game.Model.Pacts.RAM] = 240
			lab.ship.pacts.pieces[Game.Model.Pacts.HEAT] = 6
			lab.ship.pacts.layers[Game.Model.Pacts.HEAT] = 180
			lab.ship.energy = 4
			lab.ship.vel = Vector2(740,230)
		for step in 600:
			d.protected_ticks = 100
			if not hp and d.wave==0 and not d.relief:
				for u in d.units: d.kill(u)
			lab.advance(Z,Vector2.RIGHT,step%10<3,Z)
			if key=="D" and step==154: d.kill(d.boss.joints[1])
			# Stay within the 30-tick anchor window. Keep a sample immediately
			# after the detached joint as well as the regular cast samples.
			if step%24==1 or (key=="D" and step==157):
				sample(key,epoch)
				if graphical: await RenderingServer.frame_post_draw
			if failures>8: break
		if failures>8: break
		if d.boss: await phase_samples(key,epoch)
		elif not hp: check(d.wave==1 and not d.relief and d.escorts()==6,"both lane batches arrived")
	network_flight()
	anchors()
	warning_anchor()
	sonic_anchor()
	await faction_anchor()
	await relay_show()
	module_anchor()
	inbound_anchor()
	print("Feed frames ",frames," largest ",maximum," bytes")
	print("Feed checks: ",checks," failures: ",failures)
	await lab.audio.shutdown()
	get_tree().quit(1 if failures else 0)
