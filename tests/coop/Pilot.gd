extends Node

# Real Game scenes in different OS processes. The test driver speeds
# through combat with scripted damage, not a second copy of the room rules.
const Game := preload("res://src/app/Game.gd")
const Sector := Game.Sector
const ClockBoss := preload("res://src/enemies/bosses/LastHour.gd")
const Session := preload("res://src/coop/CoopSession.gd")
const Archive := preload("res://src/persistence/VoyageArchive.gd")
# The voyage script joins by address. Keep its temporary rooms private.
class TestDirectory extends "res://src/coop/LanDirectory.gd":
	func adapters() -> Array:
		for net: Dictionary in IP.get_local_interfaces():
			if "127.0.0.1" in net.addresses:
				return [{"name":net.name,"addresses":["127.0.0.1"]}]
		return []

var lab: Game
var ui: Session
var dir := ""
var index := 0
var count := 0
var started := 0
var seq := -1
var entered := 0
var controls := 0
var waves := 0
var frames := 0
var relay_waves := []
var stage := ""
var done := false
var last_view := -1
var last_action := 0
var outcomes := {}
var initial := {}
var local_ships := 0
var shot_names := {}
var visual := false
var online := false
var handed_over := false
var relay_clears := 0
var eight_at := 0
var relay_start := 0
var attrition := false
var automatic := false
var final_loss := false
var port_step := 0
var checked_lock := false
var checked_spine := false
var purchase := 0
var departed := false
var profile_dir := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<3:
		get_tree().quit(2)
		return
	dir = args[0]
	index = args[1].to_int()
	count = args[2].to_int()
	visual = "visual" in args
	online = "online" in args
	attrition = "attrition" in args
	automatic = "autopilot" in args
	final_loss = "final-loss" in args
	profile_dir = dir.path_join("profile-%d"%index)
	started = Time.get_ticks_msec()

func connect_relay(ticket := "") -> void:
	ui._fields(false)
	ui.party = ui.Party.new()
	ui.party.open(ui.input_name.text,ticket,true,ui.Party.Radio.AUTO_PORT,automatic)

func seed_solo() -> bool:
	var run := Archive.Run.new()
	run.run_id = "solo-progress-%d"%index
	run.roll_bans()
	run.enter()
	var archive := Archive.new()
	archive.open(profile_dir)
	lab.flow.session.archive = archive
	if automatic: lab.flow.session.profile(Archive.Run.Mode.AUTO).open(profile_dir,Archive.Run.Mode.AUTO)
	if not archive.remember(run,"dock"): return false
	initial = archive.progress.duplicate(true)
	lab.flow.queue_redraw()
	return true

func resume_solo() -> bool:
	var cleared: bool = ui.visible and ui.state.get("win",false)
	var run_key: String = "crew-"+ui.state.id if cleared else ""
	var plan: int = lab.campaign.strategy if cleared else 0
	if ui.visible: ui._return_title()
	var saved := Archive.new()
	saved.open(profile_dir)
	if saved.progress!=initial or not saved.seen.is_empty(): return false
	var history := saved
	if automatic:
		if not saved.records.is_empty(): return false
		history = Archive.new()
		history.open(profile_dir,Archive.Run.Mode.AUTO)
	if history.records.size()!=int(cleared): return false
	if cleared:
		var entry: Dictionary = history.records[0]
		if entry.run_id!=run_key or entry.strategy!=plan or entry.get("team",[]).is_empty(): return false
	lab.flow.session.archive = saved
	lab.flow.session.resume()
	return lab.campaign and not lab.campaign.cooperative and lab.campaign.wave==1 and lab.flow.dock.visible

func save(key: String, value: String) -> void:
	var file := FileAccess.open(dir.path_join(key),FileAccess.WRITE)
	if file: file.store_string(value)

