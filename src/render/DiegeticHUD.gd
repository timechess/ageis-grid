extends Node2D

const Model := preload("res://src/flight/FlightModel.gd")
const R_SHIELD := preload("res://src/flight/FlightTuning.gd").HIT_RADIUS
const R_OUTER := R_SHIELD+9.0
const SHIELD := Color("65f6ff")
const FUEL := Color("d5dff0")
const DRY := Color("ff685c")
const BASE := Color("020b19e6")
const HALF := 0.80
var pen := preload("VectorInk.gd").new()
var shield_ratio := 1.0
var heat_ratio := 0.0
var overload_at := 0.0
var fuel_ratio := 1.0
var locked := false
var can_dash := true
var fuel_low := false
var warning_tick := -100
var alert := 0.0
var armor_drain := 0.0
var heat_window := -1.0
var wing := Vector2.ZERO
var sweep := 0.0
var reduced := false

func reactor(tick: int) -> float:
	if overload_at<=0.0: return 0.0
	var power := Model.Pacts.heat_power(heat_ratio,overload_at)
	var burn := 0.24*power+0.76*smoothstep(overload_at,1,heat_ratio)
	if locked: burn = 0.24*heat_ratio
	return burn*(0.62 if reduced else 0.89+0.11*cos(tick*0.067))

func read_ship(ship: Model,shield: float,tick: int,steady: bool,rapid := false) -> void:
	shield_ratio = clampf(shield/ship.pacts.shield,0,1)
	heat_ratio = clampf(ship.heat/ship.pacts.heat,0,1)
	overload_at = Model.Pacts.heat_threshold(ship.pacts.fuse_rank) if ship.pacts.active(Model.Pacts.HEAT) else 0.0
	fuel_ratio = clampf(ship.fuel/ship.pacts.fuel,0,1)
	locked = ship.locked
	reduced = steady
	sweep = ship.drift_left/float(Model.DRIFT_STEPS) if ship.perfect_turn else 0.0
	if sweep>0: wing = ship.vel.normalized()
	armor_drain = 0.0
	heat_window = -1.0
	if ship.full_heat():
		heat_window = 1.0
		if shield<=0: armor_drain = 1.0 if steady else 0.78+0.22*cos(tick*0.19)
	elif locked and (overload_at>0 or ship.lock_steps!=Model.LOCK_STEPS):
		heat_window = 1.0-clampf(ship.quiet/float(ship.lock_steps),0,1)
	can_dash = ship.sustaining or ship.can_ignite(rapid)
	# A short ignition cooldown is not a fuel failure.
	var low := not ship.ignition_funded(rapid)
	if low and (not fuel_low or tick==0): warning_tick = tick
	fuel_low = low
	var elapsed := tick-warning_tick
	alert = 0.0
	if low and not steady and elapsed>=0 and elapsed<21:
		alert = (1.0-elapsed/21.0)*(0.6+0.4*cos(elapsed*0.48))
	queue_redraw()

func _rail(start: float,span: float,ratio: float,tint: Color) -> void:
	pen.arc(Vector2.ZERO,R_OUTER,BASE,8.1,start,start+span)
	pen.arc(Vector2.ZERO,R_OUTER,Color(tint,0.25),4.3,start,start+span)
	if ratio<=0.001: return
	var end := start+span*ratio
	pen.arc(Vector2.ZERO,R_OUTER,tint,4.5,start,end)
	pen.disc(Vector2.from_angle(end)*R_OUTER,2.6,Color.WHITE)

# Five metal slats have a straight baseline. Only the live shield draws a
# cyan ring. Each cell fills continuously, including during a dash cooldown.
func _fuel() -> void:
	var tint := FUEL if can_dash else Color("8898b1")
	if fuel_low: tint = DRY.lerp(Color.WHITE,alert*0.68)
	for i in 5:
		var base := Vector2(R_OUTER-1,42-i*18)
		var top := base+Vector2(4,-12)
		var fill := clampf(fuel_ratio*5-i,0,1)
		pen.edge(base,top,BASE,10)
		pen.edge(base,top,Color(tint,0.24+0.53*alert),5.4)
		if fill>0: pen.edge(base,base.lerp(top,fill),tint,5.4)
	if fuel_low:
		var at := Vector2(R_OUTER+15+alert*3,0)
		for ink: Color in [BASE,tint]:
			var w := 8.0 if ink==BASE else 4.0
			pen.edge(at-Vector2(0,10),at+Vector2(0,2),ink,w)
			pen.disc(at+Vector2(0,8),0.59*w,ink)

# Faceted vanes follow the actual turn. They clear the hit circle and
# the gun axis.
func _laurels() -> void:
	var t := 1.0-sweep
	var unfold := 0.67 if reduced else smoothstep(0,0.22,t)*(1.0-0.39*smoothstep(0.41,1.0,t))
	var fade := smoothstep(0,0.48,sweep)*(0.86 if reduced else 1.0)
	var glint := 0.0 if reduced else 1.0-smoothstep(0.15,0.45,t)
	var white := Color("fff8e1",fade)
	var bright := Color("ffcf81",fade)
	var shade := Color("9a6841",0.86*fade)
	var dark := Color("081829",0.91*fade)
	for sign_: int in [-1,1]:
		var side := wing.orthogonal()*sign_
		var knee := side*86+wing*11
		var end := knee+side*(36+62*unfold)-wing*(85-46*unfold)
		var spoke := knee.direction_to(end)
		var normal := spoke.orthogonal()*sign_
		for i in 3:
			var a := knee+normal*(i*17.0)-side*(i*2)
			var b := a.lerp(end+normal*(i*21.0),1.0-i*0.21)
			var inner := a+normal*(14-i*1.6)+spoke*10
			var spine := a.lerp(inner,0.45)
			pen.tri(a,inner,b,dark,shade,bright)
			pen.tri(a,spine,b,white,bright,white)
			pen.edge(a,inner,dark,2.2)
			pen.edge(inner,b,dark,2.2)
			pen.edge(a,b,white if i==0 else bright,3.6-i*0.6)
		var bead := knee-wing*8-side*7
		pen.tri(bead+wing*19,bead+side*7,bead-wing*19,bright,bright,shade)
		pen.tri(bead+wing*19,bead-side*7,bead-wing*19,white,bright,shade)
		pen.edge(bead-wing*12,bead+wing*15,white,2.9)
		if glint>0.01:
			var spark := knee.lerp(end,smoothstep(0.0,0.37,t))
			var length := 35*glint
			var flash := Color(white,glint)
			pen.tri(spark-normal*length,spark+spoke*4,spark+normal*length,flash,flash,flash)
			pen.tri(spark-normal*length,spark-spoke*4,spark+normal*length,flash,flash,flash)
			pen.edge(spark-spoke*20,spark+spoke*20,white,2.5)

