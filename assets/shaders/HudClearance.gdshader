shader_type canvas_item;
render_mode unshaded;

// Only the HUD yields, never the reticle, ship gauges or incoming fire.
// The control draws in viewport units, including at non-native resolutions.
uniform vec2 pilot;
uniform float radius = 0.;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	// A few layers can overlap at a phase marker. Keep their combined
	// coverage low inside the shield, then feather back to normal.
	COLOR.a *= mix(.025,1.,smoothstep(radius,radius+52.,distance(at,pilot)));
}
