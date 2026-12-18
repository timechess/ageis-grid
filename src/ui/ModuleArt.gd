extends "ModuleMetal.gd"

# Chassis encode the fitting type. The inlay is drawn to the individual
# module's name, even when two neighbours share both type and faction.
# Store the immutable geometry in local units so the 60 px cargo view and
# the full-size discovery plate can share the same drawing.
const DATA := preload("res://src/build/Modules.gd").DATA
const TONES := preload("EffectText.gd").ACCENT
static var cache := {}

static func primary(n: int, tags: Array) -> Color:
	return Color(TONES[tags[0]]) if tags.size() else Color("ffcd79" if n==121 else "9bc8e4")

func paint(canvas: Control, offset: Vector2, n: int, center: Vector2, side: float, tags: Array) -> void:
	small = side<76.0
	var key: int = n*64+32*int(small)+(tags[0]+1 if tags.size() else 0)
	if not cache.has(key):
		engrave(n,primary(n,tags))
		cache[key] = [idx,verts,colors,coords]
		# Detach before drawing a different module. No per-frame array copies.
		idx = PackedInt32Array()
		verts = PackedVector2Array()
		colors = PackedColorArray()
		coords = PackedVector2Array()
	var mesh: Array = cache[key]
	canvas.draw_set_transform(offset+center,0.0,Vector2.ONE*side/100.0)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),mesh[0],mesh[1],mesh[2],mesh[3],PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())
	canvas.draw_set_transform(offset)

func engrave(n: int, accent: Color) -> void:
	alloy(accent)
	chassis(DATA[n].part)
	var first := verts.size()
	inlay(n)
	# Seat cuts are outside the silhouette. Scale only the device itself.
	var size := 1.26 if small else 1.21
	for i in range(first,verts.size()): verts[i] *= size

