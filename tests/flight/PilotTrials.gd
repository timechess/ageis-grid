extends SceneTree
# Run the same flight fixtures against multiple checkouts. No profiles or rewards are saved.
const Buyer := preload("res://tests/balance/RouteBuyer.gd")
const Lab := preload("res://src/app/Game.gd")
const Bench := preload("res://tests/flight/AutopilotChecks.gd")
const Clock := preload("res://src/enemies/bosses/LastHour.gd")
const Rhythm := Lab.AutoPilot.Rhythm
const Run := Lab.Run
const V := Run.Voyage
const LIMIT := 60*60
const CASES := {
	"前哨":[5,"","精准·连珠","赤线·热循环"],
	"精英":[11,"","冷凝·退火","蚀刻·尾迹"],
	"合围":[12,"","赤线·热循环","精准·解锁"],
	"日翼":[4,"K","彗尾·穿屏","长燃·散热"],
	"灯笼":[8,"J","蚀刻·刻痕","借时·缓付"],
	"龙鳞":[4,"D","破阵·连撞","破阵·格挡"],
	"熔炉":[8,"A","折盾·消耗","冷凝·退火"],
	"琴弦":[8,"R","借时·超频","折盾·回盾"],
	"镜蛾":[8,"Y","精准·解锁","彗尾·拦截"],
	"星历":[8,"O","赤线·过载","蚀刻·刻痕"],
}
class Flight extends Lab:
	func _finish_combat() -> void:
		pass

var game := Flight.new()

func _initialize() -> void:
	call_deferred("run_cases")

func run_cases() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920,1080)
	root.add_child(view)
	view.add_child(game)
	game.audio.muted = true
	game.set_process_input(false)
	game.set_process(false)
	game.set_physics_process(false)
	var value := 31001
	var count := 1
	var filter := ""
	var mode := ""
	var campaign := false
	var output: FileAccess
	for arg in OS.get_cmdline_user_args():
		if arg=="voyages": campaign = true
		if arg.begins_with("seed="): value = arg.get_slice("=",1).to_int()
		if arg.begins_with("runs="): count = arg.get_slice("=",1).to_int()
		if arg.begins_with("case="): filter = arg.get_slice("=",1)
		if arg.begins_with("grade="): mode = arg.get_slice("=",1)
		if arg.begins_with("out="): output = FileAccess.open(arg.trim_prefix("out="),FileAccess.WRITE)
	var completed := 0
	for off in count:
		if campaign:
			var record := await voyage(value+off)
			if record.is_empty():
				push_error("Invalid voyage %d"%(value+off))
				quit(1)
				return
			if output:
				output.store_line(JSON.stringify(record))
				output.flush()
			else: print(JSON.stringify(record))
			completed += 1
			continue
		for label: String in CASES:
			if filter and filter!=label: continue
			for grade: String in ["ROOKIE","REGULAR","ACE","MIXED"]:
				if mode and grade!=mode: continue
				var result := fight(label,grade,value+off)
				if output:
					output.store_line(JSON.stringify(result))
					output.flush()
				else: print(JSON.stringify(result))
				completed += 1
			await process_frame
	if output: output.close()
	view.queue_free()
	await process_frame
	print("Pilot trials: ",completed)
	quit(int(completed==0))

