extends Node

const Archive := preload("res://src/persistence/VoyageArchive.gd")
const Reports := preload("res://src/ui/archive/ClearRecords.gd")
const Run := Archive.Run
const Snapshot := Archive.Checkpoint
const V := Run.Voyage
const P := Run.P
var count := 0
var failures := 0
var stamp := "isolated-test-"+Crypto.new().generate_random_bytes(12).hex_encode()
var profile := Archive.new()

func check(result: bool, detail: String) -> void:
	count += 1
	if not result:
		if failures<10: push_error(detail)
		failures += 1

func fresh() -> Run:
	var r := Run.new()
	r.run_id = stamp
	r.set_bans([1,3,4,8,9,12,16])
	r.stock_rng.seed = 538
	r.fleet_rng.seed = 907
	return r

func reload_data() -> Archive:
	var reader := Archive.new()
	reader.version = stamp
	reader.open()
	return reader

func roundtrip(r: Run, stop: String) -> Run:
	check(profile.remember(r,stop),"write "+stop)
	profile = reload_data()
	var copy := profile.resume()
	check(copy!=null and profile.progress.get("stop")==stop and not profile.recovered,"read "+stop)
	if not copy: return r
	check(copy.wave==r.wave and copy.p.funds==r.p.funds and copy.rescues==r.rescues,"money and rescue tokens")
	check(copy.bans==r.bans and copy.schedule==r.schedule and copy.offers==r.offers and copy.pool==r.pool,"shop + stock")
	check(copy.slots==r.slots and copy.p.layers==r.p.layers and copy.p.pieces==r.p.pieces,"loadout and layers")
	check(copy.fleet_rng.state==r.fleet_rng.state and copy.stock_rng.state==r.stock_rng.state and copy.p.rng.state==r.p.rng.state,"all RNG positions")
	check(copy.ledger.score==r.ledger.score and copy.ledger.awards==r.ledger.awards and copy.burden.history==r.burden.history,"immutable points")
	if r.voyage: check(copy.voyage.groups==r.voyage.groups and copy.voyage.total==r.voyage.total and copy.voyage.boss_key==r.voyage.boss_key,"same opponents")
	return copy

