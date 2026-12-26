extends Control

const L := preload("res://src/ui/FlightText.gd")
const Chart := preload("res://src/ui/StarChart.gd")
const Text := preload("res://src/ui/EffectText.gd")
const Book := preload("res://src/training/DrillBook.gd")
const Scope := preload("res://src/training/DrillScope.gd")
const Marks := preload("res://src/ui/IndexArt.gd")
const TAB := Rect2(516,13,405,76)
const FIELD := Rect2(958,302,726,292)
const TRACK := Rect2(963,619,626,40)
const PLAY := Rect2(1612,609,71,58)
const ICE := Color("ecf6ff")
const DIM := Color("a6bdcc")
const GOLD := Color("ffca79")
const MINT := Color("89eeea")
const VOID := Color("07131e")
const FOCUS_FRAME := [31,91,66,107,42,6]
var scope := Scope.new()
var marks := Marks.new()
var choice := 0
var selecting := false
var steady := false
var paused := false
var scrubbing := false
var clock := 0.0
var pointer := Vector2.ZERO

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	scope.position=FIELD.position
	scope.size=FIELD.size
	add_child(scope)
	scope.hide()
	size=Vector2(1728,1000)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var p := get_local_mouse_position()
	if pointer!=p:
		pointer=p
		if scrubbing: scrub(p.x)
		queue_redraw()
	if selecting and not paused:
		var before := floori(clock/2)
		clock=fposmod(clock+delta*60,Scope.PERIOD)
		if before!=floori(clock/2): queue_redraw()

func select(index: int) -> void:
	choice=posmod(index,Book.ROSTER.size())
	clock=FOCUS_FRAME[choice] if steady else 0.0
	paused=steady
	scrubbing=false
	queue_redraw()

func flip(value: bool) -> void:
	scrubbing=false
	selecting=value
	scope.visible=value
	if value: select(choice)
	queue_redraw()

func row(i: int) -> Rect2:
	return Rect2(0,146+i*124,395,116)

func scrub(x: float) -> void:
	paused=true
	clock=roundf(clampf((x-TRACK.position.x)/TRACK.size.x,0.0,1.0)*(Scope.PERIOD-1))
	queue_redraw()