func end(ok: bool, info: String) -> void:
	if done: return
	done = true
	if ok and not resume_solo():
		info = "solo checkpoint changed"
		ok = false
	print("RESULT ",index," ",("PASS" if ok else "FAIL")," ",info," waves=",waves," drafts=",controls," relays=",relay_waves," frames=",frames)
	if ui and ui.party: ui.party.close()
	if lab:
		lab.set_process(false)
		lab.set_physics_process(false)
		await lab.audio.shutdown()
	get_tree().quit(0 if ok else 1)

func snap(key: String) -> void:
	if not visual or shot_names.has(key): return
	shot_names[key] = true
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(dir.path_join("%d-%s.png"%[index,key]))

func click_at(point: Vector2) -> void:
	for pressed: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		lab._input(click)

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	lab._input(event)

# Graphical runs exercise the drawn hit targets and the ordinary input
# router. In headless mode there may be no draw callbacks to register them.
func control(key: String) -> bool:
	if not visual:
		ui.execute(key)
		return true
	if not ui.zones.has(key): return false
	click_at(ui.offset+ui.zones[key].get_center())
	return true

# The file barriers only pace the two drivers. All observed inventory,
# choices and subscriptions have to travel through the real peer channel.
func watch_dock() -> void:
	var panel := ui.port_view
	if not panel or not panel.visible or not panel.r: return
	var run := panel.r
	match port_step:
		0:
			if ui.party.watching!=2 or not run.offers[0]: return
			purchase = run.offers[0]
		1:
			if run.offers[0] or run.at(8)!=purchase: return
			if visual:
				click_at(panel.position+panel.slot_rect(8).get_center()*panel.scale)
				if panel.selected!=8: return
			panel.execute("sell")
			if run.at(8)!=purchase: end(false,"spectator modified cargo")
			snap("cargo")
		2:
			if run.at(8) or run.at(0)!=purchase: return
		3:
			if run.pending.is_empty() or not run.slots[0].elite: return
			purchase = run.pending[0].choices[0]
			snap("discovery")
		4:
			if not run.pending.is_empty() or run.at(8)!=purchase: return
			if count>2 and not control("switch 3"): return
		5:
			if count>2 and (ui.party.watching!=3 or run.at(0)): return
			print("PASS dock purchase, fitting, discovery and switching")
		_: return
	port_step += 1
	save("seen-%d"%port_step,"ok")

func play_dock() -> void:
	var run := lab.campaign
	if port_step>0 and not FileAccess.file_exists(dir.path_join("seen-%d"%port_step)): return
	match port_step:
		0:
			for n: int in run.DATA:
				if n not in run.blocked and not run.DATA[n].get("instant",false) and n!=run.TRANSFER and n!=28:
					purchase = n
					break
			run.offers[0] = purchase
			run.p.funds = 12
		1: run.buy(0)
		2: run.exchange(8,0)
		3:
			run.reward(purchase)
			run.reward(purchase)
		4: run.choose(0)
		_: return
	port_step += 1
	lab.flow.dock.checkpoint()
	lab.flow.dock.queue_redraw()

