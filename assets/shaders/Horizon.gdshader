shader_type canvas_item;
render_mode unshaded;

// Projection in design pixels. A separate material keeps the planetary
// atmosphere and its noise samples entirely out of the flight renderer.
uniform vec2 canvas_size;
uniform float clock;
uniform int route = 0;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx + 33.33);
	return fract((h.x+h.y)*h.z);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.-2.*t);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),t.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),t.x),t.y);
}
float clouds(vec2 p) {
	mat2 shift = mat2(vec2(1.78,1.37),vec2(-1.37,1.78));
	float n = noise2(p);
	p = shift*p;
	n += .54*noise2(p);
	p = shift*p;
	n += .32*noise2(p);
	p = shift*p;
	n += .16*noise2(p);
	return n*.5;
}
float glow(float x, float w) {
	float t = x/w;
	return 1./(1.+t*t);
}
float stars(vec2 p, float pitch, float r) {
	vec2 cell = floor(p/pitch);
	vec2 center = .1+.8*vec2(hash(cell),hash(cell+4.6));
	vec2 v = (fract(p/pitch)-center)*pitch;
	float d = dot(v,v)/(r*r);
	float light = hash(cell+7.35);
	return light*light*(exp(-d)+.135*exp(-d*.055));
}

void fragment() {
	vec2 p = (UV-.5)*canvas_size+vec2(960.,540.);
	vec2 q = p - vec2(1392.,451.);
	float t = clock;
	float tilt = q.y+.54*q.x;
	vec2 wind = vec2(q.x*.0025+.008*t,tilt*.004);
	float mist = clouds(wind+vec2(4.,5.));
	float dust = clouds(wind*2.3+mist*2.+vec2(.02*t,2.));
	float crest = tilt+mist*178.-85.;
	float band = glow(crest,225.);
	float grain = hash(FRAGCOORD.xy)-.5;
	vec3 field = vec3(.009,.021,.033)+vec3(.04,.075,.094)*mist;
	field += mix(vec3(.18,.33,.39),vec3(.26,.53,.62),mist)*band*dust*dust*.73;
	field += vec3(.24,.36,.42)*glow(crest+162.,148.)*mist*dust*.85;
	field += vec3(.53,.75,.83)*glow(crest+40.,16.+dust*20.)*pow(dust,3.)*.61;
	field += vec3(.49,.71,.93)*(stars(p+vec2(1.6,-.5)*t,27.,.87)*.73+stars(p+vec2(3.,-1.6)*t,89.,1.38));
	field += vec3(.87,.75,.55)*stars(p+vec2(3.7,-1.8)*t,174.,1.75)*.96;
	field += vec3(.042,.11,.19)*glow(length(q),240.);
	if (route==1) field *= vec3(.83,1.28,1.04);
	if (route==2) field *= vec3(.86,.87,1.28);
	if (route==3) {
		field = field.bgr*vec3(.94,.47,.68) + field*vec3(.17,.04,.26);
	}
	// An oblique sunrise. Cloud layers compress into the limb with depth.
	vec2 v = p-vec2(2090.,2300.);
	float radius = 1652.;
	if (route==1) {
		v = vec2(1870.,-1250.)-p;
		radius = 1560.;
	}
	if (route==2) v.y -= 176.;
	if (route==3) {
		v = p-vec2(1440.,420.);
		radius = 370.;
	}
	float h = length(v)-radius;
	float light = glow(v.x+479.,165.);
	vec3 cold = vec3(.22,.53,.74);
	vec3 warm = vec3(1.,.5,.19);
	if (route==1) {
		light = glow(v.x-652.,179.);
		cold = vec3(.07,.54,.47);
	}
	if (route==3) {
		cold = vec3(.86,.23,.095);
		light = .15+.65*glow(v.x+292.,71.);
		field += vec3(1.,.28,.08)*glow(h,158.)*dust*dust;
	}
	vec3 sunrise = mix(cold,warm,light);
	if (h<1.) {
		float s = sqrt(max(0.,-h))*42.;
		vec2 land = vec2(atan(v.y,v.x)*1550.+t*3.,s);
		float ridge = clouds(land*vec2(.012,.022));
		float cover = clouds(land*vec2(.019,.032)+ridge*3.+vec2(4.,t*.015));
		float valleys = smoothstep(.29,.58,ridge-.17*cover);
		float ice = smoothstep(.46,.81,cover)*(.3+.7*ridge);
		vec3 surface = vec3(.018,.036,.051)+vec3(.041,.067,.091)*valleys;
		surface += (vec3(.22,.36,.47)+warm*light*.53)*ice;
		surface *= .41+.77*glow(h,97.);
		float lamps = smoothstep(.87,1.,noise2(land*.185)) * glow(ridge-.49,.06);
		surface += vec3(.98,.59,.24)*lamps*(1.-ice);
		if (route==3) surface = surface*vec3(.28,.12,.14)+vec3(.021,.018,.047);
		field = mix(surface,field,smoothstep(-1.,1.,h));
	}
	field += sunrise*(.40*glow(h,32.)+.20*glow(h,119.))*(.38+light);
	vec3 rim = route==3 ? vec3(.92,.39,.18) : vec3(.26,.81,1.);
	field += mix(rim,vec3(1.,.89,.64),light)*(.92*glow(h,2.4)+.35*glow(h-2.,9.));
	float sun = v.x + (route==1 ? -652. : 479.);
	field += vec3(1.,.71,.49)*glow(h,18.)*glow(sun,52.);
	field += warm*.57*glow(h-6.,3.)*glow(sun,153.);
	// Leave a quiet patch behind the wordmark, even on wider displays.
	float clear = smoothstep(386.,1110.,p.x-p.y*.06);
	field = mix(field*vec3(.17,.21,.25)+vec3(.017,.034,.046),field,clear);
	field *= 1.-.62*dot(UV-.5,UV-.5);
	COLOR = vec4(field+grain*.020,COLOR.a);
}
