extends RefCounted

# A virtual mouse and four held buttons. Only Game interprets edges, aims,
# moves the ship, fires, charges or spends a resource.
const Brain := preload("PilotBrain.gd")
const Sight := Brain.Sight
const Run := Brain.Run
const Rhythm := preload("PilotRhythm.gd")
const BEAT := Rhythm.STEP
const DELAY := BEAT*2
const MAX_TRAVEL := 50.0
const MAX_TURN := PI/12.0
const VIEW := Vector2(1920,1080)
enum PilotKey { MOVE = 1, DASH = 2, FIRE = 4, PULSE = 8 }
var brain := Brain.new()
var rhythm := Rhythm.new()
var cursor: Vector2
var held := 0
var down := 0
var sampled := -999
var decided := -999
var seen := -999
var observations: Array[Sight] = []
var history: Array[Dictionary] = []
var course := Vector2.RIGHT
var decision_pivot: Vector2
var active := false

func _init(run: Run,tune: Dictionary,start: Vector2) -> void:
	rhythm.seed_value = run.stock_rng.seed if run.cooperative else run.run_id.hash()
	rhythm.start = run.pilot_since
	brain.setup(run,tune)
	cursor = start

func release() -> void:
	held = 0
	down = 0
	active = false
	observations.clear()
	history.clear()
	sampled = -999
	decided = -999

# Called from the render loop, never once per physics catch-up step.
func observe(sector: Sight.Sector,ship: Brain.Model,frame: int,urgent := false) -> void:
	if frame-sampled<BEAT: return
	var view := Sight.new()
	view.sample(sector,ship,frame,null if observations.is_empty() else observations.back())
	view.urgent = urgent
	observations.append(view)
	if observations.size()>5: observations.pop_front()
	sampled = frame

func _think(frame: int,pivot: Vector2,sector: Sight.Sector) -> int:
	var view: Sight
	var wait := DELAY+BEAT if rhythm.grade==Rhythm.Grade.ROOKIE else DELAY
	for entry in observations:
		if entry.frame<=frame-wait: view = entry
	if not view or frame-view.frame>DELAY+BEAT*3:
		active = false
		return 0
	# A forecast belongs to this decision only. Evaluate its trajectories
	# at the physics tick, even when the video frame arrived late.
	if rhythm.grade==Rhythm.Grade.ACE and sector.craft and not sector.intro:
		view = Sight.new()
		view.sample(sector,sector.craft,frame,null,true)
		view.urgent = observations.back().urgent
	# Read our last displayed gauges without giving the pilot a newer target.
	var gauges := view if view.precise else observations.back() as Sight
	brain.decide(view,frame,history,cursor-pivot,rhythm,gauges)
	seen = view.frame
	active = true
	course = brain.direction
	var keys := 0
	if brain.throttle: keys |= PilotKey.MOVE
	if brain.trigger: keys |= PilotKey.FIRE
	if brain.ignite: keys |= PilotKey.DASH
	if brain.pulse: keys |= PilotKey.PULSE
	return keys

# Limit intentional rotation about the visible bow as well as pixel speed.
# With the ship itself in motion a stationary mouse can change bearing.
func _move_mouse(viewport: Vector2,pivot: Vector2) -> void:
	var scale := minf(viewport.x/VIEW.x,viewport.y/VIEW.y)
	var offset := cursor-pivot
	var requested := course
	if offset.length_squared()>1:
		var theta := offset.angle_to(course)
		requested = offset.normalized().rotated(clampf(theta,-MAX_TURN,MAX_TURN))
	var dest := pivot+requested*(205.0*scale)
	var limit := viewport-Vector2.ONE
	var step := cursor.move_toward(dest.clamp(Vector2.ZERO,limit),MAX_TRAVEL*scale)
	var from := cursor-pivot
	var to := step-pivot
	if from.length_squared()>1 and absf(from.angle_to(to))>MAX_TURN:
		var angle := signf(from.angle_to(to))*(MAX_TURN-0.0001)
		# Never cut the corner through the centre to reverse instantly.
		var arc := from.rotated(angle).normalized()*maxf(to.length(),minf(from.length(),80*scale))
		step = cursor.move_toward(pivot+arc,MAX_TRAVEL*scale)
		if step!=step.clamp(Vector2.ZERO,limit): step = cursor
	cursor = step.clamp(Vector2.ZERO,limit)

func step(frame: int,viewport: Vector2,zoom: float,pivot: Vector2,ticks: int,sector: Sight.Sector) -> void:
	var before := held
	rhythm.sample(ticks)
	if frame-decided>=BEAT:
		decision_pivot = pivot
		held = _think(frame,pivot,sector)
		decided = frame
	down = held & ~before
	if not active: return
	if frame>decided and rhythm.grade==Rhythm.Grade.ACE and brain.target and brain.choice in ["gun","pursue"]:
		var muzzle := brain.route.origin+(pivot-decision_pivot)/zoom
		course = brain.lead(muzzle,brain.route.delay+(frame-decided)/60.0)
	_move_mouse(viewport,pivot)
	var input_dir := pivot.direction_to(cursor)
	history.append({"frame":frame,"dir":input_dir,"move":bool(held & PilotKey.MOVE),
		"dash":bool(held & PilotKey.DASH),"ignite":bool(down & PilotKey.DASH)})
	if history.size()>DELAY+3*BEAT: history.pop_front()
