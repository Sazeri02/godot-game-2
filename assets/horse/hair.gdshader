shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Mane and tail: separate locks that fan out toward the ends, darker at the root, each a slightly different colour.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float loose = 0.0; // how far the ends spread, in metres
varying float lock;

void vertex() {
	lock = fract(sin(floor(UV.x * 23.0) * 12.99) * 437.58);
	float end = clamp(UV.y / 0.72, 0.0, 1.0);
	float stray = sin(TIME * (1.7 + lock * 2.0) + lock * 30.0) * 0.35 + lock * 1.3 - 0.2;
	VERTEX += NORMAL * end * end * loose * stray;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float strand = fract(sin(floor(UV.x * 610.0) * 78.2) * 43758.5);
	float end = clamp(UV.y / 0.72, 0.0, 1.0);
	vec3 a = c.rgb * tint * mix(0.85, 1.25, lock) * mix(0.85, 1.12, strand);
	ALBEDO = a * mix(0.85, 1.12, smoothstep(0.0, 0.9, end));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
