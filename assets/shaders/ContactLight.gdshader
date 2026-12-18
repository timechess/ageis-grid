shader_type canvas_item;
render_mode unshaded;

// Render on enemy paint only. World-space contacts keep a hit on one
// dragon scale from washing the head and the rest of the chain white.
uniform vec4 lights[4];
uniform int count = 0;
varying vec2 at;
void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}
void fragment() {
	float peak = 0.;
	for (int i=0; i<count; i++) {
		vec2 offset = at-lights[i].xy;
		float d = dot(offset,offset)*lights[i].z;
		peak = max(peak,lights[i].w*(1.-smoothstep(.0,1.,d)));
	}
	COLOR.rgb = mix(COLOR.rgb,vec3(.81,.98,1.),peak*smoothstep(.09,.74,COLOR.a));
}
