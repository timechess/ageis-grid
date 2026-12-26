extends Control
const Hints := preload("res://src/ui/CombatHints.gd")
const CampaignText := preload("res://src/ui/CampaignText.gd")

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Sortie := preload("SortieArt.gd")
const Report := preload("SortieReport.gd")
var report := Report.new()
const Dial := preload("DefenseDial.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const FlightTriggers := preload("res://src/build/FlightTriggers.gd")
const ClockBoss := preload("res://src/enemies/bosses/LastHour.gd")
const ROSE := Color("ff6884")
const VIOLET := Color("d0b7ff")
const GOLD := Color("ffbc62")
var font := FontVariation.new()
const WHITE := Color("effaff")
const AQUA := Color("60f1d0")
const SOFT := Color("95b5d0")
const INK := Color("0a1526")
var rail := preload("FlightRail.gd").new()
var practice := preload("res://src/training/PracticeReadout.gd").new()
var lab: Node2D
var cutout := ShaderMaterial.new()
var seal := preload("res://src/render/bosses/Heraldry.gd").new()

func _ready() -> void:
	rail.c = self
	font.base_font = preload("res://assets/fonts/Dock.otf")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout.shader = preload("res://assets/shaders/HudClearance.gdshader")

# Follow the single interpolated hull after the camera moves.
# A local opening preserves the other end of the boss bar and the callout.
func _process(_delta: float) -> void:
	if not lab or not lab.duel_mode or lab.menu or lab.halted or lab.duel.finished or not lab.hull.visible:
		if material: material = null
		return
	if material!=cutout: material = cutout
	cutout.set_shader_parameter("pilot",size/2+lab.camera.relative(lab.hull.position))
	cutout.set_shader_parameter("radius",(Duel.HIT_RADIUS+9.0)*lab.camera.zoom.x)

func _text(p: Vector2, caption: String, font_size: int, color: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,font,p,caption,align,w,font_size,color)

# Leave the HUD in place so it never chases the pilot.
static func clearance(center: Vector2, radius: float, band: Rect2) -> float:
	var nearest := center.clamp(band.position,band.end)
	return lerpf(0.21,1.0,smoothstep(radius,radius+72,center.distance_to(nearest)))

func visibility_for(rect: Rect2,include_enemies:=false) -> float:
	var center: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var radius: float = (Duel.HIT_RADIUS+10)*lab.camera.zoom.x
	var fade := clearance(center,radius,rect)
	if include_enemies and lab.sector:
		for unit: Unit in lab.sector.units:
			if unit.hp<=0: continue
			var at: Vector2 = size/2+lab.camera.relative(unit.at(lab.fraction))
			fade = minf(fade,clearance(at,unit.radius*lab.camera.zoom.x,rect))
		if lab.sector.relief:
			for flight: RefCounted in lab.sector.relief.flights:
				var at: Vector2 = size/2+lab.camera.relative(flight.entering[0].at(lab.fraction))
				fade = minf(fade,clearance(at,100*lab.camera.zoom.x,rect))
	return fade

func _draw() -> void:
	if not lab.is_node_ready(): return
	if lab.threat_clip.clip_contents:
		# Mask the margins outside the fitted arena, below the HUD.
		var margin: Vector2 = (size-lab.duel.arena_size*lab.camera.current_zoom)/2
		if margin.x>0.5:
			for x: float in [0.0,size.x-margin.x]:
				draw_rect(Rect2(x,0,margin.x,size.y),Color("040b16"))
		if margin.y>0.5:
			for y: float in [0.0,size.y-margin.y]:
				draw_rect(Rect2(0,y,size.x,margin.y),Color("040b16"))
	var s: Model = lab.ship
	if lab.menu or lab.demo or lab.lesson>=3 or lab.halted: return
	if lab.duel_mode and lab.duel.finished:
		if lab.campaign and (lab.campaign.cooperative or lab.campaign.survival or lab.campaign.rush): return
		if lab.feedback.finish_delay<=0: _debrief(lab.duel)
		return
	if lab.sector and lab.sector.boss and lab.sector.boss.transition>0 and lab.sector.boss.phase_field:
		_phase_matte(lab.sector.boss)
	if lab.duel_mode: _duel(lab.duel)
	if lab.fx and not lab.duel.finished: _layer_gains()
	var fade := visibility_for(Rect2(size.x-409,0,409,64),true)
	var digits := visibility_for(Rect2(size.x-337,16,73,37),true)
	var jet := Color(GOLD if s.burst else WHITE,digits)
	var speed := clampf(s.vel.length()/s.tune.boost_speed,0,1)
	rail.drive(size.x,speed,s.tune.speed/s.tune.boost_speed,s.reversing,s.burst>0,fade)
	rail.flush()
	_engraved(Vector2(size.x-337,46),"%d"%roundi(s.vel.length()),30,jet,73,HORIZONTAL_ALIGNMENT_RIGHT)
	if lab.training:
		var hints := "T  装配与选敌     R  重练" if lab.sector else "T  装配     C  清空统计     R  重练"
		var zone := Rect2(35,size.y-78,381,75)
		_text(Vector2(48,size.y-42),hints,19,Color(SOFT,visibility_for(zone,true)),359)

const BADGES := preload("res://src/render/FactionBadges.gd").BADGES
const COLORS := preload("EffectText.gd").ACCENT

func _layer_gains() -> void:
	var fx: Variant = lab.fx
	if fx.p.lock_layers: return
	var visible_ids: Array[int] = []
	for t: int in fx.gains:
		if lab.tick-fx.gains[t].tick<fx.GAIN_LIFE: visible_ids.append(t)
	if visible_ids.is_empty(): return
	var center: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var width := 94.0
	var height := 38.0
	var rows := ceili(visible_ids.size()/4.0)
	var top := center.y-82-height*rows
	if top<165: top = center.y+144
	top = minf(top,size.y-120-height*rows)
	for i in visible_ids.size():
		var t := visible_ids[i]
		var entry: Dictionary = fx.gains[t]
		var age: float = (lab.tick-entry.tick)/float(fx.GAIN_LIFE)
		var alpha := 1.0-smoothstep(0.62,1.0,age)
		var count := mini(4,visible_ids.size()-(i>>2)*4)
		var left := clampf(center.x-width*count/2,12,size.x-12-width*count)
		var rise := 0.0 if lab.steady else (1-pow(1.0-age,2))*47
		var pos := Vector2(left+width*(i%4),top+height*(i>>2)-rise)
		var tint := Color(COLORS[t]).lerp(WHITE,0.18)
		var text := "+%d"%entry.amount
		Chart.glow(self,pos+Vector2(32,16),Vector2(64,33),Color(INK,0.72*alpha))
		draw_texture_rect(BADGES[t],Rect2(pos+Vector2(2,3),Vector2(27,27)),false,Color(tint,alpha))
		var at := pos+Vector2(32,25)
		draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,23,5,Color(INK,alpha*0.97))
		_text(at,text,23,Color(tint,alpha))

