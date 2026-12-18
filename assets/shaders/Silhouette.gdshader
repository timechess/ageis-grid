shader_type canvas_item;
render_mode unshaded;

// Preserve only the opaque outline. Do not leak faction colors or decals.
void fragment() {
	COLOR = vec4(0.22, 0.325, 0.43, step(0.52, COLOR.a));
}
