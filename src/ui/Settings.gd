extends Control

const UI := preload("StarChart.gd")
const Prefs := preload("res://src/app/Preferences.gd")
const MINT := UI.MINT
const GOLD := UI.GOLD
const DIM := UI.DIM
const WHITE := UI.WHITE
const ICE := Color("72ccfc")
const PANEL := Color("0b1b2c")
const ACTIONS := [["推进","Thrust"],["冲刺 / 加力","Dash / Boost"],["主炮","Fire"],["超频","Overdrive"],
	["刷新商店","Reroll shop"],["冻结货架","Freeze shop"],["全部静音","Mute all audio"],["仅静音配乐","Mute music only"]]
const FIELDS := [["语言","Language"],["显示模式","Display mode"],["窗口大小","Window size"],["动效","Motion"],
	["总音量","Master"],["音乐","Music"],["音效","Effects"]]
const BIND := 7
const RESET := 15
const CANCEL := 16
const APPLY := 17
var flow: Control
var edit: Prefs
var focus := 0
var capture := -1
var dragging := -1
var error := ""
var limit := 2
var web := OS.has_feature("web")
var origin: Vector2:
	get: return (size-Vector2(1920,1080))*0.5

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func open() -> void:
	edit = flow.lab.preferences.draft()
	edit.muted = flow.lab.audio.muted
	edit.music_off = not flow.lab.audio.music_enabled
	edit.steady = flow.lab.steady
	if web:
		# Esc can leave fullscreen without touching the saved preferences.
		edit.fullscreen = get_window().mode==Window.MODE_FULLSCREEN
	else:
		limit = Prefs.max_index(Prefs.usable(get_window()).size)
		edit.resolution = mini(limit,edit.resolution)
	focus = 0
	capture = -1
	dragging = -1
	error = ""
	flow.gate.finish()
	flow.hero.hide()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	show()
	flow.lab.audio.notify("ui_page")
	queue_redraw()

func finish(commit: bool) -> void:
	if commit:
		if not edit.save():
			error = pick("无法保存设置，请检查磁盘权限。","Could not save settings. Check write access.")
			queue_redraw()
			return
		# Only request browser fullscreen during a user gesture, never on load.
		if web and edit.fullscreen!=(get_window().mode==Window.MODE_FULLSCREEN):
			get_window().mode = Window.MODE_FULLSCREEN if edit.fullscreen else Window.MODE_WINDOWED
		flow.lab.apply_preferences(edit)
	else:
		flow.lab.preview_mix(flow.lab.preferences)
		flow.lab.preferences.apply_controls()
	hide()
	flow.last_mouse = flow.get_local_mouse_position()
	flow.hero.visible = flow.lab.menu
	flow.option_focus = -1
	flow.lab.block_click = Input.is_action_pressed("fire")
	flow.lab.audio.notify("ui_clasp",1.08 if commit else 0.94)
	flow.queue_redraw()

func pick(zh: String,en: String) -> String:
	return en if edit.english else zh

func rect(i: int) -> Rect2:
	if web and i<4: return Rect2(282,313+88*mini(i,2),622,59)
	if i<BIND: return Rect2(282,302+66*i+(82 if i>=4 else 0),622,59)
	if i<RESET: return Rect2(1024,302+66*(i-BIND),612,59)
	return Rect2([282,1122,1360][i-RESET],882,[235,215,276][i-RESET],66)

func hit(p: Vector2) -> int:
	for i in APPLY+1:
		if rect(i).has_point(p) and not (i==2 and (web or edit.fullscreen)): return i
	return -1

func knob(i: int) -> Rect2:
	return Rect2(rect(i).position+Vector2(194,0),Vector2(314,59))

func volume(i: int,amount: int) -> void:
	edit.levels[i-4] = clampi(amount,0,100)
	if i==4: edit.muted = false
	if i==5: edit.music_off = false
	flow.lab.preview_mix(edit)
	queue_redraw()

func drag(p: Vector2) -> void:
	var track := knob(dragging)
	volume(dragging,roundi(100*(p.x-track.position.x)/track.size.x))

func adjust(i: int,direction: int) -> void:
	error = ""
	match i:
		0: edit.english = not edit.english
		1: edit.fullscreen = not edit.fullscreen
		2:
			if not edit.fullscreen: edit.resolution = posmod(edit.resolution+direction,limit+1)
		3: edit.steady = not edit.steady
		4,5,6: volume(i,edit.levels[i-4]+direction*5)
	flow.lab.audio.notify("ui_detent",1.05 if direction>0 else 0.95)
	queue_redraw()