func _meter(p: Vector2, w: float, ratio: float, color: Color, count: int) -> void:
	for i in count:
		var x := p+Vector2(w*i/count,0)
		var span := w/count-3
		draw_rect(Rect2(x,Vector2(span,6)),Color(color,0.17*color.a))
		var f := clampf(ratio*count-i,0,1)
		if f>0: draw_rect(Rect2(x,Vector2(span*f,6)),color)

func _center(y: float, msg: String, point_size: int, color: Color) -> void:
	_text(Vector2(0,y),msg,point_size,color,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _engraved(p: Vector2,caption: String,points: int,tone: Color,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	caption = L.t(caption)
	points = L.fitted(font,caption,w,points)
	draw_string_outline(font,p,caption,align,w,points,5,Color(INK,0.95*tone.a))
	draw_string(font,p,caption,align,w,points,tone)

func _boss(d: Duel) -> void:
	var boss: DuelSector.Boss = lab.sector.boss
	if boss.transition>0 and boss.phase_field:
		_phase_passage(boss)
		return
	var body := boss.core
	var x := size.x*0.5
	var hue := boss.color
	var name_: String = DuelSector.Stats.caption(body.k)
	var intro: int = lab.sector.intro
	var ratio := clampf(body.hp/float(body.cap),0,1)
	var w := clampf(size.x-2*(584+52),648,768)
	var left := x-w*0.5
	var y := 52.0
	var ink := Color("050d1e")
	var phase := ["Ⅰ","Ⅱ","Ⅲ"][boss.phase-1] as String
	var mode := L.t("第 %d 波")%lab.stage_id
	var plan: DuelSector.Voyage = lab.sector.voyage
	if lab.campaign and lab.campaign.rush:
		var rush: Variant = lab.campaign.rush
		mode = L.t("单练") if rush.practice else L.t("第 %d 轮")%rush.circuit()+"  %d/7"%(rush.position()+1)
	elif lab.campaign and lab.campaign.survival: mode = L.t("远征  %02d")%(plan.id+plan.endless)
	elif plan.endless: mode = L.t("无尽 %02d")%plan.endless
	elif plan.enhanced: mode = "终焉"
	# Keep labels at one fixed baseline. Only dim the hardware when the
	# boss flies behind it, without moving the playfield or the reticle.
	var at: Vector2 = size/2+lab.camera.relative(body.at(lab.fraction))
	var clear := clearance(at,body.radius*lab.camera.zoom.x*1.20,Rect2(left,8,w,92))
	var density := lerpf(0.39,1.0,clear)
	rail.flagship(x,w,density,hue)
	rail.flush()
	Chart.glow(self,Vector2(x,35),Vector2(w*0.89,72),Color(ink,0.66*density))
	var name_width := w*(0.46 if L.english else 0.34)
	_engraved(Vector2(left,39),L.t(mode)+"   "+L.t(name_),25,GOLD if plan.enhanced else WHITE,name_width)
	var inset := name_width+12
	_engraved(Vector2(left+inset,39),phase+"    "+L.t(boss.title()),22,Color(hue,density),w-inset-(96 if L.english else inset),HORIZONTAL_ALIGNMENT_CENTER)
	_engraved(Vector2(left,39),"%d%%"%ceili(ratio*100),23,Color(AQUA if boss.stun else WHITE,density),w,HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := Rect2(left,y,w,8)
	draw_rect(bar.grow(2),Color(ink,0.83*density))
	draw_rect(bar,Color(hue,0.23*density))
	draw_rect(Rect2(left,y,w*body.seen_hp/body.cap,8),Color(WHITE,0.74*density))
	draw_rect(Rect2(left,y,w*ratio,8),Color(hue,density))
	if boss is ClockBoss and boss.pending>0:
		var due := w*(boss as ClockBoss).pending/body.cap
		var start := left+w*ratio-due
		draw_rect(Rect2(start,y,due,8),Color("905bd2",density))
		for j in floori(due/12):
			var p := Vector2(start+5+j*12,y)
			draw_line(p,p+Vector2(-4,8),Color(VIOLET,density),2,true)
	draw_rect(Rect2(left,y,w*ratio,2),Color(WHITE,0.48*density))
	if ratio>0 and ratio<1:
		var front := Vector2(left+w*ratio,y+4)
		Chart.glow(self,front,Vector2(21,16),Color(hue,density*0.65))
		draw_line(front-Vector2.DOWN*4,front+Vector2.DOWN*4,Color(WHITE,density),2,true)
	for q in boss.thresholds:
		var p := Vector2(left+w*q,y+4)
		draw_line(p-Vector2.DOWN*6,p+Vector2.DOWN*6,INK,6,true)
		var mark := Color(WHITE if ratio>=q else hue.darkened(0.4),density)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-4,0),p+Vector2(0,-7),p+Vector2(4,0),p+Vector2(0,7)]),mark)
	for side: int in [-1,1]:
		var p := Vector2(x+side*(w*0.5+15),y+4)
		var v := Vector2.RIGHT*side
		draw_polyline(PackedVector2Array([p-v*8-Vector2.DOWN*7,p+v*3,p-v*8+Vector2.DOWN*7]),Color(hue,density),2.6,true)
		draw_line(p+v*7,p+v*23,Color(hue,0.5*density),1.6,true)
	if d.finished: return
	if intro>0:
		# WaveCue names a boss in the opening formation. Keep the later
		# reveal only when the crew has first cleared a guard formation.
		if lab.sector.wave>0: _arrival(body.k,name_,hue,1.0-intro/72.0,plan.enhanced)
		return
	var span := w*0.30
	if boss.field_live() or (boss.transition==0 and boss.stun==0 and boss.windup>0 and boss.skill_tick<boss.windup):
		var fraction := boss.phase_field.ramp() if boss.field_live() else boss.skill_tick/float(boss.windup)
		var accent := GOLD.lerp(ROSE,smoothstep(0.40,1.0,fraction))
		var edge := Vector2(x-span,74)
		var tip := edge+Vector2(2*span*fraction,0)
		draw_line(edge,edge+Vector2(2*span,0),Color(ink,0.62),4,true)
		draw_line(edge,tip,accent,3,true)
		Chart.flare(self,tip,6,WHITE)

