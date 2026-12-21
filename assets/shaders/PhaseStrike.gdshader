shader_type canvas_item;
render_mode unshaded, blend_add;

// World coordinates match ThreatZone. Only the short release of a phrase
// needs this pass. No screen copy, noise texture, TIME or extra viewport.
uniform vec2 half_size;
uniform vec2 origin;
uniform vec2 bearing;
uniform vec2 focus;
uniform vec2 opening;
uniform float frame;
uniform int voice;
uniform bool last;
uniform bool sheltered;
uniform bool steady;
uniform bool economy;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float mist(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}

float ridge(float d, float width) {
	float x = d / width;
	return 1.0/(1.0+x*x);
}

void fragment() {
	vec2 p = (UV-.5)*2.0*half_size;
	vec2 q = p-origin;
	float r = length(q);
	float age = max(0.0,frame);
	float u = steady ? .25 : min(1.0,age/22.0);
	float release = 1.0-smoothstep(3.0,22.0,age);
	float heat = smoothstep(-12.0,0.0,frame);
	float light = frame<0.0 ? .12*heat : .5+.5*(1.0-smoothstep(.0,7.0,age));
	vec3 ink = vec3(0);
	float gain = 1.0;
	if (voice==0) {
		// Supersonic compression at the nose and ripples in the wake.
		vec2 d = p-focus;
		float x = dot(d,bearing);
		float y = abs(dot(d,vec2(-bearing.y,bearing.x)));
		float bands = hash(vec2(floor(y*.14),3.0));
		float wake = ridge(y,138.0)*smoothstep(-2250.0,-40.0,x)*(1.0-smoothstep(0.0,90.0,x));
		float cone = x+y*1.94-48.0;
		float shock = (ridge(cone,15.0)+.36*ridge(cone+110.,27.))*ridge(y,408.0);
		ink = vec3(1,.53,.095)*wake*(.32+.54*bands)+vec3(.47,.85,1)*shock*.94;
		if (!steady && !economy) {
			// Wake vortices peel away from the final pass. The leading
			// edge remains the only solid silhouette, even at low speed.
			float behind = max(-x,0.);
			float wave = y-69.-sqrt(behind)*4.7;
			float rip = ridge(wave-18.*sin(x*.013+u*24.),9.)+.32*ridge(wave+32.,17.);
			float dusk = smoothstep(0.,170.,behind)*(1.-smoothstep(850.,2590.,behind));
			float streak = hash(vec2(floor(y*.23),1.));
			float radial = ridge(y,510.)*(1.-smoothstep(.02,.13,abs(fract(x*.00063+streak+u*.4)-.5)));
			ink += dusk*(vec3(.13,.80,1.)*.74*rip+vec3(1.,.64,.20)*radial*step(.84,streak)*.52);
		}
	} else if (voice==1) {
		// Deep water closes on both sides of the pressure refuge.
		float gap = abs(r-opening.x)-opening.y;
		float h = economy ? .5+.35*sin(.012*q.x+.008*q.y+u*6.) : mist(q*.004+vec2(0.0,u*1.7));
		float swell = (r+91.0*h-610.0*u)*.019;
		float crest = .5+.5*sin(swell+sin(.012*q.x)*1.6);
		float foam = crest*crest*crest*crest*crest;
		float crash = ridge(gap-35.0-530.0*u,64.0);
		ink = mix(vec3(.08,.17,.93),vec3(.97,.18,.82),h)*(.20+.30*foam+.20*h)+
			vec3(.45,.68,1)*(.59*crash+.48*ridge(gap,19.0));
		gain = smoothstep(-2.0,8.0,gap);
		if (sheltered) gain *= smoothstep(92.0,101.0,length(p-focus));
	} else if (voice==2) {
		// Two scales cast real shadows in an advancing sheet of flame.
		float gap = min(r,length(p-bearing))-opening.x;
		vec2 dir = normalize(-focus+vec2(.01,.01));
		vec2 d = vec2(dot(p-focus,dir),dot(p-focus,vec2(-dir.y,dir.x)));
		float h;
		float smoke;
		if (economy) {
			h = .5+.34*sin(d.y*.039+d.x*.006-u*7.);
			smoke = .5+.37*sin(d.x*.012-u*17.+h*4.);
		} else {
			h = mist(d*vec2(.003,.007)-vec2(u*3.4,0.0));
			smoke = mist(d*vec2(.006,.016)+vec2(-u*6.1,1.9*h));
		}
		float fire = h*.58+smoke*.42;
		float filaments = ridge(fire-.58,.039);
		float curl = ridge(gap-48.0-430.0*u+106.0*h,29.0);
		float splash = ridge(d.x-587.0-2350.0*u+310.0*smoke,116.0);
		vec3 ember = mix(vec3(.88,.05,.012),vec3(1,.51,.08),smoothstep(.31,.87,fire));
		ink = ember*(.11+.37*fire+.29*filaments+.48*splash)
			+vec3(1,.76,.24)*(.66*curl+.84*ridge(gap,16.0)+.38*splash*filaments);
		gain = smoothstep(-1.0,7.0,gap);
	} else if (voice==3) {
		float angle = atan(dot(q,vec2(-bearing.y,bearing.x)),dot(q,bearing)+.0001);
		float spoke = abs(fract(angle*1.9098593+.5)-.5);
		float beam = economy ? .46 : hash(vec2(floor(angle*46.0),5.0));
		float ring = ridge(r-342.0-u*1550.0,27.0+u*78.0);
		vec3 metal = last ? vec3(.61,.27,1) : vec3(1,.52,.14);
		ink = metal*(.12+.34*beam*beam+.5*ridge(spoke,.067)) + vec3(1,.9,.57)*ring*.58;
		gain = smoothstep(opening.y-.002,opening.y+.01,abs(angle))*smoothstep(79.0,240.0,r);
	} else if (voice==4) {
		float gap = abs(dot(q,bearing))-opening.x;
		float x = dot(q,vec2(-bearing.y,bearing.x));
		float slot = abs(fract(x/202.0+.5)-.5);
		float slag = economy ? .52+.22*cos(x*.031) : mist(vec2(x*.015,gap*.003-4.0*u));
		float jets = ridge(.49-slot,.033+gap*.00011)*(1.0-smoothstep(0.0,810.0,abs(gap-600.0*u+slag*187.0)));
		ink = vec3(1,.18,.034)*(.12+.21*slag+.10*ridge(slot,.071))+
			vec3(1,.66,.2)*(.83*ridge(gap,24.0)+.33*ridge(gap-570.0*u+slag*77.0,71.0)+jets*.73);
		gain = smoothstep(-1.0,7.0,gap);
	} else if (voice==5) {
		// Excite the nodes of the two banks in quadrature.
		float x = dot(q,bearing);
		float y = dot(q,vec2(-bearing.y,bearing.x));
		float d = abs(y-clamp(round(y/327.0),-1.0,last ? 1.0 : 2.0)*327.0);
		if (last) d = min(d,abs(x-clamp(round(x/327.0),-1.0,1.0)*327.0));
		float modulated = abs(sin(x*.011+u*9.0)*cos(u*13.0));
		ink = vec3(.16,.93,.96)*ridge(d-46.0-u*72.0*modulated,9.0)*.37+
			vec3(1,.63,.23)*ridge(d,16.0)*(.14+.32*modulated);
	} else {
		// Reflected facets separate away from the central fracture.
		vec2 d = vec2(dot(q,bearing),dot(q,vec2(-bearing.y,bearing.x)));
		// Distance to the closest of the actual fracture lines.
		float dist = abs(d.y);
		if (last) dist = min(dist,abs(abs(d.y)*.5-abs(d.x)*.8660254));
		float k = dist / max(1.,length(d)) * (last ? .95493 : .31831);
		float h = hash(vec2(floor(k*21.0+abs(d.x)*.004),floor(abs(d.y)*.006+u*1.8)));
		float flash = ridge(dist-u*(110.0+h*540.0),39.0);
		ink = mix(vec3(.83,.11,.64),vec3(.24,.31,1),h)*(.07+.28*h*h+.44*flash)
			+vec3(.91,.66,1)*.51*ridge(dist,30.0);
	}
	COLOR = vec4(ink,clamp(gain*release*light*(steady ? .32 : .82),0.0,1.0));
}
