extends Node
# Run the production encounters. A protected pilot lets us inspect every
# attack clock without measuring or tuning around an autopilot.
const S := preload("res://src/combat/Sector.gd")
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const V := S.Voyage
const MOVES := {"A":["clamp","charge","boil","tamp"],
	"R":["line","chord","invert","coda"], "Y":["twin","swap","sickle","glass_rain"]}
var d: S
var s: S.Model
var b: Variant
var checks := 0
var faults := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	if faults<14: push_error(what)
	faults += 1

func boot(key: String, id:=15) -> void:
	d = S.new()
	s = S.Model.new()
	d.arena_size = Vector2(2240,1260)*float(S.ZOOM.get(id,1.0))
	var i := V.Stats.BOSSES.find(key)
	var r := Fixture.loadout(maxi(0,i),0,V.BOSS.find(id))
	d.equip(r.p)
	s.equip(r.p)
	if i<0:
		var plan := V.new(id,r.stock_rng)
		plan.groups = PackedStringArray([key+"S"])
		plan.total = plan.strength(key+"S")
		d.setup(plan)
	else:
		d.setup(r.voyage)
	d.intro = 0
	b = d.boss
	s.pos = Vector2(-388,130)

func fly(n: int) -> void:
	for frame in n:
		d.protected_ticks = 42
		d.begin(s,d.time+1,false)
		d.resolve(s,s.pos)

func break_part(u: S.Unit) -> void:
	d.hit_unit(u,u.p,Vector2.LEFT,true,u.cap*4)
	check(u.hp<=0,"part still live "+u.k)

func brackets() -> void:
	for key: String in V.Stats.BOSSES:
		for i: int in V.BOSS:
			boot(key,i)
			check(b!=null and b.core.k==key,"identity %s/%d"%[key,i])
			check(b.core.cap==d.voyage.hp(key) and is_equal_approx(b.core.attack,d.voyage.damage(key)),"base %s/%d"%[key,i])
			fly(159)
			check(b.regalia.enabled==(i==15) and b.regalia.casts==int(i==15),"crown %s/%d"%[key,i])
			if i!=15: continue
			check(b.regalia.title==b.regalia.MARKS[key] and b.stats.has(b.regalia.title),"personal "+key)
			fly(594)
			check(b.regalia.casts==2 and b.regalia.title=="残星追刻","second action "+key)
			var stamps := d.zones.filter(func(z: S.Zone) -> bool: return z.tag=="afterstar")
			check(stamps.size()==3,"three locks "+key)
			for phase: int in b.thresholds.size():
				b.core.hp = floori(b.core.cap*(b.thresholds[phase]-0.025))
				fly(1)
				check(b.phase==phase+2 and b.transition>0 and b.regalia.left==0,"phase "+key)
				fly(b.transition+1)
				check(not b.phase_field and b.skill_tick>0,"clean phase "+key)
			fly(232)
			check(b.phase==b.thresholds.size()+1 and b.core.hp>0,"last phase "+key)

func breakers() -> void:
	for key: String in MOVES:
		boot(key,4)
		fly(33)
		var target: String = {"A":"vise","R":"peg","Y":"twin"}[key]
		var armor := d.live(target)
		check(armor.size()==int({"A":2,"R":3,"Y":1}[key]),"guard "+key)
		for idx in (1 if key=="Y" else 2):
			break_part(armor[idx])
		check(b.stun>0,"interrupted "+key)
		fly(1)
		check(d.zones.is_empty() and d.live(target).is_empty(),"severed "+key)
		for action: String in MOVES[key]:
			boot(key,8)
			b.sequence = 6
			for other: String in MOVES[key]:
				if other!=action: b.last[other] = 5
			fly(1)
			check(b.action==action,"AI %s -> %s"%[key,action])
			var ticks: int = b.length
			var warnings := 0
			var live := 0
			for j in ticks-1:
				fly(1)
				for z: S.Zone in d.zones:
					warnings += int(z.age>=z.visible_from and z.age<z.windup)
					live += int(z.active())
			check(b.issued>0 and b.core.p.is_finite(),"execution "+action)
			if action!="sickle": check(warnings>0 and live>0,"warning "+action)

func wing() -> void:
	for key: String in ["p","c","s","v","r"]:
		boot(key,12)
		var u := d.units[0]
		var ally := d.units[1]
		ally.cd = 202
		ally.p = u.p+Vector2.DOWN*97
		u.cd = 75
		s.vel = Vector2(550,77)
		fly(1)
		check(d.zones.size()==int({"p":2,"c":2,"s":3,"v":1,"r":1}[key]),"zones "+key)
		for z: S.Zone in d.zones:
			check(not z.active() and z.windup>=60 and z.a.is_finite(),"lead time "+key)
		if key=="r":
			fly(45)
			check(ally.guard>0 and u.link==ally,"guarded link")
			break_part(d.live("buoy")[0])
			check(not ally.guard and ally.exposed>0 and u.disruption>0,"break guard")
		elif key=="c":
			break_part(d.live("mirror")[0])
			check(not u.disruption,"one mirror remains")
			break_part(d.live("mirror")[0])
			check(u.disruption>0,"both mirrors broken")
		else:
			fly(74)
			if key=="p": check(u.ray>0,"charge")
			if key=="s": check(u.exposed>0,"sniper vulnerable")
			if key=="v": check(d.zones[0].inward,"rising tide")
		fly(425)
		check(u.hp>0 and u.seq>0,"second action "+key)

func crossfire() -> void:
	boot("A")
	d.voyage.endless = 4
	fly(1)
	var caster: S.Unit = d.deploy("r",Vector2(795,-280),1)
	var other := d.deploy("s",Vector2(922,-301),2)
	var buoy := d.attachment("buoy",caster.p,caster)
	check(buoy.attack==caster.attack and caster.attack!=other.attack and d.shot==other.attack,"summon inherits its caster")
	check(buoy.cap==d.voyage.scaled(S.Stats.ATTACHMENTS.buoy),"buoy template")
	var child := b.summon(d,"vise",Vector2.RIGHT*400) as S.Unit
	check(child.attack==b.core.attack and child.attack!=d.shot,"boss summon inherits even between frames")
	var z := d.zone("protection",buoy,S.Zone.Shape.DISK,caster.p,Vector2.ZERO,50,120,10)
	b.interrupt(d,32,b.core.p)
	check(z in d.zones and d.zones.size()==1,"independent warnings during stagger")
	d.reinforcement = 1
	d.incoming = "M"
	d.incoming_at.assign([Vector2(-920,-288)])
	d.reinforce(s)
	var miner := d.live("M")[0]
	var pods := d.live("pod",miner)
	check(pods.size()==2 and miner.entry_delay==30,"delayed reinforcement")
	for pod in pods:
		check(pod.entry_delay==30 and pod.guard==30 and pod.attack==miner.attack,"covered pod")
	b.core.hp = floori(b.core.cap*0.625)
	fly(1)
	var trail := S.Trail.new()
	s.drift_ready = true
	s.drift_count = 1
	for i in 3: trail.advance(s,d,i)
	for c in trail.clouds: c.center = other.p
	var hp: int = b.core.hp
	d.burn(trail)
	check(b.transition>0 and b.core.hp==hp and other.hp<other.cap,"phase shield protects only the boss")
	trail.free()

func _ready() -> void:
	brackets()
	breakers()
	wing()
	crossfire()
	print("NewFleet checks: ",checks," failures: ",faults)
	get_tree().quit(int(faults>0))
