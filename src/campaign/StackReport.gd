extends RefCounted

# One read-only receipt for a single attempt. The launch snapshot includes
# purchases and departure bonuses, so a retry naturally starts at zero.
const Run := preload("DockRun.gd")

class Gain:
	var id: int
	var amount: int
	var total: int

	func _init(key: int, added: int, value: int) -> void:
		id = key
		amount = added
		total = value

	static func largest(a: Gain, b: Gain) -> bool:
		return a.id<b.id if a.amount==b.amount else a.amount>b.amount

var wave := 0
var discarded := false
var equipped := false
var combat := 0
var launch := 0
var factions: Array[Gain] = []
var modules: Array[Gain] = []

func empty_hint() -> String:
	return "查看插件的触发条件和层数上限" if equipped else "未装配战斗叠层插件"

func _init(run: Run) -> void:
	if not run or run.endless or run.before.is_empty(): return
	wave = run.wave
	for n: int in run.owners:
		if run.counts_growth(n) and not Run.DATA[n].has("when"):
			equipped = true
			break
	var base: Run.P = run.before.p
	var dock: PackedInt32Array = run.before.get("start_layers",base.layers)
	for t in base.layers.size():
		var amount := run.p.layers[t]-base.layers[t]
		if t<dock.size(): launch += maxi(0,base.layers[t]-dock[t])
		if amount>0:
			factions.append(Gain.new(t,amount,run.p.layers[t]))
			combat += amount
	for id: int in run.gains:
		var amount := int(run.gains[id])-int(run.before.gains.get(id,0))
		if amount>0:
			var activations := int(run.uses.get(id,0))-int(run.before.uses.get(id,0))
			modules.append(Gain.new(id,amount,activations))
	factions.sort_custom(Gain.largest)
	modules.sort_custom(Gain.largest)
