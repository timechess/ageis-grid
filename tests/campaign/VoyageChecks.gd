extends Node
const Lab := preload("res://src/app/Game.gd")
const Sector := preload("res://src/combat/Sector.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
var lab := Lab.new()
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	push_error(label)
	failures += 1

# Transaction fixtures, no pilot, simulated clock or damage benchmark.
func rollback(r: Lab.Run, refit: bool) -> void:
	var shop := r.offers.duplicate()
	var plan := r.voyage
	var layers := r.p.layers.duplicate()
	var money := r.p.funds
	var rescues := r.rescues
	lab.flow.dock.execute("launch")
	var launched := r.p.layers.duplicate()
	r.p.layers[0] += 33
	r.p.funds += 100
	lab.duel.armor = 0
	lab.duel.finished = true
	if refit:
		lab.flow.refit()
		check(lab.flow.dock.visible and r.offers==shop,"reopen the same shop")
		check(r.p.funds==money and r.p.layers==layers,"reverse combat and departure")
		lab.flow.dock.execute("launch")
	else:
		lab.flow.retry()
	check(r.rescues==rescues-1,"one rescue")
	check(r.p.layers==launched and r.p.funds==r.before.funds,"restore the launch snapshot")
	check(lab.sector.voyage==plan and lab.sector.waves==plan.groups,"retry preserves the formation")

# Inspect actual spawn coordinates and objective accounting. Advance each
# batch by removing its objectives directly, never by running a combat bot.
func deployment(d: Sector, plan: Voyage) -> void:
	var pending := plan.total
	for index in plan.groups.size():
		var group := plan.groups[index]
		var hulls: Array[Sector.Unit] = []
		var pool := 0
		check(d.wave==index and d.health==pending,"formation budget")
		for u in d.units:
			if d._main(u):
				for other in hulls:
					check(u.p.distance_to(other.p)>u.radius+other.radius,"separate spawn lanes "+group)
				if index==0: check(u.p.distance_to(lab.ship.pos)>u.radius+d.HIT_RADIUS,"spawn clear of player "+group)
				hulls.append(u)
			if d._main(u) or u.parent: pool += u.hp
		check(hulls.size()==group.length() and pool==plan.strength(group),"budget includes subtracted pods "+group)
		pending -= pool
		check(d.left==pending,"no duplicate multiplier")
		if d.boss: check(d.boss.core.cap==plan.hp(group),"campaign boss cap")
		d.intro = 0
		for u in hulls: d.kill(u)
		d.resolve(lab.ship,lab.ship.pos)
		check(d.health==pending and d.finished==(pending==0),"one objective transition "+group)

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.set_physics_process(false)
	lab.fixed_view = true
	lab.flow.rest(true)
	var r := lab.campaign
	var hull := 0.0
	var roster := []
	var hit := 0.0
	for id in range(1,16):
		var plan := r.voyage
		check(r.wave==id and plan.id==id,"port counter")
		check(plan.hull_scale>=hull and plan.hit_scale>=hit,"growth")
		if id in Voyage.BOSS:
			check(plan.boss_key not in roster and plan.boss_key==r.schedule[roster.size()],"distinct preselected boss")
			check(plan.enhanced==(id==15) and plan.title()==r.stage_name(id),"boss preview and signature")
			roster.append(plan.boss_key)
		hull = plan.hull_scale
		hit = plan.hit_scale
		check(plan.groups.size()==Voyage.SIZES[id].size()+int(Voyage.BOSS.has(id)),"formation count")
		for j: int in Voyage.SIZES[id].size():
			var group := plan.groups[j]
			check(group.length()==Voyage.SIZES[id][j] and group!="H","formation size and independent vessels")
		if id in [4,13]: rollback(r,id==13)
		else: lab.flow.dock.execute("launch")
		check(lab.sector.total_hull==plan.total and lab.sector.waves==plan.groups,"deployment matches port")
		deployment(lab.sector,plan)
		check(r.p.layers==PackedInt32Array(r.opening),"no free stacks on an empty ship")
		lab.flow._choose(0)
		if id in r.burden.TIER:
			var dock := lab.flow.dock
			check(dock.drafting and lab.menu and r.wave==id and r.burden.choices.size()==3,"award before next rest")
			var j := 0
			if r.burden.choices[0].id==r.TRANSFER: j = 1
			dock.execute("claim %d"%j)
			while r.pending.size(): dock.execute("choice 0")
			check(r.wave==id+1 and not dock.drafting,"one rest after prize")
	check(r.fitting and lab.flow.dock.visible and roster.size()==4,"one final refit")
	check(r.burden.history.size()==3 and r.ledger.bosses==4,"victories recorded once")
	lab.flow.dock.execute("launch")
	check(r.endless and lab.sector.voyage.endless==1 and r.rescues==0,"endless departure")
	lab.duel.armor = 0
	lab.duel.finished = true
	lab.flow._choose(0)
	check(lab.campaign==null and lab.menu,"endless debrief closes the voyage")
	lab.queue_free()
	await get_tree().process_frame
	print("Voyage checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
