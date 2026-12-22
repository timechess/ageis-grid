shader_type canvas_item;
render_mode unshaded;
uniform vec2 shift;
uniform bool economy = false;
uniform float sector_id;
uniform float travel_time;
uniform vec2 origin;
uniform vec2 extent;
uniform vec2 pilot;
uniform vec2 drift;
uniform float roll;
uniform vec4 wave_a;
uniform vec4 wave_b;
uniform float impact;
uniform vec3 status; // positive shield / negative armor, overclock, critical
uniform float reactor;
// EnemyStats.BOSSES index + 1, phase, visual time, reveal. Zero is open space.
uniform vec4 encounter;

// xy = world origin, z = advancing front radius, w = signed displacement.
// The return wave follows the crest. Nothing in the gameplay layer is sampled.
vec3 ripple(vec2 p, vec4 wave) {
	if (wave.w == 0.0) { return vec3(0.0); }
	vec2 rel = p-wave.xy;
	float r = length(rel);
	float d = (r-wave.z)*0.036;
	float envelope = 1.0/(1.0+d*d);
	float push = d*envelope*envelope*wave.w;
	return vec3(rel*(push/max(r,1.0)),envelope*abs(wave.w)*0.008);
}


float hash(vec2 p){
	vec3 p3 = fract(p.xyx * vec3(.1031,.1030,.0973));
	p3 += dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
float stars(vec2 p,float pitch,float r){
	vec2 cell = floor(p/pitch);
	vec2 center = vec2(hash(cell),hash(cell+9.35))*.84+.08;
	vec2 off = (fract(p/pitch)-center)*pitch;
	float light = hash(cell+3.78);
	float d = dot(off,off);
	return light*light*(exp(-d/(r*r))+.12*exp(-d/(r*r*12.0)));
}
float filament(float d, float w) {
	float radius = d / w;
	return 1.0 / (1.0 + radius * radius);
}
vec3 theatre(vec3 sky, vec2 p, float dust, float nebula) {
	float boss = encounter.x;
	float phase = encounter.y;
	float t = encounter.z;
	vec2 uv = p / extent.y;
	vec3 c = sky * vec3(.58,.60,.74);
	if (boss < 1.5) {
		// A blue atmosphere grazing a fast, gold-edged aurora.
		float roll_y = uv.y + .23*uv.x;
		float band = roll_y + .19 + .064*sin(uv.x*5.-.25*t);
		float folds = value_noise(vec2(uv.x*19.-t*.66,roll_y*3.+.1*t));
		vec3 cold = mix(vec3(.05,.68,.82),vec3(.96,.42,.16),phase*.61);
		c += cold*(.017+.16*filament(band+folds*.075,.034)*(.3+folds));
		c += vec3(.15,.49,.53)*filament(band-folds*.035,.10)*.12*(.4+nebula);
		c += vec3(.24,.83,.77)*filament(band+folds*.05,.006)*.04;
		vec2 loc = uv-vec2(-.37,.978);
		float rim = length(loc)-.79;
		float sun = exp(-abs(loc.x-.13)*4.);
		float ocean = 1.-smoothstep(-.001,.0,rim);
		float cloud = value_noise(loc*vec2(9.,36.)-vec2(.055*t,0.));
		c = mix(c,vec3(.015,.055,.124)+vec3(.044,.12,.13)*cloud*cloud,ocean*.90);
		c += cold*(.205*filament(rim,.019)+.135*filament(rim,.074))*(.3+sun);
		c += vec3(.83,.94,1.)*filament(rim,.0018)*(.17+.31*sun);
		c += vec3(1.,.68,.32)*filament(rim,.034)*sun*sun*.17;
	} else if (boss < 2.5) {
		// Scattered light through a second, drifting layer of deep water.
		vec2 water = vec2(uv.x+.32*uv.y,.3+uv.y);
		float column = water.x/(water.y+.98);
		float ray = value_noise(vec2(column*24.-t*.14,.07*t));
		float veil = value_noise(vec2(column*56.+t*.19,uv.y*1.6));
		float top = 1.-smoothstep(-.75,.59,uv.y);
		c += vec3(.032,.22,.32)*top*(.29+.56*ray*ray+.37*veil*veil);
		c += mix(vec3(.29,.08,.43),vec3(.43,.08,.23),phase)*(.08+.32*dust);
		vec2 cell = vec2(water.x,uv.y*.57)*8.;
		float caustic = value_noise(cell+vec2(.04,-.12)*t);
		float weave = value_noise(cell*1.7-vec2(.025,.07)*t);
		c += vec3(.23,.54,.82)*top*filament(caustic+weave*.5-.72,.028)*.038;
		c += vec3(.65,.29,.86)*stars(p+vec2(4.,17.)*t,110.,2.7)*.55;
	} else if (boss < 3.5) {
		// A reddening primary behind layers of wind-blown solar ash.
		c = c*vec3(.92,.45,.55)+vec3(.052,.014,.026);
		// Only the sunlit limb reflects copper. Leave the night side open so
		// this distant body cannot read as a solid circular attack zone.
		vec2 sun = uv-vec2(.548,-.271);
		float r = length(sun);
		float radius = .267+phase*.029;
		float light = dot(sun/max(.0001,r),vec2(-.874,.486));
		float limb = smoothstep(-.32,.94,light);
		float glow = filament(r-radius,.047)*limb;
		float heat = value_noise(uv*vec2(3.2,21.)+vec2(.07*t,.0));
		float fog = value_noise(uv*vec2(12.,56.)-vec2(.19*t,0.));
		vec3 fire = mix(vec3(.76,.245,.118),vec3(.85,.28,.17),phase);
		float opacity = .26+.31*heat;
		float globe = 1.-smoothstep(radius-.002,radius+.002,r);
		float edge = smoothstep(.54,1.,r/radius);
		float day = smoothstep(.08,.96,light*edge+.09*(fog-.5));
		c *= 1.-.37*globe;
		c += fire*opacity*(.12*dust+.20*glow);
		c += fire*globe*(.052+.26*day)*(.28+.32*nebula+.19*heat);
		c += vec3(1.,.59,.29)*filament(r-radius,.0034)*(.018+.132*limb);
		c += vec3(.56,.27,.18)*filament(r-radius,.017)*limb*.093;
		c += vec3(.72,.17,.094)*filament(uv.y-.20+heat*.13,.094)*(.08+.11*fog);
		c += vec3(1.,.48,.15)*stars(p*vec2(.77,1.42)-vec2(79.,-54.)*t,125.,2.)*.61;
	} else if (boss < 4.5) {
		// The Clock. An astrolabe under the plane of flight.
		float radius = length(uv);
		float angle = atan(uv.y,uv.x+.00001);
		float arc = angle+.065*t;
		float angular = cos(arc*12.);
		float mote = value_noise(vec2(uv.x*7.+.075*t,uv.y*9.-.12*t));
		float band = radius-.386+.034*mote;
		vec3 copper = mix(vec3(.64,.43,.20),vec3(.92,.32,.16),phase);
		c = c*vec3(.87,.65,.91)+vec3(.027,.008,.047);
		c += copper*filament(band,.097)*(.12+.066*angular)*nebula;
		c += vec3(.34,.18,.52)*(.20*filament(band-.04,.08)*mote+.1*dust);
		float ring = filament(radius-.347,.0012)+filament(radius-.431,.0014)+filament(radius-.442,.0011);
		c += copper*(ring*.137+.19*filament(radius-.41,.022)*smoothstep(.955,1.,cos(arc*60.)));
		c += copper*filament(radius-.483,.026)*smoothstep(.83,.99,angular)*.19;
		float black = .173+.064*phase;
		c *= .32+.68*smoothstep(black-.005,black+.02,radius);
		c += copper*filament(radius-black,.014)*(.17+.14*mote);
		c += vec3(.82,.51,.28)*filament(radius-black,.003)*.17;
	} else if (boss < 5.5) {
		// A. Looking down into a broken orbital foundry. The copper slits
		// are interrupted by dark bulkheads, well below the firing plane.
		vec2 dock = uv-vec2(-.42,1.065);
		float a = atan(dock.x,-dock.y);
		float r = length(dock);
		float ash = value_noise(vec2(5.*a-.05*t,30.*r+.20*t));
		float vents = abs(fract(a*11.5+.34)-.5);
		float seam = smoothstep(.041,.069,vents);
		float edge_light = filament(vents-.076,.012);
		float hatch = smoothstep(.5,.58,hash(vec2(floor(a*11.5+.34),.87)));
		float rivets = smoothstep(.27,.45,abs(fract(a*88.)-.5));
		float shell = r-.821;
		vec3 embers = mix(vec3(.82,.36,.16),vec3(.96,.24,.09),phase);
		c *= vec3(.89,.76,.81);
		c += vec3(.29,.29,.46)*(.044+.08*nebula);
		c += embers*(.075+.26*ash)*filament(shell-.038,.101);
		if (shell < .0) {
			float plate = hash(vec2(floor(a*11.5+.34),0.));
			c *= (.28+.15*plate)*(.39+.61*seam);
			c += vec3(.22,.33,.47)*(.18+.12*plate)*seam;
			c += embers*seam*(.42*filament(shell+.033,.005)+.29*rivets*filament(shell+.062,.008));
			c += vec3(.49,.63,.72)*edge_light*(.037+.16*filament(shell,.045));
			c *= 1.-.62*filament(shell+.091,.014);
			// Pierced alignment pockets and inset brass below the main lip.
			float pocket = max(vents-.327,abs(shell+.152)*3.7-.121);
			c *= .62+.38*smoothstep(-.01,.0,pocket);
			c += vec3(.32,.46,.64)*.17*filament(pocket,.009);
			c += embers*(.098+.33*hatch)*smoothstep(.26,.30,vents)*filament(shell+.117,.004);
			c += embers*filament(vents,.023)*(.24+.23*ash)*filament(shell+.084,.043);
		}
		c += vec3(.89,.67,.43)*(.41*seam+.06)*filament(shell,.0018);
		c += embers*(.093+.17*ash)*filament(shell,.017);
		c += embers*stars(p+vec2(12.,38.)*t,102.,1.4)*.56;
	} else if (boss < 6.5) {
		// R. Raked strings of polar light. All five bands follow
		// the curvature of the sky, unlike the straight damaging beams.
		float u = uv.x-.16*uv.y;
		float v = uv.y+.16*uv.x;
		float arc = v+.38-.40*u*u;
		float stream = value_noise(vec2(21.*u+.35*t,arc*5.));
		float silk = value_noise(vec2(54.*u-.6*t,arc*2.5+.1*t));
		float sweep = arc+.073*sin(3.4*u+.14*t)+.035*stream;
		vec3 jade = mix(vec3(.13,.62,.64),vec3(.20,.48,.77),phase);
		c *= vec3(.6,.93,.99);
		c += jade*(.04+.17*stream+.07*silk)*filament(sweep,.112);
		c += vec3(.19,.22,.53)*(.09+.22*dust)*filament(sweep-.13,.26);
		float spacing = .021+.013*(u+.6)*(u+.6);
		float string_id = clamp(floor(sweep/spacing+.5),-2.,2.);
		float chord = sweep-string_id*spacing;
		c += mix(jade,vec3(.51,.71,.88),.37)*filament(chord,.0022)*(.035+.12*silk);
		c += jade*filament(chord,.008)*.036;
		float horizon = length(uv-vec2(.62,1.03))-.79;
		c *= mix(.46,1.,smoothstep(-.002,.0,horizon));
		c += vec3(.56,.74,.82)*(.22*filament(horizon,.0019)+.085*filament(horizon,.043))*(.37+stream);
	} else {
		// Y. A pair of eclipsed satellites seen in opposite panes of glass.
		// The dark side stays open. The reflections never mark the arena centre.
		vec2 q = vec2(.94*uv.x+.34*uv.y,.94*uv.y-.34*uv.x);
		float side = q.x<0. ? -1. : 1.;
		vec3 tone = mix(vec3(.08,.51,.62),vec3(.58,.29,.76),smoothstep(-.31,.31,q.x));
		q *= side;
		float vane = q.x-.34*abs(q.y+.04);
		float pane = value_noise(vec2(floor(vane*21.),.029*t));
		float mist = value_noise(q*vec2(6.,14.)+vec2(.06*t,.1*t));
		c += tone*(.05+.15*mist+.09*pane)*smoothstep(.065,.82,vane+.23*dust);
		c += tone*filament(vane-.57,.059)*(.094+.13*phase);
		vec2 moon = q-vec2(.63,.048);
		float r = length(moon);
		float rim = r-.178;
		float day = smoothstep(.06,.94,-dot(moon/max(r,.0001),vec2(.83,.557)));
		float lit = smoothstep(.01,.19,r)*day;
		float land = 1.-smoothstep(-.002,.0,rim);
		// The same fractured surface on both bodies, with a narrow reflected
		// highlight. Never complete the danger-circle shape on the dark limb.
		vec2 facet = moon*vec2(16.,20.);
		facet.x += .5*facet.y;
		vec2 f = fract(facet);
		vec2 cell = floor(facet);
		float face = hash(cell+step(1.,f.x+f.y)*43.);
		float seam = min(abs(f.x+f.y-1.),min(abs(f.x-.5),abs(f.y-.5))+.045);
		c *= 1.-.64*land;
		c += tone*land*(.023+.32*lit*lit)*(.23+.49*face+.51*mist);
		c += vec3(.42,.61,.88)*land*lit*lit*filament(seam,.022)*(.054+.093*face);
		c += tone*(.39*filament(rim,.018)+.19*filament(rim,.071))*day;
		c += vec3(.74,.83,.94)*filament(rim,.0013)*(.025+.34*day);
	}
	return c;
}
// Ordinary formations cross the same sky as their chapter's sentry.
// Two speeds, two scales. None of these arcs use the radius, solid fill
// or pulsing red rim of a live warning.
vec3 passage(vec3 sky, vec2 pos, float stage, float t) {
	vec2 q = pos / extent.y;
	float side = mod(stage,2.)==1. ? 1. : -1.;
	vec3 body = stage<5. ? vec3(.10,.55,.86) : (stage<9. ? vec3(.48,.31,.84) : vec3(.10,.64,.68));
	vec3 shade = stage<5. ? vec3(.14,.23,.63) : (stage<9. ? vec3(.13,.49,.75) : vec3(.32,.25,.65));
	vec2 wind = vec2(q.x*side+.018*t,(q.y+side*q.x*.36)*2.);
	vec2 curl = wind*3.4+stage*7.;
	float cloud = value_noise(curl)+.52*value_noise(curl*2.61)+.23*value_noise(curl*5.92);
	float dust = value_noise(wind*vec2(14.,21.)+cloud*1.47-t*.12);
	float band = wind.y+.22*(cloud-.91)+.11*cos(3.*wind.x);
	float mist = filament(band,.35);
	float layer = smoothstep(.49,1.5,cloud)*(.31+.69*dust);
	sky += (shade*.12+body*.22*layer)*mist*(.37+.94*layer);
	sky += body*filament(band+dust*.20,.027)*.041*layer;
	sky += mix(vec3(.48,.63,.93),vec3(.80,.75,.53),dust)*stars(pos+vec2(6.,2.)*t,137.,1.45)*.55;
	// A distant globe with a grazing crescent. Preserve open space at
	// the centre, and keep ordinary waves quieter than a boss portrait.
	q.x *= side;
	q -= vec2(.47+.10*cos(stage*2.1),.34*sin(stage*1.8));
	float r = length(q);
	float radius = stage<5. ? .267 : (stage<9. ? .209 : .175);
	float alt = r-radius;
	float sun = pow(max(0.,dot(q/max(r,.001),vec2(-.838,-.545))),3.);
	float edge = smoothstep(-.002,.001,alt);
	float air = value_noise(q*vec2(17.,37.)+vec2(.052*t,stage));
	vec3 surface = vec3(.008,.022,.059)+shade*(.027+.06*air*air)+body*sun*air*.08;
	sky = mix(surface,sky,edge);
	sky += body*(.065+.28*sun)*filament(alt,.015);
	sky += vec3(.52,.76,.92)*(.075+.25*sun)*filament(alt,.0016);
	sky += body*.092*filament(alt,.069)*sun;
	vec2 plane = vec2(q.x+.26*q.y,q.y-.26*q.x);
	plane.y *= 3.6;
	float orbit = length(plane);
	if (q.y>0. || alt>0.) {
		float annulus = smoothstep(.25,.31,orbit)*(1.-smoothstep(.32,.54,orbit));
		sky += mix(body,shade,.39)*(.09*annulus*(.35+air)+.11*filament(orbit-.419,.0023)+.055*filament(orbit-.49,.002));
	}
	float chart = length(q+vec2(.013,-.11)) + .04*q.x;
	float chart_lines = filament(chart-.813,.001)+.52*filament(chart-.825,.001)+.75*filament(chart-1.095,.0011);
	sky += vec3(.37,.55,.80)*.12*chart_lines*(.58+.35*cloud);
	return sky;
}

// Distant silhouettes for lower-end GPUs. Reuse the dust field, with no
// scrolling noise layers, rotating dials or per-pixel star samples here.
vec3 quiet_sky(vec3 sky, vec2 uv, float dust) {
	float boss = encounter.x;
	float phase = encounter.y;
	vec3 c = sky * vec3(.71,.73,.87);
	if (boss < 1.5) {
		float rim = length(uv-vec2(-.37,.978))-.79;
		vec3 cyan = mix(vec3(.05,.68,.82),vec3(.65,.46,.32),phase);
		c += cyan*(.10*filament(uv.y+.19+.23*uv.x+.06*dust,.066)+.21*filament(rim,.025));
		c += vec3(.15,.18,.2)*filament(rim,.002);
	} else if (boss < 2.5) {
		float top = max(.0,.45-uv.y);
		float column = (uv.x+.32*uv.y)/(1.28+uv.y);
		c += vec3(.04,.22,.32)*top*(.40+.36*filament(column-.26,.049)+.28*filament(column+.35,.11));
		c += mix(vec3(.14,.04,.21),vec3(.22,.04,.12),phase)*(.13+.35*dust);
	} else if (boss < 3.5) {
		vec2 sun = uv-vec2(.548,-.271);
		float rim = length(sun)-.267-phase*.029;
		float day = smoothstep(-.1,.27,dot(sun,vec2(-.874,.486)));
		c = c*vec3(.96,.47,.52)+vec3(.052,.014,.026);
		c += vec3(.76,.24,.1)*day*(.1*filament(rim,.054)+.2*filament(rim,.005));
	} else if (boss < 4.5) {
		float r = length(uv);
		float edge = r-.173-.064*phase;
		c = c*vec3(.87,.65,.91)+vec3(.027,.008,.047);
		c *= .38+.62*smoothstep(-.005,.026,edge);
		c += vec3(.74,.37,.19)*(.24*filament(edge,.012)+.08*filament(r-.43,.002)+.04*filament(r-.386,.07));
	} else if (boss < 5.5) {
		vec2 dock = uv-vec2(-.42,1.065);
		float rim = length(dock)-.821;
		float seam = smoothstep(.07,.16,abs(fract(11.5*dock.x)-.5));
		c += vec3(.18,.21,.31)*.10;
		c += vec3(.84,.31,.12)*(.10*filament(rim,.082)+seam*.24*filament(rim+.034,.006));
	} else if (boss < 6.5) {
		float u = uv.x-.16*uv.y;
		float arc = uv.y+.16*uv.x+.38-.40*u*u;
		vec3 jade = mix(vec3(.13,.62,.64),vec3(.20,.48,.77),phase);
		c += jade*(.16*filament(arc,.098)+.08*filament(arc-.034,.004)+.05*filament(arc+.034,.004));
	} else {
		vec2 q = vec2(.94*uv.x+.34*uv.y,.94*uv.y-.34*uv.x);
		vec3 tone = q.x<0. ? vec3(.08,.51,.62) : vec3(.58,.29,.76);
		vec2 moon = (q.x<0. ? -q : q)-vec2(.63,.048);
		float day = smoothstep(-.03,.17,-dot(moon,vec2(.83,.557)));
		float rim = length(moon)-.178;
		c += tone*day*(.24*filament(rim,.017)+.18*filament(rim,.074));
	}
	return c;
}

void fragment(){
	vec2 raw = (UV-0.5)*extent;
	vec2 pos = mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*raw;
	vec2 at = pos+shift;
	vec2 rel = at-pilot;
	vec3 wave = vec3(0.);
	if (!economy) wave = ripple(at,wave_a)+ripple(at,wave_b);
	float pull = 1.0/(1.0+dot(rel,rel)*0.000046);
	vec2 bent = at+wave.xy-(rel*0.145+drift*0.032)*pull;
	pos += wave.xy*0.54;
	vec2 p = pos + (shift+origin)*0.11;
	// Flight charts have different dust fields, but no bright landmarks in the firing plane.
	p += vec2(613.0,137.0)*sector_id;
	vec2 g = p*vec2(0.0019,0.0034);
	g.y += g.x*0.48;
	if (sector_id>0.0) { g.y -= sector_id*(137.0*0.0034+613.0*0.0019*0.48); }
	float a = value_noise(g);
	if (economy) a += 0.34;
	else a += 0.52*value_noise(g*2.8)+0.24*value_noise(g*6.7);
	float dust = smoothstep(0.67,1.47,a)*exp(-abs(g.y+.25)*0.85);
	vec3 sky = vec3(0.016,0.031,0.071)+vec3(0.024,0.108,0.155)*dust;
	sky += vec3(0.075,0.035,0.16)*smoothstep(0.9,1.52,a)*0.48;
	if (economy) {
		// Keep the flight grid and every HUD warning at native resolution.
		sky += vec3(0.38,0.61,0.8)*stars(p,64.,1.15);
		if (encounter.x>0.) sky = mix(sky,quiet_sky(sky,pos/extent.y,dust),encounter.w);
	} else {
		sky += vec3(0.38,0.61,0.8)*(stars(p,42.0,0.95)*0.65+stars(pos+(shift+origin)*0.35,116.0,1.3));
	}
	if (!economy && encounter.x>0.) {
		vec3 scene = theatre(sky, pos+wave.xy, dust, a);
		if (encounter.w<1.) {
			// Keep the previous sky during the transition out of the escort.
			scene = mix(passage(sky,pos+wave.xy,sector_id,travel_time),scene,encounter.w);
		}
		sky = scene;
	} else if (!economy && sector_id>0.0) {
		sky = passage(sky,pos+wave.xy,sector_id,travel_time);
	}
	sky *= 1.0-0.99*dot(UV-0.5,UV-0.5);
	// One pixel at any camera scale, with slightly brighter survey marks.
	vec2 cell = abs(fract(bent/128.0+0.5)-0.5)*128.0;
	vec2 px = max(fwidth(bent),vec2(0.5));
	vec2 line = 1.0-smoothstep(vec2(0.0),px*1.1,cell);
	float grid = max(line.x,line.y);
	float mark = grid*(1.0-smoothstep(2.0,6.0,max(cell.x,cell.y)));
	float accent = wave.z+pull*0.23;
	sky += vec3(0.16,0.54,0.71)*(grid*(0.018+accent)+0.08*mark+wave.z*0.11);
	sky = mix(sky,vec3(0.016,0.023,0.045),impact*pull);
	// Desaturate the field only. Threats, sight and shield keep their colours.
	float grey = dot(sky,vec3(0.2126,0.7152,0.0722));
	vec2 edge_dist = abs(UV*2.0-1.0);
	float corners = smoothstep(1.05,1.82,dot(edge_dist,edge_dist));
	sky = mix(sky,vec3(grey)*1.65,status.y);
	// Only the sky receives the edge light. Incoming rounds, the reticle,
	// the ship and the middle of the firing lane keep their full contrast.
	float hit = abs(status.x);
	float available = 1.0 - smoothstep(0.0,0.7,hit);
	sky += corners*vec3(0.35,0.012,0.044)*status.z*available;
	if (hit>0.0) {
		vec2 rim = smoothstep(vec2(0.73,0.62),vec2(1.0),edge_dist);
		float band = max(rim.x*rim.x,rim.y*rim.y);
		vec3 tint = status.x>0.0 ? vec3(0.055,0.34,0.65) : vec3(0.78,0.074,0.074);
		sky += tint*hit*(band*0.56 + corners*0.54);
	}
	// Sustained redline heat is two copper vents, away from the four
	// damage corners. The hot band withdraws during a hit.
	if (reactor>0.0) {
		float ends = 1.0-smoothstep(0.14,0.89,edge_dist.y);
		float glow = smoothstep(0.79,1.0,edge_dist.x);
		float core = smoothstep(0.976,1.0,edge_dist.x);
		sky += vec3(0.48,0.075,0.031)*reactor*ends*available*(glow*glow*0.64+core*0.54);
	}
	COLOR = vec4(sky,1.0);
}