func disk_checks() -> void:
	profile = reload_data()
	var r := roundtrip(fresh(),"opening")
	r.enter()
	r.frozen = true
	r.keep.append(0)
	r.config[82] = 0
	r.difficulty = V.NORMAL
	r.voyage.difficulty = r.difficulty
	r = roundtrip(r,"dock")
	check(r.frozen and r.keep==[0] and r.config.get(82)==0,"shelf flags and dispatch")
	check(r.difficulty==V.NORMAL and r.voyage.difficulty==V.NORMAL,"new voyage difficulty survives load")
	var legacy := profile.progress.duplicate(true)
	legacy.erase("difficulty")
	legacy.erase("waiting")
	legacy.pending.append({"type":0,"choices":[1,2,3]})
	var restored := Snapshot.restore(legacy)
	check(restored.difficulty==V.HARD and restored.voyage.difficulty==V.HARD and restored.pending[0].left==1,"older runs keep hard balance and their outstanding choice")
	var twin := profile.resume()
	r.refresh()
	twin.refresh()
	check(r.offers==twin.offers and r.p.funds==twin.p.funds,"draw sequence persists")
	r = roundtrip(r,"dock")
	var stable := profile.revision
	profile.discover("K")
	profile.discover("mirror")
	profile.flush()
	var file := FileAccess.open(profile.path(profile.revision%2),FileAccess.WRITE)
	file.store_string("interrupted")
	file.close()
	profile = reload_data()
	check(profile.recovered and profile.revision==stable and profile.resume().wave==1,"recover previous intact generation")
	profile.discover("S")
	profile.discover("mirror")
	profile.flush()
	check(reload_data().seen=={"S":true},"only roster keys persist")
	var other := Archive.new()
	other.version = stamp+"-other"
	other.open()
	check(other.progress.is_empty() and other.records.is_empty() and other.seen.is_empty(),"isolate versions")
	check(other.read_generation(profile.path(profile.revision%2)).is_empty(),"reject renamed foreign version")
	var choices := r.eligible_cards(r.tier+1).slice(0,3)
	r.pending.append({"type":0,"choices":choices,"left":2})
	r.waiting.append({"id":1,"stock":true})
	r.pool[1] -= 1
	r = roundtrip(r,"dock")
	check(choices.size()==3 and r.pending[0].choices==choices and r.pending[0].left==2 and r.waiting==[{"id":1,"stock":true}],"remaining picks and reserved cargo")
	r.pending.clear()
	r.unpack()
	check(r.waiting.is_empty() and r.at(8)==1,"reserved cargo is claimed only once after load")
	var cash := r.p.funds
	r.leave()
	r = roundtrip(r,"battle")
	r.reset_battle()
	r.p.layers[0] = 320
	r = roundtrip(r,"rescue")
	check(r.refit() and r.rescues==1 and r.p.layers[0]==0 and r.p.funds==cash,"refitting after a restored defeat rolls back only battle income")
	r.leave()
	r = roundtrip(r,"battle")
	r.reset_battle()
	check(r.rescues==1 and r.ledger.score==0,"no free lives on reopening")
	var invalid := profile.progress.duplicate(true)
	invalid.difficulty = V.HARD+1
	check(Snapshot.restore(invalid)==null,"reject invalid difficulty before rendering saved voyages")
	invalid = profile.progress.duplicate(true)
	invalid.waiting = [{"id":Run.DATA.size(),"stock":true}]
	check(Snapshot.restore(invalid)==null,"reject out-of-range reserved rewards")
	invalid.waiting = [{"id":1}]
	check(Snapshot.restore(invalid)==null,"require the stock source for reserved rewards")
	invalid = profile.progress.duplicate(true)
	invalid.slots.pop_back()
	check(Snapshot.restore(invalid)==null,"reject incomplete slots")