func inlay(n: int) -> void:
	match n:
		1:
			bowl(O,22.5,steel)
			for i in 12:
				var a := i*PI/6
				segment(O,a,30 if i%3==0 else 27,20,0.21 if i%3 else 0.29,tone)
			arc(O,12.7,tone,2.4,-2.4,0.4)
			gem(O,25,6,0.63)
			pin(O,6.1)
		2:
			# Interlocking armour, dark side towards the keel.
			for j: int in [-1,1]:
				var v := X*j
				facet(v*28-Y*16,v*16-Y*10,v*12+Y*21,v*25+Y*13,steel)
				facet(v*18-Y*24,v*4-Y*18,v*6+Y*8,v*16+Y*15,tone)
				rib(v*14-Y*15,v*12+Y*3,3,enamel)
			vane(UP*12,Y*29,11,0,tone)
			gem(UP*11,15,6)
			pin(O,5)
		3,52:
			for j: int in [-1,1]:
				var p := Vector2(j*13,j*(5 if n==3 else 8))
				if n==3:
					dial(p,15)
					bar(p,p+Vector2(4,-11),3.6)
					bar(p,p+Vector2(7,3),3.1)
					pin(p,4.9)
				else:
					arc(p,13,steel,3.7)
					sun(p,16,4,j*0.23)
			if n==52:
				orbit(27,2,-0.08,1.74,4.0)
			else: rib(X*-7-Y*24,X*9-Y*19,4.8,BRASS)
		4,15,74:
			if n==74:
				# Folded paired launch arms, three charged seats.
				for j: int in [-1,1]:
					var x := X*j
					vane(x*6+Y*12,x*31-Y*18,8,-j*3,tone)
					vane(x*8+Y*20,x*29+Y*2,5,-j*3,steel)
					pin(x*16-Y*6,5.8)
				gem(O,29,7)
				pin(UP*15,6.2)
			else:
				var points := PackedVector2Array([Vector2(-22,10),Vector2(-7,-19),Vector2(9,17),Vector2(24,-9)])
				if n==15:
					points = [Vector2(-18,21),Vector2(-23,-6),Vector2(-4,4),Vector2(6,-20),Vector2(23,-4),Vector2(15,17)]
					arc(O,27,steel,2.1,0.91,3.82)
				else:
					facet(Vector2(-25,-18),Vector2(12,-24),Vector2(26,15),Vector2(-12,24),enamel)
					edge(UP*23-X*7,X*9+Y*19,Color(steel,0.53),2)
				stroke(points,tone,3.9)
				for p in points: pin(p,5.6)
				sun(points[2 if n==4 else 3],13,4)
		5,30,78:
			var p := Vector2(7,-7)
			bowl(X*-3,23,tone)
			disc(p,22,DARK)
			arc(p,21,tone,2.7,1.18,3.15)
			if n==5:
				metal_star(Vector2(12,-8),18,4)
				pin(Vector2(-22,15),4)
			elif n==30:
				arc(O,27,Color(steel,0.63),1.9,4.92,6.56)
				gem(Vector2(11,-4),29,15,0.32)
			else:
				arc(O,30,steel,3.6,-0.78,1.93)
				pin(Vector2(13,-12),9.0)
				edge(Vector2(-7,8),Vector2(6,-4),tone,2.8)
		79:
			arc(O,23,tone,5,0.24,5.12)
			arc(X*6,14,tone,6,0.15,4.6)
			pin(Vector2(19,-12),6)
			shard(Vector2(6,2),Vector2(-11,-9),5)
		6,94:
			if n==6:
				for i in 2:
					var p := Y*(i*12-14)
					arc(p-X*12,12,tone,5,0,PI)
					arc(p+X*12,12,steel,5,PI,TAU)
				gem(Y*17,11,8)
			else:
				bowl(O,23,steel)
				for i in 3:
					var p := Y*(i*11-11)
					arc(p-X*11,11,tone,4.7,0,PI)
					arc(p+X*11,11,light,4.7,PI,TAU)
				pin(X*19-Y*13,5.7)
		7,47,58:
			for s: int in [-1,1]:
				var a := 0.0 if s==1 else PI
				var p := X*s*5
				arc(p,13,tone,5.4,a-0.87,a+0.87)
				arc(p,22,steel,3.7,a-0.77,a+0.77)
				if n==47: segment(O,a,30,15,0.72,tone)
			if n==7:
				bowl(O,10,BRASS)
				gem(O,7,5)
			elif n==47: gem(O,29,9)
			else:
				for s: int in [-1,1]:
					var v := X*s*6
					bar(v-Y*21,v+Y*21,6.8)
					pin(v+Y*s*9,5.2)
		25:
			for j in 3:
				var p := Y.rotated(j*TAU/3)*15
				var shade := steel if j==2 else tone
				for i in 6:
					var a := X.rotated(i*PI/3)*12
					var b := X.rotated((i+1)*PI/3)*12
					tri(p,p+a,p+b,shade if j!=0 else enamel,shade.darkened(0.61),shade.darkened(0.22))
					edge(p+a,p+b,shade,2.8)
				edge(p+X*12,p-X*12,Color(light,0.67),1.9)
			gem(Y*15,9,5)
		8,57:
			for j in (3 if n==8 else 2):
				var y := -14+12*j
				for s: int in [-1,1]:
					var v := X*s
					var p := Y*y
					facet(p+v*26,p+Y*10,p+Y*19,p+v*23+Y*8,tone if j!=1 else steel)
			if n==8: gem(UP*15,13,7)
			else:
				vane(UP*13,Y*31,8,0,steel)
				bar(UP*27,Y*15,5)
				pin(O,6.8)
		9,26,40,119:
			match n:
				9:
					# Crated cargo beneath a rising sun.
					var p := Vector2(0,6)
					arc(UP*10,14,BRASS,4,PI,TAU)
					sun(UP*18,12,6,0.29)
					for j: int in [-1,1]:
						var v := X*j
						facet(p-Y*15,p+v*22-Y*7,p+Y*2,p-v*2-Y*2,steel)
						facet(p+v*2+Y*3,p+v*22-Y*4,p+v*21+Y*12,p+v*2+Y*21,steel if j<0 else tone)
						rib(p+v*19+Y*10,p+v*5+Y*15,3.6,BRASS)
					gem(p,8,5)
				26:
					# Return insignia: a hull crossing the open end of an orbit.
					arc(O,22,tone,5.2,2.59,6.86)
					for s: int in [-1,1]:
						var a := X*s
						facet(UP*18,a*21+Y*17,a*8+Y*13,O,steel)
						vane(a*27+Y*11,a*8+Y*25,5.8,3,BRASS)
					gem(UP*2,19,5)
					pin(UP*20,4)
				40:
					for j: int in [-1,1]:
						var p := Y*j*21
						rib(p-X*23,p+X*23,6,BRASS)
					for j in range(-2,3):
						var p := X*j*10
						rib(p-Y*21,p+Y*21,3.2,steel)
						for k in 2:
							var y := (j*3+10)%5-2
							rib(p+Y*(y*5+k*7)-X*4,p+Y*(y*5+k*7)+X*4,5.8,tone if k==0 else BRASS)
					pin(Vector2(-19,-21),4)
				119:
					# A gnomon, its cast shadow and a weighted half dial.
					arc(O,23,BRASS,10.7,0.15,3.0)
					arc(O,26,steel,3.5,3.25,5.94)
					for j in range(1,8):
						var v := Vector2.from_angle(PI*j/8)
						edge(v*20,v*26,light,2.1)
					tri(Vector2(-9,3),UP*29,Vector2(14,7),IVORY,light,steel)
					tri(Vector2(-9,3),UP*29,Vector2(1,6),BRASS,light,enamel)
					rib(Vector2(0,5),Vector2(-19,17),5,tone)
					pin(Y*5,5)
					sun(Vector2(19,-16),9,4,0.42)
		10,34,90,117:
			if n==117:
				# Five courses leave four different tracks in the actual build.
				for i in 5:
					var v := UP.rotated((i-2)*0.56)
					vane(Y*16+v*10,Y*16+v*41,6,0,tone if i%2==0 else steel)
				arc(Y*14,16,steel,4.8,0.23,2.91)
				pin(Y*14,6)
			else:
				if n==90:
					arc(O,25,steel,3.3,0.26,5.19)
					ticks(24,10,5)
				var count := 2 if n==34 else 3
				for j in count:
					var p := X*(j-(count-1)*0.5)*14
					gem(p,27-absf(p.x)*0.44,7,0.35)
				if n==90: rib(Vector2(-28,9),Vector2(28,-10),4,IVORY)
				if n==34: path([Vector2(-26,9),Vector2(-23,20),Vector2(17,12)])
		11:
			rib(Vector2(-14,-28),Vector2(-14,26),5.2,steel)
			facet(Vector2(-12,-23),Vector2(-11,8),Vector2(27,-11),Vector2(15,-23),tone)
			edge(Vector2(-7,16),Vector2(16,9),light,3.6)
			edge(Vector2(0,22),Vector2(9,19),steel,2)
			sun(Vector2(-14,-21),9.7,4)
		12,49,104:
			if n==104:
				for j: int in [-1,1]:
					var p := Vector2(14*j,-9*j)
					arc(p,14,tone,4.4,-0.16+j*PI*0.5,3.89+j*PI*0.5)
					pin(p,6)
				bar(Vector2(-10,7),Vector2(10,-7),4)
			elif n==49:
				for j: int in [-1,1]:
					var v := X*j
					facet(v*27,v*9-Y*17,v*16,v*9+Y*17,steel)
					rib(v*8+Y*24,v*14+Y*17,4,tone)
				gem(O,25,10)
			else:
				orbit(21,4,0.27,1.04,5.7)
				ticks(17,4,14)
				bowl(O,11,tone)
				pin(O,6)
		13,37,114:
			if n==13:
				dial(O,22)
				for j in 3:
					var a := j*TAU/3-PI/2
					segment(O,a,29,17,1.38,BRASS)
					rib(O,Vector2.from_angle(a)*19,4,steel)
				pin(O,7)
			elif n==37:
				for i in 4:
					var a := i*PI/2
					segment(O,a,31,13,1.45,steel)
					pin(Vector2.from_angle(a)*21,3.6)
				gem(O,17,14,0.68)
			else:
				arc(O,21,tone,6)
				for i in 8: segment(O,i*PI/4,29,21,0.34,steel)
				orbit(11,2,0.29,2.42,5.4)
				pin(O,4.5)
		14,75:
			if n==14:
				for s: int in [-1,1]:
					shard(Vector2(s*7,3),Vector2(s*7,24),7)
				arc(-Y*7,17,tone,6)
				gem(UP*7,12,8)
			else:
				orbit(25,2,0.31,2.53,5)
				orbit(19,2,0.48,2.18,3)
				sun(O,18,5,-PI*0.5)
				for s: int in [-1,1]: gem(Y*s*24,8,5)
		16,71,109:
			if n==16:
				for j in 6:
					var v := UP.rotated(j*PI/3)
					var p := v*19
					bowl(p,7.6,steel)
					disc(p,4.9,DARK)
				arc(O,10,tone,3.5)
				pin(O)
			elif n==71:
				# Crystals grow along the etch rather than sharing the cylindrical drum.
				for j in 3:
					var v := UP.rotated(j*TAU/3)
					var p := v*18
					bar(O,p,4.2)
					gem(p,12,7.9,j*TAU/3)
					pin(p+v.orthogonal()*10,3.8)
				pin(O,7)
			else:
				bowl(O,26,tone)
				arc(O,21,IVORY,2.5,3.43,4.85)
				for j in 2:
					var p := Vector2(-9,7) if j else Vector2(11,-5)
					arc(p,8,light,3.2)
				rib(Vector2(5,-13),Vector2(-5,15),4.6,BRASS)
		17:
			for j in 3:
				var d := -12+j*12
				rib(Vector2(-22,d-9),Vector2(22,d+9),3.2,steel)
				rib(Vector2(d+9,-22),Vector2(d-9,22),3.8,tone)
			for i: int in [-1,1]:
				var p := Vector2(20*i,-10*i)
				pin(p,4.1)
			sun(Vector2(5,-3),19,4)
		18,86,98:
			if n==18:
				facet(UP*27,Vector2(-24,-14),Y*28,Vector2(24,-14),steel)
				path([UP*23,X*-7,X*6,Y*24],5.1)
				edge(UP*17,X*-8,DARK,3.1)
			elif n==86:
				for j: int in [-1,1]:
					var p := X*j
					vane(p*14+Y*12,p*27-Y*17,8,0,steel)
					facet(p*4+UP*8,p*18+Y*7,p*13+Y*16,Y*16,tone)
				rib(Vector2(-15,22),Vector2(15,22),4.6,BRASS)
				gem(Vector2(3,-10),19,7,0.36)
			else:
				for j: int in [-1,1]:
					segment(O,0.16+j*PI/2,26,19,0.82,steel)
				arc(O,24,light,2.5,-0.96,1.23)
				arc(O,24,tone,3,2.23,4.04)
				var q := Vector2(-6,-2)
				vane(q,Vector2(15,-29),8,1,tone)
				vane(-q,Vector2(-14,29),8,1,steel)
				rib(q-X*4,-q+X*3,6,tone)
		19,67,93:
			var p := Y*(1 if n==19 else 5)
			if n==19:
				for i: int in [-1,1]:
					var u := X*i
					facet(u*27-Y*15,u*10+Y*14,Y*19,u*20+Y*14,steel)
				rib(Vector2(-17,23),Vector2(17,23),5.6,BRASS)
			elif n==67:
				arc(O,23,tone,5.6,-0.61,3.72)
				edge(Vector2(-23,-9),Vector2(-4,-20),steel,4)
				edge(Vector2(23,-9),Vector2(4,-20),steel,4)
			else:
				# The deflected seed returns along a rising stroke.
				facet(Vector2(-26,-4),Vector2(2,24),Vector2(25,-5),Vector2(6,15),steel)
				rib(Vector2(-28,-20),p,5.1,steel)
				vane(p,Vector2(27,-24),7,0,tone)
				pin(p,8.7)
			if n!=93:
				vane(p,p+Vector2(-7,-29),12,0,tone)
				vane(p,p+Vector2(16,-17),8,0,steel)
				pin(p,10)
		20,63,69,100:
			var a := 0.68 if n==69 or n==100 else 0.0
			var v := UP.rotated(a)
			var u := v.orthogonal()
			if n==20:
				for i in 2:
					var tip := UP*9+Y*i*13
					for s: int in [-1,1]:
						var q := tip+X*23*s+Y*15
						facet(tip,q,q+Y*9,tip+Y*10,tone if not i else steel)
				vane(Y*4,UP*30,9,0,tone)
			elif n==69:
				rib(-v*31,v*14,5.3,steel)
				rib(-u*16-v*6,u*16-v*6,5.6,BRASS)
				vane(-v*4,v*32,10,0,tone)
				pin(-v*6,5.4)
			elif n==63:
				for s: int in [-1,1]:
					vane(X*s*9+Y*23,X*s*25-Y*13,8,s*3,steel)
				vane(Y*6,UP*31,9,0,tone)
				gem(Y*10,18,6)
			else:
				arc(O,26,steel,4.3,1.08,4.04)
				rib(-v*27,v*6,5.6,tone)
				vane(-v*5,v*33,9,0,tone)
				vane(u*15+v*14,u*11-v*20,5,0,steel)
				pin(u*13+v*8,4.6)
		21,108:
			bowl(UP*17,8,steel)
			disc(UP*17,4.7,DARK)
			rib(UP*11,Y*21,7.2,tone)
			rib(Vector2(-19,-6),Vector2(19,-6),5,BRASS)
			if n==108:
				arc(UP*3,23,steel,6.6,0.27,2.87)
				for s: int in [-1,1]: vane(Vector2(s*20,12),Vector2(s*26,-4),7,s*1.5,tone)
				gem(Y*21,9,7)
			else:
				for s: int in [-1,1]: facet(Y*15,X*s*22+Y*8,X*s*10+Y*22,Y*25,steel)
				gem(Y*14,14,9)
		22,36:
			var p := Y*(15 if n==22 else -15)
			var v := Y*(-1 if n==22 else 1)
			for j: int in [-1,0,1]:
				var q := X*j*19-p
				rib(p+v*7,q-v*9,3.7,steel)
				if n==22:
					facet(q+UP*10,q-X*8,q+Y*10,q+X*8,tone)
				else: gem(q,10,7)
			if n==36: arc(p,12,steel,2.6,PI,TAU)
			if n==22: rib(X*-23+Y*24,X*23+Y*24,4.2,BRASS)
			pin(p,8.5)
		23,27,41,87:
			var count := 4 if n==27 else (3 if n==23 else 2)
			if n==87:
				dial(O,18)
				orbit(25,2,0.2,2.68,4.4)
				for s: int in [-1,1]: shard(Vector2(24*s,3*s),Vector2(-6*s,15*s),7)
				sun(O,16,4)
			elif n==41:
				for s: int in [-1,1]:
					var p := X*s*13
					vane(p+Y*12,p+X*s*10-Y*21,10,-s*5,steel)
					vane(p+Y*22,p+Y*2,5,0,tone)
				arc(O,10,tone,4)
				disc(O,6,DARK)
			else:
				for j in count:
					var a := j*TAU/count+0.28
					var v := Vector2.from_angle(a)
					var u := v.orthogonal()
					facet(v*29,v*13+u*17,u*4,v*20-u*2,tone if n==27 else steel)
					arc(O,27,steel,2.1,a+0.19,a+0.95)
				bowl(O,9,tone)
				pin(O,5.4)
		24,112:
			if n==24:
				for j in 2: arc(UP*4,15+j*10,tone if not j else steel,5,3.47,5.96)
				gem(Y*15,13,5)
				pin(UP*6,7)
			else:
				for j in 3:
					var v := UP.rotated(j*TAU/3)
					vane(v*5,v*26,7,0,steel)
					pin(v*23,6.1)
				arc(O,14,tone,3.4)
				gem(O,13,6)
		28,107:
			var v := Vector2(0.6,-0.8)
			var u := v.orthogonal()
			var p := v*10
			rib(p,-v*28,7.6,steel)
			rib(-v*15,-v*29,9.8,BRASS)
			if n==28:
				gem(p,23,12,-1.0)
				orbit(27,2,0.2,1.46)
			else:
				for j: int in [-1,1]:
					var q := p+u*j*21
					facet(p-v*10,q-v*7,q+v*10,p+v*7,steel)
					rib(q-v*8,q+v*9,7,tone)
				gem(p,11,7,0.64)
				pin(p,4)
		29,53,91:
			for s: int in [-1,1]:
				var p := Vector2(24*s,19)
				var tip := Vector2(s*6,-23)
				if n==91:
					vane(Y*18,p*1.1,6.8,0,steel)
				else:
					vane(p,tip,8.0,2*s,tone if n==53 else steel)
			if n==29:
				arc(Y*32,26,tone,6,3.39,6.0)
				arc(Y*32,18,light,2.3,3.66,5.76)
				pin(UP*4,6)
			elif n==53:
				vane(Y*27,UP*25,9.5,0,steel)
				gem(UP*7,14,4.7)
			else:
				for j in 3: arc(Y*10,14+7*j,tone if j!=1 else steel,4,3.26,6.16)
				vane(Y*18,UP*30,6,0,steel)
		31,64,72,96:
			var p := Y*7
			match n:
				31,64:
					arc(p,21,steel,6,PI,TAU)
					rib(p-X*28,p+X*28,5.1,tone)
					rib(p-X*16+Y*9,p+X*16+Y*9,4,steel)
					if n==31:
						metal_star(p-Y*3,14,8)
						for j: int in [-1,0,1]:
							var v := UP.rotated(j*0.44)
							rib(p+v*22,p+v*32,3.8,tone)
					else: gem(UP*15,15,7)
				72:
					# A dark occulting disc leaves the ring, not the fill, luminous.
					for i in 10:
						var a := i*PI/5+0.26
						vane(X.rotated(a)*18,X.rotated(a)*(31 if i%2==0 else 26),4,1.6,steel)
					disc(O,20,tone)
					disc(Vector2(3,-2),17,DARK)
					arc(O,20,light,2.6,0.48,3.31)
					sun(Vector2(16,-13),11,4)
				96:
					bowl(O,19,tone)
					arc(O,26,steel,2.7,0.24,1.84)
					arc(O,26,steel,2.7,3.38,4.97)
					rib(Vector2(-29,14),Vector2(29,-14),8.8,enamel)
					bar(Vector2(-29,14),Vector2(29,-14),4.5)
					sun(Vector2(16,-8),14,4)
		32,73:
			if n==32:
				for s: int in [-1,1]:
					var p := Vector2(s*9,-9*s)
					arc(p,14,tone if s<0 else steel,7.2)
				rib(Vector2(-11,11),Vector2(11,-11),7.1,light)
			else:
				for i: int in [-1,1]:
					var p := X*i*13
					bowl(p,14,tone if i<0 else steel)
					edge(p-Y*8,p+Y*8,light,2.4)
					edge(p-X*6,p+X*6,light,2.4)
				gem(O,25,6)
		33,88,103:
			match n:
				33:
					arc(O,24,steel,4.8,0.66,2.39)
					arc(O,24,tone,5.3,3.4,5.96)
					var p := Vector2(10,12)
					rib(UP*22,p,5,steel)
					bowl(p,10,tone)
					pin(UP*23)
				88:
					dial(O,25)
					for s: int in [-1,1]:
						var v := X*s
						facet(v*3-Y*14,v*12-Y*12,v*12+Y*12,v*3+Y*14,tone)
						rib(v*8+Y*15,v*15+Y*23,3.2,BRASS)
				103:
					orbit(23,4,0.18,1.22,4.5)
					for i in 4:
						var v := UP.rotated(i*PI/2)
						vane(v*30,v*13,4.5,0,steel)
					gem(O,18,12)
					pin(O,5)
		35,46,66,85,113:
			if n==85:
				# Five parallel ribs and the piercing line.
				for i in range(-2,3):
					var p := X*i*10
					var h := 28-absf(i)*8
					rib(p-UP*h,p+UP*h,5.6,tone if not i else steel)
				vane(O,UP*31,6,0,tone)
				pin(O,6)
			elif n==113:
				for i: int in [-1,0,1]:
					var p := Y*i*13
					var v := X*(21-i*4)
					facet(p-v-Y*5,p+v-Y*5,p+v-X*5+Y*5,p-v+X*5+Y*5,steel)
					edge(p-v+X*6+Y*4,p+v-X*6+Y*4,tone,3.1)
			else:
				var v := UP.rotated(0.47 if n==46 else 0.0)
				for i: int in [-1,0,1]:
					var p := -v.orthogonal()*i*14
					var h := 17 if i!=0 else 23
					rib(p+v*h,p-v*(h-6),9,steel if n==46 else tone)
					if n==35: vane(p+v*(h-7),p+v*(h+8),6,0,steel)
					if n==46:
						pin(p,6)
						rib(p-v*10,p-v*14,11,tone)
					if n==66:
						bowl(p+v*(h-4),6.0,tone)
						disc(p+v*(h-4),2.8,DARK)
						edge(p-v*10-X*4,p-v*10+X*4,enamel,3)
				if n==35: rib(Vector2(-20,21),Vector2(20,21),7,BRASS)
		38,43,82:
			var a := 0.53 if n==38 else (-0.61 if n==43 else 0.26)
			var v := UP.rotated(a)
			if n==38:
				dial(O,20)
				arc(O,26,tone,3.5,-1.10,0.76)
			if n==43:
				for j: int in [-1,0,1]:
					var p := v.orthogonal()*(5+absf(j)*4)
					rib(v*j*7-p,v*j*7+p,3.3,tone)
			if n==82:
				ticks(18,4,10)
				arc(O,21,tone,5)
			gem(O,31,8,a)
			if n==43:
				pin(v*21,8)
				rib(-v*13+v.orthogonal()*13,-v*13-v.orthogonal()*13,4.5,steel)
			else: pin(O)
		39,44,120:
			if n==44:
				for s: int in [-1,1]:
					var p := Vector2(12*s,-12*s)
					arc(O,19,tone,4.7,PI*(s+1)/2-0.72,PI*(s+1)/2+1.26)
					pin(p,9)
					vane(p,p+Vector2(14*s,22*s),5.1,0,steel)
			elif n==39:
				var p := Vector2(12,-13)
				vane(p,Vector2(-30,6),7,0,tone)
				vane(p,Vector2(-7,29),6,0,steel)
				pin(p,10)
				gem(Vector2(-9,-12),13,5,1.0)
			else:
				# A curving wake meets a single pilot star.
				arc(Vector2(0,-3),23,steel,4.7,0.21,3.2)
				arc(Vector2(-2,-1),17,tone,6.2,0.71,3.11)
				vane(Vector2(-18,9),Vector2(-27,-19),7,0,tone)
				sun(Vector2(13,-14),18,4)
				pin(Vector2(22,2),4.0)
		42,55,102:
			match n:
				42:
					# Observatory refractor: a long tapered barrel, two lens collars
					# and a low tripod, readable at cargo scale.
					var ray := Vector2(0.86,-0.51)
					var v := ray.orthogonal()
					var base := UP*5
					for k: int in [-1,1]:
						rib(Y*4,Vector2(k*17,24),4.8,steel)
					rib(O,Y*20,3.5,BRASS)
					facet(base-ray*18+v*5,base+ray*23+v*11,base+ray*23-v*11,base-ray*18-v*5,tone)
					rib(base-ray*27,base-ray*16,7.1,steel)
					for t: int in [-16,7,23]:
						var p := base+ray*t
						var r := 10.5+t*0.19
						rib(p-v*r,p+v*r,4.2,BRASS if t==7 else steel)
					pin(Y*4,5.8)
					sun(Vector2(-15,-20),9,4,0.16)
				55:
					for s: int in [-1,1]:
						var v := X*s
						facet(v*28,v*7-Y*11,v*16,v*8+Y*11,steel)
					arc(Y*18,30,tone,4,3.74,5.68)
					arc(-Y*18,30,tone,4,0.6,2.54)
					pin(O,10)
					gem(O,28,4)
				102:
					bowl(O,21,steel)
					arc(O,27,tone,2.6,2.1,4.21)
					arc(O,27,tone,2.6,-0.98,1.07)
					rib(Vector2(-20,13),Vector2(20,-13),4.5,tone)
					sun(Vector2(6,-6),15,4)
		45,105:
			if n==45:
				bowl(Y*6,17,tone)
				for i: int in [-1,1]:
					var p := Vector2(15*i,-1)
					facet(UP*26,p,Y*1,X*i*3,tone if i<0 else steel)
				pin(Y*9,7)
			else:
				var p := Y*6
				rib(UP*20,UP*8,12,steel)
				rib(Vector2(-12,-24),Vector2(12,-24),6,BRASS)
				bowl(p,18,steel)
				arc(p,13,tone,5,0.28,2.86)
				gem(p,12,8)
				for s: int in [-1,1]: vane(p+X*15*s,p+X*26*s-Y*16,5.3,0,tone)
		48,76,95:
			match n:
				48:
					arc(O,24,tone,5.7,-1.82,1.82)
					arc(O,15,steel,5.9,2.18,5.22)
					gem(O,20,5,0.45)
					pin(Vector2(-6,23),5.4)
				76:
					var p := X*-4
					arc(p,24,tone,5.6,-PI/2,PI/2)
					stroke([p-Y*24,p-X*17,p+Y*24],light,2.7)
					rib(p-X*18,X*22,4.1,steel)
					vane(X*6,X*30,8,0,tone)
					pin(p-Y*24,4.4)
					pin(p+Y*24,4.4)
				95:
					dial(O,24)
					disc(O,17,enamel)
					arc(O,12,light,4,-1.6,1.6)
					rib(Vector2(-9,-16),Vector2(-9,16),4.6,steel)
					pin(O,5.4)
		50,61,116:
			match n:
				50:
					vane(Vector2(-8,14),Vector2(22,-26),13,0,steel)
					edge(Vector2(-23,12),Vector2(-9,26),tone,4.3)
					path([Vector2(-24,-6),Vector2(-17,2),Vector2(1,-19)],5)
					pin(Vector2(-6,12),6)
				61:
					arc(O,24,tone,5.1,0.23,3.65)
					facet(Vector2(-24,-15),UP*24,X*23-Y*15,Y*19,steel)
					gem(O,27,10,0.55)
				116:
					# Six donor notches point towards a separate writing crystal.
					for i in 6:
						var v := Vector2(-19,16-i*6)
						rib(v,v+Vector2(9,-4),3.4,steel)
					gem(Vector2(9,-1),29,11,0.48)
					gem(Vector2(1,1),16,5,0.48)
					pin(Vector2(22,-17),5.7)
		51,60,84:
			if n==51:
				bowl(O,22,steel)
				orbit(28,2,0.4,2.24,4.2)
				arc(O,13,tone,3.7)
				pin(O,7.6)
				rib(Vector2(-24,17),Vector2(24,-17),2.6,IVORY)
			elif n==60:
				orbit(24,4,0.17,1.22,6)
				orbit(15,2,0.7,2.4)
				sun(O,15,4)
				ticks(17,4,11)
			else:
				for s: int in [-1,1]:
					var p := X*s
					facet(p*12-Y*15,p*24-Y*24,p*25+Y*24,p*13+Y*15,steel)
					edge(p*13+Y*15,p*12-Y*16,tone,3.5)
				rib(Vector2(-23,-21),Vector2(23,-21),5,tone)
				sun(Y*3,16,4)
				bar(UP*19,Y*29,2.7)
		54,111:
			rib(Vector2(-4,-29),Vector2(-4,21),4.7,BRASS)
			facet(Vector2(-1,-22),Vector2(15,-2),Vector2(20,11),Y*13,tone)
			if n==54:
				vane(Vector2(-15,10),Vector2(-7,-11),9.8,0,steel)
				gem(Vector2(5,-4),13,4)
			else:
				arc(X*-6,20,steel,4.4,1.61,4.36)
				arc(X*-6,14,light,2.8,2.08,4.13)
				pin(Vector2(-8,17),4.0)
			facet(Vector2(-21,17),Vector2(22,17),Vector2(15,24),Vector2(-8,24),steel)
		56,59,118:
			for s: int in [-1,1]:
				var p := Vector2(19*s,0)
				facet(p-Y*22,p+X*6*s-Y*9,p+Y*22,p-X*5*s+Y*7,steel)
				pin(p-Y*19)
			if n==56:
				arc(UP*15,19,tone,4.8,0,PI)
				rib(Vector2(-26,10),Vector2(26,10),6.5,tone)
				gem(O,15,6)
			if n==59:
				arc(O,19,tone,6.2,0,PI)
				gem(UP*5,17,10)
			if n==118:
				# The projected keel sits between a pair of dry-dock cranes.
				for s: int in [-1,1]:
					var v := X*s
					facet(v*12-Y*8,UP*5,Y*23,v*8+Y*18,tone)
				rib(Vector2(-25,22),Vector2(25,22),4,BRASS)
		62:
			for i: int in [-1,1]:
				var v := X*i
				vane(v*12+Y*14,v*26-Y*15,7.5,0,steel)
				facet(UP*14,v*12+Y*5,v*15+Y*15,Y*15,tone)
				rib(v*4+Y*22,v*16+Y*22,4.3,BRASS)
			gem(UP*8,17,7.1)
			pin(UP*19,4.5)
		65,68,77,83:
			for s: int in [-1,1]:
				var p := X*s*21
				if n==65:
					facet(p*0.5-UP*21,p,p*0.5+UP*21,p*0.72,tone)
				else:
					var dy := -5 if n==83 else 6
					var q := X*s*3
					var a := q-UP*19
					var b := p-UP*(19-dy)
					var e := p+UP*(19+dy)
					var f := q+UP*19
					facet(a,b,e,f,steel if n==83 else enamel)
					stroke([a,b,e,f,a],tone,3.1)
					if n==83:
						for j in 3: edge(X*s*9+Y*(j*7-8),X*s*16+Y*(j*7-5),light,1.6)
			if n==65: gem(O,24,5,0.35)
			if n==68: gem(O,17,11)
			if n==77:
				rib(Vector2(-24,0),Vector2(24,0),4,steel)
				pin(O)
		70,110:
			var rim := PackedVector2Array()
			for j in 7: rim.append(UP.rotated(j*PI/3)*26)
			for j in 3:
				var inner := rim[2*j]
				var a := rim[2*j+1]
				var q := rim[(2*j+5)%6]
				facet(inner,a,O,q,steel if n==70 else enamel)
				edge(a,O,tone,3.2)
			stroke(rim,tone,3.2)
			if n==70: pin(O,7)
			else:
				rib(Vector2(-22,-3),Vector2(0,10),4,tone)
				rib(Vector2(0,10),Vector2(22,-3),4,tone)
				gem(UP*13,7,10)
		80,89,92,97:
			if n==80:
				for j in 3: sun(UP.rotated(j*TAU/3)*14,15,4)
				arc(O,25,steel,2.5,0.95,2.16)
			if n==89:
				metal_star(O,30,5,-PI/2)
				gem(O,16,10)
			if n==92:
				for j in 6:
					var v := UP.rotated(j*PI/3)
					rib(O,v*26,4.9,steel)
					var u := v.orthogonal()
					path([v*16-u*8,v*11,v*16+u*8],3)
				pin(O,7)
			if n==97:
				metal_star(O,30,8)
				for j in 3: segment(O,j*TAU/3+0.53,23,16,0.74,BRASS)
				pin(O,6.5)
		81,99:
			for j: int in [-1,0,1]:
				var p := X*j*16
				var v := Y*(21-absi(j)*8)
				if n==81:
					rib(p-v,p+v*0.66,3.8,steel)
					gem(p+v*0.5,12,8)
				else:
					var d := UP.rotated(j*0.52)
					vane(Y*21,Y*23+d*47,6,0,tone if j==0 else steel)
					pin(Y*23+d*38,5.2)
			if n==81: rib(Vector2(-24,-16),Vector2(24,-16),4.6,BRASS)
			else:
				arc(Y*22,20,tone,3,3.71,5.72)
				pin(Y*19,7.1)
		101:
			# Cooling vanes meet the exposed sear.
			facet(Vector2(-22,-16),Vector2(26,-16),Vector2(22,-3),Vector2(-18,-3),steel)
			for j in 4:
				var a := Vector2(-10+j*8,-18)
				rib(a,a+Vector2(-3,-10),4.7,tone)
			facet(Vector2(-22,-4),Vector2(-6,-7),Vector2(-15,23),Vector2(-26,20),tone)
			arc(Vector2(5,-3),13,steel,4.9,0,1.87)
			pin(Vector2(-11,-3))
		106:
			for j: int in [-1,1]:
				vane(Vector2(j*12,21),Vector2(j*23,-13),8.4,0,steel)
			gem(O,29,12)
			pin(Y*4,6)
		115:
			for s: int in [-1,1]:
				var p := Y*s*23
				rib(p-X*21,p+X*21,5.8,BRASS)
				vane(p,-p*0.15,16,0,steel)
				gem(p*0.65,8,7)
				edge(X*s*19-Y*21,X*s*19+Y*21,Color(steel,0.85),2.1)
			pin(O)
		121:
			# Two interlocked badge mounts around a common crystal.
			for j: int in [-1,1]:
				var u := X*j
				var v := Y*j
				facet(u*30,u*13-v*24,u*10-v*11,u*21,steel)
				facet(u*30,u*22,u*7+v*17,u*16+v*22,BRASS)
				rib(u*14-v*21,-u*4-v*21,6,BRASS)
				rib(u*12-v*10,-u*2-v*17,3.6,steel)
				vane(u*24,u*9,6.6,0,tone)
				pin(-u*4-v*21,4.6)
			gem(O,14,8)
			pin(O,4)
