@tool
extends Node2D

const MUZZLE := Vector2(14.5, -17.5)
const NOZZLE := Vector2(8.5, 32.0)

const COL_HULL_BASE    := Color("#0E1D2B", 0.96)
const COL_HULL_PANEL   := Color("#0A1520", 0.96)
const COL_HULL_LINE    := Color("#8EB1C7")
const COL_HULL_SUBLINE := Color("#5A7E96", 0.72)

const COL_CORE_CYAN    := Color("#00E5FF")
const COL_CORE_BRIGHT  := Color("#A8FAFF")
const COL_CORE_FILL    := Color("#0A3649", 0.95)
const COL_COCKPIT_FILL := Color("#12394C", 0.92)

const COL_DASH_OUTER   := Color("#2EE59D")
const COL_DASH_CORE    := Color("#D8FFF4")

var _time := 0.0
var _flash := 0.0
var cached_hull: Sprite2D
var dashing := false:
	set(value):
		if dashing == value: return
		dashing = value
		queue_redraw()

func flash_muzzles() -> void:
	_flash = 0.05
	queue_redraw()

func _process(delta: float) -> void:
	if not dashing and _flash <= 0.0: return
	_time += delta
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()

func _draw() -> void:
	if dashing: _draw_vector_dash_vfx()
	if cached_hull:
		cached_hull.frame = 1 if _flash>0 else 0
		return
	_draw_starship_body()
	if _flash > 0.0: _draw_muzzle_flashes()

func _draw_starship_body() -> void:
	# --- 1. 双联尾部喷口（独立梯形，位于 R=36px 内环之内） ---
	for s: float in [-1.0, 1.0]:
		var cx := s * NOZZLE.x
		var nozzle := PackedVector2Array([
			Vector2(cx - 3.2, 26.5),
			Vector2(cx + 3.2, 26.5),
			Vector2(cx + 5.2, 32.0),
			Vector2(cx - 5.2, 32.0),
		])
		draw_colored_polygon(nozzle, COL_HULL_PANEL)
		_draw_closed_poly(nozzle, COL_HULL_LINE, 1.6)
		# 喷口内部微小发光排气缝
		draw_line(Vector2(cx - 2.6, 30.8), Vector2(cx + 2.6, 30.8), Color(COL_CORE_CYAN, 0.45), 1.0, true)

	# --- 2. 对称后掠棱翼（翼尖延伸至 R≈43.8px，与外弧齐平） ---
	for s: float in [-1.0, 1.0]:
		# 主翼外轮廓
		var wing := PackedVector2Array([
			Vector2(s * 12.0, -13.0), # 翼根前缘
			Vector2(s * 24.5,  -0.5), # 前缘折角
			Vector2(s * 39.5,  13.5), # 外翼尖前角
			Vector2(s * 36.5,  24.5), # 外翼尖后角
			Vector2(s * 13.0,  15.0), # 后缘内收缺口
		])
		draw_colored_polygon(wing, COL_HULL_BASE)
		_draw_closed_poly(wing, COL_HULL_LINE, 1.8)

		# 机翼内嵌装甲板（制造机械分层质感）
		var wing_inset := PackedVector2Array([
			Vector2(s * 16.0, -3.5),
			Vector2(s * 34.5, 13.5),
			Vector2(s * 32.5, 19.5),
			Vector2(s * 16.0, 11.5),
		])
		draw_colored_polygon(wing_inset, COL_HULL_PANEL)
		_draw_closed_poly(wing_inset, COL_HULL_SUBLINE, 1.2)

		# 翼根炮口结构凹槽（与前缘平齐，无突兀天线）
		draw_line(Vector2(s * 13.5, -13.5), Vector2(s * 15.5, -15.5), COL_HULL_LINE, 1.8, true)

	# --- 3. 中央机身脊柱与引擎舱（包裹核心六边形） ---
	var chassis := PackedVector2Array([
		Vector2(  0.0, -52.0), # 前哨首尖端（突出 R=44px 外弧）
		Vector2( 13.5, -12.5), # 右前肩
		Vector2( 16.5,   6.0), # 右中腰
		Vector2( 12.8,  24.0), # 右尾外角
		Vector2(  4.2,  24.0), # 右尾内角
		Vector2(  2.6,  20.5), # 尾中凹槽右
		Vector2( -2.6,  20.5), # 尾中凹槽左
		Vector2( -4.2,  24.0), # 左尾内角
		Vector2(-12.8,  24.0), # 左尾外角
		Vector2(-16.5,   6.0), # 左中腰
		Vector2(-13.5, -12.5), # 左前肩
	])
	draw_colored_polygon(chassis, COL_HULL_BASE)
	_draw_closed_poly(chassis, COL_HULL_LINE, 1.9)

	# 机身内部结构刻线（前哨首分隔线 & 尾引擎仓刻线）
	draw_line(Vector2(-13.2, -12.0), Vector2(0.0, -16.5), COL_HULL_SUBLINE, 1.2, true)
	draw_line(Vector2( 13.2, -12.0), Vector2(0.0, -16.5), COL_HULL_SUBLINE, 1.2, true)
	draw_line(Vector2(-14.8,  10.0), Vector2(-10.8, 23.5), COL_HULL_SUBLINE, 1.1, true)
	draw_line(Vector2( 14.8,  10.0), Vector2( 10.8, 23.5), COL_HULL_SUBLINE, 1.1, true)

	# --- 4. 前哨首风筝形驾驶舱 / 导流棱面 ---
	var cockpit := PackedVector2Array([
		Vector2( 0.0, -39.0),
		Vector2( 6.2, -22.5),
		Vector2( 0.0, -16.0),
		Vector2(-6.2, -22.5),
	])
	draw_colored_polygon(cockpit, COL_COCKPIT_FILL)
	_draw_closed_poly(cockpit, Color(COL_CORE_CYAN, 0.78), 1.3)
	# 舰首中轴脊线
	draw_line(Vector2(0.0, -51.0), Vector2(0.0, -16.5), Color(COL_CORE_CYAN, 0.55), 1.1, true)

	# --- 5. 中心六边形反应核心（无中心圆点，双层发光六边形 + 金属外框） ---
	var bezel_hex := _make_hex(Vector2(0.0, 1.0), 15.8, -PI * 0.5)
	var outer_hex := _make_hex(Vector2(0.0, 1.0), 13.0, -PI * 0.5)
	var inner_hex := _make_hex(Vector2(0.0, 1.0),  9.2, -PI * 0.5)

	# 外层装甲倒角六边形
	draw_colored_polygon(bezel_hex, COL_HULL_PANEL)
	_draw_closed_poly(bezel_hex, COL_HULL_SUBLINE, 1.3)

	# 发光青色反应核心（多层辉光叠画）
	draw_colored_polygon(outer_hex, COL_CORE_FILL)
	_draw_closed_poly(outer_hex, Color(COL_CORE_CYAN, 0.16), 6.5)
	_draw_closed_poly(outer_hex, Color(COL_CORE_CYAN, 0.36), 3.4)
	_draw_closed_poly(outer_hex, COL_CORE_CYAN, 1.9)

	# 内圈能量六边形
	draw_colored_polygon(inner_hex, Color("#114D63", 0.92))
	_draw_closed_poly(inner_hex, Color(COL_CORE_BRIGHT, 0.85), 1.2)

