shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled;
// The soft dark under a horse in open shade: two pools, one under each pair of legs.
instance uniform float high = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.7, 3.1);
	float body = exp(-dot(p * vec2(2.3, 0.95), p * vec2(2.3, 0.95)));
	float fore = exp(-dot((p + vec2(0.0, 0.62)) * 3.0, (p + vec2(0.0, 0.62)) * 3.0));
	float hind = exp(-dot((p - vec2(0.0, 0.62)) * 3.0, (p - vec2(0.0, 0.62)) * 3.0));
	float edge = smoothstep(0.5, 0.35, abs(UV.x - 0.5)) * smoothstep(0.5, 0.38, abs(UV.y - 0.5));
	float dark = (body * 0.42 + (fore + hind) * 0.24) * edge * (1.0 - smoothstep(0.0, 1.6, high) * 0.75);
	ALBEDO = vec3(1.0) - vec3(0.95, 0.92, 0.85) * dark;
}
