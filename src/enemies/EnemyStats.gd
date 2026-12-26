extends RefCounted

# Single source for a hull's intrinsic stats. Team composition, chapter and
# difficulty contracts never edit these rows. The attack value is inherited by
# its summons, then scaled by the individual attack's coefficient.
enum { NAME, HP, DAMAGE, RADIUS, INTERVAL }
const NORMAL := "SCBHTLMV"
const ELITE := "gENpcvsr"
const BOSSES := ["K","J","D","O","A","R","Y"]
# The host and all local boss controllers use the same shell boundaries.
const PHASES := {"K":[0.54],"J":[0.55],"D":[0.67,0.32],"O":[0.68,0.34],
	"A":[0.66,0.31],"R":[0.59,0.26],"Y":[0.64,0.33]}
# At 60 ticks/s. Four beats before the second shell, six before the third.
# The next downbeat belongs to the field even with music disabled. The first
# beat of the loop covers contact (seven ticks) and a harmless release.
const PICKUPS := {
	"K":[0,0,134], "J":[0,0,144], "D":[0,0,129,193], "O":[0,0,128,192],
	"A":[0,0,148,222], "R":[0,0,131,196], "Y":[0,0,126,190],
}

static func pickup(key: String, phase: int) -> int:
	return PICKUPS[key][phase]

static func recovery(key: String) -> int:
	return roundi(pickup(key,2)/4.0)

const ROWS := {
	"S":["扫射弹幕艇",216,11.0,44,214],
	"C":["裂变冲锋舰",188,11.0,48,205],
	"B":["棱盾重巡",255,12.5,65,258],
	"H":["修补辉舰",165,9.0,41,255],
	"T":["焦灼干扰艇",198,10.5,45,242],
	"L":["轨迹灼烧手",226,12.0,45,270],
	"M":["引力布雷艇",360,11.0,49,222],
	"V":["飞梭猎手",207,10.5,39,192],
	"g":["潮汐布雷官 · 精英",492,13.0,61,244],
	"E":["裁网师 · 精英",477,12.0,78,268],
	"N":["驭弹鹦鹉螺 · 精英",488,11.5,79,274],
	"p":["锁喉钳卫 · 精英",510,13.0,66,246],
	"c":["镜巡使 · 精英",418,11.5,57,239],
	"v":["逆潮司帆 · 精英",434,12.0,63,255],
	"s":["穿星哨戒 · 精英",402,14.0,54,226],
	"r":["回声牧者 · 精英",455,11.0,60,248],
	"K":["逐光鳐",2580,10.0,105,0],
	"J":["提灯水母",2490,9.0,122,0],
	"D":["衔尾天龙",2600,10.0,105,0],
	"O":["零时天文钟",2430,8.5,163,0],
	"A":["焚港巨螯",2680,10.5,143,0],
	"R":["鸣弦天琴",2550,9.0,123,0],
	"Y":["双相镜蝶",2420,9.5,108,0]}
# Parts do not count towards wave completion. Detached mines, anchors and
# decoys inherit their caster's attack. Boss parts use the caller's HP share.
const PARTS := {"rank":15,"swarm":14,"orbit":16,"mote":29,"mine":21,"well":25,"orb":23,"pod":32,
	"shade":78,"pearl":39,"scale":62,"bell":56,"pendulum":47,"knot":35,
	"vise":46,"peg":33,"twin":72,"mirror":31,"buoy":31}

# Fixed hulls always use the same two contract multipliers as their
# carrier. A wired mine has more plating than a free-floating charge.
const ATTACHMENTS := {"mote":25,"mine":18,"linked_mine":30,"well":18,
	"orb":25,"knot":34,"mirror":52,"buoy":72}
const POD_SHARE := {"M":0.25,"g":0.18}
# Proportions of a boss at the current bracket.
const PART_SHARE := {"pearl":0.026,"shade":0.055,"scale":0.075,"bell":0.020,
	"pendulum":0.025,"vise":0.054,"peg":0.033,"twin":0.052}
const LIGHT_SHARE := {"scale":0.052}

# Practice hulls share dimensions and damage resolution. Keep them out of
# ROWS, the manifest for the campaign, encounter archive and spectator wire.
const DRILLS := preload("res://src/training/DrillBook.gd").HULLS

static func row(k: String) -> Array:
	return ROWS[k] if k in ROWS else DRILLS[k]

static func main_hull(k: String) -> bool:
	return k in ROWS or k in DRILLS

static func caption(k: String) -> String:
	return row(k)[NAME]

static func radius(k: String) -> float:
	return PARTS[k] if k in PARTS else row(k)[RADIUS]

static func has_cycle(k: String) -> bool:
	return k in ROWS and ROWS[k][INTERVAL]>0
