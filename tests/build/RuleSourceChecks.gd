extends Node

const Forecast := preload("res://src/ui/DockForecast.gd")
const Guns := preload("res://src/build/FireControl.gd")
const Run := Forecast.Run
const P := Run.P
var count := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func _ready() -> void:
	for elite: bool in [false,true]:
		var r := Run.new()
		for id: int in [51,72,126]:
			r.slots[r.owners.size()] = {"id":id,"elite":elite}
			r.rebuild()
		for tag: int in [P.HEAT,P.FOLD,P.AIM,P.VOLLEY]: r.p.pieces[tag] = 6
		for layers: int in [0,44,45,59,60,300]:
			r.p.layers.fill(layers)
			r.p.compile_stats()
			var damage := r.p.attached*(1.0+Guns.well_bonus(r))
			check(damage>0 and ("%.2f"%damage) in Forecast.mode(r,51),"51 attached")
			var sparks := r.p.sparks(true)
			check(sparks>0 and str(sparks) in Forecast.mode(r,72),"72 sparks")
			check(("%.0f%%"%(r.magnitude(126)*100)) in Forecast.mode(r,126),"126 lance")
	print("RuleSource checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
