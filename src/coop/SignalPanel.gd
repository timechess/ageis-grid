extends Control

# One selector above all room screens. The same atlas cells are drawn in
# the lobby berths, pilot list and the temporary transmissions in port.
const Party := preload("Party.gd")
const Chart := preload("res://src/ui/StarChart.gd")
const L := Chart.L
const COLS := 6
const CELL := 192
const MINT := Chart.MINT
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const R := Vector2.RIGHT
const D := Vector2.DOWN
const MID := HORIZONTAL_ALIGNMENT_CENTER
const HOLD_MS := 240

# The palette is only used in desktop rooms. Load it once in the lobby so
# a first reaction during combat never has to decode and upload the atlas.
var atlas: Texture2D
var crew: Control
var party: Party
var picking := false
var pointer := Vector2.INF
var frozen_cursor := Vector2.INF
var selected := 0
var hover := -1
var pressed_at := -1
var keyboard := false
var compact := false
var sheet := Rect2()
var pitch := 0
var seat := 0
var position_in_room := -1

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()

func available() -> bool:
	return crew.visible and crew.party and crew.party.joined() and not crew.port_locked() and not crew.party.closing and not crew.party.closed and crew.party.problem==""

func _process(_dt: float) -> void:
	if not available():
		if visible: finish()
		return
	if party!=crew.party:
		finish()
		party = crew.party
		atlas = load("res://assets/mascots_192.png")
		seat = party.self_id
		selected = 0
		show()
	if position_in_room!=crew.serial:
		cancel()
		position_in_room = crew.serial
	queue_redraw()

func finish() -> void:
	cancel()
	party = null
	atlas = null
	position_in_room = -1
	pointer = Vector2.INF
	hide()

func _manual() -> bool:
	return party and not crew.automatic and party.room.playing(seat) and not crew.local_done and not party.paused and not crew.hands_off()

func _battle() -> bool:
	return party and not crew.hands_off() and not party.paused and ((party.watching>0 and party.room.s.stage!="dock") or (party.room.playing(seat) and not crew.local_done))

func _market() -> bool:
	if party.room.s.stage!="dock" or crew.flow.approach.visible or not crew.flow.dock.visible: return false
	return not party.room.s.pilots[seat].ready and not crew.flow.bans.visible and not crew.flow.dock.drafting

func button() -> Rect2:
	if _battle(): return Rect2(38,984,104,56)
	if crew.flow.builds.visible: return Rect2(165,900,238,68)
	if party.room.s.stage=="lobby": return Rect2(145,938,223,63)
	if party.room.s.stage=="strategy": return Rect2(1016,34,224,58)
	if party.room.s.stage in Party.Room.PICKS: return Rect2(1601,39,229,61)
	if _market(): return Rect2(460,1003,204,55)
	return Rect2(50,979,216,60)

func cell(index: int) -> Rect2:
	var top := sheet.position+Vector2(19,55 if compact else 75)
	return Rect2(top+Vector2(index%COLS,index/COLS)*pitch,Vector2.ONE*pitch)

func _open(held: bool) -> void:
	picking = true
	hover = -1
	keyboard = false
	pressed_at = party.now if held else -1
	compact = _battle()
	pitch = 122 if compact else 171
	var span := Vector2(COLS*pitch+38,3*pitch+(76 if compact else 105))
	var origin := Vector2(960,540)-span*0.5
	if compact:
		var ship: Vector2 = crew.lab.hull.get_global_transform_with_canvas().origin-crew.offset
		origin = Vector2(1093 if ship.x<960 else 57,503 if ship.y<540 else 175)
	if _manual(): frozen_cursor = get_viewport().get_mouse_position()
	sheet = Rect2(origin.round(),span)
	var dock: Control = crew.flow.dock
	if dock.visible and dock.pressed!="":
		dock.pressed = ""
		dock.drag_from = -1
		dock.queue_redraw()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	crew.lab.audio.notify("ui_page")
	queue_redraw()

