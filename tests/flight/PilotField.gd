extends "res://src/combat/Sector.gd"

# All targets and the separate firing battery use a shared clock. Neither
# weapon proc RNG nor faster kills can change the next attack pattern.
const TARGETS := 4
const HULL := 640
var schedule := RandomNumberGenerator.new()
var phase_offset := 0.0
var next_attack := 25
var shots_sent := 0
var skills_sent := 0
var shot_hits := 0
var skill_hits := 0
var collisions := 0
var defeats := 0
var kills := 0
var near := 0
var far := 0
var pattern := []
var deadline := 0
var battery := Unit.new()

func setup(plan: Voyage, _campaign := false) -> void:
	voyage = plan
	level = plan.id
	single_hull = false
	half_size = arena_size/2
	wave = 0
	batch_id = 1
	battery.hp = 1
	battery.attack = 8.0
	phase_offset = schedule.randf_range(0,TAU)
	total_hull = HULL*TARGETS
	health = total_hull
	for lane in TARGETS: replace_target(lane)
	sentry = units[0].p
	old_sentry = sentry

func position_at(lane: int) -> Vector2:
	var t := time/60.0
	var a := phase_offset+lane*PI*0.5+t*(0.38+0.065*lane)
	return Vector2(cos(a)*half_size.x*0.63,sin(a*1.72+lane)*half_size.y*0.65)

func replace_target(lane: int) -> void:
	var target := make("T",position_at(lane),HULL)
	target.seq = lane
	target.cd = 9999 # No gun telegraph or scripted stop. Only the battery fires.
	target.attack = 5
	target.radius = 45


func pilot(u: Unit,_ship: Model) -> void:
	u.p = position_at(u.seq)
	u.v = (u.p-u.prev)*60.0

func hit_unit(u: Unit,point: Vector2,normal: Vector2,rapid: bool,base := Pacts.CANNON,kind := Source.MAIN,
		derived := false,extra := 0.0,imprint := false,muzzle := Vector2.INF) -> bool:
	var hit := super.hit_unit(u,point,normal,rapid,base,kind,derived,extra,imprint,muzzle)
	if hit and kind==Source.MAIN:
		var distance := craft.pos.distance_to(u.p)
		if distance>400: far += 1
		if distance<240: near += 1
	return hit

func kill(u: Unit,derived := false) -> void:
	if u.dead: return
	super.kill(u,derived)
	kills += 1
	# Keep normal death effects, and replace the hull with a distinct object.
	# Spawning here would let a single beam hit an unbounded succession of hulls.

func begin(ship: Model,tick: int,activate: bool,center := Vector2.ZERO,half := Vector2.ZERO) -> void:
	super.begin(ship,tick,activate,center,half)
	if tick<next_attack or tick>deadline-100: return
	next_attack += schedule.randi_range(25,44)
	var kind := schedule.randi_range(0,5)
	var angle := schedule.randf_range(0,TAU)
	var axis := Vector2.from_angle(angle)
	var lead := schedule.randf_range(0.05,0.38)
	var speed := schedule.randf_range(710.0,1040.0)
	var warning := schedule.randi_range(26,48)
	pattern.append([tick,kind,angle,lead,speed,warning])
	var aim := ship.pos+ship.vel*lead
	# Aim is locked at the time of announcement, never retargeted.
	if kind>=4:
		skills_sent += 1
		if kind==4:
			zone("rail",battery,Zone.Shape.RAIL,aim-axis*2400,aim+axis*2400,48,warning,16)
		else:
			zone("disk",battery,Zone.Shape.DISK,aim,aim,185,warning,18)
		return
	# Select the longer side at the arena boundary to avoid point-blank spawns.
	if ship.pos.dot(axis)>0: axis = -axis
	var boundary := half_size-Vector2.ONE*20
	var origin := (ship.pos+axis*700).clamp(-boundary,boundary)
	var dir := origin.direction_to(ship.pos if kind==0 else aim)
	var wings: int = [0,0,2,4][kind]
	for i in range(-wings,wings+1):
		spawn(Kind.DIRECT,origin,dir.rotated(i*0.085)*speed,9,5,146)
		shots_sent += 1

func hurt(amount: float,kind: int,direction: Vector2) -> bool:
	var before := taken
	var outcome := super.hurt(amount,kind,direction)
	# A ram, successful block, invulnerability or fully deferred hit does not
	# increment Duel.taken. Never mix hull contact into the ranged denominator.
	if taken>before:
		match kind:
			Kind.FIELD: skill_hits += 1
			Kind.CONTACT: collisions += 1
			_: shot_hits += 1
	return outcome

func resolve(ship: Model,start: Vector2,trail_contact := Callable()) -> void:
	# No campaign victory when the last hull is killed during this frame.
	left = 1
	super.resolve(ship,start,trail_contact)
	# The clock never resets. Record lethal hits before replacing the practice hull.
	if armor<=0:
		defeats += 1
		armor = pacts.armor
		shield = pacts.shield
		finished = false
		cues.erase("loss")
	if units.size()<TARGETS:
		var lanes := {}
		for u in units: lanes[u.seq] = true
		for lane in TARGETS:
			if not lanes.has(lane): replace_target(lane)

func _next() -> void:
	# Sector calls this when all four hulls fall in the same frame.
	pass