func enter(now: int) -> void:
	if not lab:
		if not get_tree().current_scene or not get_tree().current_scene.is_node_ready(): return
		lab = get_tree().current_scene
		if visual and index%2==0: Game.L.english = true
		ui = lab.flow.coop
		ui.directory = TestDirectory.new()
		if not seed_solo():
			end(false,"solo setup")
			return
		snap("title")
		return
	if departed:
		if not ui.visible: end(true,"departed")
		return
	if not ui.visible:
		if automatic:
			click_at(lab.flow._button_rect(11).get_center())
			var modes := lab.flow.modes
			modes.choose(modes.actions.find(&"auto"))
			modes.choose(modes.actions.find(&"crew"))
		else: click_at(lab.flow._button_rect(10).get_center())
		if not ui.visible or ui.automatic!=automatic:
			end(false,"title input")
			return
		ui.input_name.text = ["Altair","Vega","Deneb","Sirius"][index-1]
		snap("entry")
		return
	if not ui.party:
		if index==1:
			if online: connect_relay()
			else:
				ui.host_port.text = "27865"
				if not control("host"): return
		elif FileAccess.file_exists(dir.path_join("room")) and (index==2 or FileAccess.file_exists(dir.path_join("present-%d"%(index-1)))):
			var code := FileAccess.get_file_as_string(dir.path_join("room"))
			if code.length()<(16 if online else 9): return
			var route := dir.path_join("route-%d"%index)
			if FileAccess.file_exists(route):
				code = code.replace("127.0.0.1",FileAccess.get_file_as_string(route).strip_edges())
			if online: connect_relay(code)
			else:
				ui.input_ip.text = code
				control("join")
		return
	if ui.party.problem!="":
		end(false,ui.party.problem)
		return
	if not ui.party.joined(): return
	var s := ui.state
	if ui.me!=index:
		end(false,"join order")
		return
	if s.stage=="lobby" and not FileAccess.file_exists(dir.path_join("present-%d"%index)): save("present-%d"%index,"ok")
	if s.stage=="lobby" and index==1 and s.order.size()==1 and not FileAccess.file_exists(dir.path_join("room")):
		if online and ui.party.radio.invite.length()!=16:
			end(false,"expected short invite")
			return
		save("room",ui.party.radio.invite if online else "127.0.0.1:%d"%ui.party.radio.port)
	if ui.serial!=s.seq or ui.party.paused: return
	if seq!=s.seq:
		seq = s.seq
		entered = now
		stage = s.stage
		print(index," ",s.wave," ",s.stage," ",seq," ",s.pilot)
		last_action = 0
		if s.auto!=automatic or (final_loss and s.wave==15 and stage=="report"):
			end(false,"wrong mode or nonterminal final result")
			return
		if lab.campaign and lab.campaign.p.lock_layers!=(stage in ["relay_intro","relay"]):
			end(false,"joint defense growth lock did not follow phase")
			return
		if stage=="dock" and s.pilots[index].life>0:
			waves += 1
			if not attrition and s.wave==3 and index==1:
				# Exercise the actual timeout instead of advancing every port
				# with Ready. Use a known multipart encounter on the two-seat run.
				ui.party.room.due = now+4200
				if count==2:
					var old: int = s.bosses.find("D")
					if old>=0: s.bosses[old] = s.bosses[1]
					s.bosses[1] = "D"
				ui.party.room._commit()
			if attrition and s.wave==1 and index==1:
				# One failed defense is enough to exercise the elimination prompt.
				s.pilots[1].life = 1
				ui.party.room._commit()
			if lab.campaign.wave!=s.wave or not lab.flow.dock.visible:
				end(false,"port")
				return
			if not attrition and s.wave==6 and count==2 and (lab.campaign.bounty!=(4 if index==2 else 0) or lab.campaign.p.funds!=(13 if index==2 else 9)):
				end(false,"wrong bounty funds "+str(lab.campaign.p.funds))
				return
			if s.wave in [5,9,15]:
				if not lab.campaign.has(s.gifts[index]) and lab.campaign.normals(s.gifts[index]).is_empty():
					# The module is in reserve until fitted.
					var found := false
					for slot in 18:
						if lab.campaign.at(slot)==s.gifts[index]: found = true
					if not found: end(false,"unclaimed module")
		if stage in ["boss","battle"]:
			local_ships = 0
			if s.pilots[index].life>0 and ui.party.room.playing(index):
				var field := lab.sector
				if not field or not field.relief or field.relay or field.boss or not field.units.is_empty():
					end(false,"personal formation already on the field")
					return
			if automatic and not lab.pilot:
				end(false,"autopilot missing")
				return
			if not attrition and s.wave==3 and not checked_lock:
				end(false,"missed the shop lock")
				return
			# Empty starting ships get distinct stacks to exercise local receipts.
			if s.wave==1 and not attrition:
				lab.campaign.p.grant(0,index,true)
			if s.stage=="boss":
				print("BOSS ",s.core.key," ",s.core.hp," crew ",s.crew)
				var expected := (2 if count==4 else 1) if attrition else count
				if s.crew!=expected or s.core.cap!=Session.Routes.boss_hp(s.core.key,s.wave,expected): end(false,"launch roster")
		# A pair of side rounds can still be in flight on the last kill.
		# Their empty module stamps must not be reused for relay main hits.
		if stage=="relay_intro" and s.pilot==index:
			lab.star_pair(1,0)
		if stage=="relay":
			if s.wave==1 and not attrition and s.pilot==index:
				var stacks := lab.campaign.p.layers.duplicate()
				lab.campaign.p.grant(1,4,true)
				if lab.campaign.p.layers!=stacks or not lab.fx.growth.opportunities().is_empty():
					end(false,"joint defense granted stacks")
					return
			if s.pilot==index and (not lab.details.is_empty() or not lab.bullets.is_empty()):
				end(false,"projectiles carried over to relay")
				return
			relay_waves.append(s.wave)
			relay_clears = 0
			last_view = -1
			if not attrition and count==4 and s.wave==7:
				if s.pilot==3:
					if s.field.size()!=7: end(false,"lost ships from the two lanes")
					relay_start = ui.party.room.remaining()
				elif s.pilot==4:
					if s.field.size()!=6 or ui.party.room.remaining()>=relay_start-500: end(false,"relay reset")
					handed_over = true
					if index==4:
						var kept := false
						for u in lab.sector.units:
							if u.fleet_id and u.hp<=ceili(u.cap*0.25): kept = true
						if not kept: end(false,"relay healed")
				else: end(false,"wrong pilot")
		if stage=="report":
			outcomes[s.wave] = s.report.result
			if not attrition and s.wave<=2 and (not ui.receipt or ui.receipt.combat!=(index if s.wave==1 else 0)):
				end(false,"personal stacks carried across pilots, relay or waves")
				return
			if attrition and s.wave==1:
				if s.report.result!="breach" or s.pilots[1].life!=0 or s.pilots[2].life!=29: end(false,"elimination")
			elif not attrition and s.wave in [1,5,7,9] and s.report.result!="perfect": end(false,"expected perfect")
			if s.wave in [4,8,14] and s.report.result!="boss_won": end(false,"boss failed")
		if stage in ["end","report"] and not attrition and s.report.get("result")=="boss_won":
			if not ui.receipt or ui.receipt.wave!=s.wave: end(false,"missing boss victory stacks")
			var credit: Dictionary = ui.party.room.shares(1000)
			# The autopilot keeps firing during scripted volleys.
			if automatic:
				if credit.values().reduce(func(a: int,b: int) -> int: return a+b,0)!=1000: end(false,"wrong total damage")
			elif s.wave==8 and s.crew==4:
				var order := ui.party.room.ranking().map(func(row: Dictionary) -> int: return row.seat)
				if credit!={1:180,2:300,3:380,4:140} or order!=[3,2,1,4]: end(false,"wrong four-pilot ranking: "+str(credit))
			elif credit.get(1)!=700 or credit.get(2)!=300: end(false,"wrong boss split: "+str(credit))
		if lab.campaign and lab.campaign.ledger.score!=0: end(false,"score leaked")
		if lab.flow.session.archive.progress!=initial: end(false,"save leaked")
	if done: return
	var age := now-entered
	var p: Dictionary = s.pilots[index]
	if ui.live.visible and ui.live.number!=last_view:
		frames += 1
		last_view = ui.live.number
		if frames>3: snap("watch-%d"%s.wave)
		if s.stage=="relay" and s.wave==7 and age>=680: snap("live-%d"%s.pilot)
		if s.stage=="relay" and s.wave==9:
			var seen := ui.live.sector
			if seen.relief and seen.relief.flights.size()==2: snap("watch-inbound")
			if seen.escorts()==Session.Routes.LIMIT: snap("watch-eight")
	if s.stage=="battle" and p.status=="down" and p.life>0 and ui.party.watching:
		end(false,"premature spectating before joint defense")
	if s.stage=="battle" and p.status=="down" and s.wave==7: snap("waiting")
	# The lobby also has zero defense until a strategy is selected.
	if attrition and index==1 and s.wave>0 and p.life==0 and stage not in ["report","end"]:
		if not ui.observer:
			if age<400: return
			snap("out")
			if visual and age<600: return
			control("watch")
		if stage=="dock" and s.wave==2:
			watch_dock()
			if age>14000: end(false,"spectator dock step %d"%port_step)
		if s.wave==2 and stage=="battle" and ui.live.visible and age>500:
			departed = control("exit")
		return
	if attrition and index==3 and s.wave==3 and stage=="battle" and age>500:
		if visual and not ui.confirm_leave:
			if lab.flow.builds.visible: click_at(lab.flow.builds.button(1).get_center())
			else: press(KEY_ESCAPE)
			return
		departed = control("exit")
		return
	match stage:
		"lobby":
			if s.order.size()!=count: return
			snap("lobby")
			if not p.ready:
				if now-last_action>=250:
					control("ready")
					last_action = now
			elif index==1 and ui.party.room.ready() and age>290: control("start")
		"strategy":
			if age<(630 if visual else 40) or not ui.party.pending.is_empty(): return
			snap("strategies")
			if ui.party.room.strategy_turn()==index:
				var panel := lab.flow.bans
				var plan: int = [0,1,7,10,12][index]
				click_at(panel.plans.cell(plan).get_center()+panel.offset)
				press(KEY_ENTER)
		"dock":
			if lab.flow.approach.visible or ui.party.room.approach_left()>0: return
			if attrition and s.wave==2 and not FileAccess.file_exists(dir.path_join("seen-6")):
				if index==2: play_dock()
				if age>15000: end(false,"pilot dock step %d"%port_step)
				return
			if not attrition and s.wave==3:
				if lab.flow.dock.arrival.visible: lab.flow.dock.arrival.finish()
				if ui.port_locked():
					if not checked_lock:
						var frozen := lab.campaign.frozen
						lab.flow.dock.execute("lock")
						ui.toggle_ready()
						if lab.campaign.frozen!=frozen or p.ready or ui.party.action("ready",[true]):
							end(false,"late shop or ready input")
							return
						checked_lock = true
					if ui.party.room.remaining()<445: snap("sealed")
				elif ui.party.room.remaining()<3000: snap("warning")
				return
			if age<(2150 if visual and s.wave in [1,5,6] else 105): return
			if visual and s.wave in [1,5,6]:
				snap("port-%d"%s.wave)
				if age<2400: return
			if visual and s.wave==1:
				var panel := lab.flow.bans
				if not shot_names.has("factions"):
					if not panel.visible: lab.flow.dock.execute("bans")
					else: snap("factions")
					return
				if not shot_names.has("blocked"):
					if not panel.details: press(KEY_TAB)
					else: snap("blocked")
					return
				if panel.visible:
					press(KEY_ESCAPE)
					return
			if not p.ready and last_action==0:
				if visual:
					var dock := lab.flow.dock
					if dock.arrival.visible:
						click_at(dock.size/2)
						return
					var target: Vector2 = dock.PortFX.ACTION.get_center()
					if dock.key_at(target)!="launch": return
					click_at(dock.offset+target)
				else: lab.flow.dock.execute("launch")
				last_action = now
		"battle","relay","boss":
			if visual and stage=="battle" and s.wave==1 and age>=520: snap("launch")
			if ui.party.room.playing(index) and not ui.local_done: combat(s,age,now)
		"relay_intro","report":
			if age>=560: snap(s.report.get("result","relay_intro"))
			if ui.defeating and age>=1420: snap("boss-crest")
			if stage=="report" and age>=1750 and s.wave in [1,2,7]:
				snap("stacks-%d"%s.wave)
			if s.stage=="report" and s.wave in [4,8,14] and age>Session.Room.BREAK_MS+850: snap("ranking-%d"%s.wave)
		"module","bounty":
			if age>60: snap(stage+"-%d"%s.wave)
			if age>90 and s.draft.cursor==count-1: snap(stage+"-claimed-%d"%s.wave)
			if ui.party.room.current_pick()!=index or age<180 or last_action: return
			var j := 0
			if stage=="bounty":
				# Seat one exercises the split-kill pair. Everyone else
				# chooses the smallest free group, regardless of turn order.
				j = -1
				for i in 6:
					if s.draft.cards[i].taken: continue
					var amount: int = s.draft.cards[i].amount
					if j<0 or (amount>s.draft.cards[j].amount if index==1 else amount<s.draft.cards[j].amount): j = i
			else:
				while s.draft.cards[j].taken: j += 1
			if ui.preview!=j:
				var before: int = s.seq
				if not control("pick %d"%j): return
				if ui.preview!=j or s.seq!=before or ui.pick_sent: end(false,"preview committed a draft")
				return
			if visual and age<510:
				snap(stage+"-preview-%d"%s.wave)
				return
			if not control("pick %d"%j): return
			if not ui.pick_sent: end(false,"second click did not confirm")
			controls += 1
			last_action = now
		"end":
			if final_loss:
				if s.win or s.report.result!="boss_lost" or ui.defeating or lab.flow.wave_cue.clearing or ui.receipt or lab.flow.last_report:
					end(false,"final defeat shows growth or a victory cue")
					return
				if age>=1100: snap("final-loss")
				if age>Session.Room.RANK_MS+800:
					end(s.wave==15 and waves==15 and controls==5 and p.life>0 and not ui.party.room.due and not lab.flow.dock.visible,"final defeat with defense left")
				return
			if ui.defeating and age>210 and age<760: snap("zero")
			if age>Session.Room.BREAK_MS+850: snap("ending")
			if age<Session.Room.BREAK_MS+1140: return
			var pass_all: bool = s.win and waves==15 and controls==5 and s.core.hp==0 and lab.duel.style.points==0 and (index!=1 or frames>=4)
			if attrition: pass_all = pass_all and s.host==2 and not s.pilots.has(1) and not s.pilots.has(3)
			elif count==4: pass_all = pass_all and handed_over
			end(pass_all,"full voyage")

