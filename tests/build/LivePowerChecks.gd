extends "TriggerChecks.gd"
# Enter at the collision layer. Calling fx.block directly misses both the
# arena and hitbox checks and cannot exercise actual interception.
func reflect(elite: bool, offset: int, jet := false) -> void:
	equip([93,35,97] if jet else [93],elite)
	s.drift_count = 1
	s.drift_ready = true
	s.heading = R
	s.exhaust_dir = -R
	s.pos = R*242
	lab.trail.advance(s,d,1)
	var point: Vector2 = lab.trail.clouds.back().center
	s.pos = Z
	a.p = point+R*offset
	a.prev = a.p
	for i in 3:
		d.spawn(d.Kind.DIRECT,point+R*2,-R*120,3,5,40)
	d.resolve(s,Z,lab.trail.blocker(d.active.size()))
	jump(11)
	fx.step()
	check(a.hp==3000 and not fx.exhaust.ember.is_empty(),"93 waits at the actual interception point")
	jump(1)
	fx.step()
	var rays: Array = fx.rays.filter(func(f: Dictionary) -> bool: return f.kind==93)
	var last: float = rays.back().a.distance_to(rays.back().b) if rays else 0.
	print("93 elite=",elite," jet=",jet," offset=",offset," blocks=",lab.trail.blocks," rays=",rays.size()," length=",last," damage=",3000-a.hp," expected=",roundi(p.trail*(10 if elite else 5)))
	check(lab.trail.blocks==3 and not fx.ready(93),"93 counts three real bullets")
	check(3000-a.hp==roundi(p.trail*(10 if elite else 5)),"93 damage even at zero distance")
	check(rays.size()==3 and (last>0.5 or (offset<47 and rays.back().a==point)),"93 visible impact")

func ember(elite: bool) -> void:
	equip([149,139],elite)
	s.drift_count = 1
	s.drift_ready = true
	s.heading = R
	s.exhaust_dir = -R
	s.pos = R*242
	lab.trail.advance(s,d,1)
	var point: Vector2 = lab.trail.clouds.back().center
	s.pos = Z
	d.spawn(d.Kind.DIRECT,point+R*2,-R*120,3,5,40)
	d.resolve(s,Z,lab.trail.blocker(d.active.size()))
	check(lab.trail.blocks==1 and fx.terminal.seekers.size()==1,"149 launched on real interception")
	for i in 10:
		jump(1)
		fx.terminal.step()
	var visible: bool = fx.rays.any(func(f: Dictionary) -> bool: return f.kind==149)
	print("149 elite=",elite," visible=",visible," damage=",3000-a.hp)
	check(visible and 3000-a.hp==roundi(p.shot(false,false)*(6 if elite else 4)),"149 delivered")

func guard_window(age: int,elite: bool) -> void:
	equip([20],elite)
	d.style.ignition = lab.tick
	fx.ignite()
	jump(age)
	d.spawn(d.Kind.DIRECT,U*5,R*120,3,5,40)
	d.resolve(s,Z)
	print("20 age=",age," guards=",d.style.guards)
	check(d.style.guards==int(age<18),"20 parry until 0.3 s")

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	for elite: bool in [false,true]:
		for offset: int in [200,8,0]: reflect(elite,offset)
		reflect(elite,200,true)
		ember(elite)
		for age: int in [8,9,17,18]: guard_window(age,elite)
	lab.queue_free()
	await get_tree().process_frame
	print("LivePower checks: ",count," failures: ",failures)
	get_tree().quit(failures)
