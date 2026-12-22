shader_type canvas_item;
render_mode unshaded;

uniform float backstep = 0.0;
uniform float opacity = 1.0;
uniform bool steady = false;
uniform vec4 hostile : source_color;
uniform vec4 intercept : source_color;
varying vec4 cast;

void vertex() {
	VERTEX.x -= COLOR.a * 8.0 * backstep;
	cast = INSTANCE_CUSTOM;
	COLOR.a = 1.0;
}

// Decorations sit behind the circular contact and its dark keyline.
// One unit is exactly one swept collision radius, regardless of caster.
float stroke(float d, float width, float aa) {
	return 1.0 - smoothstep(max(0.0, width-aa), width+aa, abs(d));
}

float range_fade(float x, float start, float end, float aa) {
	return smoothstep(start-aa, start+aa, x) * (1.0-smoothstep(end-aa, end+aa, x));
}

void fragment() {
	vec2 p = (UV-vec2(0.75,0.5))*vec2(8.0,4.0);
	float d = length(p);
	float aa = min(0.38,0.62*fwidth(d));
	float body = 1.0-smoothstep(1.0-aa,1.0+aa,d);
	float rim = 1.0-smoothstep(1.30-aa,1.30+aa,d);
	float row = step(0.55,COLOR.g);
	float lens = mix(d,0.79*(abs(p.x)+abs(p.y)),row);
	vec3 alloy = COLOR.rgb;
	float x = -p.x;
	float y = abs(p.y);
	float band = abs(y-0.33*row);
	float tail = (1.0-smoothstep(0.0,0.32,band))*(1.0-smoothstep(0.8,5.9-row,x));
	float crest = 0.0;
	int source = int(cast.x+0.5);
	float phase = steady ? 0.0 : cast.y;
	// Source order follows EnemyStats.BOSSES. No damage, expiry or motion
	// is encoded by the ornament. Fire from other ships keeps its own look.
	if (source==1) {
		// Sun kite: long golden barb with two backswept fins.
		alloy = vec3(1.0,0.73,0.22);
		crest = stroke(y-0.46-0.34*x,0.18,aa)*range_fade(x,0.44,3.6,aa);
		tail = stroke(y,0.29,aa)*(1.0-smoothstep(1.1,5.95,x));
	} else if (source==2) {
		// Lantern: round pearl trailed by two floating filaments.
		alloy = vec3(1.0,0.54,0.46);
		lens = 0.91*d;
		crest = stroke(d-1.53,0.135,aa)*smoothstep(-0.5,0.2,p.x);
		tail = stroke(y-(0.64+0.21*sin(1.72*x+phase)),0.16,aa)*(1.0-smoothstep(1.9,5.7,x));
	} else if (source==3) {
		// Sky wyrm: nested ember scales.
		alloy = vec3(1.0,0.37,0.14);
		lens = abs(p.x)*0.69+y;
		float scale = min(abs(x-1.13-y*0.89),abs(x-2.67-y*0.86));
		crest = stroke(scale,0.31,aa)*(1.0-smoothstep(0.91,1.38,y));
		tail = stroke(y,0.51,aa)*(1.0-smoothstep(0.88,5.8,x))*0.60;
	} else if (source==4) {
		// Observatory: a pierced pendulum and square divisions. Resting
		// rounds leave the reversal indicator entirely to the world HUD.
		alloy = vec3(1.0,0.78,0.38);
		lens = max(abs(x),y)*0.97;
		crest = stroke(x,0.18,aa)*range_fade(y,1.19,1.86,aa);
		crest += stroke(abs(x-2.0)+y-0.87,0.16,aa)*(1.0-cast.z);
		tail = stroke(y,0.22,aa)*range_fade(x,2.7,5.42,aa)*(1.0-cast.z);
	} else if (source==5) {
		// Forge crab: blunt hot billet with cooling segments.
		alloy = vec3(1.0,0.48,0.18);
		lens = max(abs(p.x)*1.16,y*0.79);
		float jaw = max(abs(x-1.48)-0.32,y-0.96);
		crest = 1.0-smoothstep(-aa,aa,jaw);
		tail = (1.0-smoothstep(0.30,0.65,y))*max(0.76*range_fade(x,2.14,3.18,aa),0.42*range_fade(x,3.66,4.64,aa));
	} else if (source==6) {
		// Lyre: a stem and two staggered harmonics.
		alloy = vec3(1.0,0.67,0.40);
		lens = d*0.91;
		float spine = stroke(p.y+0.65,0.18,aa)*range_fade(x,0.6,4.67,aa);
		float fork = stroke(p.y-0.42,0.16,aa)*range_fade(x,1.0,3.58,aa);
		crest = max(spine,fork);
		tail = stroke(x-4.55+0.48*(p.y+0.7),0.22,aa)*range_fade(p.y,-0.72,0.72,aa);
	} else if (source==7) {
		// Mirror moth: split rose-gold facets with an open centre.
		alloy = vec3(1.0,0.50,0.59);
		lens = 0.69*(abs(x)+y);
		float wing = abs(x-2.12)*0.50+abs(y-1.07+0.15*(x-2.12));
		crest = 1.0-smoothstep(0.53-aa,0.53+aa,wing);
		tail = stroke(y-0.26*x,0.19,aa)*(1.0-smoothstep(2.8,5.6,x));
	}
	tail *= 1.0-step(0.0,p.x);
	float ornament = max(crest*0.81,tail)*(steady && source>0 ? 0.61 : 1.0);
	float core = 1.0-smoothstep(0.54-aa,0.54+aa,lens);
	float glow = 0.45*(1.0-smoothstep(0.92,1.95,d));
	vec3 tint = mix(hostile.rgb,alloy,0.16);
	tint = mix(tint,vec3(1.0,0.89,0.91),core*0.78);
	tint = mix(tint,vec3(0.045,0.016,0.066),rim*(1.0-body));
	// Open brackets mark rounds a trail can block. Keep the collision rim dark.
	float bracket = cast.w*stroke(d-1.53,0.12,aa)*smoothstep(0.68,1.04,y);
	tint = mix(tint,intercept.rgb,bracket);
	COLOR = vec4(tint,max(max(rim,glow),max(ornament,bracket))*opacity);
}
