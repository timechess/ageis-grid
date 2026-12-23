extends RefCounted

# Choose a multi-beat weapon cycle from the pilot's own equipment and meters.
# A changed pilot can recover the phase from the ship, including a half-finished vent.
const Sight := preload("PilotSight.gd")
const Goal := Sight.Goal
const Trait := Sight.Trait
const Rhythm := preload("PilotRhythm.gd")
const P := Sight.Sector.Pacts
enum Phase { AIM, BUILD_HEAT, ANNEAL, RESTART, REDLINE, BEAM, STREAK, VOLLEY }
var phase := Phase.AIM
var last_aim := -999
var last_grade := -1
var deadline := -1

func begin(grade: int, frame: int) -> bool:
	var changed := grade!=last_grade
	if changed or frame>deadline:
		last_aim = -999
		phase = Phase.AIM
	last_grade = grade
	deadline = frame+Rhythm.STEP*2
	return changed

func plan(v: Sight,pact: P,traits: Dictionary,safe: bool,last_enemy: bool) -> void:
	phase = Phase.AIM
	if last_grade==Rhythm.Grade.ROOKIE or v.intro or v.locked or v.rapid or v.full_heat: return
	if v.laser:
		phase = Phase.BEAM
		return
	var ace := last_grade==Rhythm.Grade.ACE
	if ace and v.follow_up and (v.urgent or last_enemy):
		phase = Phase.VOLLEY
		return
	if v.urgent or last_enemy: return
	var fraction := 1.0-v.cool/v.heat_max
	# Committing to 85/68 is expensive: only accept a real lock if the
	# ship can restart quickly and we have somewhere to coast.
	var restart := traits.has(Trait.FAST_RESTART) and (
			traits.has(Trait.PIERCE) or v.wants(Goal.RECOVERY_SHOT))
	if restart and ace and v.armor+v.shield>50 and not v.first_after_lock:
		if safe:
			# Once the first recovery paid out, spend time in the hot band.
			# Repeated locks would starve overdrive, hot drifts and deep cooling.
			phase = Phase.REDLINE if v.recovered and v.wants(Goal.DEEP_COOL) else Phase.RESTART
		return
	if ace and v.wants(Goal.HOT_COMBO) and not pact.active(P.HEAT) and not v.heat_cycle:
		# Heat up on the way into a burst. Protect the actual streak.
		phase = Phase.STREAK
		return
	# Without a beam or discharge payoff, only force the first purely
	# economic cycle. Earn the rest during natural breaks in fire.
	if v.anneal or v.organ or (v.wants(Goal.COOL) and (not v.cooled_once or v.wants(Goal.FIRE))):
		if v.cooling or (v.organ and v.organ_warm and not v.anneal and not v.wants(Goal.COOL)):
			phase = Phase.ANNEAL
		elif fraction<0.9 and (ace or fraction>0.35):
			phase = Phase.BUILD_HEAT
	elif ace and v.follow_up:
		phase = Phase.VOLLEY

# The usual firing solution remains in charge of critical first shots and
# closeouts. Transfer a little accuracy into heat when a cycle can pay it back.
func keep_firing(frame: int,aimed: bool,v: Sight) -> bool:
	if aimed: last_aim = frame
	var ace := last_grade==Rhythm.Grade.ACE
	if phase==Phase.RESTART:
		if v.wants(Goal.RECOVERY_SHOT): return true
		return frame-last_aim<=18
	if phase==Phase.BUILD_HEAT:
		if ace and (v.anneal or v.wants(Goal.HOT_WRAP)): return true
		return frame-last_aim<=(12 if ace else 6)
	return aimed
