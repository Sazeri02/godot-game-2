shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Red tufa earth carted in over the paving for the week, and the worn slabs of the square around it.
#include "res://assets/arena/evening/common.gdshaderinc"
#include "res://assets/arena/ring_mask.gdshaderinc"
uniform sampler2D earth_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D footing_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 light_place = vec4(-48.0, -40.0, 96.0, 80.0);
varying vec3 world;
varying float sunny;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	float m = texture(macro_tex, p * 0.031).r;
	float m2 = texture(macro_tex, p * 0.17).r;
	float room = inside(p);
	vec3 baked = pow(texture(light_tex, (p - light_place.xy) / light_place.zw).rgb, vec3(2.2)) * 3.2;
	vec2 out_of = abs((p - light_place.xy) / light_place.zw - 0.5) * 2.0;
	float beyond = smoothstep(0.94, 1.0, max(out_of.x, out_of.y));
	sunny = mix(smoothstep(0.48, 0.85, baked.r), 1.0, beyond);
	float sky = mix(clamp(dot(baked, vec3(0.1, 0.4, 0.5)) / 0.26, 0.45, 1.15), 1.0, max(beyond, sunny));

	mat2 r = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float swap = smoothstep(0.42, 0.58, m2);
	vec3 earth = mix(texture(earth_tex, p / 2.6).rgb, texture(earth_tex, r * p / 3.7).rgb, swap);
	earth = mix(vec3(dot(earth, vec3(0.33))), earth, 0.62) * vec3(1.0, 1.01, 0.92);
	vec3 one = texture(footing_tex, p / 5.0).rgb;
	vec3 two = texture(footing_tex, r * p / 6.7).rgb;
	float busy = clamp(trodden(p) * 1.2 + smoothstep(0.50, 0.70, m) * 0.55, 0.0, 1.0);
	float height = mix(0.5, one.b, mix(0.25, 0.9, busy));
	earth *= vec3(2.05, 1.95, 1.90) * (0.66 + 0.60 * height) * mix(1.08, 0.74, busy * 0.8);
	// Watered in the morning: darker where the cart went.
	earth *= mix(1.0, 0.80, smoothstep(0.62, 0.30, m2) * 0.5);
	vec2 en = (texture(relief_tex, p / 2.6).rg * 2.0 - 1.0) * 0.5 + (one.rg - 0.5) * mix(0.25, 1.3, busy) + (two.rg - 0.5) * mix(0.15, 0.8, busy);

	vec3 slab = texture(paving_tex, r * p / 3.4).rgb * (0.95 + 0.7 * m);
	// Out in the open sun the stones would burn white.
	slab *= mix(1.0, 0.62, sunny);
	// Feet and hooves carry the earth out over the stones.
	float carried = smoothstep(-3.5, 0.0, room + (m2 - 0.5) * 4.0) * 0.75;
	slab = mix(slab * 1.25, earth * 0.92, carried);
	float in_ring = smoothstep(-0.10, 0.05, room);
	ALBEDO = mix(slab, earth, in_ring) * mix(vec3(1.0), vec3(sky) * vec3(1.10, 1.0, 0.90), 1.0 - sunny);
	ROUGHNESS = mix(0.72, 0.95, in_ring);
	SPECULAR = 0.25;
	NORMAL_MAP = vec3(mix((one.rg - 0.5) * 0.15, en, in_ring) + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.2 * (1.0 - smoothstep(3.0, 26.0, far) * 0.7);
}

void light() {
	float n = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += n * ATTENUATION * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? sunny : 1.0);
}
