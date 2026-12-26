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

# Inspect actual spawn coordinates and objective accounting. Advance each
# batch by removing its objectives directly, never by running a combat bot.
func deployment(d: Sector, plan: Voyage) -> void:
	var pending := plan.total
	for index in plan.groups.size():
		var group := plan.groups[index]
		var hulls: Array[Sector.Unit] = []
		var pool := 0
		check(d.wave==index and d.health==pending,"formation budget")
		if group[0] not in Voyage.Stats.BOSSES:
			check(d.stream!=null and d.waves==plan.groups and d.left==pending and d.units.is_empty(),"batch begins offscreen")
			if not d.stream: return
			check(d.stream.roster==group and not d.wing_salvos(),"port draw with ordinary attacks")
			var arrived := 0
			for tick in 2000:
				var before := d.stream.next
				d.stream.step(d)
				if before==d.stream.next: continue
				var lead := d.stream.next-1
				var escort: String = Sector.Light.TYPES[(lead+index)%Sector.Light.TYPES.size()]
				check(d.live(escort).size()>0 and d.escorts()==1,"one escorted arrival")
				for u in d.units:
					if u.hp<=0: continue
					if d._main(u):
						check(u.k==group[lead] and d.inside_arena(u.p,0),"ordered landing")
						hulls.append(u)
					if d._main(u) or u.parent: pool+=u.hp
				d.kill(hulls.back())
				arrived+=1
				if not d.stream.remaining(): break
				d.intro=0
				d.resolve(lab.ship,lab.ship.pos)
				check(d.wave==index and not d.finished,"reserve prevents early transfer")
			check(arrived==group.length() and pool==plan.strength(group),"shared durability and all arrivals")
			pending-=pool
			d.intro=0
			d.resolve(lab.ship,lab.ship.pos)
			check(d.health==pending and d.finished==(pending==0),"batch settles once")
			continue
		check(not d.stream and d.boss!=null,"boss keeps dedicated entrance")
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
	check(Voyage.HULL_CURVE.slice(1,6)==[1.0,1.12,1.29,1.72,2.46],"early durability unchanged")
	check(is_equal_approx(Voyage.HULL_CURVE[15],29.27*1.4) and is_equal_approx(Voyage.HIT_CURVE[15],2.21*1.15),"final curve")
	for kind: int in [Voyage.Mode.AUTO,Voyage.Mode.SURVIVAL]:
		var capped := Voyage.new(15,RandomNumberGenerator.new(),"R",null,0,0,{},Voyage.ACE,kind)
		check(capped.difficulty==Voyage.HARD,"manual difficulties excluded")
	for level in 5:
		var scale: float = [0.8,0.9,1.0,1.05,1.1][level]
		var rate: float = [0.7,0.85,1.0,1.0,1.0][level]
		var rng := RandomNumberGenerator.new()
		rng.seed = 9823
		var plan := Voyage.new(1,rng,"",null,0,0,{},level)
		var ledger := Lab.Run.new().ledger
		var expected: int = [64,81,100,125,150][level]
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
		check(u.cap==roundi(216*scale) and is_equal_approx(u.attack,11*[0.8,0.9,1.0,1.04,1.08][level]),"scaled deployed HP and damage")
		check(u.cd==roundi(80/rate) and d.cycle("E")==roundi(268/rate),"initial delay and elite cycle scale with attack frequency")
		u.cd = 1
		d.pilot(u,ship)
		check(u.cd==roundi(214/rate),"real cooldown after a shot")
		var finale := Voyage.new(15,rng,"K",null,0,0,{},level)
		for wave in range(1,16):
			var sample := Voyage.new(wave,rng,"",null,0,0,{},level)
			var factor := Voyage.wave_strength(level,wave)
			var base: float = 100.0*Voyage.HULL_CURVE[wave]*Voyage.HIT_CURVE[wave]
			check(Lab.Run.new().ledger.award(sample)==roundi(base*Voyage.score_multiplier(level)),"wave score independent of threat ramp")
			var damage := Voyage.wave_damage(level,wave)
			check(is_equal_approx(sample.hull_scale,Voyage.HULL_CURVE[wave]*factor) and is_equal_approx(sample.hit_scale,Voyage.HIT_CURVE[wave]*damage),"separate hull and damage ramps")
			if level>Voyage.HARD and wave>1: check(factor>Voyage.wave_strength(level,wave-1),"progressive difficulty")
		check(is_equal_approx(Voyage.wave_strength(level,8),[0.8,0.9,1.0,1.1625,1.325][level]) and is_equal_approx(Voyage.wave_strength(level,15),Voyage.STRENGTH[level]),"midpoint and final strength")
		check(is_equal_approx(Voyage.wave_damage(level,8),[0.8,0.9,1.0,1.13,1.26][level]),"midpoint damage")
		finale.score_rate = 1.15
		var standard: float = 100.0*Voyage.HULL_CURVE[15]*Voyage.HIT_CURVE[15]
		check(ledger.award(finale)==roundi(standard*Voyage.score_multiplier(level)*1.15),"score multiplier stacks with an ordeal exactly once")
		d = Sector.new()
		d.equip(p)
		d.setup(finale)
		d._next() # Advance past the escorts to the shared boss implementation.
		var b := d.boss
		check(b.core.cap==roundi(2580*Voyage.HULL_CURVE[15]*Voyage.STRENGTH[level]) and is_equal_approx(b.core.attack,10*Voyage.HIT_CURVE[15]*[0.8,0.9,1.0,1.4,1.8][level]),"final boss uses chosen balance")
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

func final_clock_checks() -> void:
	var r := Lab.Run.new()
	r.choose_strategy(1)
	r.wave = 15
	r.voyage = Voyage.new(15,r.fleet_rng,"K")
	var field := Sector.new()
	field.armor = 100
	r.start_clock(100,90)
	var deadline := 190+180*60
	var initial := r.defense
	r.clock_step(deadline+59,field)
	check(r.defense==initial and not field.finished,"intro and partial extra second cost nothing")
	r.clock_step(deadline+60,field)
	check(r.defense==initial-1,"one defense per full extra second")
	field.finished = true
	r.clock_step(deadline+initial*60,field)
	check(r.defense==initial-1 and not r.timed_out,"last-frame clear takes priority")
	field.finished = false
	r.clock_step(deadline+initial*60,field)
	check(r.defense==0 and r.timed_out and field.finished and field.armor==0,"final timeout ends the voyage")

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
	final_clock_checks()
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
		lab.flow.dock.execute("launch")
		check(not r.redeem() and not r.refit() and r.clock_left(lab.tick)==(180000 if plan.boss_key else 120000)+(r.defense*1000 if id==15 else 0),"timed manual wave without rescue")
		check(lab.sector.total_hull==plan.total and lab.sector.waves==plan.battle_groups(),"deployment matches port")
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
	r.defense = 1
	r.breach(lab.duel)
	lab.flow._choose(0)
	check(lab.campaign==null and lab.menu,"endless debrief closes the voyage")
	lab.queue_free()
	await get_tree().process_frame
	print("Voyage checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
