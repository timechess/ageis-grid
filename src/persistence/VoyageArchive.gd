extends RefCounted

# Two alternating, checksummed generations. An interruption while writing one
# cannot truncate the other. The decoder does not permit object construction.
const Checkpoint := preload("Checkpoint.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const SCHEMA := 1
const SIGNATURE := "AEG6"
var version := str(ProjectSettings.get_setting("application/config/version"))
var prefix := ""
var revision := 0
var progress := {}
var records: Array[Dictionary] = []
var seen := {}
var warning := ""
var recovered := false
var dirty := false

func open(directory := "user://") -> void:
	prefix = directory.path_join("voyage-"+version)
	# These builds share the checkpoint schema and every card ID. Even a
	# broken generation must not resurrect a run from an older version.
	var source := version
	var compatible := ["0.9.1","0.9.0","0.8.0","0.7.1","0.7.0"]
	if version in compatible:
		for candidate: String in compatible.slice(compatible.find(version)):
			var base := directory.path_join("voyage-"+candidate)
			if FileAccess.file_exists(path(0,base)) or FileAccess.file_exists(path(1,base)):
				source = candidate
				break
	var from_prefix := directory.path_join("voyage-"+source)
	var best := {}
	var broken := false
	for index in 2:
		var name := path(index,from_prefix)
		if not FileAccess.file_exists(name): continue
		var data := read_generation(name,source)
		if data.is_empty():
			broken = true
			continue
		if data.seq>best.get("seq",-1): best = data
	if best.size():
		revision = best.seq
		progress = best.progress
		records.assign(best.records)
		seen = best.seen
	recovered = broken and not best.is_empty()
	if broken: warning = "已恢复上一份有效存档" if recovered else "存档损坏，未能读取进度"

func path(index: int, base := prefix) -> String:
	return base+"-"+str(index)+".dat"

static func digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

func read_generation(name: String, expected_version := version) -> Dictionary:
	var file := FileAccess.open(name,FileAccess.READ)
	if not file or file.get_length()<44 or file.get_buffer(4).get_string_from_ascii()!=SIGNATURE: return {}
	var expected := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length()-36)
	file.close()
	if digest(bytes)!=expected: return {}
	var payload: Variant = bytes_to_var(bytes)
	if not payload is Dictionary: return {}
	if payload.get("schema")!=SCHEMA or payload.get("version")!=expected_version: return {}
	if not payload.get("seq") is int or payload.seq<1: return {}
	if not payload.get("progress") is Dictionary or not payload.get("records") is Array or not payload.get("seen") is Dictionary: return {}
	if payload.progress.size() and not Checkpoint.valid(payload.progress): return {}
	return payload

func flush() -> bool:
	if not dirty or prefix=="": return true
	var seq := revision+1
	var bytes := var_to_bytes({"schema":SCHEMA,"version":version,"seq":seq,
		"progress":progress,"records":records,"seen":seen})
	var file := FileAccess.open(path(seq%2),FileAccess.WRITE)
	if not file: return write_failed()
	file.store_buffer(SIGNATURE.to_ascii_buffer())
	file.store_buffer(digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error()==OK and file.get_length()==bytes.size()+36
	file.close()
	if not ok: return write_failed()
	dirty = false
	revision = seq
	warning = ""
	return true

func write_failed() -> bool:
	warning = "存档写入失败，请检查磁盘空间与目录权限"
	return false

func discover(key: String) -> void:
	if key not in Stats.ROWS or seen.has(key): return
	seen[key] = true
	dirty = true

func remember(run: Run, stop: String) -> bool:
	if run.run_id=="": return true
	progress = Checkpoint.capture(run,stop)
	if run.endless: update_endless(run,false)
	dirty = true
	return flush()

func resume() -> Run:
	return Checkpoint.restore(progress) if progress.size() else null

func retire(run: Run) -> void:
	if run.run_id=="": return
	if run.endless: update_endless(run,true)
	progress = {}
	dirty = true
	flush()

func record_clear(run: Run) -> void:
	if run.run_id=="" or run.wave!=15 or run.endless or not run.ledger.awards.size(): return
	if run.ledger.awards[-1].wave!=15: return
	for record in records:
		if record.run_id==run.run_id: return
	# Freeze this exact victory build. Refit and overtime update a distinct view.
	records.push_front({"run_id":run.run_id,"date":Time.get_datetime_string_from_system(false,true),
		"version":version,"difficulty":run.difficulty,"bans":run.bans.duplicate(),"bosses":run.schedule.duplicate(),
		"build":build_of(run),"history":run.burden.history.duplicate(true),
		"awards":run.ledger.awards.duplicate(true),"score":run.ledger.campaign_score,
		"dealt":run.ledger.dealt,"taken":run.ledger.taken,"rescues":run.rescues,"endless":{}})
	dirty = true

static func build_of(run: Run) -> Dictionary:
	return {"slots":run.slots.slice(0,8,1,true),"layers":run.p.layers.duplicate(),
		"pieces":run.p.pieces.duplicate(),"honor_mask":run.p.honor_mask,"cargo":run.slots.slice(8,18,1,true)}

func update_endless(run: Run, ended: bool) -> void:
	for record in records:
		if record.run_id!=run.run_id: continue
		record.endless = {"wave":run.voyage.endless,"bosses":run.ledger.extra_bosses,
			"score":run.ledger.score,"dealt":run.ledger.extra_dealt,"taken":run.ledger.extra_taken,
			"history":run.burden.history.slice(record.history.size(),run.burden.history.size(),1,true),
			"build":build_of(run),"ended":ended,
			"awards":run.ledger.awards.slice(record.awards.size(),run.ledger.awards.size(),1,true)}
		break
