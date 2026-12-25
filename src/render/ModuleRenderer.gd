extends RefCounted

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
	debt(c,fx.flight)
	PulseArt.draw(c,fx)
	EtchArt.draw(c,fx.etch)
	HeatArt.draw(c,fx.heat)
	TrailArt.draw(c,fx.exhaust)

static func discharge(c: Node2D,fx: FX) -> void:
	HullArt.draw(c,fx.hull)
	HeatArt.sweep(c,fx.heat)
	draw_rays(c,fx.rays,fx.now,fx.heat,fx.hull,fx.lab.steady,fx.lab.get("clock_show")!=null)

static func debt(c: Node2D,flight: FX.Triggers) -> void:
	if flight.owed>0:
		var f := clampf((flight.due-flight.now)/240.0,0,1)
		var hue := PLUM if f>0.27 else Color("ff8d87")
		c.draw_arc(flight.ship.pos,83,-PI/2,-PI/2+TAU*f*(3-flight.receipts)/3.0,48,hue,3,true)
		for i in 3:
			var point := flight.ship.pos+Vector2((i-1)*17,86)
			c.draw_circle(point,6,Color("181128"))
			c.draw_arc(point,6,0,TAU,16,MINT if i<flight.receipts else hue,2,true)
			if i<flight.receipts: c.draw_circle(point,3,MINT)

static func draw_rays(c: Node2D, effects: Array, clock: float, heater: FX.Heat, guard: FX.Hull, steady: bool, live_clock:=false) -> void:
	for f: Dictionary in effects:
		if live_clock and f.kind==52: continue
		var alpha := clampf((f.end-clock)/float(f.life),0,1)
		var col := Color(f.color,0.35+alpha*0.65)
		match int(f.kind):
			86,96,98,101,107: HeatArt.ray(c,heater,f,alpha)
			71,90,116: EtchArt.ray(c,f,alpha)
			52,75,76,95,115: PulseArt.ray(c,f,alpha,steady)
			35,51,81,85,89,99,104,106: GunArt.ray(c,f,alpha,steady)
			87,93,97,120: TrailArt.ray(c,f,alpha,steady)
			20,63,91,94,100,105,108,110,112,114,119: HullArt.ray(c,guard,f,alpha)
			146,147,148,149,150,151,154,164,177,178,181,182,184: TerminalArt.ray(c,f,alpha,steady)
			126: WeaponArt.lance(c,f,alpha,steady)
			127: WeaponArt.blackout(c,f,alpha,steady)
			92: c.draw_line(f.a,f.a.move_toward(f.b,22),col,6,true)
			_:
				if f.a==f.b: c.draw_arc(f.a,maxf(1,f.radius*(1-alpha)),0,TAU,44,col,3,true)
				else: WeaponArt.beam(c,f.a,f.b,col,alpha,steady)
