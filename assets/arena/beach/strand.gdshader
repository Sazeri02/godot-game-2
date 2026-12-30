shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// One strand: dry sand under the dunes, ribbed wet sand that holds the sky, the swash running over it, and the open sea.
#include "res://assets/arena/evening/common.gdshaderinc"
#include "tide.gdshaderinc"
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ribs_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D footing_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sky_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun = vec3(-0.272, 0.072, -0.960);
uniform vec3 sun_colour = vec3(1.0, 0.62, 0.30);
varying vec3 world;
varying float wetness;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

vec3 sky_at(vec3 way, float soft) {
	way.y = abs(way.y) + 0.012;
	way = normalize(way);
	vec3 c = textureLod(sky_tex, vec2(atan(way.x, -way.z) / TAU + 0.5, min(acos(way.y) / PI * 2.0, 0.985)), soft).rgb;
	return c * c * 3.2;
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	vec3 from = normalize(world - CAMERA_POSITION_WORLD);
	float m = texture(macro_tex, p * 0.021).r;
	float m2 = texture(macro_tex, p * vec2(0.05, 0.13) + 0.3).r;
	vec2 edge = shore(p.x);
	float deep = edge.x - p.y; // metres past the edge of the water
	float under = smoothstep(0.0, 0.12, deep);

	// Sand. Wet up to where the last waves reached, damp for a long way above that, with water standing in the low places.
	float low = smoothstep(0.50, 0.30, m2 + (m - 0.5) * 0.5);
	float wet = smoothstep(10.0, 0.0, p.y - edge.y + (m2 - 0.5) * 12.0);
	float damp = smoothstep(23.0, 6.0, p.y - edge.y + (m - 0.5) * 18.0);
	float pool = low * smoothstep(21.0, 9.0, p.y - edge.y) * 0.95;
	mat2 r = mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96));
	vec3 sand = mix(texture(sand_tex, p / 3.1).rgb, texture(sand_tex, r * p / 4.3).rgb, smoothstep(0.42, 0.58, m));
	vec3 one = texture(footing_tex, p / 5.0).rgb;
	vec3 two = texture(footing_tex, r * p / 6.7).rgb;
	float strides = smoothstep(17.5, 14.0, p.y) * smoothstep(58.0, 50.0, abs(p.x)) * (1.0 - wet);
	float busy = clamp(trodden(p) * 1.3 + smoothstep(0.46, 0.62, m) * 0.5 * strides, 0.0, 1.0) * (1.0 - wet * 0.6);
	float soft_sand = smoothstep(13.0, 19.0, p.y + (m - 0.5) * 6.0);
	busy = max(busy, soft_sand * 0.9);
	float ribbed = (1.0 - busy) * smoothstep(0.62, 0.40, m) * (1.0 - soft_sand);
	vec3 rib = texture(ribs_tex, r * p / 1.7).xyz * 2.0 - 1.0;
	vec2 bend = rib.xy * mix(0.05, 0.34, ribbed) + (one.rg - 0.5) * busy * 0.95 + (two.rg - 0.5) * busy * 0.5;
	vec3 dry = sand * vec3(1.42, 1.42, 1.50) * (0.80 + 0.40 * mix(0.5, one.b, busy));
	wetness = max(wet, pool);
	vec3 ground = dry * mix(1.0, 0.70, damp) * mix(1.0, 0.62, wetness);

	// The film of water on it, or the sea.
	float flat_far = 1.0 / (1.0 + far * 0.05);
	vec2 flow = vec2(TIME * 0.02, TIME * 0.05);
	vec2 rip = (texture(ripple_tex, p / 3.3 + flow).rg - 0.5) * smoothstep(120.0, 30.0, far) + (texture(ripple_tex, r * p / 1.3 - flow.yx * 1.6).rg - 0.5) * 0.7;
	vec2 swell = texture(ripple_tex, p / 17.0 + flow * 0.4).rg - 0.5;
	float open_sea = smoothstep(4.0, 16.0, deep);
	vec2 tilt = mix(bend * mix(0.10, 0.025, max(wet, pool)), rip * 0.09 * (0.4 + smoothstep(0.0, 3.0, deep)) + swell * 0.26 * open_sea * smoothstep(170.0, 40.0, far) + (texture(ripple_tex, r * p / 71.0 + flow * 0.1).rg - 0.5) * 0.16 * open_sea, under);
	vec3 up = normalize(vec3(-tilt.x, 1.0, tilt.y));
	float glance = 1.0 - clamp(dot(-from, up), 0.0, 1.0);
	float mirror = 0.025 + 0.975 * pow(glance, mix(mix(2.6, 5.0, under), 4.2, open_sea));
	float holds = mix(max(wet * mix(0.86, 0.6, ribbed), pool), 1.0, under);
	vec3 way = reflect(from, up);
	vec3 seen = sky_at(way, mix(3.5, 1.5, holds));
	float shine = max(dot(normalize(way), to_sun), 0.0);
	float tight = mix(380.0, 90.0, clamp(far / 90.0, 0.0, 1.0));
	vec3 glitter = sun_colour * pow(shine, tight) * mix(4.0, 2.6, open_sea);
	vec3 body = mix(ground * 0.75, vec3(0.020, 0.050, 0.055), smoothstep(0.3, 9.0, deep));

	// Foam: a bright lip at the edge, lace drawn out behind it.
	vec3 f1 = texture(foam_tex, p / vec2(4.6, 3.7) + vec2(0.0, edge.x * 0.10)).rgb;
	vec3 f2 = texture(foam_tex, r * p / 7.9 - vec2(0.0, edge.x * 0.07)).rgb;
	float lace = max(f1.r, f2.r * 0.9);
	float patchy = smoothstep(0.34, 0.62, f2.b);
	float foam = under * smoothstep(0.55, 0.05, deep + f1.g * 0.35) * 0.95;
	foam = max(foam, under * lace * smoothstep(9.0, 0.6, deep) * (0.25 + 0.85 * patchy));
	foam = max(foam, lace * open_sea * smoothstep(34.0, 10.0, deep) * patchy * 0.8);
	// What the wave leaves behind on the sand.
	foam = max(foam, (1.0 - under) * lace * smoothstep(-1.6, 0.0, p.y - edge.y - 0.9) * smoothstep(0.35, 0.0, abs(p.y - edge.y + 0.1)) * 0.6);

	vec3 base = mix(ground, body, under);
	ALBEDO = mix(base * (1.0 - mirror * holds), vec3(0.62, 0.63, 0.63), foam);
	EMISSION = (seen * mirror * holds + glitter * mirror * 1.6 * holds) * (1.0 - foam * 0.85);
	ROUGHNESS = 1.0;
	vec2 felt = mix(bend, vec2(0.0), under) * mix(1.0, 0.45, pool);
	NORMAL_MAP = vec3(felt * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0 * mix(0.25, 1.0, flat_far * 1.6);
	// Haze where sea and sky meet.
	float away = smoothstep(120.0, 400.0, length(p));
	EMISSION = mix(EMISSION, sky_at(vec3(from.x, 0.01, from.z), 2.0) * 0.72, away * 0.8);
	ALBEDO *= 1.0 - away * 0.8;
}

void light() {
	// Sand lit along its length: grains catch more of a low sun than a flat sheet would.
	float n = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += (n + 0.10 * smoothstep(0.0, 0.1, n)) * ATTENUATION * LIGHT_COLOR / PI;
}
