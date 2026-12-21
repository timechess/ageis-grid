extends RefCounted

# Collision and HUD share the outer shield radius, even when depleted.
const HIT_RADIUS := 52.0
# Keep the old reach for an intentional shielded ram only.
const RAM_RADIUS := 58.0

# Two independent profiles. C favours longer glides, D adds active control only.
const LIMITS := {
	"speed":[480,1200,10], "accel":[800,2300,50], "brake":[1.0,2.6,0.1],
	"lateral":[0.0,3.0,0.1], "turn":[180,900,15], "impulse":[180,500,10],
	"boost_accel":[900,2600,50], "trail":[0.15,1.1,0.05], "glow":[0.3,1.8,0.05]
}
const BASE := {
	"speed":800.0, "accel":1550.0, "brake":1.8, "lateral":0.85,
	"linear":0.32, "quadratic":0.00036, "aux":1.0,
	"turn":600.0, "angular":5400.0, "impulse":340.0,
	"boost_accel":2050.0, "boost_speed":1370.0,
	"trail":0.76, "glow":1.0, "recoil":true, "lead":true, "gimbal":true, "zoom":0.85, "wide_view":true,
	"kick":true, "hitstop":true
}

# The centre enters half a nose before the boundary. A deeper landing
# keeps a small correction from immediately sending the pilot back.
const ENTRY := 24.0
const EXIT := 40.0

static func flight_span(arena: Vector2) -> Vector2:
	return arena-Vector2.ONE*(ENTRY+EXIT)

static func crossing(at: Vector2, velocity: Vector2, arena: Vector2) -> Vector2:
	var jump := Vector2.ZERO
	for axis in 2:
		var gap := arena[axis]*0.5-absf(at[axis])
		if gap>ENTRY: continue
		var side := signf(at[axis])
		# Near-tangent flight can skim the rim. Never fold a retreating
		# ship just because a turn or an impact left it inside this band.
		var outward := velocity[axis]*side
		if gap<=0 or outward>maxf(gap*float(BASE.linear),velocity.length()*0.06):
			jump[axis] = side*(arena[axis]-ENTRY-EXIT)
	return jump

static func profile(index: int) -> Dictionary:
	var settings := BASE.duplicate()
	if index==1:
		settings.brake = 2.2
		settings.lateral = 2.2
	return settings