func score_checks() -> void:
	var r := fresh()
	var expected := 0
	var factor := 1.0
	var count_contracts := 0
	var next_cash := 0
	for w in range(1,16):
		r.enter()
		check(r.p.funds==r.base_pay()+next_cash and r.burden.next_funds==0,"temporary funds only in next port "+str(w))
		check(r.income.get("苦难奖励",0)==next_cash,"identify allowance on ledger")
		next_cash = 0
		r.leave()
		r.reset_battle()
		check(r.p.funds==0,"unspent funds expire")
		var value := roundi(100.0*V.HULL_CURVE[w]*V.HIT_CURVE[w]*factor)
		check(r.ledger.award(r.voyage)==value and r.ledger.award(r.voyage)==0,"no duplicate points "+str(w))
		expected += value
		check(r.ledger.score==expected and r.ledger.campaign_score==expected,"score sum")
		if w==1: check(r.ledger.score==100,"opening 100")
		if w in [4,8,14]:
			check(r.burden.offer(r),"draft offered")
			var options := r.burden.choices.duplicate(true)
			r = roundtrip(r,"draft")
			check(r.burden.offer(r) and r.burden.choices==options,"cannot reroll on load")
			var pick := -1
			for i in 3:
				var card := r.burden.choices[i]
				check(card.funds==card.grade+1 and card.score==card.funds*5,"all grades tied to allowances and points")
				if card.grade==count_contracts: pick = i
			var choices := r.burden.targets(r,pick)
			check(r.burden.accept(r,pick,choices[0] if choices.size() else -1),"draft awarded")
			count_contracts += 1
			next_cash = count_contracts
			factor *= 1+count_contracts*0.05
			check(r.ledger.score==expected and is_equal_approx(r.burden.score_rate,factor),"not retroactive")
			check(not r.burden.accept(r,pick),"no repeat")
		elif w<15: r = roundtrip(r,"won")
	profile.record_clear(r)
	profile.record_clear(r)
	check(profile.records.size()==1,"deduplicate final victory")
	var saved: Dictionary = profile.records[0].duplicate(true)
	r.transition = {"armor":83.0}
	r.fitting = true
	r = roundtrip(r,"fitting")
	for i in 4: r.slots[i] = r.card([1,19,68,85][i])
	r.rebuild()
	check(r.seal(),"seal")
	r = roundtrip(r,"battle")
	check(r.ledger.award(r.voyage)==0 and r.ledger.score==expected,"ordinary endless waves are worth zero")
	for i in 3:
		r.voyage = V.new(15,r.fleet_rng,"",r.burden,4*(i+1),i)
		var old_power := r.burden.power
		var prize := roundi(100*r.voyage.hull_scale*r.voyage.hit_scale*factor)
		check(r.ledger.award(r.voyage)==prize and r.ledger.award(r.voyage)==0,"unique endless points")
		expected += prize
		r.ledger.record_boss(true)
		check(r.burden.offer_endless(r),"extra contract")
		r = roundtrip(r,"overtime")
		var layers := r.p.layers.duplicate()
		var old_funds := r.p.funds
		check(r.next_challenge(i) and not r.next_challenge(i),"choice commits once")
		factor *= 1+0.05*(i+1)
		check(r.voyage.endless==4*(i+1)+1 and is_equal_approx(r.voyage.score_rate,factor) and is_equal_approx(r.voyage.bonus_damage,old_power*(1+r.burden.SIZE[1][i]/100.0)),"next wave receives increased damage and multiplier")
		for t in 18:
			var add := 5*(i+1) if r.p.active(t) and t not in [P.SOLO,P.SEAT] else 0
			check(r.p.layers[t]==layers[t]+add,"only active stackable factions get direct rewards")
		check(r.p.lock_layers and r.p.funds==old_funds and r.ledger.score==expected,"no cash or other points")
		r = roundtrip(r,"battle")
	profile.retire(r)
	profile = reload_data()
	var result := profile.records[0]
	check(result.build==saved.build and result.history==saved.history and result.score==saved.score,"clear snapshots never mutate")
	check(result.endless.ended and result.endless.score==expected and result.endless.bosses==3 and result.endless.history.size()==3,"one linked history")
	check(profile.progress.is_empty(),"dead run cannot resume")

func allowance_checks() -> void:
	var r := fresh()
	r.enter()
	r.slots[8] = r.card(13)
	r.rebuild()
	r.credit("苦难奖励",3)
	check(r.earnings()==0 and r.temporary_balance()==3,"allowance excluded from economic profit")
	check(r.pay(1) and r.temporary_balance()==2 and r.deposit_balance()==4,"spend allowance first")
	check(r.pay(4) and r.deposits()>0 and r.temporary_balance()==0,"ordinary funds can be saved")
	r.settle()
	check(r.saved==2 and r.p.funds==0,"only deposited principal carries forward")
	for amount in 8:
		check(r.shipyard_count(amount)==[0,0,1,1,2,2,2,2][amount],"shipyard preview matches capped pairs")

