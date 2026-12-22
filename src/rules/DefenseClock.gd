extends RefCounted

const LOSS_CAP := 10
const BATTLE_MS := 120000
const BOSS_MS := 180000

# The clock includes reserve time. Spend a point only at the *end* of
# each extra second. Snapshots, reconnects and local replays use one rule.
static func regular_ms(left: int, reserve: int) -> int:
	return clampi(left-reserve*1000,0,BOSS_MS)

static func strength(left: int, reserve: int) -> int:
	return clampi(ceili(left/1000.0),0,reserve)