func _phase_matte(boss: DuelSector.Boss) -> void:
	var age := boss.transition_ticks()-boss.transition
	var open := smoothstep(0,17,age)*smoothstep(0,22,boss.transition)
	var height := 94.0 if lab.steady else lerpf(12.0,94.0,open)
	for y: float in [0.0,size.y-height]:
		draw_rect(Rect2(0,y,size.x,height),Color(Color("030719"),0.68*open))
		var inner := height if y==0 else y
		draw_line(Vector2(0,inner),Vector2(size.x,inner),Color(boss.color,0.26*open),1.5)

func _phase_passage(boss: DuelSector.Boss) -> void:
	var z := boss.phase_field
	var x := size.x*0.5
	var a := smoothstep(0,11,z.age)*smoothstep(0,21,boss.transition)
	var last := boss.phase==3
	var midnight := boss is ClockBoss and last
	var tint := VIOLET if midnight else boss.color
	var arc_count := 12 if midnight else (6 if last else 4)
	var warning := boss.next_warning(lab.sector.zones)
	var time_left := maxf(0.0,(warning.windup-warning.age)/60.0)
	var title := ("Ⅲ    " if last else "Ⅱ    ")+L.t(boss.title())
	var mark := Color(tint,a)
	var rise := 0.0 if lab.steady else 16.0*(1-smoothstep(0,24,z.age))
	_engraved(Vector2(x-188,46-rise),title,39,Color(WHITE,a),376,HORIZONTAL_ALIGNMENT_CENTER)
	# Tick from right to left when the clock reverses. The label clears
	# before the next skill and stays outside the navigable centre.
	var step := 120.0/arc_count
	for sign_: int in [-1,1]:
		var side := Vector2.RIGHT*sign_
		var anchor := Vector2(x,33)+side*(183 if L.english else 149)
		var end := anchor+side*167
		draw_line(anchor,end,Color(tint,0.34*a),2,true)
		for i in arc_count:
			var u := arc_count-1-i if boss is ClockBoss and not last else i
			var lit := clampf(z.age*float(arc_count)/z.windup-u,0,1)
			var q := anchor+side*(20+(i+0.5)*step)
			var h := Vector2.DOWN*(4+7*lit)
			draw_line(q-h,q+h,Color(tint,a*(0.23+0.77*lit)),2.7,true)
		Chart.flare(self,end,8,mark)
	var hint := L.t(boss.phase_hint)
	if z.age>=z.windup:
		hint = L.t(boss.phase_call)
	elif time_left>0:
		hint += "     %.1f s"%(ceilf(time_left*10)/10.0)
	var safe := boss.clear_of(warning,lab.sector.zones,lab.ship.pos)
	var ink := AQUA if safe else GOLD
	_engraved(Vector2(x-338,80),hint,23,Color(ink,a),676,HORIZONTAL_ALIGNMENT_CENTER)