func patch_save() -> void:
	var dir := ProjectSettings.globalize_path("user://"+stamp)
	if DirAccess.make_dir_absolute(dir)!=OK:
		check(false,"cannot isolate patch save")
		return
	var old := Archive.new()
	old.version = "0.7.0"
	old.open(dir)
	var run := fresh()
	run.enter()
	old.discover("K")
	old.remember(run,"dock")
	var latest := Archive.new()
	latest.open(dir)
	check(latest.progress==old.progress,"0.9 also finds 0.7.0 when no patch save exists")
	var current := Archive.new()
	current.version = "0.7.1"
	current.open(dir)
	check(current.seen.has("K") and current.progress==old.progress and current.resume().pool==run.pool,"patch reads previous dock and sightings")
	current.discover("D")
	current.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("D") and latest.progress==current.progress,"0.9 prefers 0.7.1 over 0.7.0")
	var previous := Archive.new()
	previous.version = "0.8.0"
	previous.open(dir)
	previous.discover("J")
	previous.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("J") and latest.resume().pool==run.pool,"0.9 prefers 0.8 and retains inventory")
	var kept := previous.progress.duplicate(true)
	var prior_patch := Archive.new()
	prior_patch.version = "0.9.0"
	prior_patch.open(dir)
	prior_patch.discover("R")
	prior_patch.remember(run,"dock")
	var kept_patch := prior_patch.progress.duplicate(true)
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("R") and latest.progress==kept_patch and latest.resume().pool==run.pool,"fallback to the 0.9.0 voyage and sightings")
	var released := Archive.new()
	released.version = "0.9.1"
	released.open(dir)
	released.discover("Y")
	released.remember(run,"dock")
	kept_patch = released.progress.duplicate(true)
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("Y") and latest.migrating and latest.progress==kept_patch and latest.prefix!=released.prefix,"0.9.2 reads the latest 0.9.1 files without sharing a destination")
	var target := latest.path((latest.revision+1)%2)
	latest.progress.erase("stop")
	latest.dirty = true
	check(not latest.flush() and latest.dirty,"verify the first migrated checkpoint before publishing")
	check(not FileAccess.file_exists(target),"a rejected migration does not shadow the previous version")
	var interrupted := FileAccess.open(target+".pending",FileAccess.WRITE)
	interrupted.store_string("interrupted")
	interrupted.close()
	latest = Archive.new()
	latest.open(dir)
	check(latest.progress==kept_patch and latest.warning=="","an interrupted first write still opens the last compatible save")
	latest.retire(run)
	check(not latest.dirty and not FileAccess.file_exists(target+".pending"),"a successful migration replaces the incomplete staging file")
	var again := Archive.new()
	again.open(dir)
	check(again.progress.is_empty() and again.seen.has("Y"),"0.9.2 retirement survives restart")
	interrupted = FileAccess.open(target,FileAccess.WRITE)
	interrupted.store_string("damaged")
	interrupted.close()
	again = Archive.new()
	again.open(dir)
	check(again.progress.is_empty() and again.warning!="","a damaged published save still blocks older voyages")
	var untouched := Archive.new()
	untouched.version = released.version
	untouched.open(dir)
	check(untouched.progress==kept_patch and untouched.seen.has("Y"),"0.9.1 save survives retirement in 0.9.2")
	previous.open(dir)
	check(previous.progress==kept,"0.8 save survives retirement in 0.9")
	current.retire(run)
	var reload := Archive.new()
	reload.version = current.version
	reload.open(dir)
	check(reload.progress.is_empty() and reload.seen.has("K") and old.read_generation(old.path(1)).progress==old.progress,"patch never resurrects or edits a retired run")
	for file: String in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)

func old_catalogue(run: Run) -> Dictionary:
	var data := Snapshot.capture(run,"battle")
	for pool: Dictionary in [data.pool,data.berth.pool]:
		for n in range(122,Run.DATA.size()): pool.erase(n)
	for p: Dictionary in [data.p,data.before.p,data.berth.p]:
		for key: String in ["honor_mask","fuse_rank","ember_rank"]: p.erase(key)
	return data

