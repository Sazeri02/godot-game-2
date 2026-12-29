shader_type spatial;
render_mode diffuse_burley;
// Sand after a day of horses: every hoof has left its dent, deeper where they jump, combed flat by the harrow along the rail.
#include "common.gdshaderinc"
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D footing_tex : filter_linear_mipmap_anisotropic, repeat_enable; // normal x and y, height
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	mat2 r = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float m = texture(macro_tex, p * 0.027).r;
	float m2 = texture(macro_tex, p * 0.13).r;
	vec3 one = texture(footing_tex, p / 5.0).rgb;
	vec3 two = texture(footing_tex, r * p / 6.7).rgb;
	float busy = clamp(trodden(p) * 1.1 + smoothstep(0.40, 0.62, m) * 0.75, 0.0, 1.0);
	float edge = min(25.0 - abs(p.x), 18.0 - abs(p.y));
	float combed = smoothstep(2.6, 1.2, edge + (m2 - 0.5) * 1.6) * (1.0 - busy);
	// The harrow leaves lines along the rail.
	float across = 25.0 - abs(p.x) < 18.0 - abs(p.y) ? p.x : p.y;
	float comb = sin(across * 42.0 + (m2 - 0.5) * 5.0);
	vec2 n = (one.rg - 0.5) * mix(0.55, 1.5, busy) + (two.rg - 0.5) * mix(0.35, 0.9, busy);
	n = mix(n, vec2(comb * 0.06), combed * 0.8);
	vec3 shade = texture(light_tex, p / vec2(120.0, 100.0) + 0.5).rgb * 3.2;
	// Low sun is what draws the dents; in the shade of the stand they flatten out.
	float sunny = smoothstep(0.25, 1.1, shade.r);
	n *= mix(0.15, 1.0, sunny);
	float height = mix(mix(0.5, one.b, mix(0.5, 1.0, busy)), 0.5 + comb * 0.08, combed * 0.8);
	height = mix(0.5, height, mix(0.20, 1.0, sunny));
	vec3 a = texture(sand_tex, p * 0.6).rgb * vec3(0.79, 0.77, 0.77);
	float damp = clamp(busy * 0.55 + (0.5 - height) * 1.1 + smoothstep(0.55, 0.40, m) * 0.25, 0.0, 1.0);
	a *= mix(vec3(1.10), vec3(0.56, 0.50, 0.45), damp);
	a *= 0.70 + 0.60 * height;
	// How much of the open evening light reaches here: 1 in the sun, about a fifth in the shade of the stand.
	ALBEDO = a * clamp(shade / vec3(1.54, 1.38, 1.20), 0.0, 1.1);
	ROUGHNESS = mix(0.95, 0.70, damp);
	SPECULAR = 0.25 * clamp(shade.r, 0.0, 1.0);
	NORMAL_MAP = vec3(n + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.25 * (1.0 - smoothstep(16.0, 55.0, far) * 0.7);
}
