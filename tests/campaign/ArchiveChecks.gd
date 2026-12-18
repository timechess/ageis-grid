extends Node

const Archive := preload("res://src/persistence/VoyageArchive.gd")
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
	r.config[28] = 3
	r = roundtrip(r,"dock")
	check(r.frozen and r.keep==[0] and r.config.get(28)==3,"shelf flags and dispatch")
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
	r.pending.append({"type":0,"choices":[3,4,5]})
	r.pin = 3
	r.rerolls = 1
	r = roundtrip(r,"dock")
	check(r.pending[0].choices==[3,4,5] and r.pin==3 and r.rerolls==1,"choice state")
	r.pending.clear()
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
	check(r.pay(4) and r.can_deposit() and r.temporary_balance()==0,"ordinary funds can be saved")
	r.settle()
	check(r.saved==2 and r.p.funds==0,"only deposited principal carries forward")
	for amount in 8:
		check(Run.shipyard_count(amount)==[0,0,1,1,2,2,2,2][amount],"shipyard preview matches capped pairs")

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
	check(latest.progress==old.progress,"0.8.0 also finds 0.7.0 when no patch save exists")
	var current := Archive.new()
	current.version = "0.7.1"
	current.open(dir)
	check(current.seen.has("K") and current.progress==old.progress and current.resume().pool==run.pool,"patch reads previous dock and sightings")
	current.discover("D")
	current.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("D") and latest.progress==current.progress,"0.8.0 prefers 0.7.1")
	latest.retire(run)
	var again := Archive.new()
	again.open(dir)
	check(again.progress.is_empty() and again.seen.has("D"),"0.8.0 retirement survives restart")
	current.retire(run)
	var reload := Archive.new()
	reload.version = current.version
	reload.open(dir)
	check(reload.progress.is_empty() and reload.seen.has("K") and old.read_generation(old.path(1)).progress==old.progress,"patch never resurrects or edits a retired run")
	for file: String in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)

func _ready() -> void:
	patch_save()
	allowance_checks()
	disk_checks()
	score_checks()
	for index in 2:
		var name := profile.path(index)
		if FileAccess.file_exists(name) and name.contains(stamp): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	print("Archive checks: ",count," failures: ",failures)
	get_tree().quit(failures)