func _draw_vector_dash_vfx() -> void:
	var pulse := 1.0 if Engine.is_editor_hint() else (1.0 + sin(_time * 45.0) * 0.10)

	# 1. 双联折线尾焰（Chevron Thrust Plumes：多层锋利羽状尾焰）
	for s: float in [-1.0, 1.0]:
		var cx := s * NOZZLE.x
		var base_y := NOZZLE.y
		var tip_y := base_y + 42.0 * pulse

		# 外层半透明辉光羽翼
		var glow_plume := PackedVector2Array([
			Vector2(cx - 5.2, base_y),
			Vector2(cx + 5.2, base_y),
			Vector2(cx + 9.2, base_y + 11.0),
			Vector2(cx + 4.8, base_y + 10.5),
			Vector2(cx + 6.8, base_y + 21.0),
			Vector2(cx + 2.8, base_y + 20.0),
			Vector2(cx,       tip_y),
			Vector2(cx - 2.8, base_y + 20.0),
			Vector2(cx - 6.8, base_y + 21.0),
			Vector2(cx - 4.8, base_y + 10.5),
			Vector2(cx - 9.2, base_y + 11.0),
		])
		draw_colored_polygon(glow_plume, Color(COL_DASH_OUTER, 0.22))
		_draw_closed_poly(glow_plume, Color(COL_DASH_OUTER, 0.85), 1.5)

		# 中层高亮尾焰箭矢
		var mid_plume := PackedVector2Array([
			Vector2(cx - 3.6, base_y),
			Vector2(cx + 3.6, base_y),
			Vector2(cx + 5.2, base_y + 12.0),
			Vector2(cx + 2.2, base_y + 11.5),
			Vector2(cx,       base_y + 30.0 * pulse),
			Vector2(cx - 2.2, base_y + 11.5),
			Vector2(cx - 5.2, base_y + 12.0),
		])
		draw_colored_polygon(mid_plume, Color(COL_DASH_OUTER, 0.55))

		# 内层白青炽热核心
		var core_plume := PackedVector2Array([
			Vector2(cx - 2.0, base_y),
			Vector2(cx + 2.0, base_y),
			Vector2(cx,       base_y + 17.5 * pulse),
		])
		draw_colored_polygon(core_plume, Color(COL_DASH_CORE, 0.92))

	# 2. 惯性直线拖尾（Linear Trails：从双翼翼尖向后平滑衰减的冷色流线）
	var trails := [
		[-36.5, 25.0, 48.0, 1.5],
		[-31.5, 23.0, 34.0, 1.2],
		[-26.0, 21.0, 22.0, 1.0],
		[ 36.5, 25.0, 48.0, 1.5],
		[ 31.5, 23.0, 34.0, 1.2],
		[ 26.0, 21.0, 22.0, 1.0],
	]
	for t: Array in trails:
		var x: float = t[0]
		var y0: float = t[1]
		var length: float = t[2] * pulse
		var w: float = t[3]
		# 三段渐变衰减直线，避免生硬切口
		draw_line(Vector2(x, y0), Vector2(x, y0 + length * 0.35), Color(COL_HULL_LINE, 0.52), w, true)
		draw_line(Vector2(x, y0 + length * 0.35), Vector2(x, y0 + length * 0.72), Color(COL_HULL_LINE, 0.28), w * 0.85, true)
		draw_line(Vector2(x, y0 + length * 0.72), Vector2(x, y0 + length), Color(COL_HULL_LINE, 0.10), w * 0.7, true)

	# 3. 瞬时矢量冲刺迎风折线波纹（紧贴机翼斜前方的气动折线 + 微型菱形火花）
	var wave_shift := 0.0 if Engine.is_editor_hint() else fmod(_time * 48.0, 10.0)
	for s: float in [-1.0, 1.0]:
		for i: int in 2:
			var dist := 9.0 + i * 7.5 + wave_shift * 0.35
			var alpha := 0.82 - i * 0.34
			var chevron := PackedVector2Array([
				Vector2(s * (19.0 + dist * 0.55), -19.0 - dist * 0.55),
				Vector2(s * (30.0 + dist * 0.70), -11.5 - dist * 0.35),
				Vector2(s * (37.5 + dist * 0.65),   0.5 - dist * 0.10),
			])
			draw_polyline(chevron, Color(COL_DASH_OUTER, alpha * 0.30), 4.5, true)
			draw_polyline(chevron, Color(COL_DASH_OUTER, alpha), 1.6, true)

		# 迎风微小菱形粒子
		_draw_diamond(Vector2(s * 24.0, -24.0), 2.2, 2.2, Color(COL_DASH_CORE, 0.75), 1.1)

