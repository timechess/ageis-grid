extends Node

const RangeGame := preload("RangeGame.gd")
const Field := RangeGame.Field
const Run := RangeGame.Run
const V := Run.Voyage
const Rhythm := RangeGame.AutoPilot.Rhythm
const GRADES := [Rhythm.Grade.ROOKIE,Rhythm.Grade.REGULAR,Rhythm.Grade.ACE]
const DURATION := 60*40
# Every chassis has eight real sockets. Badges, partners and growth recipients
# are resolved by the dock, never injected into the pilot's observation.
const BUILDS := {
	"赤线·过载":[1,46,62,72,96,107,128,15],
	"赤线·热循环":[1,19,68,85,92,80,130,113],
	"冷凝·退火":[31,101,150,164,15,158,149,74],
	"破阵·连撞":[47,69,63,75,2,114,91,108],
	"破阵·格挡":[20,32,23,151,2,66,81,29],
	"借时·超频":[52,88,99,103,109,95,54,15],
	"借时·缓付":[52,76,119,109,103,56,54,23],
	"蚀刻·刻痕":[43,65,55,90,104,116,166,146],
	"蚀刻·尾迹":[71,90,43,110,35,5,39,149],
	"彗尾·穿屏":[5,78,11,60,44,105,87,151],
	"彗尾·拦截":[29,161,39,93,66,129,97,5],
	"彗尾·追击":[35,120,41,44,5,97,39,15],
	"折盾·消耗":[24,30,51,67,89,98,169,106],
	"折盾·回盾":[79,57,30,67,86,112,115,100],
	"回澜·破盾":[57,154,115,127,112,86,148,81],
	"精准·连珠":[1,146,126,147,15,74,106,46],
	"余烬·特技":[117,125,158,149,113,31,20,23],
	"长燃·散热":[151,105,54,56,31,23,113,15],
	"精准·解锁":[85,92,146,74,126,147,15,23],
}

# Condition the production draw on one grade, retaining its actual reaction
# delay, bias, slip, decision interval and movement constraints.
class FixedRhythm extends Rhythm:
	var target: int
	func _roll(tick: int) -> void:
		var saved := seed_value
		super._roll(tick)
		while grade!=target:
			seed_value += 1
			super._roll(tick)
		seed_value = saved

# The control arm changes only the pilot's inputs. The ship retains every
# combat effect, faction, cooldown and stack reward.
class ControlBrain extends RangeGame.AutoPilot.Brain:
	func setup(run: Run,tuning: Dictionary) -> void:
		super.setup(run,tuning)
		capabilities.clear()
		drift_fit = pact.active(P.FLAME)

	func decide(v: Sight,frame: int,history: Array[Dictionary],mouse: Vector2,segment: Rhythm,gauges: Sight) -> void:
		v.goals = {}
		v.trail_reward = false
		v.recovering = false
		v.graze_window = false
		# Run the same test harness against older pilots without these gauges.
		for field: String in ["anneal","organ","follow_up","pulse_barrage"]:
			if field in v: v.set(field,false)
		super.decide(v,frame,history,mouse,segment,gauges)

var control := false
var game := RangeGame.new()
var checks := 0
var errors := 0
var totals := {}
var patterns := {}
var covered := {}
var factions := {}
var observed := {}
var total := 0
var out: FileAccess

