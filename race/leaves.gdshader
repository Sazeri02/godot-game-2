shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Hedge photographed from twig scans, hung in sheets one behind the other. COLOR.r: how deep in the hedge.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cut = 0.38;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool spray = false; // a loose tuft cut out of the sheet, not a whole length of it
varying float depth;
varying vec2 whole;
varying vec3 at;

void vertex() {
	depth = COLOR.r;
	whole = UV;
	if (spray) {
		depth = INSTANCE_CUSTOM.z;
		UV = INSTANCE_CUSTOM.xy + UV * vec2(0.36, 0.40);
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.xz += vec2(0.02, 0.012) * sin(TIME * 2.4 + at.x * 1.7 + at.z) * COLOR.g;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	float lod = max(log2(length(fwidth(UV)) * 700.0), 0.0);
	if (spray) {
		float ragged = texture(sheet, whole * 0.9 + UV * 0.3).g * 0.9;
		c.a *= smoothstep(0.54, 0.40, length(whole - 0.5) + ragged - 0.12);
	}
	ALPHA = clamp(c.a * (1.0 + lod * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cut;
	float along = at.x + at.z * 0.83;
	float patch_ = 0.5 + 0.5 * sin(along * 0.21 + sin(along * 0.057) * 4.0);
	// Bushes stand side by side in it: hollows between them stay dark however far off.
	float bush = smoothstep(0.12, 0.5, textureLod(sheet, vec2(along * 0.043, 0.31 + along * 0.007 + at.y * 0.02), 4.0).g * 2.2);
	ALBEDO = c.rgb * tint * mix(vec3(0.85, 0.95, 0.85), vec3(1.25, 1.08, 0.85), patch_) * mix(1.0, 0.55, depth) * mix(0.72, 1.05, bush);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(0.0, 0.85, 0.35)), 0.0)).xyz);
	// The low sun comes through the thin top.
	BACKLIGHT = vec3(0.12, 0.12, 0.05) * (1.0 - depth) * bush;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
