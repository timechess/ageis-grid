extends RefCounted
# Record the real combat cues at 60 Hz. Control the next move through its memory
# of recent casts, then let the ordinary sector clock drive hazards and parts.
const Fixture := preload("BuildFixture.gd")
const Sector := preload("res://src/combat/Sector.gd")
const MOVES := {
	"K":["dive","bank","molt"],"J":["veil","tide","thread"],
	"D":["hunt","coil","breath","cross"],"A":["clamp","tamp","boil","charge"],
	"R":["line","coda","chord","invert"],"Y":["twin","swap","glass_rain","sickle"],
	"O":["return","hands","echo","midnight"],
}
var d: Sector
var ship: Sector.Model
var events: Array = []
var visuals: Array = []
var tick := 0

func _event(kind: String, at: Vector2, _dir: Vector2) -> void:
	events.append([tick,kind,roundi(at.x),roundi(at.y),true])

func _visual(kind: String, _at: Vector2, _dir: Vector2) -> void:
	visuals.append([tick,kind])

func setup(key: String, phase: int, enhanced := false) -> void:
	var plan := Fixture.loadout(Fixture.KEYS.find(key),1,3 if enhanced else 0).voyage
	var p := Sector.Pacts.new()
	d = Sector.new()
	ship = Sector.Model.new()
	d.equip(p)
	ship.equip(p)
	d.arena_size = Vector2(2240,1260)*float(Sector.ZOOM.get(plan.id,1))
	d.setup(plan)
	d.intro = 0
	d.boss.phase = phase
	ship.pos = Vector2(-366,130)
	ship.vel = Vector2(115,48)
	events = []
	visuals = []
	tick = 0
	d.style.effect.connect(_event)
	d.style.visual.connect(_visual)

func step(break_peg := -1) -> void:
	tick += 1
	d.protected_ticks = 90
	d.begin(ship,tick,false)
	if break_peg>=0: d.apply_damage(d.boss.pegs[break_peg],1000000)
	d.resolve(ship,ship.pos)
	for i in d.cues.size():
		var position: Vector2 = d.alerts.get(i,d.sentry)
		events.append([tick,d.cues[i],roundi(position.x),roundi(position.y),false])

func move(key: String, phase: int, skill: String, break_peg := -1) -> Dictionary:
	setup(key,phase)
	var boss := d.boss
	boss.sequence = 9
	for action: String in MOVES[key]:
		if action!=skill: boss.last[action] = boss.sequence
	if skill=="echo":
		for i in 55: boss.recording.append(Vector2.from_angle(0.06*i)*345)
	step()
	assert(boss.action==skill,"Unexpected attack "+boss.action+" instead of "+skill)
	var name_: String = boss.call
	var duration := boss.length
	while tick<duration:
		step(break_peg if tick==51 else -1)
	return {"key":key,"phase":phase,"skill":skill,"title":name_,"length":duration,
		"windup":boss.windup,"events":events,"visuals":visuals}

func crown(key: String, mode: int) -> Dictionary:
	setup(key,3 if Sector.Stats.PHASES[key].size()==2 else 2,true)
	var boss := d.boss
	var crown_: Variant = boss.regalia
	crown_.casts = mode
	crown_.next = 1
	# Isolate the extra attack from the normal one for the listening pass.
	for i in 158:
		tick += 1
		d.cues.clear()
		d.alerts.clear()
		crown_.step(d,boss,ship)
		d.advance_zones()
		for j in d.cues.size():
			var p: Vector2 = d.alerts[j]
			events.append([tick,d.cues[j],roundi(p.x),roundi(p.y),false])
	return {"key":key,"phase":boss.phase,"skill":"crown"+str(mode),"title":crown_.title,
		"length":tick,"windup":0,"events":events}

func all() -> Array:
	var traces := []
	for key: String in MOVES:
		for phase in range(1,Sector.Stats.PHASES[key].size()+2):
			for skill: String in MOVES[key]:
				if skill=="midnight" and phase!=3: continue
				traces.append(move(key,phase,skill))
		for mode in 2: traces.append(crown(key,mode))
	return traces
