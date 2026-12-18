shader_type canvas_item;
render_mode unshaded, blend_add;
void fragment() {
	vec2 p = abs(UV-0.5)*348.0;
	float d = length(p);
	float a = COLOR.a;
	float r = 26.0+142.0*(1.0-a*a);
	float edge = abs(d-r);
	float ring = (1.0-smoothstep(0.6,2.6,edge))*a*a;
	float haze = exp(-d*d/(1.0+2750.0*a*a))*0.54;
	float flare = exp(-p.y*p.y/4.0-p.x*p.x/(1.0+7000.0*a*a));
	float core = 1.0-smoothstep(1.0,2.0+24.0*a*a,d);
	vec3 light = COLOR.rgb*(ring+haze*a+flare*a*0.7);
	if (COLOR.r>0.95 && COLOR.g<0.05 && COLOR.b>0.95) {
		vec2 uv = (UV-0.5)*348.0;
		float t = 1.0-a;
		float theta = atan(uv.y,uv.x+0.0001);
		// Eight shallow metal facets break open at the corners. Keep the
		// centre transparent after contact, including on chained ignitions.
		float sector = fract(theta*1.27323954+.5);
		float facet = abs(sector-.5);
		float shock = 14.+109.*(1.-a*a*a);
		float shell = d*mix(1.,cos(facet*.785398),.47)-shock;
		float gap = 1.-smoothstep(.24+.12*a,.34+.13*a,facet);
		float lip = (1.-smoothstep(.45,2.25,abs(shell)))*gap;
		float bevel = exp(-abs(shell+3.)*.37)*gap;
		float score = (1.-smoothstep(.15,1.6,abs(shell+9.)))*(1.-smoothstep(.18,.26,facet));
		float veil = exp(-abs(shell)*.115)*(.3+.7*gap);
		float edge_light = smoothstep(.18,.36,facet);
		vec3 bronze = vec3(.88,.48,.17);
		vec3 silver = vec3(1.,.92,.77);
		vec3 glow = (silver*lip*(.54+.6*edge_light)+bronze*(.47*bevel+.17*veil+.30*score))*a;
		// A pointed cap on each facet follows the expanding front, leaving
		// a visible gap between ticks even in a cluster of overlapping bursts.
		float nib = abs(shell-6.)/17.+facet*max(shock,16.)*.16;
		glow += mix(bronze,silver,.67)*(1.-smoothstep(.77,1.,nib))*a*a;
		float strike = 1.-smoothstep(.018,.218,t);
		float ray = exp(-p.y*p.y*.16-p.x*p.x*.00021);
		float tip = exp(-d*d*.0015);
		glow += strike*(silver*(ray*.77+tip*.59)+bronze*tip);
		COLOR = vec4(glow,1.);
	} else {
		COLOR = vec4(light+vec3(core+flare*0.35)*a,1.0);
	}
}
