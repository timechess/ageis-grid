extends RefCounted

const F := preload("res://src/factions/FactionStats.gd")
const Catalog := preload("Modules.gd")
const LANCE_INTERVAL := 5

static func well_bonus(p: F, rank: int) -> float:
	var aim := p.active_layers(F.AIM)
	return 0.70+0.012*aim if rank==2 else 0.45+0.008*aim

static func sparks(layers: int, cost: int) -> int:
	return mini(6,1+floori(float(layers)/cost))

static func lance(p: F, rank: int) -> float:
	return Catalog.magnitude(126,rank,p)
