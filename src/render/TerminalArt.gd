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