func _arrival(key: String,title: String,hue: Color,f: float,enhanced: bool) -> void:
	var a := smoothstep(0.0,0.13,f)*(1-smoothstep(0.75,1.0,f))
	if a<0.01: return
	var q := smoothstep(0.0,0.50,f) if not lab.steady else 1.0
	var p := Vector2(size.x*0.5,size.y*0.721)
	Chart.glow(self,p,Vector2(630,148),Color(INK,0.96*a))
	Chart.glow(self,p,Vector2(478,100),Color(INK,0.88*a))
	var mark := Color(GOLD if enhanced else hue,a)
	var medal := p-Vector2(197,0)
	seal.c = self
	seal.cartouche(key,medal,59,mark,q*0.79)
	seal.flush()
	for side: int in [-1,1]:
		var v := Vector2(side,0)
		var inner := p+v*282-Vector2.DOWN*6
		var reach := 19+q*237
		draw_line(inner,inner+v*reach,Color(mark,0.74*a),2.0,true)
		draw_line(inner+Vector2.DOWN*6,inner+Vector2.DOWN*6+v*reach*0.61,Color(mark,0.29*a),1.5,true)
		Chart.flare(self,inner,8,Color(WHITE,a))
		for j in 5:
			var point := inner+v*(reach-j*9)
			draw_line(point-Vector2(3*side,5),point+Vector2(3*side,5),Color(mark,a*(0.89-j*0.15)),2.1,true)
	var base := p-Vector2(143,-18)
	_engraved(base,title,54,Color(WHITE,a),398,HORIZONTAL_ALIGNMENT_CENTER)

