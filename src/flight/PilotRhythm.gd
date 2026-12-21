extends RefCounted

# One draw per interval of live flight. The start tick also identifies its
# draw, so a new pilot can resume mid-interval without replaying the voyage.
enum Grade { REGULAR, ACE, ROOKIE }
const STEP := 6
const DURATION := [10*60,6*60,5*60]
var seed_value: int
var start := 0
var until := -1
var grade := Grade.REGULAR
var bias := 0.0
var slip := 0
var age := 0

static func choose(roll: int) -> Grade:
	if roll<6: return Grade.REGULAR
	return Grade.ACE if roll<9 else Grade.ROOKIE

func _roll(tick: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,tick])
	start = tick
	grade = choose(rng.randi_range(0,9))
	until = start+DURATION[grade]
	bias = 0.0
	slip = 0
	if grade==Grade.REGULAR:
		bias = rng.randf_range(-0.05,0.05)
	elif grade==Grade.ROOKIE:
		bias = rng.randf_range(-0.075,0.075)
		slip = rng.randi_range(0,2)

func sample(ticks: int) -> void:
	if ticks<start: _roll(0)
	elif until<0: _roll(start)
	while ticks>=until: _roll(until)
	age = ticks-start
