extends RefCounted

# Everything here is reconstructed from the same compact ray record used
# in spectator frames. Keep contacts visible through the translucent fill.
const PAPER := Color("efffff")

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	if alpha<=0: return
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var ink: Color = f.color
	var t := 1-alpha
	var k := int(f.kind)
	var light := Color(PAPER,alpha)
	var col := Color(ink,alpha)
	var dim := Color(ink,alpha*(0.12 if steady else 0.22))
	var axis := a.direction_to(b)
	var wing := axis.orthogonal()
	match k:
		147,149:
			c.draw_line(a,b,dim,10 if k==149 else 6,true)
			c.draw_line(a,b,col,3 if k==149 else 2,true)
			if alpha>=0.74:
				c.draw_circle(b,4 if k==149 else 2.6,light)
				if k==149: c.draw_arc(b,7,0,TAU,14,col,1.4,true)
		148:
			var heading := axis.angle()
			var radius := float(f.radius)*(1-alpha*alpha*alpha)
			var start := heading-PI/3
			var end := heading+PI/3
			for angle: float in [start,end]:
				var d := Vector2.from_angle(angle)
				c.draw_line(a+d*18,a+d*f.radius,dim,2,true)
			c.draw_arc(a,f.radius,start,end,42,dim,2,true)
			if radius>1:
				c.draw_arc(a,radius,start,end,42,col,3,true)
				c.draw_arc(a,radius*0.9,start,end,42,dim,14,true)
				for j in 5:
					var angle := start+(j+0.5)*TAU/15
					c.draw_arc(a,radius,angle-0.11,angle+0.11,10,light,4,true)
		150:
			var radius := maxf(1,float(f.radius)*(1-alpha*alpha))
			c.draw_arc(a,f.radius,0,TAU,52,dim,2,true)
			c.draw_arc(a,radius,0,TAU,52,col,2,true)
			for j in 8:
				var d := Vector2.from_angle(j*TAU/8)
				var p := a+d*radius
				c.draw_line(p-d*20,p,light,2,true)
				for side: int in [-1,1]:
					c.draw_line(p-d*8,p-d.rotated(0.4*side)*16,col,2,true)
		151:
			if axis.is_zero_approx(): return
			var w := 8+alpha*15
			c.draw_colored_polygon(PackedVector2Array([a+wing*8,b+wing*w,b+axis*10,b-wing*w,a-wing*8]),dim)
			for side: int in [-1,1]:
				c.draw_line(a+wing*side*4,b+wing*side*w,col,2.5,true)
			c.draw_line(a,b,light,5*alpha+1,true)
		154,177,184:
			var tip := a.lerp(b,minf(1,t*3+0.25))
			c.draw_line(a,tip,dim,10,true)
			c.draw_line(a,tip,light,2,true)
			for side: int in [-1,1]:
				c.draw_line(tip,tip-axis*24+wing*side*8,col,2.8,true)
			if k==184:
				for j in 3:
					var angle := TAU*j/3+t*0.5
					c.draw_arc(b,16+t*40,angle,angle+1.75,14,col,2.8,true)
		178,181,182:
			var center := b if k==182 else a
			var radius := maxf(1,float(f.radius)*(0.55+0.45*t))
			var count := 6 if k==178 else (2 if k==181 else 4)
			var pitch := TAU/count
			for j in count:
				var ang := pitch*j+(0.0 if steady else t*0.6)
				c.draw_arc(center,radius,ang,ang+pitch*0.78,20,col,3,true)
				var d := Vector2.from_angle(ang)
				c.draw_line(center+d*(radius-7),center+d*(radius+4),light,2,true)
		146,164:
			c.draw_line(a,b,dim,16 if k==146 else 9,true)
			c.draw_line(a,b,light,2,true)
			var offset := wing*(3+t*(7 if k==146 else 3))
			for side: int in [-1,1]:
				c.draw_line(a+offset*side,b+offset*side,col,1.5,true)
