extends Node
const P := preload("res://src/build/Pacts.gd")
const D := preload("res://src/combat/Duel.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
var lab := preload("res://src/app/Game.gd").new()
var errors := 0
var tests := 0

func check(ok: bool, label: String) -> void:
	tests += 1
	if not ok:
		push_error(label)
		errors += 1

func click(at: Vector2,button := MOUSE_BUTTON_LEFT,shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = button
	e.shift_pressed = shift
	e.pressed = true
	lab._input(e)
	e.pressed = false
	lab._input(e)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.unicode = code
	e.pressed = true
	lab._input(e)

func snap(id: String) -> void:
	if DisplayServer.get_name()=="headless": return
	lab._display(1)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("Pacts-"+id+".png"))

const Report := preload("res://src/training/PracticeReadout.gd")

func graph() -> void:
	var m := P.Meter.new()
	var graph_ := Report.samples(m)
	check(graph_.size()==30 and not graph_.has(1.0),"blank history before first hit")
	m.record(3.0,0)
	m.record(8.0,1)
	check(Report.samples(m)[29]==11.0 and m.elapsed==1,"same tick entries share the newest bar")
	for i in 179: m.step()
	m.record(9.0,2)
	graph_=Report.samples(m)
	check(graph_[0]==11 and graph_[29]==9,"oldest and newest buckets straddle the ring wrap")
	m.step()
	check(Report.samples(m)[0]==0 and m.window==9,"expire at exactly 180 ticks")
	for i in 243:
		m.step()
		m.record((i%9)*0.25,i%6)
	var sum_ := 0.0
	for v in Report.samples(m): sum_+=v
	check(is_equal_approx(sum_,m.window) and is_equal_approx(sum_/3,m.recent()),"display matches the full three-second meter")

func _ready() -> void:
	graph()
	var mix := P.new()
	for t: int in [P.TIME,P.AIM,P.VOLLEY,P.HEAT]:
		mix.pieces[t] = 6
		mix.layers[t] = 100
	mix.compile_stats()
	check(is_equal_approx(mix.fire_rate(true)*6,15.76),"volley plus overdrive rate")
	check(is_equal_approx(mix.shot(true),30.08),"main, aim and time damage")
	check(is_equal_approx(mix.fire_rate(true,1.0)*6,21.26) and is_equal_approx(mix.shot(true,1.0),46.704),"heat additive")
	check(is_equal_approx(mix.fire_rate(true,0.5)*6,18.51) and is_equal_approx(mix.shot(true,0.5),38.392),"half heat bonus stacks additively with overdrive")
	check(mix.duration==480 and P.new().duration==360,"8s and 6s")
	var pair := P.new()
	pair.pieces[P.HEAT] = P.FIRST[P.HEAT]
	pair.pieces[P.TIME] = P.FIRST[P.TIME]
	for count: int in [0,100,400,999]:
		pair.layers[P.HEAT] = count
		pair.layers[P.TIME] = count
		pair.compile_stats()
		check(is_equal_approx(pair.fire_rate(false,1.0),pair.fire_rate(true)) and
			is_equal_approx(pair.shot(false,1.0),1.30*pair.shot(true)),"redline peak vs chronos at %d stacks"%count)
	for capacity: int in [100,315,613]:
		var model := preload("res://src/flight/FlightModel.gd").new()
		var build := P.new()
		build.pieces[P.HEAT] = 3
		build.compile_stats()
		build.heat = capacity
		model.equip(build)
		var cap := ceili(capacity*0.75/4.0)
		for i in cap:
			while model.fire_cd>1: model.step(Z,R,true,Z)
			model.step(Z,R,true,Z)
		check(model.heat==4*cap and model.overloaded() and not model.locked,"ordinary heat gain at capacity %d"%capacity)
		while model.fire_cd>1: model.step(Z,R,true,Z)
		model.step(Z,R,true,Z)
		check(model.heat==4*(cap+1) and is_equal_approx(model.salvo[0],build.shot(false,1.0)),"full power after fractional crossing")
	add_child(lab)
	lab.set_physics_process(false)
	var desk := lab.flow.desk
	click(lab.flow._button_rect(2).get_center())
	check(desk.visible and lab.halted,"entry")
	for t: int in [P.AIM,P.VOLLEY,P.COOL]:
		lab.loadout.pieces[t] = 3
		lab.loadout.layers[t] = 250
	await snap("desk")
	for t: int in [P.SEAT,P.SOLO]:
		var locked := desk.origin+desk.tile(t).position+Vector2(472,40)
		click(locked)
		click(locked,MOUSE_BUTTON_WHEEL_UP)
		check(desk.build.pieces[t]==0 and not desk.editing,"non-stacking column is read-only")
	var point := desk.origin+desk.tile(P.AIM).position+Vector2(470,40)
	click(point,MOUSE_BUTTON_RIGHT)
	check(not desk.editing and desk.build.layers[P.AIM]==250,"right button cannot change levels")
	click(point,MOUSE_BUTTON_WHEEL_UP,true)
	check(desk.build.layers[P.AIM]==251,"fine adjustment")
	click(point,MOUSE_BUTTON_WHEEL_DOWN)
	check(desk.build.layers[P.AIM]==241,"normal adjustment")
	click(point)
	key(KEY_6)
	key(KEY_ESCAPE)
	check(desk.visible and not desk.editing and desk.build.layers[P.AIM]==241,"cancel only the numeric edit")
	key(KEY_9)
	key(KEY_9)
	key(KEY_9)
	key(KEY_9)
	key(KEY_ENTER)
	check(desk.visible and not desk.editing and desk.build.layers[P.AIM]==999,"enter commits three digits before launch")
	key(KEY_BACKSPACE)
	check(desk.editing and desk.build.layers[P.AIM]==99,"backspace starts at the existing layer count")
	key(KEY_ESCAPE)
	click(point)
	key(KEY_4)
	key(KEY_0)
	key(KEY_0)
	check(lab.loadout.layers[6]==400,"type layers")
	for t: int in [P.AIM,P.VOLLEY,P.COOL]:
		lab.loadout.pieces[t] = 3
		lab.loadout.layers[t] = 250
	click(desk.origin+desk.action(2).get_center())
	check(lab.training and lab.duel.dummy and not lab.halted,"dummy")
	var p := lab.duel.pacts
	p.rng.seed = 42
	check(p.extra==4 and is_equal_approx(p.bonus,2.31) and is_equal_approx(p.heat,308),"250 layers")
	for i in 60: lab.advance(Z,R,false,Z)
	check(lab.duel.meter.elapsed==0,"wait for first hit")
	for i in 240: lab.advance(Z,R,true,Z)
	var m := lab.duel.meter
	check(m.average()>0 and m.events>4,"training meter receives primary and side rounds")
	check(m.sources[1]>0 and m.sources[0]>0 and is_equal_approx(m.total,m.sources[0]+m.sources[1]),"breakdown")
	check(not lab.duel.finished and lab.duel.sentry==D.TARGET and lab.duel.active.is_empty(),"stationary")
	await snap("range")
	key(KEY_ESCAPE)
	var stamp := m.elapsed
	lab.advance(Z,R,true,Z)
	check(m.elapsed==stamp,"paused")
	await snap("range-history")
	key(KEY_ESCAPE)
	for i in 300: lab.advance(Z,R,false,Z)
	check(m.recent()<0.01,"rolling expiration")
	for sample in Report.samples(m): check(sample==0,"no stale chart bars")
	key(KEY_C)
	check(lab.duel.meter.total==0 and lab.duel.meter.elapsed==0 and Report.samples(lab.duel.meter)[29]==0,"meter reset")
	key(KEY_T)
	desk.run(1)
	desk.run(2)
	for i in 120: lab.advance(Z,R,true,Z)
	check(lab.duel.meter.total==lab.hits*10 and lab.hits>0,"base fire")
	var b := lab.loadout
	b.pieces[P.HEAT] = 5
	b.layers[P.HEAT] = 400
	b.pieces[P.SEAT] = 2
	key(KEY_R)
	p = lab.duel.pacts
	check(p.advanced(P.HEAT) and is_equal_approx(p.shot(false,1.0),55.016),"seat")
	for i in 253: lab.advance(Z,R,true,Z)
	check(lab.duel.shield<50 and not lab.ship.locked,"overheat payment")
	check(lab.duel.safe_ticks==0 and lab.duel.draw_ticks>0,"redline costs reset shield recovery")
	var paid_shield := lab.duel.shield
	lab.advance(Z,R,false,Z)
	check(lab.ship.locked and lab.duel.shield==paid_shield,"release starts free recovery")
	lab.duel.hurt(5,lab.duel.Kind.DIRECT,R)
	check(lab.duel.safe_ticks==0,"hostile damage still resets regeneration")
	lab.duel.armor = 1
	lab.duel.shield = 0
	for i in 12: lab.advance(Z,R,true,Z)
	check(lab.ship.locked and lab.duel.armor==1,"floor")
	b.pieces.fill(0)
	b.pieces[P.TIME] = 6
	key(KEY_R)
	lab.duel.strike_target(R)
	check(lab.duel.charge==3,"time on ordinary main hit")
	lab.duel.strike_target(R,true)
	check(lab.duel.charge==3,"rapid bullets cannot charge themselves")
	lab.duel.charge = 100
	lab.activate = true
	lab.advance(Z,R,false,Z)
	lab.activate = false
	for i in 179: lab.advance(Z,R,false,Z)
	lab.activate = true
	lab.advance(Z,R,false,Z)
	check(lab.duel.pulse==0 and is_equal_approx(lab.duel.charge,62.5),"exit after three seconds retains five seconds")
	for i in 9:
		lab.advance(Z,R,false,Z)
		check(lab.duel.pulse==300-i,"resume consumes exactly one tick per toggle")
		lab.advance(Z,R,false,Z)
	lab.duel.power(2)
	check(is_equal_approx(lab.duel.charge,62.625),"new charge stacks on fractional remainder")
	lab.ship.fire_cd = 5
	lab.advance(Z,R,true,Z)
	check(lab.duel.pulse>0 and lab.ship.fire_cd==4 and not lab.ship.shot,"partial resume keeps shot cadence")
	key(KEY_R)
	lab.duel.charge = 24
	lab.activate = true
	lab.advance(Z,R,false,Z)
	check(not lab.duel.pulse and lab.duel.charge==24,"partial pulse requires 25 charge")
	lab.duel.charge = 25
	lab.activate = true
	lab.advance(Z,R,false,Z)
	lab.activate = false
	for i in 140: lab.advance(Z,R,false,Z)
	check(lab.duel.sustaining_time and lab.duel.shield<50,"partial overdrive")
	lab.activate = true
	lab.advance(Z,R,false,Z)
	check(lab.duel.pulse==0 and lab.duel.charge==0,"no refund during shield sustain")
	b.pieces.fill(0)
	b.pieces[P.ETCH] = 6
	b.layers[P.ETCH] = 400
	key(KEY_R)
	lab.advance(Z,R,true,Z)
	for i in 660: lab.advance(Z,R,false,Z)
	check(is_equal_approx(lab.duel.meter.sources[4],20*lab.duel.pacts.tick_damage()) and lab.duel.etch.stacks==0,"20 ticks")
	# A single drift clips the target four times and triggers a nova.
	# Only the direct contacts apply Etch, even though both count as trail damage.
	b.layers[P.ETCH] = 0
	b.pieces[P.FLAME] = 3
	key(KEY_R)
	lab.manual = false
	for i in 14: lab.advance(Vector2.UP,R,false,Z)
	var turn := R.rotated(deg_to_rad(165))
	for i in 100: lab.advance(Z,turn,false,turn if i==0 else Z,i<8)
	lab.manual = true
	check(lab.trail.hits==4 and lab.duel.etch.stacks==4,"nova does not add a fifth mark")
	check(lab.duel.style.counts.get("尾迹聚爆",0)==1 and is_equal_approx(lab.duel.meter.sources[P.Source.TRAIL],78.44),
		"training preserves the explosion and its damage")
	b.pieces[P.FLAME] = 6
	b.pieces[P.ASH] = 3
	b.layers[P.ASH] = 250
	key(KEY_R)
	lab.ship.pos = Vector2(600,0)
	lab.advance(Z,R,false,R)
	for i in 80: lab.advance(Z,R,false,Z)
	check(lab.duel.meter.sources[3]>0 and lab.ship.drift_count==0 and lab.duel.pacts.durability==228,"flame")
	b.pieces.fill(0)
	b.pieces[P.RAM] = 6
	b.pieces[P.REPAIR] = 3
	b.layers[P.REPAIR] = 250
	key(KEY_R)
	lab.ship.pos = Vector2(213,0)
	lab.advance(Z,R,false,R)
	for i in 12: lab.advance(Z,R,false,R)
	check(is_equal_approx(lab.duel.armor,383.0) and is_equal_approx(lab.duel.shield,241.5) and lab.duel.meter.sources[5]>0,"impact")
	b.pieces[P.PAY] = 2
	b.pieces[P.SHARE] = 2
	b.layers[P.SHARE] = 25
	b.grant(P.PAY,45)
	b.compile_stats()
	check(b.funds==8 and b.layers[P.PAY]==45 and b.layers[P.SHARE]==25,"prep")
	b.pieces.fill(6)
	b.layers.fill(999)
	b.pieces[P.SOLO] = 1
	b.compile_stats()
	key(KEY_R)
	check(lab.duel.pacts.extra==4 and lab.duel.pacts.base==14 and b.layers[P.SHARE]==999,"caps")
	for i in 160: lab.advance(Z,R,true,Z)
	check(lab.duel.meter.sources[2]>0,"shield attach")
	key(KEY_T)
	desk.run(2)
	check(lab.training and lab.duel.dummy and not lab.campaign,"training restricted to dummy")
	lab.flow.title()
	lab.flow.launch(preload("res://tests/fixtures/BuildFixture.gd").plan(1))
	check(not lab.campaign and lab.duel.pacts.extra==0,"no leak")
	print("Pact checks: ",tests," failures: ",errors)
	get_tree().quit(int(errors>0))