func verify(ok: bool,why: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors<10: push_error(why)


func build(ids: Array,value: int) -> Run:
	var r := Run.new()
	r.wave = 9
	r.mode = V.Mode.AUTO
	r.p.rng.seed = value
	r.fleet_rng.seed = value
	r.voyage = V.new(9,r.fleet_rng,"",null,0,0,{},V.NORMAL,V.Mode.AUTO)
	for i in ids.size(): r.slots[i] = r.card(ids[i])
	r.rebuild()
	for t in Run.P.NAMES.size():
		if r.p.active(t): r.p.layers[t] = 12
	r.p.compile_stats()
	r.leave()
	return r

func fight(label: String,grade: int,value: int) -> Dictionary:
	var ids: Array = BUILDS[label]
	seed(value)
	var r := build(ids,value)
	game.trial_seed = value
	game.window = DURATION
	game.campaign = r
	game.current_plan = r.voyage
	game.flow._start(0,false)
	var field := game.sector as Field
	var rhythm := FixedRhythm.new()
	rhythm.target = grade
	rhythm.seed_value = value
	game.pilot.rhythm = rhythm
	if control:
		game.pilot.brain = ControlBrain.new()
		game.pilot.brain.setup(r,game.ship.tune)
	var tags := []
	for t in Run.P.NAMES.size():
		if r.p.active(t):
			factions[t] = true
			tags.append(Run.P.NAMES[t])
	for n: int in ids:
		var spec: Dictionary = Run.DATA[n]
		var ok := r.effect_enabled(n) and Run.Catalog.prerequisites_met(n,r.p)
		if spec.kind=="叠层" and n!=125:
			ok = ok and r.growth_possible(n) and not r.stack_targets(n).is_empty()
		verify(ok,"%s inactive equipment %d"%[label,n])
		if ok: covered[n] = true
	var decisions := 0
	var controls := 0
	var pinned := true
	var windups := 0
	var perfect := 0
	var valid := true
	for step in DURATION:
		if field.finished or game.tick!=step: break
		game.pilot.observe(field,game.ship,game.tick,game._short_clock())
		var count := game.ship.drift_count
		game._physics_process(1.0/60)
		if game.ship.drift_windup==game.ship.DRIFT_WINDUP: windups += 1
		if game.ship.drift_windup>0:
			valid = valid and not game.ship.drift_ready and count==game.ship.drift_count
		if game.ship.drift_count>count and game.ship.perfect_turn: perfect += 1
		pinned = pinned and rhythm.grade==grade
		controls |= game.pilot.held
		if game.pilot.decided==step: decisions += 1
		game.sample_effects()
	var fired := game.fired
	var landed := game.hits+game.laser_hits
	var damage := 0
	for amount: int in field.dealt: damage += amount
	var key := "%s/%d/%d"%[label,grade,value]
	verify(game.tick==DURATION and not field.finished and game.ship.pos.is_finite(),key+" full window")
	verify(valid,key+" windup cannot award or overlap a drift")
	verify(pinned and decisions>0 and (controls&7)==7,key+" grade and controls")
	verify(landed>0 and landed<=fired and damage>0,key+" cannon accounting")
	var lost := field.kills*Field.HULL
	for target in field.units: lost += target.cap-target.hp
	verify(lost==damage,key+" real target HP losses equal the combat breakdown")
	verify(field.shots_sent>0 and field.skills_sent>0 and field.shot_hits<=field.shots_sent and field.skill_hits<=field.skills_sent,key+" valid attacks")
	verify(field.taken==field.shot_hits+field.skill_hits+field.collisions,key+" contacts reconciled")
	var pattern := hash(field.pattern)
	verify(patterns.get_or_add(value,pattern)==pattern,key+" matching attack schedule")
	var effects := game.observed(ids)
	for id: int in ids:
		if effects[id].seen: observed[id] = true
	var row := {"control":control,"defeats":field.defeats,"build":label,"grade":Rhythm.Grade.keys()[grade],"seed":value,"tags":tags,
		"ticks":game.tick,"controls":controls,"decisions":decisions,"shots":fired,"hits":landed,
		"bullets":field.shots_sent,"skills":field.skills_sent,"bullet_hits":field.shot_hits,
		"skill_hits":field.skill_hits,"contacts":field.collisions,"blocks":game.trail.blocks,
		"damage":damage,"sources":field.dealt.duplicate(),"drifts":game.ship.drift_count,"windups":windups,"perfect":perfect,
		"wraps":game.crossings,"pulse_ticks":game.active_ticks,"lock_ticks":game.locked_ticks,
		"burn":game.burn_time,"dash":game.burst_ticks,"near":field.near,"far":field.far,"kills":field.kills,"effects":effects,"pattern":pattern}
	game.flow.title()
	return row

func _ready() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920,1080)
	add_child(view)
	var value := 20261223
	var repeats := 1
	for arg in OS.get_cmdline_user_args():
		if arg=="range-control": control = true
		if arg.begins_with("range-seed="): value = arg.get_slice("=",1).to_int()
		if arg.begins_with("range-runs="): repeats = maxi(1,arg.get_slice("=",1).to_int())
		if arg.begins_with("range-output="):
			out = FileAccess.open(arg.trim_prefix("range-output="),FileAccess.WRITE)
			verify(out!=null,"range report writable")
	view.add_child(game)
	game.audio.muted = true
	game.set_process_input(false)
	game.set_process(false)
	game.set_physics_process(false)
	for trial in repeats:
		for label: String in BUILDS:
			for grade: int in GRADES:
				var row := fight(label,grade,value+trial)
				record(row)
				if out:
					out.store_line(JSON.stringify(row))
					out.flush()
				total += 1
			await get_tree().process_frame
	if out: out.close()
	for t: int in Run.P.COMBAT: verify(factions.has(t),"missing faction %d"%t)
	var missing := []
	for n: int in Run.DATA:
		var d: Dictionary = Run.DATA[n]
		if d.kind!="战力" and not (d.kind=="叠层" and not d.has("when") and d.get("relay","limit")=="limit"): continue
		verify(covered.has(n),"missing combat module %d"%n)
		if not observed.has(n): missing.append(n)
	print("Pilot range: ",total," runs, ",covered.size()," modules, not observed: ",missing)
	for grade: String in totals:
		var v: Dictionary = totals[grade]
		print("Range ",grade," windups ",v.windups," drifts ",v.drifts," perfect ",v.perfect)
		verify(v.windups>0 and v.drifts>v.perfect and v.perfect>0,grade+" uses windup and both drift grades")
		print("Range %s (%d) cannon %.2f%%   bullets %.2f%%   skills %.2f%%   damage/40s %.1f   shots %.1f"%[
			grade,v.count,100.0*v.hits/maxi(1,v.shots),100.0*v.bullet_hits/maxi(1,v.bullets),
			100.0*v.skill_hits/maxi(1,v.skills),float(v.damage)/v.count,float(v.shots)/v.count])
	verify(total==repeats*GRADES.size()*BUILDS.size(),"all paired runs completed")
	view.queue_free()
	await get_tree().process_frame
	print("Autopilot checks: ",checks," failures: ",errors)
	get_tree().quit(int(errors>0))

func record(row: Dictionary) -> void:
	var group: Dictionary = totals.get_or_add(row.grade,{"count":0})
	group.count += 1
	for field: String in ["hits","shots","bullets","bullet_hits","skills","skill_hits","damage","drifts","perfect","windups"]:
		group[field] = int(group.get(field,0))+row[field]