func cancel() -> void:
	if not picking: return
	picking = false
	pressed_at = -1
	hover = -1
	if frozen_cursor.is_finite():
		frozen_cursor = Vector2.INF
		crew.lab.last_cursor = Vector2.INF
		if _manual():
			crew.lab._hold_course(get_viewport().get_mouse_position())
			Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	queue_redraw()

func _send(index: int) -> void:
	if party.emote(index):
		crew.lab.audio.notify("ui_clasp",1.11)
		selected = index
	cancel()

func handle(event: InputEvent) -> bool:
	if not available() or party!=crew.party: return false
	if event is InputEventKey and event.keycode==KEY_T:
		if event.echo: return true
		if event.pressed:
			if picking: cancel()
			else: _open(true)
		elif picking and pressed_at>=0:
			# A tap pins the palette. On a hold only an explicit movement
			# selects a sticker, never the original position of the gunsight.
			var held := party.now-pressed_at
			pressed_at = -1
			if keyboard or hover>=0: _send(selected)
			elif held>=HOLD_MS: cancel()
		return true
	if event is InputEventMouse:
		pointer = event.position-crew.offset
		var down: bool = event is InputEventMouseButton and event.pressed
		if not picking:
			if down and event.button_index==MOUSE_BUTTON_LEFT and not _manual() and button().has_point(pointer):
				_open(false)
				return true
			return false
		# Releasing a shot over the newly opened sheet is not a selection.
		if event is InputEventMouseButton and not down: return true
		hover = -1
		for i in Party.EMOTE_COUNT:
			if cell(i).has_point(pointer):
				hover = i
				selected = i
				break
		keyboard = false
		if down:
			if event.button_index==MOUSE_BUTTON_LEFT and hover>=0: _send(hover)
			elif event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]: cancel()
		return true
	if not picking: return false
	if event is InputEventKey:
		if event.keycode not in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			return not _manual()
		if not event.pressed or event.echo: return true
		hover = -1
		keyboard = true
		match event.keycode:
			KEY_ESCAPE: cancel()
			KEY_ENTER,KEY_KP_ENTER: _send(selected)
			KEY_LEFT,KEY_RIGHT: selected = (selected/COLS)*COLS+posmod(selected%COLS+(1 if event.keycode==KEY_RIGHT else -1),COLS)
			KEY_UP,KEY_DOWN: selected = posmod(selected+(COLS if event.keycode==KEY_DOWN else -COLS),Party.EMOTE_COUNT)
	return true

func image(c: CanvasItem,i: int,center: Vector2,side: float,alpha := 1.0) -> void:
	var region := Rect2(Vector2(i%COLS,i/COLS)*CELL,Vector2.ONE*CELL)
	var b := Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side)
	c.draw_texture_rect_region(atlas,b,region,Color(1,1,1,alpha))

func _opacity(id: int) -> float:
	return 1.0-smoothstep(Party.EMOTE_MS-330,Party.EMOTE_MS,party.now-party.emotes[id].at)

func sticker(c: CanvasItem,id: int,pt: Vector2,side: float,alpha := 1.0) -> bool:
	if not party or not party.emotes.has(id): return false
	var msg: Dictionary = party.emotes[id]
	var rise := smoothstep(0,119,party.now-msg.at) if not crew.lab.steady else 1.0
	image(c,msg.frame,pt,side*lerpf(0.78,1.0,rise),alpha*_opacity(id))
	return true

func _call_button() -> void:
	var b := button()
	var small := b.size.x<=110
	var over := b.has_point(pointer) and not _manual()
	var opacity: float = crew.art._visibility(b,party.watching>0) if small else 1.0
	var tint := Color(MINT if over else DIM,opacity)
	var at := b.position+Vector2(33,b.size.y*0.5)
	Chart.plate(self,b,Color("193442" if over else "0d1b23",0.92*opacity),tint if over else Color(Chart.LINE,opacity),8)
	# An open speech balloon and three luminous pips.
	draw_polyline(PackedVector2Array([at+Vector2(-6,11),at+Vector2(-16,11),at+Vector2(-16,-8),at+Vector2(-12,-12),at+Vector2(16,-12),at+Vector2(16,8),at+Vector2(12,11),at+Vector2(2,11),at+Vector2(-6,17),at+Vector2(-6,10)]),tint,2,true)
	for i in 3: draw_circle(at+R*7*(i-1),2.1,tint)
	if not small: Chart.label(self,at+Vector2(30,8),"舰队通讯",21,tint,b.size.x-114)
	Chart.label(self,b.end-Vector2(42,b.size.y*0.5-9),"T",24,Color(MINT,opacity),26,MID)

