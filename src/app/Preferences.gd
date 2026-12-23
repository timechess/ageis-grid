extends RefCounted

# Negative codes represent mouse buttons. Keyboard bindings use physical
# positions so that switching the OS input method doesn't stop the ship.
const L := preload("res://src/ui/FlightText.gd")
const ACTIONS := ["move_up","dash","fire","overdrive","roll","freeze","mute","music"]
const DEFAULT := [KEY_W,KEY_SHIFT,-MOUSE_BUTTON_LEFT,KEY_SPACE,KEY_R,KEY_F,KEY_M,KEY_B]
const SIZES := [Vector2i(960,540),Vector2i(1152,648),Vector2i(1280,720),Vector2i(1440,810),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]
var file := ""
var english := false
var fullscreen := false
var resolution := 2
var steady := false
var economy := false
const FLAGS := ["fullscreen","steady","economy","muted","music_off"]
var muted := false
var music_off := false
var difficulty := 1
var tutorial_seen := false
var levels := [100,100,100]
var keys := DEFAULT.duplicate()

func open(path := "user://settings.cfg",locale := OS.get_locale_language()) -> void:
	file = path
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path) and cfg.load(path)!=OK: cfg.clear()
	var language: Variant = cfg.get_value("display","language","")
	english = language=="en" if language in ["en","zh"] else locale!="zh"
	for field: String in FLAGS:
		var value: Variant = cfg.get_value("preferences",field,false)
		set(field,value is bool and value)
	var level: Variant = cfg.get_value("voyage","difficulty",1)
	difficulty = clampi(level,0,preload("res://src/campaign/Voyage.gd").ACE) if level is int else 1
	tutorial_seen = cfg.get_value("voyage","tutorial_seen",false)==true
	var width: Variant = cfg.get_value("display","width",1280)
	resolution = 2
	for i in SIZES.size():
		if width is int and width==SIZES[i].x: resolution = i
	for i in 3:
		var amount: Variant = cfg.get_value("volume",["master","music","effects"][i],100)
		levels[i] = clampi(amount,0,100) if amount is int else 100
	var saved := []
	for i in ACTIONS.size():
		var code: Variant = cfg.get_value("input",ACTIONS[i],DEFAULT[i])
		if not code is int or not allowed(i,code) or code in saved: break
		saved.append(code)
	keys = saved if saved.size()==DEFAULT.size() else DEFAULT.duplicate()

func save() -> bool:
	if file.is_empty(): return true
	var cfg := ConfigFile.new()
	cfg.set_value("display","language","en" if english else "zh")
	cfg.set_value("display","width",SIZES[resolution].x)
	cfg.set_value("voyage","tutorial_seen",tutorial_seen)
	cfg.set_value("voyage","difficulty",difficulty)
	for field: String in FLAGS:
		cfg.set_value("preferences",field,get(field))
	for i in 3: cfg.set_value("volume",["master","music","effects"][i],levels[i])
	for i in ACTIONS.size(): cfg.set_value("input",ACTIONS[i],keys[i])
	return cfg.save(file)==OK

# Defaults cover the options shown on the settings page. Keep the save
# destination, language and voyage progress even when discarding edits.
func draft(defaults := false) -> RefCounted:
	var copy := new()
	copy.file = file
	copy.english = english
	copy.tutorial_seen = tutorial_seen
	copy.difficulty = difficulty
	if not defaults:
		for field: String in FLAGS: copy.set(field,get(field))
		copy.resolution = resolution
		copy.levels = levels.duplicate()
		copy.keys = keys.duplicate()
	return copy

static func allowed(i: int,code: int) -> bool:
	if code<0: return i<4 and -code in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]
	if code==KEY_R: return i==4 # Also retry in flight.
	if code in [KEY_T,KEY_V,KEY_C,KEY_G,KEY_U]: return false
	if code in [KEY_SPACE,KEY_SHIFT]: return i<4
	if code>=KEY_0 and code<=KEY_9: return i<4
	return code>=KEY_A and code<=KEY_Z

static func event_code(event: InputEvent) -> int:
	if event is InputEventMouseButton: return -event.button_index
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode else event.keycode
	return 0

static func caption(code: int,en: bool) -> String:
	if code<0:
		match -code:
			MOUSE_BUTTON_LEFT: return "LMB" if en else "鼠标左键"
			MOUSE_BUTTON_RIGHT: return "RMB" if en else "鼠标右键"
			MOUSE_BUTTON_MIDDLE: return "MMB" if en else "鼠标中键"
			MOUSE_BUTTON_XBUTTON1: return "Mouse 4" if en else "鼠标侧键 1"
			MOUSE_BUTTON_XBUTTON2: return "Mouse 5" if en else "鼠标侧键 2"
	if code==KEY_SPACE: return "Space" if en else "空格"
	if code==KEY_SHIFT: return "Shift"
	if OS.has_feature("web") or DisplayServer.get_name()=="headless": return OS.get_keycode_string(code)
	var local := DisplayServer.keyboard_get_keycode_from_physical(code as Key)
	return OS.get_keycode_string(local if local else code)

func matches(action: String,event: InputEvent) -> bool:
	return event_code(event)==keys[ACTIONS.find(action)]

func apply_controls() -> void:
	var labels := {}
	for i in ACTIONS.size():
		var action: String = ACTIONS[i]
		var code: int = keys[i]
		labels[action] = caption(code,english)
		if action not in ["move_up","dash","fire"]: continue
		Input.action_release(action)
		InputMap.action_erase_events(action)
		if code<0:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = -code as MouseButton
			InputMap.action_add_event(action,mouse)
		else:
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			InputMap.action_add_event(action,key)
	L.bindings = labels

static func usable(window: Window) -> Rect2i:
	if DisplayServer.get_name()=="headless": return Rect2i(0,0,1920,1080)
	var work := DisplayServer.screen_get_usable_rect(window.current_screen)
	if work.size.x<1 or work.size.y<1: return Rect2i(0,0,1920,1080)
	return work

static func max_index(area: Vector2i) -> int:
	for i in range(SIZES.size()-1,-1,-1):
		if (area.x>=SIZES[i].x+16 and area.y>=SIZES[i].y+48): return i
	return 0

func apply_window(window: Window) -> void:
	if OS.has_feature("web") or DisplayServer.get_name()=="headless" or window.is_embedded(): return
	var work := usable(window)
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	resolution = mini(resolution,max_index(work.size))
	var width := mini(SIZES[resolution].x,mini(work.size.x-16,floori((work.size.y-48)*16.0/9)))
	window.size = Vector2i(16,9)*maxi(1,floori(width/16.0))
	window.position = work.position+(work.size-window.size)/2+Vector2i(0,12)
