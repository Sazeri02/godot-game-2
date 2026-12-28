shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
// Light caught on the edge of a horse that is not there.

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.80, 0.91, 1.0);

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.8);
	ALBEDO = tint;
	ALPHA = (0.34 + 0.6 * edge) * strength;
}
