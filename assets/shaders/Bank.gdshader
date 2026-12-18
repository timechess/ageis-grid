shader_type canvas_item;
render_mode unshaded;
uniform float bank;
uniform float alarm;
void vertex() {
	COLOR.rgb = mix(COLOR.rgb,vec3(1.0,0.16,0.21),alarm*smoothstep(12.0,31.0,VERTEX.y));
	float x = VERTEX.x;
	float outer = max(0.0,abs(x)-17.0);
	float tilt = sign(x)*bank;
	VERTEX.x -= sign(x)*outer*(0.18*abs(bank)+0.215*tilt);
	VERTEX.y += outer*0.18*tilt;
	COLOR.rgb *= 1.0-clamp(outer*0.08,0.0,1.0)*tilt*0.34;
}
