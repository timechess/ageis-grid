extends RefCounted

const Heavy := preload("HeavyArt.gd")
const Ram := preload("RamArt.gd")
const Impact := preload("res://src/render/ImpactArt.gd")
const Optics := preload("res://src/render/BeamArt.gd")
const FX := preload("res://src/build/ModuleFX.gd")
const TrailArt := preload("res://src/render/TrailArt.gd")
const HullArt := preload("res://src/render/HullArt.gd")
const HeatArt := preload("res://src/render/HeatArt.gd")
const EtchArt := preload("res://src/render/EtchArt.gd")
const PulseArt := preload("res://src/render/PulseArt.gd")
const GunArt := preload("res://src/render/FireControlArt.gd")
const GrowthArt := preload("res://src/render/GrowthArt.gd")
const TerminalArt := preload("res://src/render/TerminalArt.gd")
const WeaponArt := preload("res://src/render/WeaponArt.gd")
const MINT := Color("79ffb3")
const PLUM := Color("dba6ff")

static func draw(c: Node2D,fx: FX) -> void:
	GrowthArt.draw(c,fx)
	GunArt.gunner(c,fx.guns)
	debt(c,fx)
	PulseArt.draw(c,fx)
	EtchArt.draw(c,fx.etch)
	HeatArt.draw(c,fx.heat)
	TrailArt.draw(c,fx.exhaust)

static func discharge(c: Node2D,fx: FX) -> void:
	HullArt.draw(c,fx.hull)
	Heavy.stores(c,fx.ship.pos,fx.ship.gun,floori(fx.terminal.frost/30),floori(fx.terminal.reserve/20))
	if fx.lab.duel.armor>0:
		var state := Optics.state(fx.guns)
		Optics.ready_parts(c,fx.lab.hull.position,fx.ship.gun,state,fx.lab.duel.hit_fx)
		if fx.lab.duel.hit_fx<10: Impact.armed(c,fx.lab.hull,state>>49,fx.rays,fx.now)
	draw_rays(c,fx.rays,fx.now,fx.heat,fx.hull,fx.lab.steady,fx.lab.get("clock_show")!=null)

static func debt(c: Node2D,fx: FX) -> void:
	var flight := fx.flight
	if flight.owed<=0: return
	const S := FX.DisplayState
	var t := clampf((flight.due-flight.now)/240.,0,1)
	var level := fx.panel[S.BILL_LEVEL]/100.
	var elite := fx.panel[S.BILL_GRADE]==2
	var tone := PLUM if t>.25 else Color("ff9a86")
	var center := flight.ship.pos+Vector2(0,85)
	var dark := Color("17192e")
	var edge := Color("f2ebff")
	var span := 37 if elite else 34
	c.draw_line(center+Vector2(-span,20),center+Vector2(span,20),dark,6,true)
	c.draw_line(center+Vector2(-span,20),center+Vector2(span*(2*t-1),20),tone,2.7,true)
	for i in 3:
		var at := center+Vector2((i-1)*24,0)
		var cleared := i<flight.receipts
		var frame := PackedVector2Array([at+Vector2(-9,-12),at+Vector2(9,-12),
			at+Vector2(9,6),at+Vector2(0,13),at+Vector2(-9,6),at+Vector2(-9,-12)])
		c.draw_colored_polygon(frame.slice(0,5),dark)
		c.draw_polyline(frame,MINT if cleared else tone,2.2,true)
		if elite:
			c.draw_line(at+Vector2(-9,-16),at+Vector2(9,-16),Color("f5c67c") if not cleared else MINT,3.,true)
		if cleared:
			c.draw_line(at+Vector2(-6,5),at+Vector2(6,-7),MINT,3.3,true)
		else:
			var top := at+Vector2(0,6-15*level)
			c.draw_line(at+Vector2(0,6),top,Color(tone,.59),11,true)
			c.draw_line(top-Vector2(6,0),top+Vector2(6,0),edge,2.3,true)
			c.draw_line(at+Vector2(-5,2),at+Vector2(3,2),dark,1.6,true)

static func draw_rays(c: Node2D, effects: Array, clock: float, _heater: FX.Heat, guard: FX.Hull, steady: bool, live_clock:=false) -> void:
	var tracer: TerminalArt
	var mirror: GunArt.PlateInk
	var heavy: Heavy
	for f: Dictionary in effects:
		if live_clock and f.kind==52: continue
		var alpha := clampf((f.end-clock)/float(f.life),0,1)
		if alpha<=0: continue
		if mirror and f.kind!=89: mirror.flush()
		if f.get("linked",false) and f.kind!=97:
			match int(f.kind):
				108: Heavy.chain(c,f.a,guard.ship.pos,f.petals==2,smoothstep(0,15,f.end-clock))
				150:
					Heavy.stores(c,guard.ship.pos,guard.ship.gun,f.slots%4,f.slots>>2)
					Heavy.counter(c,guard.ship.pos,guard.ship.gun,f.petals)
				87: Heavy.gate(c,f.a,(f.end-clock)/240.0,f.first)
			continue
		var col := Color(f.color,0.35+alpha*0.65)
		match int(f.kind):
			86: GunArt.plate(c,f.a,f.a.lerp(f.b,1-alpha),5,Color(HeatArt.GOLD,alpha))
			87,90,95,96,98,101,107,150,151:
				if not heavy:
					heavy = Heavy.new()
					heavy.c = c
				heavy.project(f,1-alpha,steady)
			71: Heavy.colony(c,f,1-alpha,steady)
			116,166: EtchArt.ray(c,f,alpha,steady)
			75: Ram.wreath(c,f.a,f.radius,(1-alpha)*f.life,f.radius>320,f.axis,f.contacts,steady)
			91: Ram.bow(c,f,(1-alpha)*f.life,steady)
			52,76,103,115: PulseArt.ray(c,f,alpha,steady,guard.ship.pos)
			89:
				if not mirror:
					mirror = GunArt.PlateInk.new()
					mirror.c = c
				mirror.reflect(f,alpha,steady)
			35,51,81,106: GunArt.ray(c,f,alpha,steady,guard.ship.pos)
			93,97,120: TrailArt.ray(c,f,alpha,steady)
			20,63,94,100,105,108,110,112,114,119,169: HullArt.ray(c,guard,f,alpha,steady)
			146,147,149,154,164:
				if not tracer:
					tracer = TerminalArt.new()
					tracer.c = c
				tracer.project(f,1-alpha,steady)
			177,178,181,182,184: TerminalArt.strategy(c,f,alpha,steady)
			104: Impact.imprint(c,f,alpha,steady)
			148: Impact.hammer(c,f,alpha,steady)
			85,99,126: Optics.fire(c,f,alpha,steady)
			127:
				if f.life>27: Heavy.blackout(c,f,1-alpha,steady)
				else:
					if not heavy:
						heavy = Heavy.new()
						heavy.c = c
					heavy.undertow(f,1-alpha,steady)
			92: c.draw_line(f.a,f.a.move_toward(f.b,22),col,6,true)
			_:
				if f.a==f.b: c.draw_arc(f.a,maxf(1,f.radius*(1-alpha)),0,TAU,44,col,3,true)
				else: WeaponArt.beam(c,f.a,f.b,col,alpha,steady)
	if mirror: mirror.flush()
	if heavy: heavy.flush()
	if tracer: tracer.flush()