const DuelSector := preload("res://src/combat/Sector.gd")

# The report stays on the static HUD layer. Only focus and prompts on the
# input layer need to be redrawn as the pointer moves.
func _drill_label() -> String:
	var i: int = Hints.Drills.ROSTER.find("".join(lab.sector.waves))
	return L.fmt("演练    /    %s",[Hints.Drills.NAMES[i]])

func _debrief(d: Duel) -> void:
	if lab.campaign and lab.campaign.endless and (not lab.campaign.uses_defense() or not lab.campaign.defense):
		_scoreboard(lab.campaign.ledger)
		return
	var status := L.t("命中 %d 次      受击 %d 次")%[lab.hits,d.taken]
	var b: DuelSector.Boss = lab.sector.boss if lab.sector else null
	var won := d.armor>0
	var cx := size.x/2
	var cy := size.y/2
	var x := cx-487
	var cleared: bool = won and lab.campaign!=null and lab.stage_id==15
	var tint := (Sortie.GOLD if cleared else Sortie.TEAL) if won else Sortie.RED
	var grade := L.fmt("最高连段评价  %s    ·    %d",[d.style.GRADES[d.style.peak],d.style.best])
	var title := "靶舰击破"
	if lab.sector: title = "首领击破" if b else "本波肃清"
	if lab.campaign and lab.stage_id==15: title = "航程完成"
	if lab.training and lab.sector: title = "演练完成"
	var defending: bool = lab.campaign!=null and lab.campaign.uses_defense()
	if not won:
		title = "救援耗尽" if lab.campaign and not lab.campaign.rescues else "舰体损毁"
		if defending:
			title = "战斗超时" if lab.campaign.timed_out else "舰体损毁"
			if not lab.campaign.defense: title = "防线失守"
	var mission := "单舰对练"
	if lab.sector: mission = L.fmt("第 %d 波    /    %s",[lab.stage_id,CampaignText.title(lab.sector.voyage)])
	if lab.campaign and lab.campaign.endless: mission = L.t("无尽模式    /    第 %02d 波")%lab.sector.voyage.endless
	if lab.training and lab.sector: mission = _drill_label()
	if b: mission += L.fmt("     ·     第 %d 相   %s",[b.phase,b.title()])
	var summary := L.t("本波用时   %.2f 秒")%(lab.tick/60.0)
	if b: summary = L.t("首领战   %.2f 秒")%(b.time/60.0)
	var growth := Report.shown(lab.campaign,won)
	var header := cy-96 if growth else cy
	Sortie.report(self,tint,-364 if growth else -268,not won,358 if growth else 258)
	_text(Vector2(x,header-153),mission,24,b.color.lerp(WHITE,0.28) if b else SOFT,655)
	_text(Vector2(x+665,header-153),grade,23,Chart.GOLD,309,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(x,header-72),title,54,tint,422)
	if lab.campaign:
		var logbook: DuelSector.Journal = lab.campaign.ledger
		if won: summary = L.fmt("本波 +%d      %s %d 分",[logbook.last_award(),"通关" if lab.stage_id==15 else "累计",logbook.score])
		else: summary = L.t("累计 %d 分")%logbook.score
	_text(Vector2(x+431,header-72),summary,31,WHITE,543,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(x,header-47),Vector2(x+974,header-47),Color(SOFT,0.28),1.5)
	draw_line(Vector2(x,header-47),Vector2(x+128,header-47),tint,2.5,true)
	if growth:
		var reset: bool = not won and (not defending or lab.campaign.defense==0)
		report.paint(self,lab.campaign,reset)
		cy += 122
	_text(Vector2(x,cy+1),status,22,WHITE)
	var detail := L.t("擦弹 %d 次      漂移 %d 次")%[d.style.grazes,lab.ship.drift_count]
	if b: detail = L.t("破招 %d 次      ")%b.breaks+detail
	_text(Vector2(x+360,cy+1),detail,22,SOFT,614,HORIZONTAL_ALIGNMENT_RIGHT)
	var message := ""
	if not won:
		if defending and lab.campaign.last_loss==0:
			message = CampaignText.reserve(lab.campaign)
		elif defending:
			message = L.t("防线强度  %d   −%d   →   %d")%[lab.campaign.defense+lab.campaign.last_loss,lab.campaign.last_loss,lab.campaign.defense]
		elif b and not b.call.is_empty(): message = L.t(b.call)+"    /    "+Hints.boss_hint(b)
		elif lab.sector: message = Hints.describe(lab.sector)
		else: message = "点火配合急转方向，让尾迹拦截来袭弹幕"
	elif lab.campaign:
		if lab.stage_id==15: message = "无尽模式    /    保留当前护甲与护盾"
		elif lab.campaign.burden.required(lab.stage_id):
			message = L.t("苦难奖励    /    %s 阶插件与资金")%L.ROMAN[lab.campaign.burden.TIER[lab.stage_id]]
		else: message = L.t("下一波    /    ")+L.t(CampaignText.stage_name(lab.campaign,lab.stage_id+1))
	else: message = L.t("剩余护甲  %d      剩余护盾  %d")%[ceilf(d.armor),ceilf(d.shield)]
	if message.is_empty(): return
	var pt := 23
	message = L.t(message)
	while pt>18 and font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>940: pt -= 1
	Chart.chevron(self,Vector2(x+8,cy+47),7,tint,2)
	_text(Vector2(x+24,cy+55),message,pt,Chart.GOLD if not won else Sortie.TEAL,946)