func _draw() -> void:
	pen.c = self
	pen.pixel = clampf(1.0/maxf(0.01,get_screen_transform().x.length()),0.8,2.4)
	if sweep>0 and not wing.is_zero_approx(): _laurels()
	# The shield and the unshielded hull boundary use exactly the hit radius.
	pen.arc(Vector2.ZERO,R_SHIELD,BASE,6.1,0,TAU)
	if shield_ratio>0:
		var low := shield_ratio<=0.25
		pen.arc(Vector2.ZERO,R_SHIELD,Color(SHIELD,0.14 if low else 0.32),2,0,TAU)
		var half_span := PI*shield_ratio
		# Light stays inside the radius. The white end caps track remaining charge.
		var start := -PI/2-half_span
		var end := -PI/2+half_span
		pen.arc(Vector2.ZERO,R_SHIELD-3.2,Color(SHIELD,0.16),7.2,start,end)
		pen.arc(Vector2.ZERO,R_SHIELD,SHIELD,4.4 if low else 3.3,start,end)
		if shield_ratio<0.97:
			for side: int in [-1,1]:
				var n := Vector2.from_angle(-PI/2+half_span*side)
				if low: pen.edge(n*(R_SHIELD-5),n*(R_SHIELD+5),Color.WHITE,3.2)
				else: pen.disc(n*R_SHIELD,2.7,Color.WHITE)
	else:
		# Four broken brackets on the hit circle. No coloured shield remains.
		for i in 4:
			var a := PI/4+i*PI/2
			var n := Vector2.from_angle(a)
			pen.arc(Vector2.ZERO,R_SHIELD,BASE,10,a-0.23,a+0.23)
			pen.arc(Vector2.ZERO,R_SHIELD,Color("ff5367"),5.8,a-0.23,a+0.23)
			pen.edge(n*(R_SHIELD-8),n*R_SHIELD,Color("ff9782"),4)
	var heat := Color("ffda6e").lerp(Color("ff7744"),smoothstep(0.56,1.0,heat_ratio))
	if armor_drain>0:
		heat = Color("ff3751").lerp(Color("ff9c78"),armor_drain-0.55)
		pen.arc(Vector2.ZERO,R_OUTER,Color("bc1431",0.55*armor_drain),10+6*armor_drain,PI-HALF,PI+HALF)
		for i in 3:
			var u := Vector2.from_angle(PI+(i-1)*0.26)
			pen.edge(u*(R_OUTER+5),u*(R_OUTER+5+8*armor_drain),heat,4.2)
	_rail(PI-HALF,2*HALF,heat_ratio,DRY if locked else heat)
	if overload_at>0:
		var gate := Vector2.from_angle(PI-HALF+2*HALF*overload_at)
		pen.edge(gate*(R_OUTER-5),gate*(R_OUTER+4),BASE,6.0)
		var active := not locked and Model.Pacts.heat_power(heat_ratio,overload_at)>=1.0
		pen.edge(gate*(R_OUTER-4),gate*(R_OUTER+3),Color("fff3c2" if active else "ff8b49"),2.9)
		if overload_at<.75:
			var cross := gate.orthogonal()
			var rim := gate*(R_OUTER+12)
			var tip := gate*(R_OUTER+3)
			pen.tri(tip,rim-cross*6,rim+cross*6,BASE,BASE,BASE)
			var brass := Color("ffe8ac" if active else "ec8746")
			pen.tri(tip+gate,rim-cross*4,rim+cross*4,Color.WHITE if active else brass,brass,Color("844129"))
			if overload_at<.5: pen.edge(rim-cross*5+gate*3,rim+cross*5+gate*3,brass,2.3)
		if active and heat_ratio>overload_at:
			pen.arc(Vector2.ZERO,R_OUTER,Color("ff6638"),3.7,PI-HALF+2*HALF*overload_at,PI-HALF+2*HALF*heat_ratio)
	if heat_window>=0:
		# The outer rim empties as the locked cannon cools.
		for i in 5:
			var start := PI-HALF+i*(2*HALF/5)
			var fill := clampf(heat_window*5-i,0,1)
			if fill>0.01:
				pen.arc(Vector2.ZERO,R_OUTER+7,Color("ff6550") if not armor_drain else Color("ffd6ae"),3.9,start,start+fill*0.25)
	_fuel()
	var cap := Vector2.from_angle(PI+HALF)
	pen.edge(cap*(R_OUTER-3),cap*(R_OUTER+7),BASE,5.6)
	pen.edge(cap*(R_OUTER-2),cap*(R_OUTER+6),DRY if heat_ratio>=0.75 or locked else Color("d99962"),2.6)
	pen.flush()
