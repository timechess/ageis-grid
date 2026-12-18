extends RefCounted

# Events with the same source share one clock. Rewards never call damage,
# so a VFX, a damage echo or a pickup cannot be mistaken for a new direct hit.
const Run := preload("res://src/campaign/DockRun.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const P := Run.P
const Tracking := 90
var r: Run
var lab: Node2D
var now: int:
	get: return lab.tick
var launch_until := -1
var sample_at := -1
var sample_origin := Vector2.ZERO
var sample_ready := 0
var heated := false
var cycle := 0
var hot_ticks := 0
var hot_hit := false
var target: Unit
var lock_at := -1
var lock_end := -1
var lock_ticks := 0
var probing := {}
var decoded := {}
var pair_at := {}
var seals: Array[Dictionary] = []
var entrance := Vector2.ZERO

func _init(host: Node2D,run: Run) -> void:
	lab = host
	r = run

func enabled(n: int) -> bool:
	return not r.endless and r.has(n) and r.uses.get(n,0)<Run.DATA[n].cap

func earn(n: int,pos := Vector2.INF,axis := Vector2.ZERO) -> bool:
	if not enabled(n): return false
	var prior := int(r.gains.get(n,0))
	r.award(n)
	if r.gains.get(n,0)<=prior: return false
	if seals.size()>=10: seals.pop_front()
	seals.append({"id":n,"tick":now,"pos":pos,"axis":axis})
	return true

func ignite(shielded: bool) -> void:
	launch_until = now+24 if shielded and not r.p.active(P.RAM) else -1

func dodge(parry: bool,point: Vector2) -> void:
	if launch_until>=0 and now<launch_until:
		earn(32,point)
		launch_until = -1
	if parry or not enabled(45) or lab.duel.shield<=0 or now<sample_ready or sample_at>=0: return
	sample_origin = point
	sample_at = now+60

func damaged(retained: bool) -> void:
	sample_at = -1
	if retained: _sample()

func _sample() -> void:
	if now>=sample_ready and earn(45): sample_ready = now+Run.DATA[45].cd

func fire_clock(hot: bool,firing: bool) -> void:
	if not enabled(46): return
	if not hot:
		if heated: cycle += 1
		heated = false
		hot_ticks = 0
		hot_hit = false
		return
	heated = true
	if firing: hot_ticks = mini(120,hot_ticks+1)
	_release_chain()

func overdrive_hit(info: Dictionary) -> void:
	if not heated or not info.get("hot",false) or info.get("cycle",-1)!=cycle: return
	hot_hit = true
	_release_chain()

func _release_chain() -> void:
	if hot_ticks==120 and hot_hit:
		earn(46)
		hot_ticks = 0
		hot_hit = false

func track(u: Unit) -> void:
	if not enabled(49): return
	_follow()
	if u.hp<=0 or u.guard or not u.vulnerable:
		target = null
		return
	if u!=target: lock_ticks = 0
	target = u
	lock_at = now
	lock_end = now+Tracking

func _follow() -> void:
	if not target: return
	if target.hp<=0 or target.guard or not target.vulnerable or not enabled(49):
		target = null
		return
	lock_ticks += mini(now,lock_end)-lock_at
	lock_at = now
	if lock_ticks>=120:
		lock_ticks -= 120
		earn(49,target.p)
	if now>=lock_end: target = null

func etched(u: Unit) -> void:
	if not enabled(43) or u.etch.stacks<6 or not lab.sector._main(u): return
	var id := u.get_instance_id()
	var count := 2 if u.etch.stacks>=10 else 1
	var old := int(probing.get(id,0))
	if count<=old: return
	probing[id] = count
	for i in range(old,count): earn(43,u.p,Vector2.RIGHT*(i+1))

func decode(u: Unit) -> void:
	if not enabled(65) or u.etch.stacks<=0 or not lab.sector._main(u): return
	var id := u.get_instance_id()
	if decoded.has(id): return
	decoded[id] = true
	earn(65,u.p)

func change_target(previous: Unit,current: Unit) -> void:
	if not enabled(77) or not previous or previous==current or previous.hp<=0: return
	if previous.etch.stacks<2 or current.etch.stacks<2: return
	var a := previous.get_instance_id()
	var b := current.get_instance_id()
	var key := "%d/%d"%[mini(a,b),maxi(a,b)]
	if now<int(pair_at.get(key,0)): return
	pair_at[key] = now+180
	earn(77,current.p,current.p.direction_to(previous.p))

func step() -> void:
	if sample_at>=0 and now>=sample_at:
		sample_at = -1
		_sample()
	_follow()
	while not seals.is_empty() and seals[0].tick+24<=now: seals.pop_front()