# Timers stay near their resources. Tactical advice is available on pause.
func _status(d: Duel,x: float) -> void:
	var wait := 0.0
	var label := ""
	var tint := AQUA
	var receipts := -1
	if lab.fx:
		var skill: FlightTriggers = lab.fx.flight
		if skill.owed>0:
			wait = maxf(0,(skill.due-lab.tick)/60.0)
			label = L.t("借据 %d")%ceili(skill.owed)
			receipts = skill.receipts
			tint = VIOLET if wait>0.8 else ROSE
		elif lab.fx.heat.anneal_end>lab.tick:
			wait = (lab.fx.heat.anneal_end-lab.tick)/60.0
			label = "退火"
		elif lab.fx.heat.beam_end>lab.tick:
			wait = (lab.fx.heat.beam_end-lab.tick)/60.0
			label = "贯穿"
	if lab.training and not label and lab.ship.full_heat():
		tint = ROSE
		label = L.fmt("%s  -%d / 秒",["护盾" if d.shield>0 else "护甲",Duel.Pacts.HEAT_DRAIN])
	if label.is_empty(): return
	var fade := visibility_for(Rect2(x-6,64,244,37),true)
	if wait>0: label = L.t(label)+"   %.1f s"%(ceilf(wait*10)/10.0)
	_engraved(Vector2(x,93),label,19,Color(tint,fade),162 if receipts>=0 else 233)
	if receipts>=0:
		for j in 3:
			var p := Vector2(x+174+18*j,86)
			draw_line(p-Vector2(2,-5),p+Vector2(2,-5),Color(tint,fade if j<receipts else 0.35*fade),6,true)

