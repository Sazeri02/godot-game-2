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
uniform vec4 fences[20]; // x and z of each fence, and the way it is jumped
uniform vec2 fence_size[20]; // half its width, and its spread
uniform int fence_count = 0;
uniform vec3 mud : source_color = vec3(0.235, 0.185, 0.125);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

// Where horses leave the ground and come down, the grass gives way to earth.
float trodden(vec2 p) {
	float most = 0.0;
	for (int i = 0; i < fence_count; i++) {
		vec2 d = p - fences[i].xy;
		vec2 way = fences[i].zw;
		float on = dot(d, way);
		float side = dot(d, vec2(-way.y, way.x)) / (fence_size[i].x * 0.62);
		float up = (on + 2.1) / 1.25;
		float down = (on - fence_size[i].y - 2.5) / 1.45;
		most = max(most, max(exp(-up * up), 0.92 * exp(-down * down)) * exp(-side * side * 1.4));
	}
	return most;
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
	// Cut with a tractor on Thursday, in one direction, and not very straight.
	along = smoothstep(-0.25, 0.25, sin(p.x * 0.78 + (m - 0.5) * 1.6 + p.y * 0.01));
	a *= 1.0 + mown * ((along - 0.5) * 0.13 + (cross_way - 0.5) * 0.02);
	// Summer grass: straw in the dry patches, clover in the wet ones.
	float dry = smoothstep(0.44, 0.70, m * 0.65 + m2 * 0.35);
	a = mix(a, vec3(grain) * vec3(1.18, 1.02, 0.62) * 1.12, (0.20 + 0.42 * dry) * step(0.001, macro_amount) * float(tile < 0.8));
	float wear = texture(wear_tex, p / vec2(80.0, 60.0) + 0.5).r * step(abs(p.x), 40.0) * step(abs(p.y), 30.0);
	wear = smoothstep(0.18, 0.80, wear + (m2 - 0.5) * 0.55 + (grain - 0.18) * 0.9 * step(0.02, wear)) * step(0.01, wear);
	a = mix(a, worn * (0.55 + grain * 2.2), wear * 0.5);
	float bare = trodden(p);
	bare = smoothstep(0.30, 0.82, bare + (m2 - 0.5) * 0.75 + (grain - 0.18) * 0.7) * step(0.03, bare);
	a = mix(a, mud * (0.60 + grain * 2.0), bare * 0.86);
	vec2 spot = (p + vec2(100.0, 100.0)) / vec2(200.0, 160.0);
	float inside = step(abs(spot.x - 0.5), 0.499) * step(abs(spot.y - 0.5), 0.499);
	vec3 shade = mix(vec3(0.62, 0.66, 0.70), texture(shade_tex, spot).rgb * 1.15, inside);
	ALBEDO = a * shade;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2 * shade.g;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = normal_strength * mix(0.35, 1.0, 1.0 - smoothstep(14.0, 60.0, length(VERTEX)));
}