func _inbox() -> void:
	var board: bool = crew.flow.builds.visible
	var intro: bool = crew.flow.approach.visible
	if crew.art.embedded and not crew.hands_off() and not party.paused and not intro and not crew.flow.gate.visible: return
	var row := _market() and not board
	var draft: bool = party.room.s.stage in Party.Room.PICKS and not board
	var index := 0
	for id: int in party.room.s.order:
		if not party.emotes.has(id): continue
		var pilot: Dictionary = party.room.s.pilots[id]
		if intro and pilot.life>0: continue
		if row:
			var p := Vector2(716+193*index,1038)
			sticker(self,id,p,83)
			var tint := Color(crew.art.COLORS[id-1],_opacity(id))
			draw_string(Chart.FONT,p+Vector2(47,7),pilot.name,HORIZONTAL_ALIGNMENT_LEFT,98,L.fitted(Chart.FONT,pilot.name,98,19),tint)
			index += 1
			continue
		var pt := Vector2(48,824-118*index) if board else Vector2(99,854-148*index)
		if draft: pt = Vector2(551+145*index,51)
		var a := 0.17 if pointer.distance_squared_to(pt)<105*105 and not picking else 1.0
		var fade := a*_opacity(id)
		var ink := Color(crew.art.COLORS[id-1],fade)
		var side := 83 if board else (92 if draft else 118)
		Chart.glow(self,pt,Vector2.ONE*side,Color(Chart.INK,0.92*fade))
		Chart.glow(self,pt,Vector2.ONE*side*0.68,Color(ink,0.27*fade))
		sticker(self,id,pt,side,a)
		var w := 86 if board else (139 if draft else 156)
		var nameplate := Rect2(pt+Vector2(-w/2,side/2),Vector2(w,30))
		Chart.plate(self,nameplate,Color("081218",0.95*fade),Color(ink,0.64*fade),6)
		var max_w := w-9
		var font_size := L.fitted(Chart.FONT,pilot.name,max_w,19)
		draw_string(Chart.FONT,nameplate.position+Vector2(4,22),pilot.name,MID,max_w,font_size,ink)
		index += 1

func _picker() -> void:
	if not compact: draw_rect(Rect2(-crew.offset,size),Color("03090ea4"))
	var at := sheet.position
	var ink: Color = crew.art.COLORS[seat-1]
	Chart.console(self,sheet,0,ink)
	var top := at+Vector2(31,42 if compact else 55)
	Chart.label(self,top,"舰队通讯",26 if compact else 33,WHITE,420)
	var x := sheet.size.x-58
	Chart.label(self,top,"Esc",20,DIM,x,HORIZONTAL_ALIGNMENT_RIGHT)
	var chosen := Color(ink,0.92)
	if party.emotes.has(seat) and party.now-party.emotes[seat].at<Party.EMOTE_GAP: chosen = DIM
	for i in Party.EMOTE_COUNT:
		var frame := cell(i)
		var active := i==selected
		var pt := frame.get_center()
		if active:
			Chart.plate(self,frame.grow(-2),Color("233843"),chosen,11,2.2)
			Chart.glow(self,pt-D*12,Vector2.ONE*pitch*0.61,Color(ink,0.21))
		elif i%COLS:
			draw_line(frame.position+D*11,frame.position+D*(pitch-11),Color(Chart.LINE,0.38),1.2,true)
		image(self,i,pt,pitch-(8 if active else 24))

func _draw() -> void:
	if not party or not available() or party!=crew.party: return
	draw_set_transform(crew.offset)
	if not picking: _call_button()
	if party.emotes: _inbox()
	if picking: _picker()
