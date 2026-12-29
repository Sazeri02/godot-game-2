shader_type spatial;
render_mode diffuse_burley;
// Sand after a day of horses, scanned from a trodden one with its bits of leaf, and deep prints where they jump.
#include "common.gdshaderinc"
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D footing_tex : filter_linear_mipmap_anisotropic, repeat_enable; // normal x and y, height
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : filter_linear_mipmap, repeat_disable;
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
	// Marks sit deep where they jump and turn; elsewhere the harrow has been over them.
	float busy = clamp(trodden(p) * 1.2 + smoothstep(0.54, 0.70, m) * 0.40, 0.0, 1.0);
	vec3 sun_here = pow(texture(light_tex, p / vec2(120.0, 100.0) + 0.5).rgb, vec3(2.2));
	// The offline light is soft at the edges of a shadow; low sun is not.
	float k = dot(sun_here * 3.2 / vec3(1.54, 1.38, 1.20), vec3(0.4, 0.4, 0.2));
	float sunny = smoothstep(0.40, 0.72, k);
	float edge = min(25.0 - abs(p.x), 18.0 - abs(p.y));
	// Trampled sand, taken twice at an angle so that nothing repeats down the length of the ring.
	vec2 at = p / 2.3;
	vec2 at2 = r * p / 3.1;
	float swap = smoothstep(0.42, 0.58, m2);
	vec2 n = mix(texture(relief_tex, at).rg, texture(relief_tex, at2).rg, swap) * 2.0 - 1.0;
	n *= 0.6;
	n += (one.rg - 0.5) * mix(0.10, 1.15, busy) + (two.rg - 0.5) * mix(0.08, 0.7, busy);
	n *= mix(0.25, 1.0, sunny);
	float height = mix(0.5, one.b, mix(0.10, 0.85, busy) * mix(0.3, 1.0, sunny));
	vec3 a = mix(texture(sand_tex, at).rgb, texture(sand_tex, at2).rgb, swap);
	a = mix(vec3(dot(a, vec3(0.33))), a, 0.75) * vec3(1.06, 1.02, 1.01);
	float damp = clamp(busy * 0.45 + (0.5 - height) * 1.1 + smoothstep(0.55, 0.40, m) * 0.18, 0.0, 1.0);
	a *= mix(vec3(1.05), vec3(0.60, 0.55, 0.51), damp);
	a *= 0.72 + 0.56 * height;
	// Swept up against the boards, paler and finer.
	a *= mix(1.0, 1.08, smoothstep(0.7, 0.2, edge));
	ALBEDO = a * mix(vec3(0.50, 0.52, 0.58), vec3(1.0), sunny);
	ROUGHNESS = mix(0.95, 0.70, damp);
	SPECULAR = 0.25 * sunny;
	NORMAL_MAP = vec3(n + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.25 * (1.0 - smoothstep(3.0, 26.0, far) * 0.72);
}
