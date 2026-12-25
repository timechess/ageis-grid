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
	debt(c,fx.flight)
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

static func draw_rays(c: Node2D, effects: Array, clock: float, _heater: FX.Heat, guard: FX.Hull, steady: bool, live_clock:=false) -> void:
	for f: Dictionary in effects:
		if live_clock and f.kind==52: continue
		var alpha := clampf((f.end-clock)/float(f.life),0,1)
		if alpha<=0: continue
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
			96: Heavy.rail(c,f,1-alpha,f.layers/120.0,steady)
			98: Heavy.lightning(c,f,1-alpha,steady)
			101: Heavy.anneal(c,f,1-alpha,f.layers/120.0,steady)
			107:
				Heavy.furnace(c,f.a,f.radius,1-alpha,f.petals==2,steady)
				if f.get("first",false) and not steady: Heavy.pour(c,f.a,f.radius,1-alpha)
			71: Heavy.colony(c,f,1-alpha,steady)
			90: Heavy.tremor(c,f,1-alpha)
			87: Heavy.orbit(c,f,1-alpha,f.layers/120.0,steady)
			150: Heavy.frost(c,f,1-alpha,f.layers/120.0,steady)
			151: Heavy.jet(c,f,1-alpha,f.layers/120.0,steady)
			95: Heavy.silence(c,f,1-alpha,steady)
			116: EtchArt.ray(c,f,alpha)
			75: Ram.wreath(c,f.a,f.radius,(1-alpha)*f.life,f.radius>320,f.axis,f.contacts,steady)
			91: Ram.bow(c,f,(1-alpha)*f.life,steady)
			52,76,115: PulseArt.ray(c,f,alpha,steady)
			35,51,81,89,106: GunArt.ray(c,f,alpha,steady)
			93,97,120: TrailArt.ray(c,f,alpha,steady)
			20,63,94,100,105,108,110,112,114,119: HullArt.ray(c,guard,f,alpha)
			146,147,149,154,164,177,178,181,182,184: TerminalArt.ray(c,f,alpha,steady)
			104: Impact.imprint(c,f,alpha,steady)
			148: Impact.hammer(c,f,alpha,steady)
			85,99,126: Optics.fire(c,f,alpha,steady)
			127: Heavy.blackout(c,f,1-alpha,steady)
			92: c.draw_line(f.a,f.a.move_toward(f.b,22),col,6,true)
			_:
				if f.a==f.b: c.draw_arc(f.a,maxf(1,f.radius*(1-alpha)),0,TAU,44,col,3,true)
				else: WeaponArt.beam(c,f.a,f.b,col,alpha,steady)
