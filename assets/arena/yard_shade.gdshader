shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled;
// The shade under and beside what stands in the yard.
void fragment() {
	ALBEDO = mix(vec3(1.0), vec3(0.34, 0.38, 0.42), COLOR.r);
}