# Handled before faction editing. Escape from the scope returns to the
# same loadout, and Enter always belongs to the desk's launch action.
func handle(event: InputEvent,at: Vector2) -> bool:
	if event is InputEventKey and event.pressed:
		var key: int=event.keycode
		if key==KEY_TAB:
			if not event.echo: flip(not selecting)
			return true
		if not selecting: return false
		match key:
			KEY_UP,KEY_DOWN: select(choice+(1 if key==KEY_DOWN else -1))
			KEY_LEFT,KEY_RIGHT:
				paused=true
				clock=posmod(floori(clock)+(1 if key==KEY_RIGHT else -1),Scope.PERIOD)
			KEY_SPACE:
				if not event.echo: paused=not paused
			KEY_ESCAPE:
				if not event.echo: flip(false)
			KEY_ENTER,KEY_KP_ENTER: return false
		queue_redraw()
		return true
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT: scrubbing=false
			return selecting
		if event.button_index==MOUSE_BUTTON_LEFT and TAB.has_point(at):
			flip(not selecting)
			return true
		if not selecting: return false
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			select(choice+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
		elif event.button_index==MOUSE_BUTTON_LEFT:
			for i in Book.ROSTER.size():
				if row(i).has_point(at): select(i)
			if PLAY.has_point(at) or FIELD.has_point(at): paused=not paused
			if TRACK.grow(5).has_point(at):
				scrubbing=true
				scrub(at.x)
			if at.y>=905: return false
			queue_redraw()
		return true
	return selecting

func text(x: float,y: float,s: String,pt: int,tint: Color,width := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,Chart.FONT,Vector2(x,y),s,align,width,pt,tint)

func thumbnail(index: int,p: Vector2,s: float) -> void:
	if index==5:
		for i in 2:
			var offset := Vector2(26,-27)*(1 if i==0 else -1)
			scope.hull(self,1+i*2,p+offset*s,s*0.64,-0.30,-1)
	else: scope.hull(self,index,p,s,-0.28,-1)

func _tab(tone: Color) -> void:
	var over := TAB.has_point(pointer)
	Chart.control(self,TAB,tone,true,over)
	var key := Rect2(539,31,66,39)
	Chart.frame(self,key,tone if over else Color(tone,0.74),5)
	text(key.position.x,58,"Tab",21,ICE,66,HORIZONTAL_ALIGNMENT_CENTER)
	if selecting:
		text(637,60,"返回装配",26,ICE,213)
	else:
		thumbnail(choice,Vector2(661,51),0.53)
		text(711,45,"演练目标",18,tone,149)
		text(711,74,Book.NAMES[choice],24,ICE,149)
	for j in 2: Chart.chevron(self,Vector2(873+12*j,51),11,tone if j or over else Color(tone,0.60))

func _list() -> void:
	for i in Book.ROSTER.size():
		var box := row(i)
		var tint := Color(Book.TONES[i])
		var lit := box.has_point(pointer) or choice==i
		var y := box.get_center().y
		marks.entry(box,tint,choice==i,box.has_point(pointer))
		thumbnail(i,Vector2(70,y),0.80 if i else 0.62)
		text(134,y-2,Book.NAMES[i],28,ICE if lit else Color("c2d6df"),194)
		text(134,y+33,Book.THEMES[i],20,tint if lit else DIM,204)
		text(323,y+10,"%02d"%i,19,tint if choice==i else Color("7c94a4"),45,HORIZONTAL_ALIGNMENT_RIGHT)

func _header(tone: Color) -> void:
	Chart.console(self,Rect2(432,149,1296,729),0.0,tone)
	marks.rule(475,248,1209,Color(tone,0.43))
	marks.rule(475,248,181,tone)
	marks.flush()
	text(477,219,Book.NAMES[choice],43,ICE,342)
	text(856,217,Book.THEMES[choice],26,tone,343)
	var value := "不会还击" if choice==0 else "共 4 艘"
	if choice in [1,2,3,4]:
		value=L.t("耐久   %d")%Book.HULLS[Book.ROSTER[choice]][1]
	text(1256,216,value,24,DIM,422,HORIZONTAL_ALIGNMENT_RIGHT)

func _model(tone: Color) -> void:
	var mid := Vector2(691,477)
	marks.specimen(mid,181,tone)
	if choice==5:
		var start := 0 if clock<Scope.PERIOD/2.0 else 2
		for j in 2:
			var index := Book.ROSTER.find(Book.ROSTER[5][start+j])
			scope.hull(self,index,mid+Vector2(51,-71)*(1-j*2),1.52,-0.34,-1)
	else:
		var scale_ := 2.36 if choice==0 else 2.94
		var angle := -0.25 if choice!=2 else -0.12
		scope.hull(self,choice,mid,scale_,angle,clock/60)
	marks.edge(Vector2(913,286),Vector2(913,660),Color(Chart.LINE,0.73),1.3)
	marks.flush()

func _project(tone: Color) -> void:
	var mouse := FIELD.has_point(pointer)
	var tint := tone if mouse else Color(tone,0.56)
	text(960,285,"战术演示",22,tone,165)
	text(1147,285,scope.phase(),23,ICE,250)
	text(1432,285,"%.2f   /   %.2f s"%[floori(clock)/60.0,Scope.PERIOD/60.0],21,DIM,249,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(FIELD,VOID)
	for i in 18:
		var p := FIELD.position+Vector2(3+i*42,1)
		marks.edge(p,p+Vector2(0,290),Color(Chart.LINE,0.22),1.2)
	for i in 7:
		var p := FIELD.position+Vector2(1,20+i*42)
		marks.edge(p,p+Vector2(724,0),Color(Chart.LINE,0.23),1.2)
	for j in 4:
		var s := Vector2(1 if j%2 else -1,1 if j<2 else -1)
		var p := FIELD.get_center()+s*FIELD.size/2
		marks.edge(p,p-Vector2(18*s.x,0),tint,2.5)
		marks.edge(p,p-Vector2(0,18*s.y),tint,2.5)
	var from := TRACK.position+Vector2(0,20)
	var to := from+Vector2(TRACK.size.x,0)
	var at := from.lerp(to,floorf(clock)/(Scope.PERIOD-1.0))
	marks.edge(from,to,Chart.LINE,4)
	marks.edge(from,at,tone,4.5)
	for i in 8:
		var p := from.lerp(to,i/7.0)
		marks.edge(p-Vector2(0,6),p+Vector2(0,6),DIM,1.9)
	for event: int in scope.impacts():
		var point := from.lerp(to,event/float(Scope.PERIOD-1))
		marks.tick(point-Vector2(0,13),4.8,5.1,GOLD)
	marks.tick(at,8.7,12.6,ICE if TRACK.has_point(pointer) else tone)
	marks.halo(at,38,Color(tone,0.58))
	marks.flush()
	Chart.control(self,PLAY,tone,false,PLAY.has_point(pointer))
	var center := PLAY.get_center()
	if paused:
		marks.tri(center+Vector2(-8,-12),center+Vector2(12,0),center+Vector2(-8,12),tone,ICE,tone)
	else:
		for j: int in [-1,1]:
			var p := center+Vector2(j*6,0)
			marks.edge(p-Vector2(0,11),p+Vector2(0,11),ICE,5.1)
	marks.flush()

func _notes(tone: Color) -> void:
	marks.rule(473,697,1211,Color(tone,0.35))
	marks.flush()
	for i in 2:
		var y := 749+i*60
		var title := ("测试" if choice==0 else ("编队" if choice==5 else "攻击")) if i==0 else ("调整" if choice==0 else "应对")
		text(480,y,title,22,tone if not i else GOLD,108)
		var words := Text.effect_lines(Book.MOVE[choice] if not i else Book.COUNTER[choice],1067,25)
		for j in words.size():
			text(608,y-10*(words.size()-1)+j*30,words[j],25,ICE,1067)

func _draw() -> void:
	marks.c=self
	var tone := Color(Book.TONES[choice])
	_tab(MINT if selecting else tone)
	if not selecting: return
	scope.sample(choice,floori(clock),steady)
	_list()
	_header(tone)
	_model(tone)
	_project(tone)
	_notes(tone)