func combat(s: Dictionary, age: int, now: int) -> void:
	var d := lab.sector
	if d and not d.relay and d.relief and d.intro>0 and d.intro<=22:
		if d.relief.flights.is_empty() or not d.units.is_empty():
			end(false,"missing personal fly-in")
			return
		if s.wave in [1,4,6,13] and index==1:
			snap("lane-%02d-%d"%[s.wave,d.wave])
	if not d or d.intro or d.finished or d.battle<3: return
	if visual and s.stage=="battle" and s.wave==6 and index==1 and d.relief:
		if d.escorts()>=2: snap("lane-reinforcements-%d"%d.wave)
		return
	# Stationary test pilots must live through phase attacks to deliver
	# the prescribed ranking split. Real deaths are scripted in lanes and relay.
	if final_loss and s.stage=="boss" and s.wave==15:
		d.armor = 0
		return
	if s.stage=="boss": d.protected_ticks = 60
	if s.stage=="boss" and d.boss:
		if d.boss.transition or d.boss.time<2 or now-last_action<110: return
		# Send each scripted volley only once, including on slow GPUs
		# where the round trip can take longer than the action interval.
		if d.shared_damage or not ui.party.pending.is_empty(): return
		if d.boss is ClockBoss and d.boss.pending: return
		if not attrition and count==2 and s.wave==8 and not checked_spine:
			if index==2 and not s.core.parts.has(1):
				if not d.boss.part_total: d.apply_damage(d.boss.joints[1],d.boss.joints[1].cap)
				return
			if not s.core.parts.has(1) or not d.boss.joints[0].dead or not d.boss.joints[1].dead or d.boss.wound!=1:
				end(false,"late pilot missed a joint")
				return
			snap("sever")
			checked_spine = true
		snap("boss-%d"%s.wave)
		if attrition:
			d.apply_damage(d.boss.core,s.core.cap)
			last_action = now
			return
		var targets := {2:0.30}
		if s.wave==8 and s.crew==4: targets.merge({3:0.38,4:0.14})
		for seat: int in targets:
			var target := roundi(s.core.cap*targets[seat])
			if s.core.damage[seat]>=target: continue
			if index==seat:
				d.apply_damage(d.boss.core,target-s.core.damage[seat])
				last_action = now
			return
		if index==1: d.apply_damage(d.boss.core,s.core.cap)
		last_action = now
		return
	if s.stage=="boss" and index==1 and s.core.damage[2]==0: return
	if s.stage=="relay":
		if d.escorts()+d.relief.flights.size()>Session.Routes.LIMIT:
			end(false,"too many relay ships")
			return
		if not attrition and not automatic and s.wave==9 and not relay_clears:
			if d.relief.flights.size()==2: snap("inbound")
			if d.escorts()<mini(Session.Routes.LIMIT,s.field.size()) and age<7500: return
			if d.escorts()!=Session.Routes.LIMIT:
				end(false,"did not reach eight ships")
				return
			if not eight_at:
				eight_at = age
				print("RELAY active=",d.escorts()," queued=",s.field.size()-d.escorts()," arrival_ms=",age)
				snap("eight")
			if age-eight_at<680: return
		if age<1000 or now-last_action<180: return
		if attrition:
			d.armor = 0
			return
		if s.wave in [7,9] and age<1150: snap("defend-%d"%s.wave)
		if count==4 and s.wave==7 and index==3 and not relay_clears and d.escorts()<2: return
		if count==4 and s.wave==7 and index==3 and relay_clears:
			# Wait for the first kill's room receipt, independent of draw FPS.
			if s.field.size()>6: return
			if s.field.size()<6: end(false,"unexpected chain kill")
			for u in d.units:
				if u.fleet_id and u.hp>0:
					d.apply_damage(u,u.hp-maxi(1,floori(u.cap*0.25)))
					d.armor = 0
					return
			return
	if s.stage=="battle" and attrition:
		if index==1:
			d.armor = 0
			return
		if s.wave==2 and s.order.has(1): return
	elif s.stage=="battle":
		if count==4 and s.wave==7:
			if index==2 and local_ships>=5:
				d.armor = 0.0
				return
			if index==4 and s.pilots[3].status!="clear": return
		if index>=3 and s.wave in [5,9] and s.pilots[2].status!="clear": return
		if index==1 and s.wave in [1,9]:
			d.armor = 0.0
			return
		if index==1 and s.wave==7 and local_ships>=2:
			d.armor = 0.0
			return
		if index==1 and s.wave==5 and local_ships>=7:
			d.armor = 0.0
			return
	if now-last_action<85: return
	for u in d.units:
		if u.hp<=0 or u.fleet_id==0: continue
		if s.stage=="relay" and count==4 and index==3 and s.wave==7 and u.k=="C" and d.units.any(func(x: Sector.Unit) -> bool: return x.fleet_id!=0 and x.k!="C"): continue
		d.apply_damage(u,100000)
		if s.stage=="relay": relay_clears += 1
		local_ships += 1
		last_action = now
		return

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if done: return
	if now-started>290000: end(false,"timeout "+stage)
	else: enter(now)
