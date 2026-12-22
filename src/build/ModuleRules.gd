extends RefCounted

const F := preload("res://src/factions/FactionStats.gd")
const Catalog := preload("Modules.gd")
const LANCE_INTERVAL := 5
const PISTON_INTERVAL := 10
const OPENING_HITS := 4

static func well_bonus(p: F, rank: int) -> float:
	var aim := p.active_layers(F.AIM)
	return 0.70+0.012*aim if rank==2 else 0.45+0.008*aim

static func sparks(layers: int, cost: int) -> int:
	return mini(6,1+floori(float(layers)/cost))

static func lance(p: F, rank: int) -> float:
	return Catalog.magnitude(126,rank,p)

static func impact_ratio(rank: int) -> float:
	return 0.75 if rank==2 else 0.50

static func thunder_ratio(rank: int) -> float:
	return 0.70 if rank==2 else 0.45

static func vent_ratio(rank: int) -> float:
	return 1.2 if rank==2 else 0.8

static func opening_charge(rank: int) -> int:
	return 10 if rank==2 else 7

static func link_ratio(rank: int) -> float:
	return 0.70 if rank==2 else 0.50

static func piston_ratio(rank: int) -> float:
	return 6.75 if rank==2 else 4.5

static func anchor_ratio(rank: int) -> float:
	return 3.0 if rank==2 else 2.10

static func ram_fuel(rank: int) -> int:
	return 16 if rank==2 else 10

static func etch_repeats(rank: int) -> int:
	return 6 if rank==2 else 4
