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
	view.audio = null
	probe.free()

func check(ok: bool, detail: String) -> void:
	checks += 1
	if ok: return
	if failures<6: push_error(detail)
	failures += 1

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
	elif source.wave==1:
		check(d.units.any(func(u: Game.Sector.Unit) -> bool: return u.prize==3),"bounty markers")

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

func _ready() -> void:
	graphical = DisplayServer.get_name()!="headless"
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	lab.audio.muted = true
	var overlay := CanvasLayer.new()
	overlay.layer = 11
	add_child(overlay)
	overlay.add_child(view)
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
			for u in d.units: d.kill(u)
			d.intro = 0
		for step in 600:
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,step%10<3,Z)
			if key=="D" and step==154: d.kill(d.boss.joints[1])
			# Stay within the 30-tick anchor window. Keep a sample immediately
			# after the detached joint as well as the regular cast samples.
			if step%24==1 or (key=="D" and step==157):
				sample(key,epoch)
				if graphical: await RenderingServer.frame_post_draw
			if failures>8: break
		if failures>8: break
	network_flight()
	anchors()
	print("Feed frames ",frames," largest ",maximum," bytes")
	print("Feed checks: ",checks," failures: ",failures)
	await lab.audio.shutdown()
	get_tree().quit(1 if failures else 0)
