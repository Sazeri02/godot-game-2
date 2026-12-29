shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Tree pictures from the arena, turned to November. INSTANCE_CUSTOM: tile across, tile down, turn of the leaf, brightness.
uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform float trim = 1.0; // how much of the picture to keep, from the top: the trunk may be a real one
uniform float pull = 0.0; // metres nearer in depth, so that a bush in a hedge is not sliced by it
varying flat vec4 pick;
varying float high;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz);
	float sway = sin(TIME * 0.9 + root.x) * 0.008;
	vec3 at = root + vec3(to.y, 0.0, -to.x) * (VERTEX.x + sway * VERTEX.y * VERTEX.y) * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	vec4 nearer = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + normalize(CAMERA_POSITION_WORLD - at) * pull, 1.0);
	POSITION.z = nearer.z / max(nearer.w, 0.1) * POSITION.w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	pick = INSTANCE_CUSTOM;
	high = VERTEX.y;
}

void fragment() {
	vec4 c = texture(sheet, (pick.xy + UV) / vec2(6.0, 4.0));
	float g = dot(c.rgb, vec3(0.35, 0.5, 0.15));
	vec3 turned = g * mix(vec3(1.25, 1.12, 0.62), vec3(1.75, 1.05, 0.52), pick.z);
	ALBEDO = mix(c.rgb, turned, 0.80) * 1.35 * pick.w;
	ALPHA = c.a * (trim > 0.99 ? 1.0 : smoothstep(trim, trim - 0.012, UV.y + (g - 0.12) * 0.55));
}
