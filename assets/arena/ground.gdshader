shader_type spatial;
render_mode diffuse_burley;
// World-space ground, tiled at two scales so repeats do not show, with offline-rendered shade from trees and stands.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D shade_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 worn : source_color = vec3(0.40, 0.36, 0.20);
uniform float tile = 0.45;
uniform float normal_strength = 1.0;
uniform float macro_amount = 0.35;
uniform float mown = 0.0; // light and dark mower stripes
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	mat2 r = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83));
	float m = texture(macro_tex, p * 0.021).r;
	float m2 = texture(macro_tex, p * 0.11).r;
	float pick = smoothstep(0.42, 0.58, m2);
	vec3 a = mix(texture(albedo_tex, p * tile).rgb, texture(albedo_tex, r * p * tile * 0.61).rgb, pick);
	vec3 n = mix(texture(normal_tex, p * tile).rgb, texture(normal_tex, r * p * tile * 0.61).rgb, pick);
	float grain = dot(a, vec3(0.3, 0.59, 0.11));
	a *= tint;
	a *= 1.0 + (m - 0.5) * macro_amount * 2.0 + (m2 - 0.5) * macro_amount;
	// Rolled one way and then the other, so stripes catch the light.
	float along = smoothstep(-0.12, 0.12, sin(p.x * 0.6283));
	float cross_way = smoothstep(-0.12, 0.12, sin(p.y * 0.6283));
	a *= 1.0 + mown * ((along - 0.5) * 0.30 + (cross_way - 0.5) * 0.14);
	a = mix(a, a * vec3(1.18, 1.05, 0.62), mown * smoothstep(0.52, 0.75, m) * 0.5);
	float wear = texture(wear_tex, p / vec2(80.0, 60.0) + 0.5).r * step(abs(p.x), 40.0) * step(abs(p.y), 30.0);
	wear = smoothstep(0.18, 0.80, wear + (m2 - 0.5) * 0.55 + (grain - 0.18) * 0.9 * step(0.02, wear)) * step(0.01, wear);
	a = mix(a, worn * (0.55 + grain * 2.2), wear * 0.5);
	vec2 spot = (p + vec2(100.0, 100.0)) / vec2(200.0, 160.0);
	float inside = step(abs(spot.x - 0.5), 0.499) * step(abs(spot.y - 0.5), 0.499);
	vec3 shade = mix(vec3(0.62, 0.66, 0.70), texture(shade_tex, spot).rgb * 1.15, inside);
	ALBEDO = a * shade;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2 * shade.g;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = normal_strength * mix(0.35, 1.0, 1.0 - smoothstep(14.0, 60.0, length(VERTEX)));
}
