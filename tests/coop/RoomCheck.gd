extends SceneTree

const Room := preload("res://src/coop/Room.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const R := Room.Rules
var room := Room.new()
var checks := 0
var failures := 0

func check(condition: bool, why: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures<10: push_error(why)

func send(id: int, op: String, args: Array = []) -> void:
	var n: int = room.s.pilots[id].ack+1
	var stage: int = room.s.seq
	check(room.apply(id,stage,n,op,args),"input %s / %s / %d"%[room.s.stage,op,id])
	check(Room.readable(room.s,id),"replicable %s"%room.s.stage)
	check(not room.apply(id,stage,n,op,args),"duplicate %s"%op)

func start(n := 2,automatic := false,level := Run.Voyage.HARD) -> void:
	room = Room.new()
	room.create("test",1,"North",1337,automatic)
	for i in range(2,n+1): check(room.add(i,str(i)),"join")
	if level!=Run.Voyage.HARD:
		check(not room.apply(2,room.s.seq,1,"difficulty",[level]),"only captain selects difficulty")
		send(2,"ready",[true])
		send(1,"difficulty",[level])
		check(not room.s.pilots[2].ready,"changed difficulty clears ready votes")
	for id: int in room.active(): send(id,"ready",[true])
	send(1,"start")
	# The four players have distinct live strategies and their own reserves.
	var lineup := [0,Run.Strategy.TRAIN,Run.Strategy.CROSS,Run.Strategy.FOCUS,Run.Strategy.RELIEF]
	for turn in n:
		var id := room.strategy_turn()
		send(id,"strategy",[lineup[id]])
		check(room.s.pilots[id].life==Run.Strategy.limit(lineup[id]),"strategy sets defense")
	check(room.s.stage=="dock" and room.s.wave==1,"open first port")
	check(room.s.bans.size()==7,"compatible shelves")

func battle(w: int) -> void:
	if room.s.wave!=w:
		room.s.wave = w-1
		room._port()
	if room.approach_left(): room.step(room.due-R.PORT_MS)
	for id: int in room.active(): send(id,"ready",[true])
	check(room.s.stage in ["battle","boss"],"launch")

func ids(id: int, bounty_only := false) -> Array:
	return room.s.ships.keys().filter(func(uid: int) -> bool:
		var u: Dictionary = room.s.ships[uid]
		return u.owner==id and (not bounty_only or u.prize>0))

func hit(id: int, kills: Array, lost := false, damage := 0, hulls: Dictionary = {}) -> void:
	send(id,"combat",[kills,lost,room.s.core.get("phase",0),damage,hulls])

func timeout() -> void:
	check(room.due>0,"timer")
	room.step(room.due)

func voyage() -> void:
	start()
	var rounds := 0
	for w in range(1,16):
		if w==15:
			check(room.approach_left()==R.APPROACH_MS and not room.apply(1,room.s.seq,999,"ready",[true]),"reveal before final port")
			room.step(room.now+R.APPROACH_MS)
		check(room.s.wave==w and room.remaining()==R.PORT_MS,"port %d"%w)
		if w==1: timeout()
		else: battle(w)
		if w not in R.WAVE:
			hit(1,ids(1))
			check(room.s.stage=="battle","wait for partner")
			hit(2,ids(2))
		else:
			var hp: int = room.s.core.cap
			hit(2,ids(2))
			hit(2,[],false,roundi(hp*0.3))
			check(room.s.pilots[1].status=="fly" and room.s.core.hp==hp-roundi(hp*0.3),"early boss")
			hit(1,ids(1))
			for i in 3:
				if room.s.stage=="boss": hit(1,[],false,hp)
			check(room.s.core.hp==0 and room.s.core.damage[1]+room.s.core.damage[2]==hp,"boss")
			check(room.shares(100)=={1:70,2:30} and room.shares(1000)=={1:700,2:300},"rounded team credits")
		if w==15: break
		timeout()
		while room.s.stage in Room.PICKS and rounds<10:
			rounds += 1
			var d: Dictionary = room.s.draft
			check(d.cards.size()==6,"draft size")
			if room.s.stage=="bounty":
				for n: int in [1,2,3]: check(d.cards.any(func(x: Dictionary) -> bool: return x.amount==n),"three rewards")
			var budget := 20000 if room.s.stage=="bounty" else 10000
			check(room.remaining()==budget,"full opening turn")
			room.step(room.now+4350)
			var first := room.current_pick()
			send(first,"pick",[0])
			var second := room.current_pick()
			check(room.remaining()==budget,"full independent turn after handoff")
			room.step(room.due-1)
			check(room.current_pick()==second and room.remaining()==1,"no early auto pick")
			check(first!=second and not room.apply(second,room.s.seq,999,"pick",[0]),"exclusive")
			timeout()
			check(room.current_pick()==0,"auto pick")
			check(room.remaining()==Room.REVEAL_MS,"finished draft uses only the reveal interval")
			timeout()
	check(rounds==5 and room.s.stage=="end" and room.s.win,"15 waves, five drafts, no endless")

func wave_arena(id: int) -> Sector:
	var d := Sector.new()
	d.equip(Sector.Pacts.new())
	d.arena_size = Vector2(2240,1260)
	d.setup(Sector.Voyage.new(room.s.wave,room.rng,room.head(),null,0,0,room.s.lanes[id]))
	return d

func personal_entries() -> void:
	# Clear each ship the instant it lands. Empty space between arrivals
	# must never advance the batch, create a bounty or expose the boss.
	var edges := {}
	for w in range(1,16):
		start(2,w%2==0)
		if w==13: room.s.contracts[2] = {"ships":"pN","amount":3}
		battle(w)
		var d := wave_arena(2)
		var ship := Front.Model.new()
		ship.equip(d.pacts)
		ship.pos = Vector2(-300,0)
		var roster := ids(2)
		var tick := 0
		var left := d.voyage.total
		var deadline := room.due
		for batch: int in R.GROUPS[w].size():
			var size := d.waves[batch].length()
			check(not d.relay and not d.boss and d.units.is_empty() and d.wave==batch and d.relief!=null,"guard or personal batch starts offscreen")
			if not d.relief: return
			check(d.relief.waiting.size()==size and d.left==left and d.intro==R.FORMATION_TICKS,"one roster, one intro")
			var launches := 0
			for age in range(1,R.FORMATION_TICKS+(size-1)*Sector.Relay.GAP+1):
				tick += 1
				d.begin(ship,tick,false)
				if d.relief:
					for entry in d.relief.flights:
						if entry.elapsed!=1: continue
						if entry.slot==0: edges[entry.direction] = true
						var edge := (entry.entering[0].p.abs()-d.half_size)
						check(maxf(edge.x,edge.y)>entry.entering[0].radius,"personal hull starts beyond the edge")
						check(entry.slot==launches and age==R.FORMATION_TICKS-Sector.Light.FLIGHT+1+launches*Sector.Relay.GAP,"one scheduled launch")
						launches += 1
				var elapsed := age-R.FORMATION_TICKS
				if elapsed>=0 and elapsed%Sector.Relay.GAP==0:
					var slot := floori(elapsed/float(Sector.Relay.GAP))
					var uid := Room.number(2,batch,slot)
					check(d.escorts()==1 and not d.boss,"exactly one more ship joins")
					if d.units.is_empty(): return
					var u := d.units[0]
					check(u.fleet_id==uid and u.k==room.s.ships[uid].k and u.prize==room.s.ships[uid].prize,"owner, order and bounty are fixed at dock")
					check(u.entry_delay>0 and u.wait_for_gap and d.battle==elapsed,"contact grace without restarting opening triggers")
					if u.k=="N": check(u.cd>=Sector.Shell.LOAD,"last nautilus cannot skip loading")
					left -= d.voyage.hp(u.k)
					for part in d.units: d.kill(part)
				else:
					check(d.units.is_empty() and not d.finished and d.wave==batch and not d.boss,"no target or premature transition during a gap")
				d.resolve(ship,ship.pos)
				check(d.health==left,"reserve and pod HP counted once")
			check(launches==size and not d.relay,"complete personal formation")
		check(d.defeated==roster and room.due==deadline,"one defeat per ship, unchanged room deadline")
		if room.head()!="":
			check(d.boss and d.boss.core.k==room.head() and not d.relief and not d.finished,"shared boss opens only after the last guard")
		else:
			check(d.finished and d.left==0 and not d.relief,"complete only after both batches")
	check(edges.size()==4,"openings rotate among all four edges")

func arrival_contact() -> void:
	start(2)
	battle(9)
	var d := wave_arena(2)
	var ship := Front.Model.new()
	ship.equip(d.pacts)
	var state := {"seq":3,"field":[100],"ships":{100:{"owner":1,"k":"C","prize":0}},"wounds":{}}
	Front.new().enter(d,ship,state)
	var flight := d.relief.flights[0]
	# The pilot reverses after the signal and stops on the assigned berth.
	ship.pos = flight.destination
	for tick in range(1,Sector.Light.FLIGHT+Sector.Light.GRACE+5):
		d.begin(ship,tick,false)
		d.resolve(ship,ship.pos)
	check(d.taken==0 and d.escorts()==1,"an existing overlap cannot turn into a free hit at activation")
	var target := d.units[0]
	ship.pos = target.p+Vector2.RIGHT*(target.radius+d.HIT_RADIUS+24)
	d.begin(ship,100,false)
	d.resolve(ship,ship.pos)
	var start_pos := ship.pos
	ship.pos = target.p
	d.begin(ship,101,false)
	d.resolve(ship,start_pos)
	check(d.taken>0,"after separating, another contact with the same hull is dangerous")

func relay_entries() -> void:
	start(4)
	battle(9)
	hit(1,[],true)
	hit(2,[],true)
	hit(3,ids(3))
	hit(4,ids(4))
	timeout()
	var front := Front.new()
	var ship := Front.Model.new()
	var d := wave_arena(3)
	ship.equip(d.pacts)
	var field: Array = room.s.field.duplicate()
	for i in field.size():
		room.s.ships[field[i]].k = "MgBSVELT"[i%8]
	d.armor = 43
	d.shield = 7
	front.enter(d,ship,room.s)
	var target := d.health
	var batch := d.batch_id
	check(d.units.is_empty() and d.outstanding()==16 and d.left==target and target>0,"queued relay arrival is not a clear")
	check(d.armor==43 and d.shield==7 and d.relief.flights.size()==1,"no pilot refill on entry")
	for part in d.relief.flights[0].entering:
		check(absf(part.p.x)>d.half_size.x+part.radius,"entire carrier outside the edge")
	for j in 20: front.sync(d,ship,room.s)
	check(d.relief.flights[0].elapsed==0 and d.relief.waiting.size()==7,"render sync cannot advance a flight")
	var previous := d.relief.flights[0].entering[0].p
	var arc := false
	for tick in range(1,68):
		d.begin(ship,tick,false)
		d.resolve(ship,ship.pos)
		if tick%3: front.sync(d,ship,room.s)
		if tick<Sector.Light.FLIGHT:
			var lead := d.relief.flights[0].entering[0]
			arc = arc or absf(lead.p.y-d.relief.flights[0].marker.y)>40
			check(lead.p.distance_to(previous)<30 and d.units.is_empty() and d.active.is_empty(),"continuous noncombat arc")
			previous = lead.p
		elif tick==Sector.Light.FLIGHT:
			check(arc and d.escorts()==1 and d.units.size()==3 and d.units[0].p.distance_to(previous)<10,"one arrival with both pods")
			check(d.units[0].entry_delay==Sector.Light.GRACE-1 and d.units[2].entry_delay==d.units[0].entry_delay,"carrier contact grace")
		check(not d.finished and d.outstanding()==16 and d.health==target and batch==d.batch_id,"HP transfer, no interrupt")
	d.apply_damage(d.units[0],19)
	d.kill(d.units[1])
	var saved := Front.hulls(d)
	var position := d.relief.flights[0].entering[0].p
	check(saved.size()==3 and saved[field[1]][2]==40 and saved[field[2]][2]==13,"two inbound clocks and one live carrier")
	room.step(room.now+1150)
	hit(3,[],true,0,saved)
	check(room.s.pilot==4 and room.remaining()==118850,"handoff during entry preserves relay time")
	d = wave_arena(4)
	ship.equip(d.pacts)
	front.enter(d,ship,room.s)
	check(d.escorts()==1 and d.units[0].hp==saved[field[0]][0] and d.units.size()==2 and d.live("pod").size()==1,"no restored pod or duplicate carrier")
	check(d.relief.flights[0].entering[0].p==position and d.relief.flights.size()==2,"inbound ship continues from the same position")
	for tick in range(68,Sector.Light.FLIGHT+Sector.Relay.GAP*(R.LIMIT-1)+1):
		d.protected_ticks = 60
		d.begin(ship,tick,false)
		d.resolve(ship,ship.pos)
		if tick%5==0: front.sync(d,ship,room.s)
		var expected := 1+floori(float(tick-Sector.Light.FLIGHT)/Sector.Relay.GAP)
		check(d.escorts()==expected and d.escorts()+d.relief.flights.size()<=R.LIMIT,"all eight staggered")
	check(d.escorts()==8 and d.outstanding()==16 and d.relief.reserves==8,"full relay front")
	var full := Front.hulls(d)
	hit(4,[],false,0,full)
	check(room.s.wounds==full and full.size()==8,"room accepts all eight live clocks")
	hit(4,[],false,0,{field[1]:[1,2,21]})
	check(room.s.wounds==full,"late flight cannot reset existing wounds")
	for u in d.units:
		if u.fleet_id in [field[0],field[1],field[7]]: d.kill(u)
	front.sync(d,ship,room.s)
	check(d.escorts()==5 and d.relief.flights.size()==1 and d.relief.waiting.size()==2,"triple kill never creates a spawn pile")
	check(front.tally(d,room.s)==PackedByteArray([7,6,0,0]),"in-flight and reserve cost, excluding unacknowledged kills")
	hit(4,d.defeated.duplicate(),false,0,Front.hulls(d))
	d.defeated.clear()
	front.sync(d,ship,room.s)
	for tick in range(244,280):
		d.protected_ticks = 60
		d.begin(ship,tick,false)
		d.resolve(ship,ship.pos)
	check(d.relief.flights.size()==2 and d.escorts()==5,"staggered replacements")
	room.leave(2)
	front.sync(d,ship,room.s)
	check(d.relief.flights.size()==1 and d.relief.flights[0].entering[0].fleet_id==field[8],"leaver withdraws only their inbound ship")
	check(d.outstanding()==7 and d.defeated.is_empty() and room.s.paid.is_empty(),"no free kills or rewards on withdrawal")
	for tick in range(280,451):
		d.protected_ticks = 60
		d.begin(ship,tick,false)
		d.resolve(ship,ship.pos)
		front.sync(d,ship,room.s)
	check(d.escorts()==7 and d.left==0 and Front.hulls(d).size()==7,"survivors refill every slot from remaining owner")
	var kills := Front.hulls(d).keys()
	hit(4,kills)
	check(room.s.stage=="report" and room.s.report.result=="perfect","single final clear")

func relay_attacks() -> void:
	const Front := preload("res://src/coop/Front.gd")
	var front := Front.new()
	var d := Front.Sector.new()
	var ship := Front.Model.new()
	var p := Run.P.new()
	d.equip(p)
	ship.equip(p)
	ship.pos = Vector2(-388,130)
	d.arena_size = Vector2(1920,1080)
	d.setup(Run.Voyage.new(9,RandomNumberGenerator.new()))
	var state := {"seq":1,"field":[110],"ships":{110:{"k":"v","prize":0}},"wounds":{}}
	var windups := {"v":74,"p":74,"s":74,"c":74,"r":74,"E":104,"N":117,"L":110,"V":48}
	var zones := {"v":1,"p":2,"s":3,"c":2,"r":1,"E":4}
	for k: String in windups:
		var lead: int = windups[k]
		state.ships[110].k = k
		for cd: int in [lead+1,lead,10]:
			state.wounds[110] = [32,0,0,330,-60,cd,120]
			front.enter(d,ship,state)
			var u := d.units[0]
			var label := k+" handoff at "+str(cd)
			check(u.hp==32 and u.age==120 and u.cd==lead+1,label+" retains wounds and can rebuild the windup")
			d.begin(ship,1,false)
			if k in zones: check(d.zones.size()==zones[k],label+" shows the warning to the new pilot")
			if k=="N": check(d.live("mote").size()==3,label+" loads its empty chambers")
			if k=="L": check(u.link!=null and u.link.k=="orb",label+" can still be interrupted")
			if k=="V": check(u.face.is_equal_approx(u.p.direction_to(ship.pos)),label+" aims at the new pilot")
			if k!="v": continue
			for step in lead:
				d.protected_ticks = 90
				d.resolve(ship,ship.pos)
				d.begin(ship,step+2,false)
			check(d.active.size()==9 and d.active.all(func(b: Variant) -> bool: return not b.velocity.is_zero_approx()),label+" launches moving rounds")
	# At zero the salvo was already fired. A new pilot must not trigger it again.
	state.ships[110].k = "v"
	for cd: int in [0,-1,-47]:
		state.wounds[110] = [32,0,0,330,-60,cd,120]
		front.enter(d,ship,state)
		for step in 48:
			d.begin(ship,step+1,false)
			d.resolve(ship,ship.pos)
		check(d.active.is_empty() and d.zones.is_empty() and d.units[0].cd>74,"handoff during recovery does not replay a salvo")

func relay() -> void:
	start()
	battle(7)
	hit(1,ids(1).slice(0,2),true)
	check(room.count(1)==5 and room.s.stage=="battle","pending batch included")
	hit(2,ids(2))
	check(room.s.stage=="relay_intro" and room.s.pilot==2,"entry")
	timeout()
	check(room.remaining()==120000 and room.s.field.size()==5,"fresh relay clock")
	hit(2,room.s.field.duplicate())
	check(room.s.report.result=="perfect" and room.s.pilots[1].life==29,"perfect")
	timeout()
	battle(9)
	hit(2,ids(2))
	timeout()
	timeout()
	hit(2,room.s.field.slice(0,5))
	timeout()
	check(room.s.pilots[1].life==26 and room.s.pilots[2].life==29,"only outstanding ships")
	room.s.pilots[1].life = 3
	battle(1)
	hit(1,[],true)
	hit(2,ids(2))
	timeout()
	hit(2,[],true)
	check(room.active()==[2] and room.s.pilots[2].life==29,"helper survives")
	timeout()
	room.leave(1)
	check(room.s.host==2 and room.s.term==2,"handoff")
	battle(15)
	check(room.s.core.cap==R.boss_hp(room.head(),15,1),"solo finish")
	timeout()
	check(room.s.stage=="end" and not room.s.win,"hard loss")

func bounty() -> void:
	start()
	room.s.contracts = {1:{"ships":"Ng","amount":3},2:{"ships":"C","amount":1}}
	battle(5)
	var a := ids(1)
	a.pop_back()
	hit(1,a,true)
	hit(2,ids(2))
	check(room.s.pilots[1].earned==0 and room.s.pilots[2].earned==1,"unpaid half group")
	timeout()
	hit(2,ids(1))
	timeout()
	check(room.s.pilots[1].pay==0 and room.s.pilots[2].pay==4,"last kill takes all")
	start()
	battle(4)
	var hp: int = room.s.core.cap
	room.leave(2)
	check(room.s.core.cap==hp,"locked hp")
	timeout()
	check(room.s.pilots[1].life==19,"boss cost")
	timeout()
	check(room.s.stage=="dock" and room.s.wave==5 and room.s.gifts.is_empty(),"skip")

func final_loss(automatic: bool) -> void:
	start(2,automatic)
	room.s.pilots[2].life = 10
	battle(15)
	var twin := preload("res://src/coop/Party.gd").new()
	twin.self_id = 2
	twin.automatic = automatic
	twin.room.restore(room.s.duplicate(true),0,0)
	var packet := twin.Wire.pack(["state",room.s,room.remaining(),0,0])
	twin._state(1,twin.Wire.unpack(packet))
	check(twin.room.reserve()==39 and twin.room.remaining()==Room.START_MS+R.BOSS_MS+39000,"combined reserve survives transport")
	room.step(room.due-36001)
	hit(1,[],true)
	check(room.s.stage=="boss" and room.playing(2),"last survivor can finish the boss")
	hit(2,[],true)
	check(room.s.report.strength==37 and room.s.report.loss=={1:1,2:1},"charge only the two completed overtime seconds")
	check(room.s.stage=="end" and not room.s.win and room.s.report.result=="boss_lost" and not room.due,"a final wipe ends either crew mode with defense left")
	var seq: int = room.s.seq
	room.step(room.now+Room.RANK_MS+R.PORT_MS)
	check(room.s.stage=="end" and room.s.seq==seq and room.s.draft.is_empty() and room.s.wave==15,"no reward, port or second attempt")
	twin._state(1,twin.Wire.unpack(twin.Wire.pack(["state",room.s,0,0,0])))
	check(twin.room.s==room.s and twin.room.due==0,"guest keeps final defeat and standings")
	var stale := room.s.duplicate(true)
	stale.stage = "report"
	check(not Room.readable(stale,2),"reject a nonterminal final report")
	start(2,automatic)
	battle(15)
	hit(1,[],true)
	hit(2,[],true)
	check(room.s.stage=="end" and not room.s.win and room.s.report.loss=={1:0,2:0},"early final wipe has no extra wave penalty")
	start(2,automatic)
	battle(15)
	timeout()
	check(room.s.stage=="end" and not room.s.win and room.active().is_empty() and twin.Wire.plain(room.s),"timeout ends the voyage without a retry")

func four() -> void:
	start(4)
	battle(7)
	hit(1,ids(1).slice(0,2),true)
	hit(3,ids(3))
	hit(2,ids(2).slice(0,5),true)
	check(room.s.stage=="battle","wait for fourth lane")
	hit(4,ids(4))
	timeout()
	check(room.s.pilot==3 and room.s.field.size()==7,"first helper faces both lanes")
	var field: Array = room.s.field.duplicate()
	check(not room.apply(4,room.s.seq,100,"combat",[[field[0]],false,0,0,{}]),"inactive helper")
	room.step(room.now+35000)
	hit(3,[field[0]],true,0,{field[1]:[52,0,0,67,120,55,10]})
	check(room.s.pilot==4 and room.s.wounds[field[1]][0]==52 and room.remaining()==85000,"handoff hp and clock")
	while room.count(1) and room.s.stage=="relay":
		var targets: Array = room.s.field.slice(0,R.LIMIT).filter(func(uid: int) -> bool: return room.s.ships[uid].owner==1)
		hit(4,targets)
	check(room.count(1)==0 and room.count(2)==2,"personal leak view includes reserve")
	timeout()
	for id: int in room.active():
		check(room.s.pilots[id].life==Run.Strategy.limit(room.s.pilots[id].strategy)-int(id==2)*2,"per owner")
	start(4)
	for id in range(1,4): room.s.contracts[id] = {"ships":"gE","amount":3}
	battle(9)
	for id in range(1,4): hit(id,[],true)
	hit(4,ids(4))
	timeout()
	check(room.s.field.size()==30 and R.LIMIT==2*Sector.Light.MAX_LEADS,"8 approaching + 22 in reserve")
	check(not room.apply(4,room.s.seq,100,"combat",[[room.s.field[R.LIMIT]],false,0,0,{}]),"ninth hull in reserve immune")
	var wire := preload("res://src/coop/Wire.gd")
	var packed := wire.pack(["state",room.s,room.remaining(),0,0])
	check(packed.size()<15000 and wire.unpack(packed)[1]==room.s,"snapshot round trip")
	room.leave(1)
	check(room.s.field.size()==20 and room.s.host==2 and room.s.pilots[4].earned==0,"host leave withdraws unpaid bounty")
	room.leave(4)
	check(room.s.stage=="report" and room.s.pilots[3].life==19,"last helper leaves")
	start(4)
	room.s.pilots[1].life = 10
	battle(13)
	hit(1,[],true)
	hit(2,[],true)
	hit(3,ids(3))
	hit(4,ids(4))
	timeout()
	timeout()
	check(room.active()==[2,3,4] and room.s.pilots[1].life==0,"observer excluded")
	room.leave(1)
	room.leave(3)
	battle(15)
	var hp: int = room.s.core.cap
	check(room.s.crew==2 and hp==R.boss_hp(room.head(),15,2),"four seats become two")
	room.leave(4)
	check(room.s.core.cap==hp,"departing during combat does not rescale")
	start(4)
	battle(15)
	for id in range(1,5):
		hit(id,ids(id))
		hit(id,[],false,roundi(room.s.core.cap*0.07341))
	room.leave(1)
	for i in 3:
		if room.s.stage=="boss": hit(3,[],false,room.s.core.cap)
	var parts := room.shares(1000)
	check(parts[1]>0 and parts[1]+parts[2]+parts[3]+parts[4]==1000,"departed damage stays visible")

func edge_cases() -> void:
	start()
	battle(15)
	hit(1,ids(1))
	room.now = room.due
	check(not room.apply(1,room.s.seq,999,"combat",[[],false,1,1000,{}]),"late hit ignored")
	timeout()
	check(not room.s.win and room.s.core.hp==room.s.core.cap,"final deadline is definitive")
	start(4)
	var broken := room.s.duplicate(true)
	broken.pilots[1].erase("ack")
	check(not Room.readable(broken,1),"incomplete pilot ignored")
	broken = room.s.duplicate(true)
	broken.order[1] = 1
	check(not Room.readable(broken,1),"duplicate seat ignored")
	broken = room.s.duplicate(true)
	broken.stage = "boss"
	check(not Room.readable(broken,1),"missing boss ignored")
	battle(1)
	check(not room.apply(1,room.s.seq,105,"combat",[[110],false,0,0,{}]),"unspawned lane immune")
	hit(1,[],true)
	hit(2,[],true)
	hit(3,ids(3))
	hit(4,ids(4))
	timeout()
	room.leave(1)
	hit(3,[100,200],true)
	check(room.s.pilot==4 and room.count(2)==2,"one owner withdrew during a simultaneous kill and handoff")
	hit(4,ids(2))
	check(room.s.report.result=="perfect","no phantom leak after a withdrawal")
	start()
	battle(13)
	room.s.ships[199] = {"owner":1,"k":"S","batch":1,"prize":0}
	timeout()
	check(room.s.report.remaining[1]==11 and room.s.pilots[1].life==19,"cap an overfull wave at ten")
	start()
	battle(4)
	hit(1,[],true)
	check(room.count(1)==0 and room.s.stage=="boss","downed guards retreat")
	hit(2,ids(2))
	var hp: int = room.s.core.cap
	hit(2,[],false,hp)
	var left: int = room.s.core.hp
	send(2,"combat",[[],false,1,hp,{}])
	check(room.s.core.hp==left and left>0,"old shell cannot erase a new one")
	hit(2,[],true)
	check(room.s.pilots[2].life==19 and room.s.pilots[1].life==19,"shared boss penalty")
	battle(8)
	timeout()
	battle(14)
	timeout()
	check(room.active().is_empty() and room.s.stage=="end" and not room.s.win,"three boss failures")
	start()
	battle(4)
	hit(1,ids(1))
	for i in 3:
		if room.s.stage=="boss": hit(1,[],false,room.s.core.cap)
	timeout()
	room.leave(room.current_pick())
	check(room.current_pick()==room.active()[0] and room.remaining()==10000,"skip departed pick")
	timeout()
	timeout()
	check(room.s.stage=="bounty","one remaining player still drafts")
	timeout()
	check(room.s.contracts[room.active()[0]].amount==1,"auto choose cheapest")

	start(3,true)
	room.s.wave = 8
	room._draft("bounty")
	room.step(room.now+10000)
	var leaving := room.current_pick()
	check(leaving>0 and room.remaining()==10000,"auto crew still choosing at ten seconds")
	room.leave(leaving)
	check(room.current_pick()!=leaving and room.remaining()==20000,"new bounty turn after departure")

func abandoned() -> void:
	# A spectator remains while the only surviving player leaves either
	# during a successful boss draft or after accepting both rewards.
	for after_port: bool in [false,true]:
		start()
		room.s.pilots[1].life = 1
		battle(3)
		hit(1,[],true)
		hit(2,ids(2))
		timeout()
		hit(2,[],true)
		timeout()
		battle(4)
		hit(2,ids(2))
		while room.s.stage=="boss": hit(2,[],false,room.s.core.cap)
		timeout()
		if after_port:
			while room.s.stage in Room.PICKS: timeout()
			check(room.s.stage=="dock" and room.s.report.is_empty(),"no results leak into the next port")
		room.leave(2)
		check(room.s.order==[1] and room.s.stage=="end" and not room.s.win,"spectator sees withdrawal")
		check(room.s.report.result=="withdrawn","no stale boss win after last pilot leaves")

func rewards() -> void:
	var rng := RandomNumberGenerator.new()
	# Every restricted faction, ship class and bounty size in each position.
	for seed_value: int in [0,9,10,12,52,59]:
		rng.seed = seed_value
		var bans := R.restrictions(rng)
		check(R.Stock.valid_bans(bans) and R.Stock.P.SEAT not in bans and R.Stock.P.SOLO not in bans,"team draw exempts Honor and Solo")
		for rank: int in R.TIER.values():
			check(R.modules(rank,bans).size()>=6,"enough usable modules for all six slots")
		var cards := R.bounties(rng)
		var groups := {}
		var seen := {}
		for c: Dictionary in cards:
			var key: String = c.ships
			groups[c.amount] = true
			check(key.length()==(2 if c.amount==3 else 1),"contract size")
			for k: String in key:
				check(k in (R.Stats.NORMAL if c.amount==1 else R.Stats.ELITE),"contract class")
			check(not seen.has(key) and not seen.has(key.reverse()),"no mirrored bounties")
			seen[key] = true
		check(groups.size()==3 and cards.size()==6,"all tiers, six groups")

	var run := Run.new()
	run.cooperative = true
	run.set_bans([])
	run.wave = 5
	run.bounty = 4
	run.enter()
	check(run.p.funds==13 and run.temporary_balance()==4 and run.p.funds-run.temporary_balance()==9,"next-port bounty")
	check(run.pay(3) and run.temporary_balance()==1 and run.p.funds-run.temporary_balance()==9,"spend bounty first")
	for j in 18: run.slots[j] = run.card(1,j!=9)
	var gift: int = R.modules(3,[])[0]
	run.reward(gift,false)
	check(run.waiting.size()==1 and run.at(4)==1,"full hold defers rewards")
	var prior: int = run.pool[1]
	run.finish_orders()
	check(run.at(9)==1 and run.pool[1]==prior,"timeout never replaces cargo")
	run.sell(9)
	check(run.at(9)==gift and run.waiting.is_empty(),"free cargo space claims the waiting reward")
	run.slots[10] = run.card(gift)
	run.reward(gift,false)
	check(run.slots[9].elite and not run.pending.is_empty(),"triple in a full hold")
	run.finish_orders()
	check(run.pending.is_empty() and run.at(10)>0 and run.waiting.is_empty(),"timeout resolves discovery")
	run.reward(gift,false)
	run.sell(11)
	check(run.at(11)==gift and run.waiting.is_empty(),"next free slot receives cargo")
	run.pending.append({"type":59,"slot":11,"choices":[2],"left":1})
	run.finish_orders()
	check(run.pending.is_empty() and run.at(11)==gift,"cancel uncommitted trade preview at launch")
	var intact := run.slots.duplicate(true)
	for i in 8:
		intact[i].sortie = run.wave
		intact[i].position = i
	var stock := run.pool.duplicate()
	run.reward(85,false)
	run.reward(1)
	check(run.waiting.size()==2,"both shared and local overflow held until launch")
	run.finish_orders()
	run.leave()
	check(run.waiting.is_empty() and run.slots==intact and run.pool==stock,"timed launch drops only pending rewards and only refunds local stock")

class Congested extends "res://src/coop/Radio.gd":
	var blocked := 2
	var attempts: Array[int] = []
	var last: Array = []

	func send(k: int, packet: PackedByteArray, _picture := false) -> bool:
		attempts.append(k)
		last = preload("res://src/coop/Wire.gd").unpack(packet)
		return k!=blocked

func slow_peer() -> void:
	start(3)
	var party := preload("res://src/coop/Party.gd").new()
	var link := Congested.new()
	party.radio = link
	party.room = room
	party.self_id = 1
	party.now = 100
	party._broadcast(true)
	check(link.attempts==[2,3] and party.unsent==[2],"queue only the slow peer")
	party._broadcast()
	check(link.attempts==[2,3],"no duplicate sends in the same frame")
	link.blocked = 0
	party._deliver()
	check(link.attempts==[2,3,2] and party.unsent.is_empty(),"retry does not flood other pilots")
	party.self_id = 3
	link.blocked = 1
	party.leave()
	check(link.last==["leave"] and party.unsent==[1],"hold a rejected guest departure")
	link.blocked = 0
	party.pump(100+party.INPUT_RETRY)
	check(link.last==["leave"] and party.unsent.is_empty(),"retry guest departure before close")
	party.close()

const Front := preload("res://src/coop/Front.gd")
const Sector := Front.Sector

func arena(id: int) -> Sector:
	var d := Sector.new()
	d.equip(Sector.Pacts.new())
	d.arena_size = Vector2(2240,1260)
	var lane: Dictionary = room.s.lanes[id].duplicate(true)
	lane.groups = [room.head()]
	d.setup(Sector.Voyage.new(4,room.rng,room.head(),null,0,0,lane))
	d.intro = 0
	return d

func post_parts(d: Sector) -> void:
	send(d.voyage.seat,"combat",[[],false,d.boss.phase,d.shared_damage,d.boss.part_hits])
	d.boss.clear_hits()
	d.shared_damage = 0

func shared_parts() -> void:
	start()
	room.s.bosses[0] = "D"
	battle(4)
	for id: int in room.active(): hit(id,ids(id))
	var a := arena(1)
	var b := arena(2)
	var x: Variant = a.boss
	var y: Variant = b.boss
	x.time = 2
	y.time = 2
	var cap: int = x.joints[1].hp
	check(cap==roundi(x.part_basis*0.075) and x.joints[9].hp==roundi(x.part_basis*0.052),"dragon body and tail HP")
	a.apply_damage(x.joints[1],31)
	b.apply_damage(y.joints[1],27)
	post_parts(a)
	post_parts(b)
	for d: Sector in [a,b]:
		Front.shared(d,room.s.core)
		check(d.boss.joints[1].hp==cap-58 and d.boss.wound==0,"additive damage, no premature sever")
	var before: int = room.s.core.hp
	x.time += 1
	y.time += 1
	a.apply_damage(x.joints[1],cap)
	b.apply_damage(y.joints[0],cap)
	post_parts(a)
	post_parts(b)
	var value := roundi((cap-58)*0.58)+ceili(x.part_basis*0.031)
	check(room.s.core.hp==before-value,"one transfer and recoil per pair even on opposite simultaneous hits")
	for d: Sector in [a,b]:
		for i in 3: Front.shared(d,room.s.core)
		check(d.boss.joints[0].dead and d.boss.joints[1].dead and d.boss.wound==1 and d.boss.core.exposed==57,"paired death, once")
		check(not d.shared_damage and not d.boss.part_total,"no damage echo")
	b.apply_damage(y.joints[3],cap)
	post_parts(b)
	for d: Sector in [a,b]:
		Front.shared(d,room.s.core)
		check(d.boss.wound==2 and d.boss.stun==74 and d.boss.breaks==1,"remote break cancels casts")
	var late := arena(2)
	Front.shared(late,room.s.core)
	check(late.boss.wound==2 and not late.boss.stun and late.boss.breaks==0,"late join inherits geometry without a free interruption")
	var bad := room.s.duplicate(true)
	bad.core.parts.erase(0)
	check(not Room.readable(bad,2),"no broken half-pair in a snapshot")
	for bad_hit: Dictionary in [{11:[50,0,false]},{0:[-1,0,false]},{0:[1,2,false]},{0:[30,0,1]},{"x":[]}]:
		check(not room.apply(1,room.s.seq,room.s.pilots[1].ack+1,"combat",[[],false,1,1,bad_hit]),"invalid socket report")
	hit(1,[],false,room.shell_left())
	send(2,"combat",[[],false,1,100,{5:[cap,0,false]}])
	Front.shared(b,room.s.core)
	check(y.phase==2 and y.wound==2 and y.joints[3].dead and y.joints[5].hp==cap,"shell boundary keeps permanent breaks, rejects stale hits")
	start()
	room.s.bosses[0] = "A"
	battle(4)
	for id: int in room.active(): hit(id,ids(id))
	a = arena(1)
	b = arena(2)
	x = a.boss
	y = b.boss
	for boss: Variant in [x,y]: boss.time = 1
	x.next_skill(a)
	y.next_skill(b)
	a.apply_damage(x.jaws[0],18)
	post_parts(a)
	Front.shared(b,room.s.core)
	check(y.jaws[0].hp==y.jaws[0].cap-18 and y.jaws[1].hp==y.jaws[1].cap,"claw damage across lanes without a core hit")
	a.apply_damage(x.jaws[0],100000)
	post_parts(a)
	Front.shared(b,room.s.core)
	check(y.fractured==1 and y.jaws[0].dead and y.core.exposed==68,"remote claw removes its blockade")
	y.cast("clamp","","",88,199)
	var next: Sector.Unit = y.summon(b,"vise",Vector2.ZERO)
	Front.shared(b,room.s.core)
	check(next.hp==next.cap,"next cast gets a new claw")
	hit(1,[],false,room.shell_left())
	check(room.s.core.parts.is_empty(),"temporary sockets retired with shell")

func boss_batches() -> void:
	start(4)
	battle(4)
	for id: int in room.active(): hit(id,ids(id))
	var party := preload("res://src/coop/Party.gd").new()
	party.room = room
	party.self_id = 1
	party.sent = room.s.rev
	var before: int = room.s.core.cap
	var volleys := 0
	var batches := 0
	var pending := 0
	var submitted := 0
	# 120 hits at 60 Hz from two lanes. No other state changes.
	for i in range(120):
		party.now = 1200+roundi(i*1000.0/60)
		room.now = party.now
		pending += 1
		if party.volley_due(pending,party.now):
			var prior_hp := party.published_hp()
			var rev: int = party.sent
			for id: int in [1,2]:
				var ack: int = room.s.pilots[id].ack+1
				check(party._apply(id,room.s.seq,ack,"combat",[[],false,1,pending,{}]),"accepted damage batch")
				check(not party._apply(id,room.s.seq,ack,"combat",[[],false,1,pending,{}]),"duplicate damage batch")
			check(party.holding_damage() and party.sent==rev,"one window for two pilots")
			check(party.published_hp()==prior_hp and room.s.core.hp<prior_hp,"captain holds the visible meter")
			party.next_volley = 0
			volleys += 1
			submitted += pending
			pending = 0
		if party.sent!=room.s.rev and not party.holding_damage():
			check(party.published_hp()==room.s.core.hp,"captain publishes with the guests")
			batches += 1
			party.sent = room.s.rev
			party.batch_rev = -1
	room.now = 3200
	party.now = room.now
	if party.sent!=room.s.rev and not party.holding_damage(): batches += 1
	check(volleys==8 and batches==8,"quarter-second cadence")
	check(room.s.core.hp+2*submitted==before and submitted+pending==120,"all hits accounted for")
	print("HP windows ",batches," from ",submitted*2," hits, ",2*pending," pending")
	party.sent = room.s.rev
	party.batch_rev = -1
	room.now += 10
	party.now = room.now
	check(party.volley_due(room.shell_left(),room.now),"break shell immediately")
	check(party._apply(1,room.s.seq,room.s.pilots[1].ack+1,"combat",[[],false,1,room.shell_left(),{}]),"shell hit")
	check(not party.holding_damage() and room.s.core.phase==2,"flush shell transition")
	party.sent = room.s.rev
	check(party._apply(2,room.s.seq,room.s.pilots[2].ack+1,"combat",[[],false,2,7,{}]),"next shell")
	check(party.holding_damage(),"noncritical damage buffered")
	check(party._apply(3,room.s.seq,room.s.pilots[3].ack+1,"combat",[[],true,2,9,{}]),"final hit before death")
	check(not party.holding_damage() and room.s.core.damage[3]==9,"immediate death flush")
	room.now = room.due-30
	party.now = room.now
	check(party.volley_due(1,room.now),"do not hold at timeout")
	timeout()
	check(room.remaining()==Room.RANK_MS and room.s.report.result=="boss_lost","time to read failed encounter")
	var rows := room.ranking()
	var sum := 0
	for row: Dictionary in rows: sum += row.share
	check(rows.size()==4 and rows[0].seat==1 and rows[3].amount==0,"rank participants including zero")
	check(sum==roundi((1.0-room.s.core.hp/float(before))*1000) and sum<1000,"failed battle is not normalized")
	start(4)
	battle(15)
	for id: int in room.active(): hit(id,ids(id))
	hit(4,[],false,57)
	hit(1,[],false,83)
	hit(3,[],false,57)
	room.leave(1)
	for i in 3:
		if room.s.stage=="boss": hit(2,[],false,room.s.core.cap)
	rows = room.ranking()
	check(rows[0].seat==2 and rows[1].seat==1 and rows[1].name=="North","retain a departed pilot in rank order")
	check(rows[2].rank==3 and rows[3].rank==3 and rows[2].seat==3,"stable ties")
	check(Room.readable(room.s,2),"ranking survives captain change")
	var invalid := room.s.duplicate(true)
	invalid.core.damage[2] += 1
	check(not Room.readable(invalid,2),"total contribution must match HP")

func death_report() -> void:
	start()
	battle(1)
	room.s.pilots[1].life = 1
	hit(1,[],true)
	check(room.s.stage=="battle" and room.s.pilots[1].fallen and not room.playing(1),"death waits for remaining lanes")
	timeout()
	check(room.s.stage=="report" and room.s.report.loss[1]==1 and room.s.pilots[1].life==0,"loss clipped to remaining defense")
	check(not room.s.pilots[2].fallen and room.s.report.loss[2]>0,"timeout is not death")
	timeout()
	check(room.s.stage=="dock" and not room.apply(1,room.s.seq,500,"ready",[true]),"spectator cannot ready")
	start()
	battle(1)
	hit(1,[],true)
	hit(2,[],true)
	check(room.s.pilots[2].fallen,"last death survives immediate report")
	timeout()
	check(not room.s.pilots[2].fallen,"new dock resets transient death")

func sealed_port() -> void:
	start()
	check(R.PORT_WARN_MS==10000 and R.PORT_LOCK_MS==1000,"warning and shop seal deadlines")
	room.step(room.due-1001)
	check(not room.port_locked(),"port usable at 1.001 seconds")
	send(1,"ready",[true])
	room.step(room.due-1000)
	check(room.port_locked(),"exact boundary locks the port")
	var frozen := room.s.duplicate(true)
	for id: int in room.active():
		check(not room.apply(id,room.s.seq,room.s.pilots[id].ack+1,"ready",[id==2]),"reject either direction of the ready vote")
	check(frozen==room.s,"seal does not change readiness or commit a late command")
	room.step(room.due-1)
	check(room.s.stage=="dock" and room.port_locked(),"keep the last animation frame")
	timeout()
	check(room.s.stage=="battle" and not room.port_locked(),"launch on the original deadline")
	start()
	room.step(room.due-1001)
	for id: int in room.active(): send(id,"ready",[true])
	check(room.s.stage=="battle","voluntary early launch still works")

func temporary_parts() -> void:
	for key: String in ["Y","R","J","O"]:
		for part: String in {"Y":["twin"],"R":["peg"],"J":["pearl","shade"],"O":["bell","pendulum"]}[key]:
			start()
			room.s.bosses[0] = key
			battle(4)
			for id: int in room.active(): hit(id,ids(id))
			var a := arena(1)
			var b := arena(2)
			var count := 1 if part in ["pendulum","twin"] else 2
			for d: Sector in [a,b]:
				d.boss.time = 3
				d.boss.cast(part,"","",50,130)
				for i in count:
					d.boss.summon(d,part,Vector2(81+120*i,0))
			var first: Sector.Unit = a.live(part)[0]
			var mirror: Sector.Unit = b.live(part)[0]
			a.apply_damage(first,8)
			b.apply_damage(mirror,5)
			post_parts(a)
			post_parts(b)
			for d: Sector in [a,b]:
				Front.shared(d,room.s.core)
				check(d.live(part)[0].hp==first.cap-13,"both shots counted on "+part)
			for i in count:
				var shooter := a if i==0 else b
				shooter.apply_damage(shooter.live(part)[0],100000)
				post_parts(shooter)
				Front.shared(a,room.s.core)
				Front.shared(b,room.s.core)
			for d: Sector in [a,b]:
				Front.shared(d,room.s.core)
				check(d.boss.breaks==1 and d.boss.stun>0 and d.live(part).is_empty(),"one shared break on "+part)
				check(d.shared_damage==0 and not d.boss.part_total,"no return volley on "+part)
				d.boss.cast(part,"","",50,130)
				var fresh: Sector.Unit = d.boss.summon(d,part,Vector2.ZERO)
				Front.shared(d,room.s.core)
				check(fresh.hp==fresh.cap and fresh.part_slot!=first.part_slot,"no inherited damage on "+part)

func difficulty_checks() -> void:
	room.create("auto",1,"Test",23,true)
	check(not room.apply(1,0,1,"difficulty",[Run.Voyage.ACE]),"no high difficulty in auto rooms")
	for level: int in [Run.Voyage.EXTREME,Run.Voyage.ACE]:
		start(2,false,level)
		var scale := 1.5 if level==Run.Voyage.EXTREME else 2.0
		check(room.s.lanes[1].hull==1.0+(scale-1.0)*0.1 and is_equal_approx(room.s.lanes[1].hit,1.04 if level==Run.Voyage.EXTREME else 1.08),"difficulty applies to each lane")
		battle(15)
		var lane: Dictionary = room.s.lanes[1]
		var plan := Run.Voyage.new(15,room.rng,room.head(),null,0,0,lane)
		check(is_equal_approx(plan.hit_scale,R.HIT[15]*(1.4 if level==Run.Voyage.EXTREME else 1.8)),"final lane damage")
		var hp: float = R.Stats.ROWS[room.head()][R.Stats.HP]*29.27*1.4*scale
		check(plan.difficulty==level and plan.core_hp==roundi(hp*1.5) and plan.part_basis==roundi(hp),"shared HP and parts scale once")
		check(plan.hp("S")==R.ordinary_hp("S",15,level),"relay HP bound matches combat")
		check(not room.apply(1,room.s.seq,999,"difficulty",[Run.Voyage.HARD]),"cannot change difficulty in combat")

func _initialize() -> void:
	difficulty_checks()
	sealed_port()
	temporary_parts()
	death_report()
	slow_peer()
	boss_batches()
	shared_parts()
	voyage()
	personal_entries()
	arrival_contact()
	relay_entries()
	relay_attacks()
	relay()
	bounty()
	final_loss(false)
	final_loss(true)
	four()
	edge_cases()
	abandoned()
	rewards()
	print("Room checks: ",checks," failures: ",failures)
	quit(1 if failures else 0)
