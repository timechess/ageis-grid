extends "res://src/factions/FactionStats.gd"

# Equipped modifiers. The faction layer never reads plugin IDs.
const Mod := preload("res://src/build/ModuleRules.gd")
const MODIFIERS := ["bridge_rank","shard_rank","lens_rank","spark_cost","fuse_rank","ember_rank"]
var bridge_rank := 0
var shard_rank := 0
var lens_rank := 0
var spark_cost := 0
var fuse_rank := 0
var ember_rank := 0

func etch_limit() -> int:
	return ETCH_LIMIT+(2+2*lens_rank if lens_rank and active(ETCH) else 0)

func mark_multiplier(stacks: int) -> float:
	if not lens_rank or not active(ETCH): return 1.0
	return 1.0+(0.03 if lens_rank==2 else 0.015)*stacks

func snapshot() -> RefCounted:
	var result: RefCounted = get_script().new()
	result.cannon_bonus = cannon_bonus
	result.hull_bonus = hull_bonus
	result.honor_mask = honor_mask
	result.pieces = pieces.duplicate()
	result.promoted = promoted
	result.lock_layers = lock_layers
	for key: String in MODIFIERS: result.set(key,get(key))
	result.layers = layers.duplicate()
	result.rng.seed = rng.seed
	result.rng.state = rng.state
	result.compile_stats()
	return result

static func heat_threshold(rank: int) -> float:
	return 0.25 if rank==2 else (0.50 if rank==1 else 0.75)

func redline(fraction: float) -> float:
	return heat_power(fraction,heat_threshold(fuse_rank)) if active(HEAT) else 0.0

func bridge_stacks() -> int:
	return active_layers(COOL)+active_layers(FUEL) if bridge_rank else 0

func bridge_power() -> float:
	return bridge_stacks()*(0.012 if bridge_rank==2 else 0.008)

func bridge_rate() -> float:
	return bridge_stacks()*(0.008 if bridge_rank==2 else 0.005)

func fire_rate(rapid: bool, power := 0.0) -> float:
	return super.fire_rate(rapid,power)+(bridge_rate() if rapid else 0.0)

func shot(rapid: bool, power := 0.0) -> float:
	return super.shot(rapid,power)+(base*bridge_power() if rapid else 0.0)

# The shard pays once per direct contact, after momentum and chain bonuses.
func ram(value: float, strike_scale := 1.0) -> float:
	var raw := ram_base(value)
	if raw<=0: return 0.0
	var extra_hit := 0.0
	if shard_rank:
		extra_hit = shield*(0.35 if shard_rank==2 else 0.25)+layers[RAM]*(1.5 if shard_rank==2 else 1.0)
	return raw*strike_scale+extra_hit

func sparks(hot: bool) -> int:
	if not hot or not spark_cost or not active(HEAT): return 0
	return Mod.sparks(layers[HEAT],spark_cost)
