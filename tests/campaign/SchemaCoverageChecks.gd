extends Node

const Save := preload("res://src/persistence/Checkpoint.gd")
const Fields := Save.Fields
const Run := Save.Run
const SPECIAL := ["difficulty","survival","rush","pilot_ticks","pilot_since","defense",
	"fleet_rng","stock_rng","p","voyage","burden","ledger","before","berth"]
const TRANSIENT := ["port","actions","lane","unpacking","last_loss","final_reserve","clock_origin",
	"timed_out","excluded","owners","yard_target","yard_layers","last_discovery"]
const DERIVED := ["armor","shield","armor_regen","shield_regen","immune","heat","fuel","cost",
	"no_heat","base","bonus","crit","rate","extra","attached","trail","durability","life","duration"]
var rng := RandomNumberGenerator.new()
var count := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func verify(source: Object, target: Object, keys: Array, exceptions: Array) -> void:
	var remaining := keys + exceptions
	for prop: Dictionary in source.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var key := String(prop.name)
			check(key in remaining,"Unclassified field " + key)
			remaining.erase(key)
	check(remaining.is_empty(),"Stale fields " + str(remaining))
	for key: String in keys:
		var value: Variant = source.get(key)
		var n := rng.randi_range(2,99)
		match typeof(value):
			TYPE_BOOL: source.set(key,not value)
			TYPE_INT: source.set(key,n)
			TYPE_FLOAT: source.set(key,rng.randf())
			TYPE_STRING: source.set(key,str(n))
			TYPE_DICTIONARY: value.test = n
			TYPE_ARRAY:
				if value.get_typed_builtin()==TYPE_DICTIONARY: value.append({"test":n})
				else: value.append(n)
			TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_STRING_ARRAY:
				value.append(str(n) if value is PackedStringArray else n)
				source.set(key,value)
			_: check(false,"Missing generator " + key)
	var data := Fields.capture(source,keys)
	Fields.restore(target,bytes_to_var(var_to_bytes(data)),keys)
	for key: String in keys:
		check(source.get(key)==target.get(key),"Round trip " + key)

func _ready() -> void:
	rng.seed = 20261222
	var r := Run.new()
	r.set_bans([0,1,2]+Run.Stock.DRAWABLE_MINORS.slice(0,4))
	r.choose_strategy(1)
	r.wave = 1
	r.schedule = [1,2,3,4]
	r.voyage = Save.Plan.new(1,rng)
	r.spent = rng.randi_range(1,100)
	r.p.funds = rng.randi_range(1,100)
	r.ledger.score = rng.randi_range(1,100)
	r.burden.hull = rng.randf_range(1,2)
	var saved := Save.capture(r,"dock")
	var restored := Save.restore(bytes_to_var(var_to_bytes(saved)))
	check(restored!=null and Save.capture(restored,"dock")==saved,"Checkpoint round trip")
	check(Run.FORECAST_STATE==Save.PORT+["mode","cooperative","strategy","events","tactics","bounty","waiting","bans","blocked"],"Forecast scope")
	var other := Run.new()
	verify(r.port,other.port,[],["_host","r"])
	verify(r.p,other.p,Save.FACTIONS,DERIVED+["rng","cannon_bonus","hull_bonus"])
	verify(r.burden,other.burden,Save.CONTRACT,[])
	verify(r.ledger,other.ledger,Save.LOGBOOK,["audit"])
	verify(r.voyage,Save.Plan.new(1,rng),Save.FORMATION,
		["mode","difficulty","cooperative","seat","core_hp","part_basis","bounty","extra"])
	verify(r,other,Run.FORECAST_STATE,SPECIAL+TRANSIENT)
	print("SchemaCoverage checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))
