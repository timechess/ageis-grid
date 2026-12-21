extends "BossFlight.gd"

# The lyre conducts in discrete beats. A broken tuning peg silences the
# corresponding phrase (both the telegraph and its later projectile fan).
const NOTES := {
	"line":["pluck_e3","pluck_g3","pluck_b3","pluck_e4"],
	"coda":["damp_e4","damp_b3","damp_g3","damp_b3","damp_e3"],
	"chord":["pluck_in","pluck_out"],
	# Follow the spatial ranks 0, 2, 4, 3, 1, -1 back across the screen.
	"invert":["pluck_g3","pluck_e4","pluck_b4","pluck_g4","pluck_b3","pluck_e3"],
}
var pegs: Array[Unit] = []
var key_points: Array[Vector2] = []
var broken := 0
var pluck := 0.0
var tonic := 0.0
var anchor := Vector2.ZERO
var axis_note := Vector2.RIGHT
var melody := 0

func configure(_d: Variant) -> void:
	thresholds.assign(Stats.PHASES[core.k])
	titles = ["调弦","复调","终止式"]
	color = Color("6dffd0")
	core.p = Vector2(0,-arena.y*0.36)
	core.prev = core.p

func cleanup(d: Variant) -> void:
	super.cleanup(d)
	pegs.clear()
	key_points.clear()
	melody = 0

func hint() -> String:
	if action=="line" and broken==1 and stun<=0 and transition<=0:
		return "已断一弦    ·    再击碎一枚弦钉可断招"
	return super.hint()

func phase_attack(d: Variant, pilot: Vector2) -> void:
	var edge := 370 if pilot.length()<540 else 567
	forecast(d,"驻波","移入明亮的同心环带",Zone.Shape.BAND,Z,X,edge,1.38)
	phase_field.breach = 135

func observe(_d: Variant, _ship: Model) -> void:
	pluck = maxf(0,pluck-0.047)
	tonic = fposmod(tonic+0.009+pluck*0.062,TAU)

func next_skill(d: Variant) -> void:
	cleanup(d)
	broken = 0
	var key := choose({
		"line":4.0+int(drift.length()>460)*4,
		"coda":3.8+int(range_to_ship>820)*4+int(still>54)*3,
		"chord":3.2+absf(orbit_bias)*6.0,
		"invert":3.5+int(wrap_memory>50)*4.8})
	if sequence==0: key = ["line","chord","invert"][phase-1]
	anchor = inside(predict(0.33),190)
	axis_note = drift.normalized() if drift.length()>154 else axis(core.p,anchor)
	match key:
		"line":
			cast(key,"分拍拨弦","击破弦钉，切断对应的弦线",86,230,"")
			# Even on narrow arenas keep each socket reachable at the margins.
			var n := 3+int(phase==3)
			var axis_ := Vector2.from_angle(0.26*turn if absf(axis_note.x)>0.52 else 1.34*turn)
			var perp := axis_.orthogonal()
			var reach := minf(arena.x,arena.y)*0.54
			var mid := (anchor*0.54).clamp(-arena*0.26,arena*0.26)
			for i in n:
				var along := (i-(n-1)*0.5)*reach*0.7*turn
				var pos := inside(mid+axis_*along+perp*reach*(1 if i%2 else -1),89)
				var peg := summon(d,"peg",pos,Stats.PART_SHARE.peg)
				peg.joint = i
				peg.face = perp
				peg.guard = 23
				pegs.append(peg)
				var z: Zone = d.zone("string",peg,Zone.Shape.RAIL,pos-perp*2500,pos+perp*2500,19,windup+i*26,19)
				z.rail_cue = NOTES[key][i]
				z.visible_from = maxi(0,z.windup-83)
				z.hurt_scale = 1.12
		"coda":
			cast(key,"远星断奏","每次拨弦后变向，避开下一组音符",62,217,"")
		"chord":
			cast(key,"逆向和弦","两轮音波缺口错位，先逆行再转向",70,236,"")
			for i in 2:
				var p := inside(core.p+axis_note.orthogonal()*220*(1 if i else -1),120)
				var z := ripple(d,p,axis(p,focus).rotated((0.59 if i else -0.28)*turn),70+i*62,90,0.92,1550)
				z.inward = i==0
				z.visible_from = 37*i
				key_points.append(p)
		"invert":
			cast(key,"倒放琶音","沿弦缝飞行，最后一拍逆向扫回",65,206,"")
			for i in 6:
				var rank := [0,2,4,3,1,-1]
				var pos := anchor+axis_note*(int(rank[i])-1.5)*201
				var z: Zone = d.zone("string",core,Zone.Shape.RAIL,pos-axis_note.orthogonal()*2900,pos+axis_note.orthogonal()*2900,26,65+i*19,14)
				z.rail_cue = NOTES[key][i]
				z.visible_from = i*16
				key_points.append(pos)

func play(d: Variant, p: Vector2, accent: int) -> void:
	melody = accent
	pluck = 1.0
	# Rails sound on contact. The flash still accompanies the projectile fan.
	if action not in ["line","invert"]: d.cue_at(NOTES[action][accent],p)
	d.style.visual.emit("crack",p,axis(p,focus))

func execute(d: Variant, _ship: Model) -> void:
	var f := skill_tick
	var toward := axis(core.p,focus)
	turn_to(toward,0.04)
	if f<length-44:
		slide(inside(anchor*0.42-toward*489+toward.orthogonal()*turn*224),205)
	else: core.exposed = maxi(core.exposed,3)
	match action:
		"line":
			var interval := 26
			var beat := f-windup
			if beat>=0 and beat%interval==0 and beat/interval<pegs.size():
				var index := floori(beat/float(interval))
				var pin := pegs[index]
				if pin.hp<=0: return
				play(d,pin.p,index)
				fan(d,pin.p,axis(pin.p,focus),3+phase,0.21,356,turn*0.005)
		"coda":
			if f<=146 and (f-1)%36==0:
				var p := predict(0.37)
				key_points.append(p)
				d.zone("tremolo",core,Zone.Shape.DISK,p,Z,125+phase*12,61,12)
				d.cue_at("lyre_touch",p)
			if f>=windup and (f-windup)%36==0:
				var index := floori((f-windup)/36.0)
				var point := key_points[index]
				play(d,point,index)
				for j in 6+phase:
					d.round_at(point,Vector2.from_angle(tonic+j*TAU/(6+phase)),285,d.Path.SPIRAL,turn*0.008)
		"chord":
			if f in [70,132]:
				var i := int(f>70)
				play(d,key_points[i],i)
				fan(d,core.p,toward,5+phase,0.32,317,turn*0.012)
		"invert":
			if f>=65 and f<174 and (f-65)%19==0:
				play(d,key_points[floori((f-65)/19.0)],floori((f-65)/19.0))
				fan(d,core.p,toward,2+phase,0.31,381)

func part(_d: Variant, u: Unit, _ship: Model) -> void:
	u.spin = tonic+u.joint*0.6

func destroyed(d: Variant, u: Unit) -> void:
	if u.k!="peg": return
	d.style.visual.emit("sever",u.p,u.face)
	broken += 1
	if broken>=2:
		interrupt(d,106,u.p)
	else:
		d.cue_at("lyre_snap",u.p)
