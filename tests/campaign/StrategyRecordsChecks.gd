extends Node

const Session := preload("res://src/app/CampaignSession.gd")
const Room := preload("res://src/coop/Room.gd")
const Run := Session.Run
const S := Run.Strategy
const Marks := preload("res://src/ui/StrategyMarks.gd")
var count := 0
var failures := 0

func check(result: bool,detail: String) -> void:
	count += 1
	if not result:
		push_error(detail)
		failures += 1

func _ready() -> void:
	var game := Session.new()
	var stamp := "badge-"+Crypto.new().generate_random_bytes(8).hex_encode()
	for mode: int in [Run.Mode.AUTO,Run.Mode.STANDARD]:
		game.profile(mode).version = stamp
		game.profile(mode).open("user://",mode)
	game.archive.records.append({"run_id":"no-plan"})
	for j in 5:
		var run := Run.new()
		run.mode = Run.Mode.AUTO if j%2 else Run.Mode.STANDARD
		run.difficulty = j%3
		var book := game.profile(run.mode)
		check(run.choose_strategy(24),"plan available")
		run.tactics.frame = S.frame(game.strategy_clears()[24])
		run.run_id = str(j)
		run.wave = 15
		book.record_clear(run)
		check(game.strategy_clears()[24]==j,"not a win without the last wave")
		run.ledger.awards.append({"wave":15})
		book.record_clear(run)
		book.record_clear(run)
		run.endless = true
		book.record_clear(run)
		check(game.strategy_clears()[24]==j+1 and book.records[0].strategy==24,"one win across modes and difficulties")
		check(book.records[0].frame==[0,1,1,2,2][j],"frozen rating")
		check(book.flush(),"write history")
	var reloaded := Session.new()
	for mode: int in [Run.Mode.AUTO,Run.Mode.STANDARD]:
		reloaded.profile(mode).version = stamp
		reloaded.profile(mode).open("user://",mode)
	var wins := reloaded.strategy_clears()
	check(wins[24]==5 and wins[0]==0 and S.frame(wins[24])==3,"all difficulties in one tally")
	for i: int in S.candidates([]):
		wins[i] = [0,1,3,5][(i-1)%4]
		for tier in 4:
			var image := Marks.raster(i,48,tier)
			check(image.get_used_rect().size.x>38 and image.get_width()==48,"small pennant")
			if tier: check(image.get_data()!=Marks.raster(i,48,tier-1).get_data(),"distinct frame")
	var packed := S.ribbons(wins)
	check(packed>1<<32 and S.valid_ribbons(packed),"last strategy need not fit in a 32-bit word")
	for i: int in S.candidates([]): check(S.ribbon(packed,i)==(i-1)%4,"two bits per border")
	var room := Room.new()
	room.create(stamp,1,"A",9115)
	room.add(2,"B")
	check(not room.apply(1,0,1,"ready",[true,-1]) and not room.apply(2,0,1,"ready",[true,1<<48]),"reject invalid ribbons")
	for id in range(1,3): check(room.apply(id,0,1,"ready",[true,packed]),"ribbon announcement")
	check(room.apply(1,0,2,"start"),"room opens")
	var first := room.strategy_turn()
	check(room.apply(first,room.s.seq,3,"strategy",[24]),"chosen strategy")
	room._random_strategy()
	var user: Dictionary = room.s.pilots[first]
	check(user.frame==3 and user.ribbons==0,"only chosen border retained")
	var other: Dictionary = room.s.pilots[3-first]
	check(other.frame==S.frame(wins[other.strategy]) and other.ribbons==0,"timeout inherits correct tier")
	var copy: Dictionary = bytes_to_var(var_to_bytes(room.s))
	check(Room.readable(copy,first),"peer sees selected border")
	for protected: int in [Run.P.SOLO,Run.P.SEAT]:
		var invalid := copy.duplicate(true)
		invalid.bans[3] = protected
		check(not Room.readable(invalid,first),"reject protected faction in peer draw")
	copy.pilots[first].frame = 4
	check(not Room.readable(copy,first),"reject an unknown frame")
	var run := Run.new()
	run.cooperative = true
	run.choose_strategy(24)
	run.wave = 15
	room.s.wave = 15
	room.s.stage = "end"
	room.s.core = {"damage":{first:828}}
	var plan := Run.new()
	plan.run_id = stamp
	plan.roll_bans()
	reloaded.archive.remember(plan,"opening")
	check(not reloaded.archive.record_team(run,room.s,first),"loss has no victory record")
	room.s.win = true
	check(reloaded.archive.record_team(run,room.s,first) and not reloaded.archive.record_team(run,room.s,first),"one team victory per room")
	check(reloaded.strategy_clears()[24]==6 and reloaded.archive.records[0].team[first-1].frame==3,"victory retains the chosen border")
	reloaded.archive.open("user://",Run.Mode.STANDARD)
	check(reloaded.archive.resume().run_id==stamp and reloaded.strategy_clears()[24]==6,"team history cannot erase solo progress")
	for mode: int in [Run.Mode.AUTO,Run.Mode.STANDARD]:
		for gen in 2:
			var path := game.profile(mode).path(gen)
			if FileAccess.file_exists(path) and path.contains(stamp): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("StrategyRecords checks: ",count," failures: ",failures)
	get_tree().quit(failures)
