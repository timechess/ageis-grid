shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float rapid;
uniform float brightness = 1.0;

// UV.x runs across the wake, UV.y from a live nozzle to the oldest sample.
// Vertex red is intensity, green is boost, blue is the nozzle flame mask.
void fragment() {
	float x = abs(2.0*UV.x - 1.0);
	float t = UV.y;
	// Alpha zero identifies a wing heat trace in the same indexed mesh.
	float thermal = 1.0-COLOR.a;
	float flame = COLOR.b;
	float boost = COLOR.g;
	float gain = COLOR.r * brightness;
	vec3 tail = mix(vec3(.10,.18,.52),vec3(.12,.39,.78),boost);
	vec3 near_color = mix(vec3(.05,.79,.98),vec3(.22,.96,.96),boost);
	vec3 hue = mix(near_color,tail,smoothstep(.06,.85,t));
	hue = mix(hue,vec3(.30,.57,1.),rapid*(.54-.16*boost));
	float core = mix(0.064,0.215,flame);
	float inner = 1.0-smoothstep(0.0,core+fwidth(x)*0.6,x);
	float soft = exp(-x*x*mix(37.0,15.0,flame));
	float halo = exp(-x*x*5.8);
	float taper = pow(max(0.0,1.0-t),mix(1.45,0.72,flame));
	// A blue sheath around the ion jet and a tight white-hot nozzle.
	// No time-based strobe. The existing thrust envelope drives the light.
	float rim = max(0.0,halo-soft);
	float nozzle = flame*(1.0-smoothstep(0.0,0.37,t))*soft;
	vec3 light = hue*(halo*(0.18+0.16*flame) + soft*(0.54+0.42*flame) + inner*0.6)
		+ vec3(0.76,0.95,1.0)*inner*(0.45+1.2*flame)*(1.0-t);
	light += vec3(.15,.27,.85)*rim*(.39+.31*boost) + vec3(1.,.84,.61)*nozzle*(.32+.26*boost);
	vec3 rail = vec3(.19,.78,.96)*(inner*.65+soft*.36+halo*.09);
	COLOR = vec4(mix(light,rail,thermal) * gain * taper, 1.0);
}