func choose(i: int) -> void:
	error = ""
	if i==APPLY or i==CANCEL:
		finish(i==APPLY)
		return
	if i==RESET:
		var locale := edit.english
		var path := edit.file
		edit = Prefs.new()
		edit.file = path
		edit.english = locale
		edit.resolution = mini(limit,edit.resolution)
		flow.lab.preview_mix(edit)
	elif i>=BIND: capture = i-BIND
	elif i in [4,5]:
		if i==4: edit.muted = not edit.muted
		else: edit.music_off = not edit.music_off
		flow.lab.preview_mix(edit)
	else:
		adjust(i,1)
		return
	flow.lab.audio.notify("ui_clasp")
	queue_redraw()

func bind_event(event: InputEvent) -> void:
	var code := Prefs.event_code(event)
	error = ""
	if code==KEY_ESCAPE:
		capture = -1
	elif not Prefs.allowed(capture,code):
		error = pick("此键已保留，换一个试试。","Reserved input. Try another key.")
	elif code in edit.keys and edit.keys[capture]!=code:
		var other: Array = ACTIONS[edit.keys.find(code)]
		error = pick("已用于「%s」","Already bound to %s")%other[int(edit.english)]
	else:
		edit.keys[capture] = code
		capture = -1
		flow.lab.audio.notify("ui_clasp",1.08)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if capture>=0: return
		var p: Vector2 = event.position-origin
		if dragging>=0: drag(p)
		else:
			var over := hit(p)
			if over>=0 and focus!=over:
				focus = over
				queue_redraw()
		return
	if not (event is InputEventKey or event is InputEventMouseButton): return
	if event is InputEventKey and (event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed): return
	if not event.is_pressed():
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and dragging>=0:
			dragging = -1
			flow.lab.audio.notify("ui_clasp")
		return
	if capture>=0:
		bind_event(event)
		return
	if event is InputEventKey:
		var key: Key = event.keycode
		match key:
			KEY_ESCAPE: finish(false)
			KEY_TAB,KEY_DOWN,KEY_UP:
				var step := -1 if key==KEY_UP or (key==KEY_TAB and event.shift_pressed) else 1
				focus = posmod(focus+step,APPLY+1)
				if focus==2 and (web or edit.fullscreen): focus += step
			KEY_LEFT,KEY_RIGHT:
				var step := -1 if key==KEY_LEFT else 1
				if focus<BIND: adjust(focus,step)
				elif focus<RESET: focus = mini(focus-BIND,6)
				else: focus = RESET+posmod(focus-RESET+step,3)
				if focus==2 and (web or edit.fullscreen): focus = 1
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: choose(focus)
		queue_redraw()
		return
	var point: Vector2 = event.position-origin
	var i := hit(point)
	if i<0: return
	focus = i
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if i<BIND: adjust(i,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if i in [4,5,6] and point.x>=knob(i).position.x-14:
			dragging = i
			drag(point)
		elif i<4: adjust(i,-1 if point.x<rect(i).position.x+314 else 1)
		else: choose(i)
	queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		dragging = -1
		capture = -1
		error = ""
		queue_redraw()

func label(p: Vector2,s: String,pt: int,ink: Color,w := -1.0,a := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(UI.FONT,p,s,a,w,pt,ink)

func section(at: Vector2,s: String,end: float,tone: Color) -> void:
	UI.flare(self,at-Vector2(0,9),10,tone)
	label(at+Vector2(26,0),s,25,tone)
	var start := at+Vector2(UI.FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+48,-9)
	draw_line(start,Vector2(end,start.y),Color(tone,0.28),1.5,true)
	for j in 3:
		var p := Vector2(end-j*8,start.y)
		draw_line(p+Vector2(-3,6),p+Vector2(3,-6),Color(tone,0.7-j*0.17),2,true)

func _draw() -> void:
	if not edit: return
	UI.sky(self,size)
	draw_set_transform(origin)
	var panel := Rect2(210,96,1500,900)
	UI.glow(self,panel.get_center(),Vector2(1050,720),Color("17406077"))
	UI.plate(self,panel,Color("091829f7"),Color("46728e"),32,2)
	UI.frame(self,panel.grow(-9),Color("1b354c"),27)
	var emblem := Vector2(317,173)
	draw_arc(emblem,36,0.42,TAU-0.42,48,ICE,1.6,true)
	for j in 12:
		var d := Vector2.from_angle(j*TAU/12)
		draw_line(emblem+38*d,emblem+(46 if j%3==0 else 42)*d,Color(ICE,0.65),2,true)
	UI.sliders(self,emblem,MINT)
	label(Vector2(390,191),pick("设置","Settings"),52,WHITE)
	label(Vector2(1196,183),"A E G I S    /    G R I D",22,DIM,440,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(282,222),Vector2(1638,222),UI.LINE,1.6)
	draw_line(Vector2(960,262),Vector2(960,821),UI.LINE,1.6)
	UI.flare(self,Vector2(960,540),9,ICE)
	section(Vector2(295,277),pick("显示","Display"),900,ICE)
	section(Vector2(295,621),pick("声音","Audio"),900,ICE)
	section(Vector2(1036,277),pick("键位设置","Controls"),1634,GOLD)
	var lang := int(edit.english)
	var res: Vector2i = Prefs.SIZES[edit.resolution]
	var values := ["English" if edit.english else "简体中文",pick("全屏","Fullscreen") if edit.fullscreen else pick("窗口","Windowed"),
		pick("桌面分辨率","Native") if edit.fullscreen else "%d × %d"%[res.x,res.y],pick("精简","Reduced") if edit.steady else pick("标准","Full")]
	if web and not edit.fullscreen: values[1] = pick("网页内","In page")
	for i in RESET:
		if web and i==2: continue
		var b := rect(i)
		var p := b.position
		var lit := focus==i
		var active := i>=BIND and capture==i-BIND
		var tone := GOLD if active else MINT
		if lit: UI.plate(self,b,Color("163247"),Color(tone,0.68),10)
		else: draw_line(p+Vector2(0,59),b.end,Color(UI.LINE,0.5),1)
		var disabled := i==2 and edit.fullscreen
		var name: String = FIELDS[i][lang] if i<BIND else ACTIONS[i-BIND][lang]
		label(p+Vector2(18,39),name,24,Color("607b91") if disabled else (WHITE if lit else DIM))
		if i<4:
			if not disabled:
				for side: int in [-1,1]:
					var mid := p+Vector2(438+side*152,30)
					draw_polyline(PackedVector2Array([mid+Vector2(-side*7,-8),mid,mid+Vector2(-side*7,8)]),MINT if lit else DIM,2.2,true)
			label(p+Vector2(312,39),values[i],24,Color("607b91") if disabled else (MINT if lit else WHITE),252,HORIZONTAL_ALIGNMENT_CENTER)
		elif i<BIND:
			var muted := (i==4 and edit.muted) or (i==5 and edit.music_off)
			var ink := GOLD if muted else (DIM if edit.muted else MINT)
			var amount: int = edit.levels[i-4]
			var track := knob(i)
			var a := track.position+Vector2(0,30)
			var f := a+Vector2(track.size.x*amount/100,0)
			draw_line(a,a+Vector2(track.size.x,0),Color("354961"),5,true)
			draw_line(a,f,Color(ink,0.8),4,true)
			for j in 11:
				var tick := a+Vector2(j*track.size.x/10,0)
				draw_line(tick-Vector2(0,7),tick+Vector2(0,7),Color(ink,0.46 if tick.x<=f.x else 0.16),1.4,true)
			UI.glow(self,f,Vector2(23,23),Color(ink,0.46))
			UI.flare(self,f,12,ink)
			label(p+Vector2(522,38),pick("静音","Off") if muted else "%d%%"%amount,22,ink,84,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var cap := Rect2(p+Vector2(374,8),Vector2(222,43))
			UI.plate(self,cap,Color("173346") if lit else Color("10253a"),tone if lit else UI.LINE,8)
			var caption := pick("等待输入…","Press a key…") if active else Prefs.caption(edit.keys[i-BIND],edit.english)
			label(cap.position+Vector2(0,29),caption,22,tone if lit else WHITE,222,HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(282,852),Vector2(1636,852),UI.LINE,1.5)
	for i in range(RESET,APPLY+1):
		var b := rect(i)
		var accent := MINT if i==APPLY or focus==i else DIM
		if i==APPLY:
			UI.launch(self,b,0,false)
			if focus==i:
				UI.frame(self,b.grow(5),MINT,13,2.1)
				UI.flare(self,Vector2(b.position.x+23,b.get_center().y),9,UI.INK)
		else: UI.control(self,b,accent,focus==i,false)
		var name: String = [pick("恢复默认","Defaults"),pick("取消","Cancel"),pick("应用","Apply")][i-RESET]
		label(b.position+Vector2(0,42),name,26,UI.INK if i==APPLY else accent,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	var hint := error
	if hint=="" and capture>=0:
		hint = pick("键盘或鼠标按键    ·    Esc 取消","Key or mouse button    ·    Esc cancels") if capture<4 else pick("按下字母键    ·    Esc 取消","Press a letter    ·    Esc cancels")
	if hint=="" and focus==4: hint = pick("点击总音量静音或恢复全部声音","Click Master to mute or restore all audio")
	if hint=="" and focus==5: hint = pick("点击音乐可单独开关配乐","Click Music to toggle the score only")
	label(Vector2(549,923),hint,20,GOLD if error!="" else DIM,550,HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
