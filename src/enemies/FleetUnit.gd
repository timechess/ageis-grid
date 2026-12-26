extends RefCounted

const Duel := preload("res://src/combat/Duel.gd")
const HeatLoad := Duel.HeatLoad
const Pacts := Duel.Pacts

var scorch := HeatLoad.new()
var etch := Pacts.Etching.new()
var k: String
var p: Vector2
var prev: Vector2
var v := Vector2.ZERO
var face := Vector2.LEFT
var home: Vector2
var hp: int
var fleet_id := 0 # Only cooperative main hulls have an identity across battlefields.
var part_slot := -1 # Shared boss socket, independent of this lane’s fleet IDs.
var prize := 0
var attack := 0.0
var fraction := 0.0
var entry_delay := 0
var wait_for_gap := false
var cap: int
var radius: float
var parent: RefCounted
var offset: Vector2
var cd := 0
var seq := 0
var flash := 0
var guard := 0
var load := 0
var age := 0
var trail_cd := 0
var colony_ready_at := 0 # Shared by trail and jet hits on this unit, even across mark resets.
var ray := 0
var lock := Vector2.ZERO
var link: RefCounted
var spin := 0.0
var flank := 1
var jump := 0
var exit_point := Vector2.ZERO
var dead := false
# A parent contributes to the formation HP budget. An owner is a temporary
# encounter object, removed with its caster and never counted as wave HP.
var owner: RefCounted
var solid := true
var vulnerable := true
var exposed := 0
var disruption := 0
var stunned_until := -1
var alarm := 0
var weak := false
var joint := -1
var heading := 0.0
var seen_hp := 0
var recoil := 0.0
var hit_tint := 0
var wind := Vector2.ZERO

# Teleports also reset prev. Rendering may sample the span without ever
# changing the world points used by continuous collisions.
func at(weight: float) -> Vector2:
	return prev.lerp(p,weight)