# Both meters stay put when a hit changes the number of digits.
func _gauge(x: float,shield: bool,value: float,capacity: float,tint: Color) -> void:
	var ink := Color(tint,visibility_for(Rect2(x-5,11,255,52),true))
	rail.reserve(x,shield,value/maxf(1.0,capacity),ink)
	rail.flush()
	_engraved(Vector2(x+32,44),"护盾" if shield else "护甲",21,Color(tint,ink.a*0.87),54)
	_engraved(Vector2(x+93,46),str(ceili(value)),28,ink,46,HORIZONTAL_ALIGNMENT_RIGHT)

func _duel(d: Duel) -> void:
	var cx := size.x*0.5
	rail.hull_plate(visibility_for(Rect2(0,0,584,64),true))
	_gauge(26,false,d.armor,d.pacts.armor,ROSE if d.armor<35 else WHITE)
	var shield_x := 296.0
	_gauge(shield_x,true,d.shield,d.pacts.shield,ROSE if d.shield<=0 else AQUA)
	var status_x := 30.0
	if lab.campaign and lab.campaign.uses_defense() and not lab.campaign.cooperative:
		var alpha := visibility_for(Rect2(24,64,235,40),true)
		Dial.draw(self,Vector2(30,93),lab.campaign.clock_left(lab.tick),lab.campaign.final_reserve,alpha,lab.campaign.defense,true)
		status_x = shield_x
	if not d.finished: _status(d,status_x)
	if lab.training and not lab.sector:
		var upper := visibility_for(Rect2(cx-334,0,668,110))
		var side := visibility_for(Rect2(28,126,333,337))
		practice.live(self,d.meter,lab.hits,cx,upper,side)
	elif lab.sector and lab.sector.boss:
		_boss(d)
	elif lab.sector:
		var title := _drill_label() if lab.training else L.fmt("%02d    %s",[lab.stage_id,CampaignText.title(lab.sector.voyage)])
		var n: int = lab.sector.voyage.endless
		if lab.campaign and lab.campaign.survival: title = L.t("远征  %02d")%(lab.stage_id+n)
		elif n>0: title = L.t("无尽    %02d")%n
		var batches: int = lab.sector.waves.size()
		var alpha := visibility_for(Rect2(cx-253,0,506,74),true)
		rail.wave(cx,lab.sector.objective_ratio(),batches,lab.sector.wave,alpha)
		rail.flush()
		var seat := 81.0 if lab.pilot else 0.0
		var col := cx-209
		if lab.pilot:
			_engraved(Vector2(col,40),"自律",21,Color(AQUA,alpha),60)
			draw_line(Vector2(col+67,19),Vector2(col+60,43),Color(SOFT,0.65*alpha),2,true)
		_engraved(Vector2(col+seat,41),title,25,Color(WHITE,alpha),411-batches*26-seat)
	else:
		_center(57,L.t("单舰对练    /    脉冲靶舰     %04d")%d.health,24,WHITE)
		_meter(Vector2(cx-204,78),408,d.health/float(Duel.HEALTH),ROSE,20)
	var target: Vector2 = lab.camera.relative(d.old_sentry.lerp(d.sentry,lab.fraction))
	var edge := size/2-Vector2(85,175)
	var factor := maxf(absf(target.x)/edge.x,absf(target.y)/edge.y)
	# The arrival arrows already show the real lanes. The last combat
	# target may be gone while its replacement is still inbound.
	if factor>1 and not (lab.sector and (lab.sector.relay or lab.sector.relief)):
		var pos := size/2+target/factor
		var v := target.normalized()*15
		draw_polyline(PackedVector2Array([pos-v+v.orthogonal()*0.6,pos,pos-v-v.orthogonal()*0.6]),ROSE,3,true)
	var clock_y := size.y-44.0
	var power_alpha := visibility_for(Rect2(cx-252,clock_y-53,504,97),true)
	if d.enabled:
		var active := d.pulse>0
		var label := L.t("超频    %d / 100")%d.charge
		var available: bool = lab.ship.can_overdrive()
		if d.charge==100:
			if available: label = "超频就绪" if lab.pilot else "{overdrive}    超频"
			elif lab.ship.locked: label = "冷却"
		if active: label = L.t("超频    %.1f 秒")%(d.pulse/60.0)
		if d.pacts.advanced(Duel.Pacts.TIME):
			if active:
				if d.sustaining_time: label = L.t("续时    %.1f 秒")%((Duel.Pacts.TIME_LIMIT-d.borrowed_ticks)/60.0)
				if not lab.pilot: label += L.t("    {overdrive}")
			elif not lab.pilot and d.charge>=Duel.Pacts.TIME_MIN and available: label = L.t("{overdrive}超频    %.1f / 100")%d.charge
		if active and lab.fx and lab.fx.flight.deferred>0:
			var debt := L.t("待结算伤害 %.1f")%lab.fx.flight.balance_due()
			var zone := Rect2(cx-232,clock_y-82,464,34)
			_engraved(Vector2(zone.position.x,clock_y-54),debt,21,Color(ROSE,visibility_for(zone,true)),zone.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		var remaining := d.pulse/float(d.pulse_duration) if active else d.charge/100.0
		if d.sustaining_time: remaining = 1.0-d.borrowed_ticks/float(Duel.Pacts.TIME_LIMIT)
		var ready: bool = available and d.charge==100 and not active
		rail.capacitor(Vector2(cx,clock_y),remaining,active,ready,d.sustaining_time,power_alpha)
		rail.flush()
		var span := 330.0
		var tone := ROSE if d.sustaining_time else (VIOLET if active or ready else WHITE)
		_engraved(Vector2(cx-span/2,clock_y-13),label,25,Color(tone,power_alpha),span,HORIZONTAL_ALIGNMENT_CENTER)
		if lab.fx: preload("res://src/render/PulseArt.gd").meter(self,lab.fx,Vector2(cx-156,clock_y),power_alpha)
		if lab.fx and lab.fx.r.has(103) and (lab.sector.battle<=300 or lab.fx.flight.unsettled>0):
			var origin := Vector2(cx-155,clock_y+14)
			var unit: float = lab.fx.flight.level(103,7,10)
			for i in 4:
				var to := origin+Vector2(13*i,0)
				var ink := Color(SOFT if i>=lab.fx.flight.opening_hits else VIOLET,power_alpha)
				var fill := clampf(lab.fx.flight.credited/unit-i,0,1)
				draw_rect(Rect2(to,Vector2(9,8)),ink,false,1.5)
				if fill>0: draw_rect(Rect2(to,Vector2(9,fill*8)),Color(WHITE,power_alpha))
			if lab.sector.battle<300:
				draw_line(origin+Vector2(0,13),origin+Vector2(48*(1.0-lab.sector.battle/300.0),13),Color(VIOLET,power_alpha),1.6,true)
	else: _center(clock_y-9,"超频已关闭",22,Color(SOFT,power_alpha))


func _scoreboard(logbook: DuelSector.Journal) -> void:
	var pos := size/2-Vector2(540,332)
	Sortie.report(self,Sortie.GOLD,-366)
	_text(pos+Vector2(48,70),L.t("无尽模式    /    第 %02d 波")%logbook.extra_wave,26,GOLD)
	_text(pos+Vector2(48,139),"航程结束",54,WHITE)
	_text(pos+Vector2(48,136),L.t("总分 %d     ·     无尽 +%d")%[logbook.score,logbook.score-logbook.campaign_score],29,GOLD,981,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(pos+Vector2(48,175),pos+Vector2(1030,175),Color(SOFT,0.36),2)
	var fields := [
		["击败首领","%d"%logbook.bosses,"%d"%logbook.extra_bosses],
		["累计输出","%d"%logbook.dealt,"%d"%logbook.extra_dealt],
		["累计承伤","%.1f"%logbook.taken,"%.1f"%logbook.extra_taken]]
	for i in 3:
		var x := pos+Vector2(48+334*i,0)
		draw_line(x+Vector2(0,175),x+Vector2(78,175),Sortie.GOLD,2.4,true)
		if i>0: draw_line(x+Vector2(-31,209),x+Vector2(-31,355),Color(SOFT,0.20),1.5,true)
		_text(x+Vector2(0,226),fields[i][0],24,SOFT)
		var pt := 45 if fields[i][1].length()<=10 else 34
		_text(x+Vector2(0,295),fields[i][1],pt,WHITE,292)
		_text(x+Vector2(0,349),L.t("其中无尽    ")+fields[i][2],22,Sortie.TEAL,292)
