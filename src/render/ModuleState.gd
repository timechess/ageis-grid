extends RefCounted

# Small screen-only instruments that cannot be reconstructed from ship
# motion (e.g. a partial magazine on a spectator joining halfway through).
# Slots use bytes so the whole bank takes less space than a single ray.
const P := preload("res://src/build/Pacts.gd")
enum {
	ECHO, COMET, MOON, WELL, SPARKS, SPARK_AGE, WING, STAR, WING_LEFT, WING_AGE,
	WING_SHOT, LOCK_GRADE, LOCK_LEFT, OPENING, WINDOW, SAND, SAND_LEFT, CROWN,
	FUEL, COOLING, BRIDGE, BRIDGE_GRADE, STRING, OWED, ORGAN, FLOAT_VALVE, LENS,
	VULNERABLE, INK_GRADE, EMBER, SIGHT, ROCKET, GUIDE, TURBINE, BUBBLE, BUOY,
	ECHO_LEFT, COMET_GRADE, SAND_GRADE, LOCK_DURATION, BRIDGE_AGE, DIAL_WINDOW, BILL_LEVEL, BILL_GRADE, SIZE,
}
const MAXIMA := [4,240,2,240,8,12,2,144,180,190,20,2,186,5,100,9,140,2,
	20,20,240,2,100,100,6,7,6,240,2,2,4,10,4,240,2,2,180,2,2,186,18,240,100,2]

static func blank() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SIZE)
	return data

static func valid(data: PackedByteArray) -> bool:
	if data.size()!=SIZE: return false
	for i in SIZE:
		if data[i]>MAXIMA[i]: return false
	return true

static func sample(fx: Variant) -> PackedByteArray:
	var data := blank()
	var now: int = fx.now
	var r: Variant = fx.r
	var p: P = fx.p
	var g: Variant = fx.guns
	var f: Variant = fx.flight
	var t: Variant = fx.terminal
	if g.echo_end>now and r.effect_enabled(41):
		data[ECHO] = g.echo_power
		data[ECHO_LEFT] = clampi(g.echo_end-now,0,180)
	data[COMET] = clampi(g.comet_end-now,0,240)
	if data[COMET]: data[COMET_GRADE] = r.quality(35)
	if p.active(P.FOLD) and r.has(51):
		data[MOON] = r.quality(51)
		data[WELL] = mini(240,p.active_layers(P.AIM))
	if p.spark_cost and fx.ship.overloaded():
		data[SPARKS] = p.sparks(true)
		data[SPARK_AGE] = clampi(now-fx.heat.last_sparks,0,12)
	if r.has(74):
		data[WING] = r.quality(74)
		data[STAR] = clampi(g.stars*48+g.star_ticks,0,144)
		data[WING_LEFT] = clampi(g.wing_end-now,0,180)
		data[WING_AGE] = clampi(now-g.wing_start,0,190)
		data[WING_SHOT] = clampi(now-g.wing_shot,0,20)
		data[TURBINE] = mini(240,p.active_layers(P.VOLLEY))
	if fx.ship.locked and r.has(92):
		data[LOCK_GRADE] = r.quality(92)
		data[LOCK_DURATION] = clampi(fx.ship.lock_steps,1,186)
		data[LOCK_LEFT] = clampi(fx.ship.lock_steps-fx.ship.quiet,0,186)
	if r.has(103) and fx.lab.sector and not fx.lab.sector.intro and fx.lab.sector.battle<=300:
		data[OPENING] = 1+f.opening_hits
		data[WINDOW] = clampi(ceili((300-fx.lab.sector.battle)/3.0),0,100)
	if f.sand and f.sand_end>now:
		data[SAND] = f.sand
		data[SAND_GRADE] = r.quality(115)
		data[SAND_LEFT] = clampi(ceili((f.sand_end-now)/3.0),0,140)
	if fx.heat.arc>now: data[CROWN] = r.quality(86)
	if now<fx.wheel_at+28:
		data[FUEL] = clampi(ceili(fx.wheel_fuel),0,20)
		data[COOLING] = clampi(ceili(fx.wheel_cooling),0,20)
	if fx.ship.bridge_active:
		data[BRIDGE] = mini(240,p.bridge_stacks())
		data[BRIDGE_GRADE] = p.bridge_rank
		data[BRIDGE_AGE] = clampi(fx.now-fx.bridge_at,0,18)
	if f.deferred>0:
		data[STRING] = clampi(ceili(f.deferred),1,100)
		data[OWED] = clampi(roundi(100*f.balance_due()/f.deferred),0,100)
	if t.organ_until>now: data[ORGAN] = t.organ_rounds
	if r.has(169) and p.active(P.FOLD):
		data[FLOAT_VALVE] = 1+clampi(floori(t.shield_cash),0,6)
	data[LENS] = p.etch_limit()-P.ETCH_LIMIT
	if r.has(88):
		if fx.dial_mode: data[DIAL_WINDOW] = clampi(241-fx.pulse_age,0,240)
		data[VULNERABLE] = mini(240,p.active_layers(P.VOLLEY))
		data[INK_GRADE] = r.quality(88)
	if p.active(P.FLAME): data[EMBER] = p.ember_rank
	if r.has(146) and p.active(P.AIM): data[SIGHT] = 1+clampi(int(r.progress.get("146:",0)),0,3)
	if r.has(147) and p.active(P.VOLLEY): data[ROCKET] = 1+clampi(int(r.progress.get("147:",0)),0,9)
	if f.owed>0:
		# Each outstanding stub represents one third of the original bill.
		# The fill of the remaining stubs must not shrink when a neighbour clears.
		data[BILL_LEVEL] = clampi(roundi(10.*f.owed/maxi(1,3-f.receipts)),1,100)
		data[BILL_GRADE] = r.quality(119)
	if fx.exhaust.guide_end>now:
		data[GUIDE] = (2 if now>=fx.exhaust.assign_at else 1)+(2 if r.quality(120)==2 else 0)
	if f.bubble_until>now: data[BUBBLE] = r.quality(109)
	if not f.bubbles.is_empty(): data[BUOY] = r.quality(112)
	return data
