extends RefCounted
const D := preload("res://src/combat/Duel.gd")
const P := preload("res://src/build/Pacts.gd")
const R := Vector2.RIGHT
const Z := Vector2.ZERO
const RAM_GATE := 196.0
const NEXT_DISTANCE := 400.0
const GOALS := ["完美漂移","尾迹聚爆","精准冲撞","定向弹射"]
const TIPS := [
	"鼠标朝右，按住 {move_up} 加速至 400。迅速向上转，转向时按 {dash}。",
	"橙靶在左。鼠标朝右，轻点一次 {dash}，让舰尾的焰流连续命中。",
	"破阵舰团已激活。瞄准橙靶，按住 {move_up} 接近，舰心进入金圈时轻点 {dash}。",
	"先精准撞中右靶。松开 {dash}，瞄准左侧新靶，在 0.6 秒内再按一次 {dash}。"
]
const NOTES := [
	"0.2 秒内瞄准方向转过至少 70°，航向改变至少 24°。完美漂移会回复燃料。",
	"同一目标在 1.6 秒内被焰流击中 4 次，聚爆额外造成 2.4 倍尾迹伤害。",
	"点火后 0.15 秒内撞中即为精准冲撞。先激活破阵舰团，并保留护盾。",
	"第二次撞击计入连段。同一个目标也能连撞，最多计 5 段。"
]
var moved := false
var finish := -1

func setup(l: Variant) -> void:
	var d: D = l.duel
	d.dummy = true
	d.sentry = Vector2(390,185)
	l.ship.pos = Vector2(-350,0)
	var p := d.pacts
	match l.lesson:
		4:
			d.single_hull = false
			d.sentry = Vector2(0,-5000)
		5:
			p.pieces[P.FLAME] = P.SECOND[P.FLAME]
			l.ship.pos = R*35
			d.sentry = -R*325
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
