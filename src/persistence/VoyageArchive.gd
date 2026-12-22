extends RefCounted

# Two alternating, checksummed generations. An interruption while writing one
# cannot truncate the other. The decoder does not permit object construction.
const Checkpoint := preload("Checkpoint.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const SCHEMA := 1
const SIGNATURE := "AEG6"
const FILES := ["voyage-","survival-","auto-","rush-"]
var mode: int = Run.Mode.STANDARD
var version := str(ProjectSettings.get_setting("application/config/version"))
var prefix := ""
var revision := 0
var progress := {}
var records: Array[Dictionary] = []
var seen := {}
var warning := ""
var recovered := false
var dirty := false
var migrating := false
var retry_steps := 0

func open(directory := "user://",kind: int = Run.Mode.STANDARD) -> void:
	mode = kind
	var stem: String = FILES[mode]
	prefix = directory.path_join(stem+version)
	# Import histories, even when a ruleset change has retired the voyage.
	# A broken generation must not resurrect an older version.
	var source := version
	var compatible := ["0.9.2","0.9.1","0.9.0","0.8.0","0.7.1","0.7.0"]
	if version==str(ProjectSettings.get_setting("application/config/version")) and version not in compatible:
		compatible.push_front(version)
	if version in compatible:
		for candidate: String in compatible.slice(compatible.find(version)):
			var base := directory.path_join(stem+candidate)
			if FileAccess.file_exists(path(0,base)) or FileAccess.file_exists(path(1,base)):
				source = candidate
				break
	var from_prefix := directory.path_join(stem+source)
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
	migrating = source!=version and not best.is_empty()
	recovered = broken and not best.is_empty()
	if best.get("expired",false):
		# Preserve both original generations until a normal save.
		warning = "旧版航程无法续玩，战报与图鉴已保留。"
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
	if not payload.progress.is_empty():
		if payload.progress.get("mode",Run.Mode.STANDARD)!=mode: return {}
		var rules: Variant = payload.progress.get("ruleset",1)
		if not rules is int or rules>Checkpoint.RULESET: return {}
		if rules<Checkpoint.RULESET:
			payload.progress = {}
			payload.expired = true
		else:
			if not Checkpoint.valid(payload.progress): return {}
	return payload

# Throttle only background writes. Checkpoints and explicit exits always try now.
func battle_step() -> void:
	if not dirty: return
	if retry_steps>0:
		retry_steps -= 1
		if retry_steps>0: return
	flush()

func flush() -> bool:
	if not dirty or prefix=="": return true
	var seq := revision+1
	var bytes := var_to_bytes({"schema":SCHEMA,"version":version,"seq":seq,
		"progress":progress,"records":records,"seen":seen})
	# Even an incomplete file under the new version's name blocks older saves.
	# Publish the first migrated generation only after it can be read back.
	var target := path(seq%2)
	var name := target+".pending" if migrating else target
	var file := FileAccess.open(name,FileAccess.WRITE)
	if not file: return write_failed()
	file.store_buffer(SIGNATURE.to_ascii_buffer())
	file.store_buffer(digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error()==OK and file.get_length()==bytes.size()+36
	file.close()
	if not ok: return write_failed()
	if migrating:
		if read_generation(name).get("seq")!=seq or DirAccess.rename_absolute(name,target)!=OK:
			return write_failed()
		migrating = false
	dirty = false
	retry_steps = 0
	revision = seq
	warning = ""
	return true

func write_failed() -> bool:
	retry_steps = 60
	warning = "存档写入失败，请检查磁盘空间与目录权限"
	return false

func discover(key: String) -> void:
	if key not in Stats.ROWS or seen.has(key): return
	seen[key] = true
	dirty = true

func remember(run: Run, stop: String) -> bool:
	if run.run_id=="": return true
	if mode!=run.mode: return false
	if run.rush:
		if run.rush.practice: return false
		if stop=="battle":
			if run.rush.cleared!=0 or run.rush.finished: return false
		elif stop!="interval" or not run.rush.finished: return false
	progress = Checkpoint.capture(run,stop)
	if run.endless: update_endless(run,false)
	dirty = true
	return flush()

func resume() -> Run:
	return Checkpoint.restore(progress) if progress.size() else null

func retire(run: Run) -> void:
	if run.run_id=="" or mode!=run.mode: return
	if run.endless: update_endless(run,true)
	progress = {}
	dirty = true
	flush()

func record_clear(run: Run) -> void:
	if run.run_id=="" or run.mode!=mode or run.survival or run.rush or run.wave!=15 or run.endless or not run.ledger.awards.size(): return
	if run.ledger.awards[-1].wave!=15: return
	for record in records:
		if record.run_id==run.run_id: return
	# Freeze this exact victory build. Refit and overtime update a distinct view.
	records.push_front({"run_id":run.run_id,"date":Time.get_datetime_string_from_system(false,true),
		"version":version,"difficulty":run.difficulty,"bans":run.bans.duplicate(),"bosses":run.schedule.duplicate(),
		"strategy":run.strategy,"frame":run.tactics.get("frame",0),
		"build":build_of(run),"history":run.burden.history.duplicate(true),
		"awards":run.ledger.awards.duplicate(true),"score":run.ledger.campaign_score,
		"dealt":run.ledger.dealt,"taken":run.ledger.taken,"rescues":run.rescues,"endless":{}})
	if run.mode==Run.Mode.AUTO: records[0].defense = run.defense
	dirty = true

# A room has its own id. Team clears neither overwrite a solo checkpoint
# nor invent a personal score for the shared boss.
func record_team(run: Run,state: Dictionary,me: int) -> bool:
	if not run or not run.cooperative or run.mode!=mode or state.stage!="end" or not state.win or state.wave!=15: return false
	if not state.pilots.has(me) or not Run.Strategy.valid(run.strategy) or state.pilots[me].strategy!=run.strategy: return false
	var key: String = "crew-"+state.id
	for row: Dictionary in records:
		if row.run_id==key: return false
	var members := []
	for id: int in state.order:
		var pilot: Dictionary = state.pilots[id]
		members.append({"name":pilot.name,"strategy":pilot.strategy,"frame":pilot.get("frame",0),
			"life":pilot.life,"self":id==me,"damage":int(state.core.get("damage",{}).get(id,0))})
	records.push_front({"run_id":key,"date":Time.get_datetime_string_from_system(false,true),
		"version":version,"difficulty":run.difficulty,"bans":state.bans.duplicate(),"bosses":state.bosses.duplicate(),
		"strategy":run.strategy,"frame":state.pilots[me].get("frame",0),"team":members,"last_wave":run.wave,
		"build":build_of(run),"history":run.burden.history.duplicate(true),"awards":[],
		"dealt":run.ledger.dealt,"taken":run.ledger.taken,"defense":state.pilots[me].life,"endless":{}})
	dirty = true
	return flush()

# Keep one report per run. A resume, rescue or new wave updates the same row.
func record_attempt(run: Run) -> void:
	if mode!=run.mode or run.run_id=="" or (run.rush and run.rush.practice): return
	var old: Dictionary = records[0] if not records.is_empty() else {}
	var report := {"run_id":run.run_id,"difficulty":run.difficulty,"date":Time.get_datetime_string_from_system(false,true)}
	if run.rush:
		report.cleared = run.rush.cleared
		report.boss = run.voyage.boss_key
		report.order = run.rush.order.slice(0,run.rush.losses.size())
		report.losses = run.rush.losses.duplicate()
		if old.get("run_id")==run.run_id:
			# A new shuffle clears the live damage ledger. Keep each completed
			# circuit once, without copying the whole run into every checkpoint.
			report.previous = old.get("previous",[])
			if old.order.size()==Stats.BOSSES.size() and report.order.size()==1:
				report.previous.append({"order":old.order,"losses":old.losses})
	elif run.survival:
		report.cleared = run.survival.cleared(run)
		report.bosses = run.survival.bosses(run)
		report.build = build_of(run)
	else: return
	var best: Dictionary = old.get("best",{}).duplicate()
	best[run.difficulty] = maxi(best.get(run.difficulty,0),report.cleared)
	report.best = best
	if old.get("run_id")==run.run_id: records[0] = report
	else: records.push_front(report)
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