func catalogue_checks() -> void:
	var r := fresh()
	r.enter()
	r.leave()
	var old := old_catalogue(r)
	# Ember and Luck are suspended, but these models also used to have
	# Solo or Focus. A first and a second restore must keep both playable.
	old.slots[0] = r.card(17,true)
	old.offers[0] = 36
	for pool: Dictionary in [old.pool,old.berth.pool]:
		pool[17] = 0
		pool[36] = 0
		pool[101] = 0
	old.before.p.pieces[P.SOLO] = 1
	old.before.p.promoted = P.HEAT
	old.p.layers[P.ASH] = 11
	old.before.p.layers[P.ASH] = 11
	var copy := Snapshot.restore(old)
	check(copy.has(17) and copy.quality(17)==2 and copy.p.layers[P.ASH]==11,"existing elite remains active with current badge")
	check(copy.offer_tags(0)==[P.LUCK] and 36 not in copy.excluded[P.LUCK],"previously stocked shelf stays valid")
	check(copy.pool[101]==0 and copy.pool[122]==r.pool[122] and copy.pool[129]==r.pool[129],"new stock respects bans without replenishing exhausted copies")
	check(copy.stock_rng.state==r.stock_rng.state and copy.gains==r.gains,"resume never replays arrival or a purchase")
	copy.reset_battle()
	check(not copy.p.pieces[P.SOLO] and copy.p.pieces[P.ASH]==1 and copy.p.promoted==-1,"retry recompiles the current loadout")
	copy = Snapshot.restore(Snapshot.capture(copy,"battle"))
	check(copy.has(17) and copy.offer_tags(0)==[P.LUCK] and copy.pool[101]==0,"continuation survives a second save")
	check(copy.refit() and copy.has(17) and copy.pool[122]==r.pool[122] and copy.pool[101]==0,"refit restores stock from the same edition")
	check(17 in fresh().blocked and 36 in fresh().blocked,"unrelated new voyages keep the current bans")
	var banned := Run.new()
	banned.set_bans([0,1,2,6,7,8,9])
	banned.enter()
	banned.leave()
	old = old_catalogue(banned)
	old.pool[101] = 0
	old.berth.pool[101] = 0
	copy = Snapshot.restore(old)
	check(copy.pool[101]==Run.Stock.supply(101) and copy.berth.pool[101]==copy.pool[101],"Anneal joins old stock when only its former major is suspended")

func report_checks() -> void:
	var build := Archive.build_of(fresh())
	build.erase("honor_mask")
	build.pieces[P.HEAT] = 2
	build.pieces[P.AIM] = 2
	build.pieces[P.VOLLEY] = 1
	build.pieces[P.SEAT] = 1
	var endless := build.duplicate(true)
	endless.honor_mask = 1
	var record := {"version":"0.8.0","build":build,"endless":{"build":endless}}
	var saved := record.duplicate(true)
	for i in 2:
		var old := Reports.report_pacts(build,Reports.legacy_build(record,build))
		check(old.count_for(P.HEAT)==2 and not old.active(P.HEAT) and not old.active(P.SEAT),"one Honor did not activate a pre-0.9 major or itself")
		check(old.active(P.AIM) and not old.active(P.VOLLEY),"historical secondary counts are displayed as saved")
		var live := Reports.report_pacts(endless,Reports.legacy_build(record,endless))
		check(live.active(P.HEAT) and live.active(P.SEAT) and live.count_for(P.RAM)==0,"later endless build uses its own Honor mask")
	check(record==saved,"switching reports leaves both builds untouched")
	check(Reports.legacy_build({"version":"0.7.1"},build) and not Reports.legacy_build({"version":"0.9.0"},build),"only known pre-0.9 builds use historical rules")
	build.pieces[P.SEAT] = 2
	build.pieces[P.HEAT] = 5
	var two := Reports.report_pacts(build,true)
	check(two.count_for(P.SEAT)==2 and two.active(P.SEAT) and two.count_for(P.HEAT)==5 and two.advanced(P.HEAT),"two old Honors reduced the major threshold without adding pieces")
	check(Reports.report_card(101,true).tags==[0,10] and Reports.report_card(114,true).tags==[1,11,15],"report badges from the original catalogue")
	check(Reports.report_card(28,true).tier==2 and Reports.report_card(28,false).tier==4 and P.SEAT not in Run.DATA[114].tags,"historical tiers and tags do not alter live cards")

func _ready() -> void:
	report_checks()
	catalogue_checks()
	patch_save()
	allowance_checks()
	disk_checks()
	score_checks()
	for index in 2:
		var name := profile.path(index)
		if FileAccess.file_exists(name) and name.contains(stamp): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	print("Archive checks: ",count," failures: ",failures)
	get_tree().quit(failures)
