extends Node
const CampaignText := preload("res://src/ui/CampaignText.gd")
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

func difficulty_checks() -> void:
	for level in 3:
		var scale: float = [0.8,0.9,1.0][level]
		var rate: float = [0.7,0.85,1.0][level]
		var rng := RandomNumberGenerator.new()
		rng.seed = 9823
		var plan := Voyage.new(1,rng,"",null,0,0,{},level)
		var ledger := Lab.Run.new().ledger
		var expected: int = [64,81,100][level]
		check(is_equal_approx(Voyage.score_multiplier(level),expected/100.0) and ledger.award(plan)==expected,"difficulty multiplier matches first wave receipt")
		plan.groups = PackedStringArray(["S"])
		plan.total = plan.hp("S")
		var d := Sector.new()
		var ship := Sector.Model.new()
		var p := Lab.Run.P.new()
		d.equip(p)
		ship.equip(p)
		d.setup(plan)
		var u := d.units[0]
		check(u.cap==roundi(216*scale) and is_equal_approx(u.attack,11*scale),"scaled deployed HP and damage")
		check(u.cd==roundi(80/rate) and d.cycle("E")==roundi(268/rate),"initial delay and elite cycle scale with attack frequency")
		u.cd = 1
		d.pilot(u,ship)
		check(u.cd==roundi(214/rate),"real cooldown after a shot")
		var finale := Voyage.new(15,rng,"K",null,0,0,{},level)
		finale.score_rate = 1.15
		var standard: float = 100.0*Voyage.HULL_CURVE[15]*Voyage.HIT_CURVE[15]
		check(ledger.award(finale)==roundi(standard*Voyage.score_multiplier(level)*1.15),"score multiplier stacks with an ordeal exactly once")
		d = Sector.new()
		d.equip(p)
		d.setup(finale)
		d._next() # Advance past the escorts to the shared boss implementation.
		var b := d.boss
		check(b.core.cap==roundi(2580*Voyage.HULL_CURVE[15]*scale) and is_equal_approx(b.core.attack,10*Voyage.HIT_CURVE[15]*scale),"final boss uses chosen balance")
		b.step(d,ship)
		var gap := roundi(b.length/rate)-b.length
		check(b.recovery==gap and b.regalia.next==roundi(158/rate)-1,"boss skill gap and final signature scale")
		var sequence := b.sequence
		b.skill_tick = b.length
		for tick in gap: b.step(d,ship)
		check(b.sequence==sequence and b.recovery==0,"no duplicate cast while recovering")
		b.step(d,ship)
		check(b.sequence==sequence+1 and b.skill_tick==1,"next cast starts on schedule")
	var coop := Lab.Run.new()
	coop.cooperative = true
	coop.difficulty = Voyage.EASY
	coop.lane = {"seat":1,"hull":1.1,"hit":1.05,"cap":0,"basis":0,"groups":["S"]}
	coop.enter()
	check(coop.difficulty==Voyage.HARD and coop.voyage.difficulty==Voyage.HARD and coop.voyage.interval(214)==214 and coop.voyage.hp("S")==238,"co-op ignores saved solo preference and retains its own route balance")

func template_checks() -> void:
	const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
	check(Voyage.HULL_CURVE.size()==16 and Voyage.HIT_CURVE.size()==16 and Voyage.HULL_CURVE!=Voyage.HIT_CURVE,"independent tuning tables")
	var rng := RandomNumberGenerator.new()
	for stage in range(1,16):
		var v := Voyage.new(stage,rng)
		for k: String in Voyage.Stats.ROWS:
			var base: Array = Voyage.Stats.ROWS[k]
			var life := roundi(base[Voyage.Stats.HP]*Voyage.HULL_CURVE[stage])
			var power: float = base[Voyage.Stats.DAMAGE]*Voyage.HIT_CURVE[stage]
			check(v.hp(k)==life,"template life %d %s"%[stage,k])
			check(is_equal_approx(v.damage(k),power),"template attack %d %s"%[stage,k])
			if stage not in Voyage.BOSS or k not in Voyage.Stats.BOSSES: continue
			var fixture := Fixture.loadout(Voyage.Stats.BOSSES.find(k),Lab.Run.P.HEAT,Voyage.BOSS.find(stage))
			check(fixture.voyage.total==life and fixture.voyage.boss_key==k and fixture.voyage.enhanced==(stage==15),"fixture %d %s"%[stage,k])

func _ready() -> void:
	template_checks()
	difficulty_checks()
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
			check(plan.enhanced==(id==15) and CampaignText.title(plan)==CampaignText.stage_name(r,id),"boss preview and signature")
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
