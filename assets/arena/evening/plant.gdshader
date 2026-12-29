shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Branches and flower heads as crossed cards; many together make a shrub.
// INSTANCE_CUSTOM: which of the 16 pictures, a random number, how deep in the bush it sits.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
varying flat vec2 tile;
varying flat float deep;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float n = floor(INSTANCE_CUSTOM.x + 0.5);
	tile = vec2(mod(n, 4.0), floor(n / 4.0));
	deep = INSTANCE_CUSTOM.z;
	VERTEX.x += sin(TIME * 1.7 + root.x * 2.0 + root.z + INSTANCE_CUSTOM.y * 6.0) * 0.022 * VERTEX.y * VERTEX.y;
	// Lit as the outside of a round bush rather than as a flat card.
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * normalize(MODEL_MATRIX[2].xyz * 0.6 + vec3(0.0, 0.8, 0.0) + (MODEL_MATRIX[0].xyz * VERTEX.x) * 1.2));
}

void fragment() {
	vec4 c = texture(sheet, (tile + clamp(UV, 0.01, 0.99)) / 4.0);
	// Flowers were painted white, to take any colour.
	float pale = smoothstep(0.32, 0.16, (max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(max(c.r, max(c.g, c.b)), 0.01)) * smoothstep(0.10, 0.30, c.g);
	ALBEDO = c.rgb * mix(vec3(1.10, 1.08, 0.80), COLOR.rgb, pale) * mix(0.35, 1.05, clamp(deep + (1.0 - UV.y) * 0.8, 0.0, 1.0));
	BACKLIGHT = vec3(0.30, 0.32, 0.14) * (1.0 - pale) + vec3(0.25) * COLOR.rgb * pale;
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
