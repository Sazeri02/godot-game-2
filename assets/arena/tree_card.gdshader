shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Trees rendered offline from six sides; each card turns to face the camera.
// INSTANCE_CUSTOM: tile across, tile down, sheet (0 or 1), brightness.
uniform sampler2D sheet_a : source_color, filter_linear_mipmap;
uniform sampler2D sheet_b : source_color, filter_linear_mipmap;
uniform float gain = 1.35;
varying flat vec3 pick;
varying flat float bright;
varying flat float hue;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz);
	float sway = sin(TIME * 0.9 + root.x) * 0.006 + sin(TIME * 2.3 + root.z * 2.0) * 0.003;
	float across = VERTEX.x + sway * VERTEX.y * VERTEX.y;
	vec3 at = root + vec3(to.y, 0.0, -to.x) * across * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	pick = INSTANCE_CUSTOM.xyz;
	bright = INSTANCE_CUSTOM.w;
	hue = fract(root.x * 0.731 + root.z * 0.417);
}

void fragment() {
	vec2 uv = (pick.xy + UV) / vec2(6.0, 4.0);
	vec4 a = texture(sheet_a, uv);
	vec4 b = texture(sheet_b, uv);
	vec4 c = pick.z > 0.5 ? b : a;
	// No two trees are the same green: some yellow, some grey, one or two turning.
	float g = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	vec3 leaf = mix(vec3(g), c.rgb, 0.70);
	ALBEDO = leaf * mix(vec3(0.90, 0.98, 1.10), vec3(1.16, 1.0, 0.78), hue) * gain * bright;
	ALPHA = c.a;
}
