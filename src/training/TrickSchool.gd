extends RefCounted
const D := preload("res://src/combat/Duel.gd")
const P := preload("res://src/build/Pacts.gd")
const R := Vector2.RIGHT
const Z := Vector2.ZERO
const RAM_GATE := 196.0
const NEXT_DISTANCE := 400.0
const GOALS := ["完美漂移","尾迹聚爆","精准冲撞","定向弹射"]
const TIPS := [
	"蓄势时继续急转，达标立即触发完美漂移。",
	"焰流从舰尾喷出。",
	"舰心进金圈时点火。",
	"撞中后松开 {dash}，0.6 秒内再次点火。"
]
const NOTES := [
	"0.2 秒内，瞄准转过 70°，航向改变 24°。",
	"聚爆追加 240% 尾迹伤害。",
	"点火后 0.15 秒内撞中，额外回盾并清除正面近处的普通弹。",
	"同一艘也能连撞，最多 5 段。"
]
var moved := false
var finish := -1

func setup(l: Variant, comet := false) -> void:
	var d: D = l.duel
	d.dummy = true
	d.sentry = Vector2(390,185)
	l.ship.pos = Vector2(-350,0)
	var p := d.pacts
	match l.lesson:
		4:
			d.single_hull = false
			if comet:
				p.pieces[P.FLAME] = P.FIRST[P.FLAME]
				d.sentry = Vector2(135,260)
			else: d.sentry = Vector2(0,-5000)
		5:
			p.pieces[P.FLAME] = P.SECOND[P.FLAME]
			l.ship.pos = R*35
			d.sentry = -R*325 if l.demo else Vector2(-235,225)
		6,7:
			p.pieces[P.RAM] = P.SECOND[P.RAM]
			d.sentry = R*115
			if l.lesson==6: d.spawn(D.Kind.DIRECT,Vector2(229,0),Vector2.LEFT*300,8,3,150)
	d.old_sentry = d.sentry
	p.compile_stats()
	d.equip(p)
	if l.lesson>=6: d.shield = p.shield*0.65
	l.ship.equip(p)

# The scripted approach rebounds 13.60 units in the remainder of the
# contact tick. PilotChecks compares this mark to the actual target.
# No prediction is made for arbitrary approaches in free practice.
static func preview(first: Vector2) -> Vector2:
	const DEMO_RECOIL := 13.60
	return first-R*(D.BODY+D.RAM_RADIUS+NEXT_DISTANCE+DEMO_RECOIL)

func after(l: Variant) -> void:
	var d: D = l.duel
	if finish<0 and passed(l): finish = l.tick
	if l.lesson==7 and not moved and d.style.counts.has("精准冲撞"):
		moved = true
		d.contact_id = 1
		d.sentry = l.ship.pos-R*NEXT_DISTANCE
		d.old_sentry = d.sentry

func passed(l: Variant) -> bool:
	var s: Variant = l.duel.style
	if l.lesson==7: return s.counts.has("定向弹射") and s.counts.has("连续弹射")
	return s.counts.has(GOALS[l.lesson-4])

func play(l: Variant) -> void:
	var f: int = l.tick
	var s: Variant = l.duel.style
	var drive := Vector2.UP
	var push := false
	var held := false
	var pointer := R
	match l.lesson:
		4:
			if f>=33:
				pointer = Vector2.UP
				push = f==33
				held = f<37
				drive = Z
		5:
			drive = Z
			pointer = l.duel.sentry.direction_to(l.ship.pos)
			push = f==0
		6,7:
			var dist: float = l.ship.pos.distance_to(l.duel.sentry)
			if moved:
				pointer = -R
				drive = Z
				push = s.now-s.last_ram==12
				held = s.now-s.last_ram>=12
			elif dist<=RAM_GATE:
				push = s.ignition<0
				held = true
	l.advance(drive,pointer,false,pointer if push else Z,held)
