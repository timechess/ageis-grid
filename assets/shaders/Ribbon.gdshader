shader_type canvas_item;
render_mode unshaded;
uniform float heat_level = 0.;
uniform float coil = 0.;

// Cross-section is signed. The second coordinate travels with the exhaust,
// so reflections and the fine filament continue through curved spans.
void fragment() {
	float x = UV.x/max(4.,96.*COLOR.a);
	float t = UV.y;
	float strength = COLOR.r;
	// A whole segment shares flame, perfect-turn and depleted flags. The blue channel
	// softens the fine accents as a bend squeezes the rails together.
	float flags = round(7.*COLOR.g);
	float hot = mod(flags,2.);
	float perfect = step(2.,mod(flags,4.));
	float grain = .57*sin(t*3.7+x*5.4) + .43*sin(t*6.1-x*8.1);
	// Keep the hot filament on the spine when a guided turn doubles back.
	// Turbulence changes its width, never which side of the bend it is on.
	float d = abs(x);
	float w = min(.15,max(.004,fwidth(x)*.53));
	float rail = mix(.53+.067*sin(t*2.4+sign(x)*.84)+.024*grain,.47+.025*sin(t*1.5),perfect);
	float band = abs(d-rail);
	float wing = 1.-smoothstep(.01+.019*perfect,.028+.028*perfect+w,band);
	float open = (mix(.051,.055,hot)+perfect*.014)*(1.+.09*grain);
	float core = 1.-smoothstep(open*.35,open+w,d);
	float inner = 1.-smoothstep(.03,.28+hot*.04+grain*.038,d);
	float veil = (1.-smoothstep(.14,.95,d))*.49;
	float etch = (1.-smoothstep(.015,.08+w,abs(d-.78)))*(.5+.5*sin(t*2.1));
	float sweep = .5+.5*sin(3.*t+2.*x);
	float edge = (wing*(.28+.5*perfect)*(.26+.74*sweep)+etch*.23*perfect)*COLOR.b;
	vec3 deep = mix(vec3(.018,.21,.53),vec3(.32,.16,.087),hot);
	vec3 tint = mix(vec3(.095,.80,1.),vec3(.85,.604,.30),hot);
	vec3 white = mix(vec3(.85,1.,1.),vec3(1.,.976,.899),hot);
	vec3 rgb = mix(deep,tint,clamp(1.3*inner+edge+.28*veil,0.,1.));
	rgb = mix(rgb,white,clamp(core+.25*perfect*edge,0.,1.));
	float a = clamp((.67-.12*hot)*inner+core+edge+veil*(.58+.20*perfect+.19*grain-.14*hot),0.,1.);
	if (hot>0. && flags<4.) {
		float fire = 0.;
		for (int i=0; i<5; ++i) {
			float phase = t+float(i)*2.41;
			float strand = (.27+.42*heat_level)*(.67*cos(float(i)*2.3)+.23*sin(phase*1.4)+.10*sin(phase*3.3));
			float width = .021+.036*heat_level;
			float streak = 1.-smoothstep(.005,width+w,abs(x-strand));
			fire += streak*(.56+.36*sin(phase*3.7))*(.4+.6*heat_level);
		}
		fire = min(fire,1.)*COLOR.b;
		rgb = mix(rgb,mix(vec3(1.,.46,.13),white,fire),fire);
		a = max(a,fire+.18*heat_level*veil);
		// The upgraded wake gains a rolled inner edge. It stays inside
		// the same curved spine, and never reappears on a spent segment.
		if (coil>0.) {
			float twist = 1.39*t+.47*sin(.67*t);
			float pitch = (.37+.16*heat_level)*sin(twist);
			float depth = .5+.5*cos(twist);
			float fold = abs(x-pitch);
			float lip = 1.-smoothstep(.046,.113+.044*depth+w,fold);
			float skirt = 1.-smoothstep(.05,.29+w,fold);
			float lit = coil*sqrt(COLOR.b)*(.73+.27*depth);
			float return_edge = abs(x+pitch+.05*sin(2.5*t));
			float reflected = (1.-smoothstep(.025,.102+w,return_edge))*coil*COLOR.b*(.77-.46*depth);
			float scoria = .49+.25*cos(t*11.+x*4.)+.23*sin(t*19.-x*9.);
			float shadow = skirt*lit*(1.-lip)*smoothstep(.07,.19,d);
			rgb = mix(rgb,vec3(.32,.097,.049),shadow*.86);
			rgb = mix(rgb,vec3(1.,.98,.81),lip*lit*(.88+.12*scoria));
			rgb = mix(rgb,vec3(1.,.67,.25),reflected);
			a = max(a,max(reflected,lit*(.71*skirt+.29*lip)));
		}
	}
	// Two continuous gilt rails are unique to perfect turns. Maintain the
	// original white/ice or white/amber spine and the collision silhouette.
	if (perfect>0.) {
		float twin = min(1.,wing+etch*.54)*COLOR.b;
		vec3 gilt = mix(vec3(.98,.67,.32),vec3(1.,.98,.84),.53+.27*sweep+.20*hot);
		rgb = mix(rgb,gilt,twin);
		a = max(a,twin*.93);
	}
	// Only the hot filament remains when bullets can pass through.
	// A faint veil still shows the full area that can burn a target.
	if (flags>=4.) {
		float glow = .64+.21*grain+.15*sweep;
		float coal = (1.-smoothstep(.026,.08+w,abs(d-.18-.064*grain)))*smoothstep(.08,.85,sweep);
		rgb = mix(vec3(.86,.20,.045),vec3(1.,.83,.47),core);
		rgb = mix(rgb,vec3(1.,.54,.16),coal);
		a = clamp(core+inner*glow*.67+veil*.29+coal*.47,0.,1.);
	}
	COLOR = vec4(rgb,a*strength*(1.-.13*hot));
}