func fight(label: String,grade: String,value: int) -> Dictionary:
	seed(value)
	var spec: Array = CASES[label]
	var r := Run.new()
	r.wave = spec[0]
	r.mode = V.Mode.AUTO
	r.fleet_rng.seed = value
	r.p.rng.seed = value
	r.stock_rng.seed = value
	r.voyage = V.new(r.wave,r.fleet_rng,spec[1],null,0,0,{},V.NORMAL,V.Mode.AUTO)
	# Isolate bosses so low-output fleets still face their mechanics.
	if spec[1]!="":
		r.voyage.groups = PackedStringArray([spec[1]])
		r.voyage.total = r.voyage.hp(spec[1])
	var build: String = spec[2+(value+1)%2]
	var ids: Array = Bench.BUILDS[build]
	for i in ids.size(): r.slots[i] = r.card(ids[i])
	r.rebuild()
	for t in Run.P.NAMES.size():
		if r.p.active(t): r.p.layers[t] = 12
	r.p.compile_stats()
	r.leave()
	var initial := r.gains.duplicate()
	game.campaign = r
	game.current_plan = r.voyage
	game.flow._start(0,false)
	var d := game.sector
	if grade!="MIXED":
		var fixed := Bench.FixedRhythm.new()
		fixed.target = Rhythm.Grade[grade]
		game.pilot.rhythm = fixed
	game.pilot.rhythm.seed_value = value
	var prior := -1
	var changes := 0
	var casts := 0
	var returns := 0
	var ready := false
	var reversed := false
	var timeline := {}
	var started := Time.get_ticks_usec()
	for step in LIMIT:
		if d.finished: break
		game.pilot.observe(d,game.ship,game.tick,game._short_clock())
		game._physics_process(1.0/60)
		var current := game.pilot.rhythm.grade
		if prior>=0 and current!=prior: changes += 1
		prior = current
		if game.pilot.active and game.pilot.decided==step:
			var plan := game.pilot.brain.choice
			timeline[plan] = int(timeline.get(plan,0))+1
		if d.boss is Clock:
			var clock := d.boss as Clock
			var opened := clock.action=="return" and clock.skill_tick>=clock.windup+Clock.CATCH_START
			if opened and not ready: casts += 1
			if clock.reversed and not reversed: returns += 1
			ready = opened
			reversed = clock.reversed
	var spent := Time.get_ticks_usec()-started
	var layers := 0
	for n: int in r.gains: layers += int(r.gains[n])-int(initial.get(n,0))
	var total := 0
	for amount: int in d.dealt: total += amount
	var result := {"case":label,"build":build,"grade":grade,"seed":value,"groups":r.voyage.groups,
		"won":d.finished and d.armor>0,"finished":d.finished,"ticks":game.tick,"damage":total,"taken":d.taken,"remaining":d.health,"hull":d.total_hull,"armor":d.armor,
		"changes":changes,"casts":casts,"returns":returns,"gains":layers,"plans":timeline,"us":spent}
	game.flow.title()
	return result

# Play a whole automatic run, including lost waves, challenge rewards and the
# final reserve. Only shopping is scripted. No pre-filled equipment or stacks.
func voyage(value: int) -> Dictionary:
	var route := value%6
	var r := Run.new()
	for attempt in 100:
		r = Run.new()
		seed(value+attempt*104729)
		r.roll_bans()
		if route not in r.bans: break
	r.mode = V.Mode.AUTO
	r.difficulty = V.NORMAL
	r.stock_rng.seed = value*3
	r.fleet_rng.seed = value*3+1
	r.p.rng.seed = value*3+2
	if route in r.bans or not r.choose_strategy(Run.Strategy.BARRIER): return {}
	var buyer := Buyer.new(r,route)
	var record := {"seed":value,"route":Run.P.NAMES[route],"bans":r.bans,"waves":[],"won":false}
	var again := false
	var elapsed := 0
	for attempt in 20:
		if not again: r.enter()
		buyer.shop()
		if r.pending.size() or r.p.funds<0 or r.locked_port(): return {}
		var gear := []
		for i in 8: gear.append(r.at(i))
		r.leave()
		r.last_loss = -1
		var initial := r.gains.duplicate()
		game.campaign = r
		game.current_plan = r.voyage
		game.flow._start(0,false)
		game.pilot.rhythm.seed_value = value
		var d := game.sector
		for step in 60*240:
			if d.finished: break
			game.pilot.observe(d,game.ship,game.tick,game._short_clock())
			game._physics_process(1.0/60)
		if not d.finished: return {}
		var won := d.armor>0
		if not won: r.breach(d)
		var layers := 0
		for n: int in r.gains: layers += int(r.gains[n])-int(initial.get(n,0))
		record.waves.append({"wave":r.wave,"gear":gear,"won":won,"boss":r.voyage.boss_key,
			"ticks":game.tick,"defense":r.defense,"hits":d.taken,"layers":layers,
			"major":r.p.layers[route],"timeout":r.timed_out})
		elapsed += game.tick
		game.flow.title()
		if won and r.wave==15:
			record.won = true
			break
		if r.defense==0: break
		again = r.wave==15
		if again and not r.regroup(): return {}
		if won and r.burden.required(r.wave):
			if not r.burden.offer(r) or not buyer.reward(): return {}
		if not again: await process_frame
	record["defense"] = r.defense
	record["ticks"] = elapsed
	return record
