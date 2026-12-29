shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// A groomed summer coat: glossy along the big muscles, velvety at the edges, with fine hair and faint dapples.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D hair_tex : filter_linear_mipmap_anisotropic, repeat_enable; // red: strands, green: patches
uniform float gloss = 1.0;
uniform float sweat : hint_range(0.0, 1.0) = 0.0;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
varying float wet;

// The model's colours are not colours: red is where sweat shows, green how far a breath moves the skin.
void vertex() {
	wet = smoothstep(1.0 - sweat * 0.85, 1.5 - sweat * 0.55, COLOR.r) * smoothstep(0.02, 0.2, sweat);
	VERTEX += NORMAL * COLOR.g * breath * 0.022;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float hair = texture(hair_tex, UV * 14.0).r - 0.5;
	float patches = texture(hair_tex, UV * 3.0).g - 0.5;
	float near = 1.0 - smoothstep(2.5, 9.0, length(VERTEX));
	float face_on = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - face_on, 3.0);
	float grey = dot(a, vec3(0.3, 0.59, 0.11));
	a = mix(vec3(grey), a, 0.76);
	a *= 1.0 + hair * 0.45 * near + patches * 0.16;
	float damp = clamp(wet * (1.0 + hair * 0.9 + patches * 0.5), 0.0, 1.0);
	a *= mix(vec3(1.0), vec3(0.48, 0.43, 0.40), damp);
	ALBEDO = a * mix(0.72, 1.0, orm.r) * (1.0 + edge * 0.06);
	ROUGHNESS = clamp(orm.g * mix(1.0, 0.82, gloss) + 0.20 * smoothstep(0.10, 0.02, grey) + patches * 0.10 + hair * 0.22 * near - damp * 0.16 + 0.10 * (1.0 - damp), 0.52, 1.0);
	SPECULAR = 0.24;
	METALLIC = 0.0;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	RIM = 0.025 * gloss;
	RIM_TINT = 0.55;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.85;
}