func _draw_muzzle_flashes() -> void:
	for s: float in [-1.0, 1.0]:
		var m := MUZZLE * Vector2(s, 1)
		# 柔和青色发光底晕
		draw_circle(m, 6.5, Color(COL_CORE_CYAN, 0.18))
		# 锐利纵向延伸几何十字星闪光
		var star := PackedVector2Array([
			m + Vector2( 0.0, -11.5),
			m + Vector2( 1.6,  -1.8),
			m + Vector2( 6.5,   0.0),
			m + Vector2( 1.6,   1.8),
			m + Vector2( 0.0,   5.5),
			m + Vector2(-1.6,   1.8),
			m + Vector2(-6.5,   0.0),
			m + Vector2(-1.6,  -1.8),
		])
		draw_colored_polygon(star, Color(COL_CORE_CYAN, 0.45))
		_draw_closed_poly(star, Color.WHITE, 1.1)

func _make_hex(c: Vector2, r: float, start_angle: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in 6:
		pts.append(c + Vector2.from_angle(start_angle + i * TAU / 6.0) * r)
	return pts


func _draw_closed_poly(pts: PackedVector2Array, col: Color, width: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, col, width, true)

func _draw_diamond(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0.0, -ry), c + Vector2(rx, 0.0),
		c + Vector2(0.0,  ry), c + Vector2(-rx, 0.0),
	])
	_draw_closed_poly(pts, col, w)
