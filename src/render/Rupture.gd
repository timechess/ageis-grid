extends "res://src/render/ArmorInk.gd"

# Everything uses the transmitted clock and position. A fragment loses
# its hot edge before coasting to a stop. It has no independent lifetime.
func scatter(origin: Vector2,r: float,life: float,steady: bool) -> void:
	var elapsed := clampf(1-life/31.0,0,1)
	var quick: float = 1.0-pow(1.0-elapsed,4.0)
	var split: float = 1.0-pow(1.0-elapsed,2.0)
	var flare := 1-smoothstep(0.03,0.38,elapsed)
	var scale := clampf(r,18,87)
	var push := 0.50 if steady else 1.0
	var seed_angle := fposmod(origin.x*0.075+origin.y*0.032+scale*0.12,TAU)
	var small := r<=32 or economy
	var count := 4 if small else (8 if r>60 else 6)
	var fin := Color("559eaa") if r==39 else (JADE if r==41 else COPPER)
	if flare>0.01:
		halo(origin,scale*(1.6+quick),Color(HOT,0.84*flare*push))
		halo(origin,scale*1.06,Color(AMBER,0.90*flare))
		disc(origin,scale*0.24*flare,Color(WHITE,flare*push))
	for i in count:
		var angle := seed_angle+i*TAU/count+sin(i*1.39)*0.23
		var axis := Vector2.from_angle(angle)
		var wing := axis.orthogonal()
		var at := origin+axis*scale*(0.26+split*(0.82+fmod(0.44*i,0.93)))
		var alpha := 1.0-smoothstep(0.42,0.88+0.06*(i%3),elapsed)
		var blade := axis.rotated((0.6+1.3*split)*(1 if i%2 else -1))*scale*(0.13+0.047*(i%4))*(1.0-0.75*elapsed)
		var side := blade.orthogonal()
		var tip := at+blade
		var base := at-blade*0.84
		var corner := at+side*0.74
		var hot := Color(BONE if i%2 else fin,alpha)
		tri(tip,corner,base,hot,Color(METAL,alpha),Color(IRON,alpha))
		tri(tip,base,at-side*0.47,hot,Color(IRON,alpha),Color(fin,alpha))
		edge(tip,corner,Color(WHITE,alpha*(0.4+flare*0.6)),1.8)
		if elapsed<0.53:
			var fall := 1.0-smoothstep(0.17,0.53,elapsed)
			var spark := origin+axis*scale*(0.37+(1.4+0.19*(i%4))*quick)
			var start := spark-axis*fall*scale*0.52
			tri(start-wing*1.9,start+wing*1.9,spark,Color(HOT,0),Color(AMBER,fall),Color(WHITE,fall))
			edge(spark,spark-axis*fall*scale*0.22,Color(BRASS,fall),2.3)
			if not small:
				arc(origin,scale*(0.24+quick*1.28),Color(AMBER,0.68*fall),2.0+2*fall,angle,angle+0.44*fall)
