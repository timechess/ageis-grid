extends RefCounted

# Each interception has a fixed path at the time of the warning. Damage
# is resolved by the same zone as the telegraph, and killing its source
# cancels it. No fresh tracking between the warning and the strike.
const Unit := preload("FleetUnit.gd")
const Ship := preload("res://src/flight/FlightModel.gd")
const Zone := preload("res://src/combat/ThreatZone.gd")

static func chain(d: Variant, parent: Unit, ship: Ship, pods: Array[Unit]) -> void:
	var axis := ship.vel.normalized() if ship.vel.length()>190 else ship.heading
	if axis.is_zero_approx(): axis = Vector2.RIGHT
	# Alternate between cutting across the drift and catching a straight dash.
	if (parent.seq>>1)%2==0: axis = axis.orthogonal()
	var limit: Vector2 = d.half_size-Vector2(96,96)
	var aim := (ship.pos+ship.vel.limit_length(710)*0.82).clamp(-limit,limit)
	var first: Unit
	for i in 2:
		var target := (aim+axis*(360 if i else -360)).clamp(-limit,limit)
		var m: Unit = d.attachment("mine",pods[i].p,parent)
		m.seq = 1
		m.solid = false # Only the armed wire deals damage. Both ends remain targetable.
		m.home = target
		# Ease the mine into the displayed socket in exactly 54 physics ticks.
		m.v = (target-m.p)/54.0
		if i==0:
			first = m
		else:
			var wire: Zone = d.zone("wire",first,Zone.Shape.RAIL,first.home,m.home,20,89,63)
			wire.anchor = m
			wire.hurt_scale = 1.35
	d.cue_at("laser",parent.p)

static func deploy(m: Unit) -> bool:
	if m.k!="mine" or m.seq!=1: return false
	if m.age<54: m.p += m.v
	else: m.p = m.home
	if m.age>=175: m.hp = 0
	return true

# A successful teleport zips the seam between the old and new positions.
# Intercepting the landing cancels both the move and the seam.
static func seam(d: Variant, caster: Unit, start: Vector2) -> void:
	if start.distance_squared_to(caster.p)<320*320: return
	var z: Zone = d.zone("seam",caster,Zone.Shape.RAIL,start,caster.p,22,58,28)
	z.hurt_scale = 1.2
	d.cue_at("laser",caster.p)

# Ranged pressure on the guard's face triggers an incoming counter-ring.
# The rear gap points in the same direction as its unarmoured side.
static func counter(d: Variant, guard: Unit) -> void:
	var z: Zone = d.zone("recoil",guard,Zone.Shape.RIPPLE,guard.p,-guard.face,14,64,78)
	z.breach = 1.12
	z.reach = 1120
	z.hurt_scale = 1.18
	d.cue_at("warn",guard.p)
