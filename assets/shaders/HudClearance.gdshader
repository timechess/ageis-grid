shader_type canvas_item;
render_mode unshaded;

// Only the HUD yields, never the reticle, ship gauges or incoming fire.
// The control draws in viewport units, including at non-native resolutions.
uniform vec2 pilot[4];
uniform int count = 0;
uniform float radius = 0.;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = 1e8;
	for (int i=0;i<count;i++) {
		vec2 v = at-pilot[i];
		d = min(d,dot(v,v));
	}
	// A few layers can overlap at a phase marker. Keep their combined
	// coverage low inside the shield, then feather back to normal.
	COLOR.a *= mix(.025,1.,smoothstep(radius,radius+52.,sqrt(d)));
}
