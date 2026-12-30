shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Snow rolled by the piste machine inside the bank, wind-packed outside it, and bare black ice where the wind has had it all.
#include "res://assets/arena/evening/common.gdshaderinc"
#include "res://assets/arena/ring_mask.gdshaderinc"
uniform sampler2D snow_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D footing_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_tex : filter_linear_mipmap_anisotropic, repeat_enable; // cracks, cloud, grain
uniform sampler2D sky_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun = vec3(-0.4803, 0.4226, 0.7686);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

vec3 sky_at(vec3 way, float soft) {
	way.y = abs(way.y) + 0.01;
	way = normalize(way);
	vec3 c = textureLod(sky_tex, vec2(atan(way.x, -way.z) / TAU + 0.5, min(acos(way.y) / PI * 2.0, 0.99)), soft).rgb;
	return c * c * 3.2;
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	vec3 from = normalize(world - CAMERA_POSITION_WORLD);
	float room = inside(p);
	float in_ring = smoothstep(-0.3, 0.3, room);
	mat2 r = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float m = texture(macro_tex, p * 0.019).r;
	float m2 = texture(macro_tex, r * p * 0.07).r;
	vec3 one = texture(footing_tex, p / 5.0).rgb;
	vec3 two = texture(footing_tex, r * p / 6.7).rgb;

	// Ridges left by the roller, in passes five metres wide, trodden out where horses go.
	float pass = p.y / 5.0 + sin(p.x * 0.045) * 0.10;
	float seam = abs(fract(pass) - 0.5) * 10.0; // metres from the middle of a pass, doubled
	float line = p.y + sin(p.x * 0.045) * 0.5;
	float fine = 1.0 - smoothstep(0.02, 0.09, fwidth(line));
	float busy = clamp(trodden(p) * 1.4 + smoothstep(0.47, 0.62, m2) * 0.85, 0.0, 1.0) * in_ring;
	float people = (1.0 - in_ring) * smoothstep(9.0, 2.0, -room) * 0.8;
	float churn = max(busy, people);
	float ridge = cos(line * TAU / 0.11);
	vec2 bend = vec2(0.0, ridge * 0.42 * fine) * in_ring * (1.0 - churn) * smoothstep(0.0, 0.5, 4.75 - seam);
	bend += vec2(0.0, 0.5) * in_ring * (1.0 - churn) * smoothstep(4.80, 5.0, seam) * fine;
	bend += (one.rg - 0.5) * churn * 1.7 + (two.rg - 0.5) * churn * 0.9;
	vec2 packed = texture(snow_tex, p / 3.7).rg * 2.0 - 1.0;
	vec2 drift = texture(snow_tex, r * p / 19.0).rg * 2.0 - 1.0;
	bend += (packed * 0.6 + drift * 0.9) * (1.0 - in_ring) + packed * 0.12;

	float height = mix(0.5, one.b, churn);
	vec3 snow = vec3(0.86, 0.885, 0.93) * (0.90 + 0.20 * height) * mix(1.0, 0.94, churn);
	// Straw and dung trodden in by the way round, never quite white.
	snow *= mix(vec3(1.0), vec3(0.93, 0.89, 0.80), smoothstep(0.58, 0.72, texture(macro_tex, p * 0.11).r) * churn * 0.8);

	// Bare ice.
	float blown = texture(macro_tex, vec2(p.x * 0.006, p.y * 0.013) + 0.37).r + (m2 - 0.5) * 0.35 + (texture(macro_tex, p * 0.23).r - 0.5) * 0.12;
	float bare = smoothstep(0.545, 0.60, blown) * smoothstep(-5.0, -10.0, room);
	vec3 crack = texture(ice_tex, p / 9.0).rgb;
	vec3 body = mix(vec3(0.018, 0.050, 0.062), vec3(0.10, 0.19, 0.21), crack.g * 0.75);
	body = mix(body, vec3(0.55, 0.64, 0.68), max(crack.r, texture(ice_tex, r * p / 23.0).r * 0.7) * 0.8);
	vec3 up = normalize(vec3(-packed.x * 0.02, 1.0, packed.y * 0.02));
	float mirror = 0.03 + 0.75 * pow(1.0 - clamp(dot(-from, up), 0.0, 1.0), 4.0);
	vec3 way = reflect(from, up);
	ALBEDO = mix(snow, body * (1.0 - mirror), bare);
	EMISSION = (sky_at(way, 2.0) * mirror + vec3(1.0, 0.92, 0.80) * pow(max(dot(way, to_sun), 0.0), 260.0) * 5.0 * mirror * 4.0) * bare;
	// Crystals that catch the sun as the camera passes.
	vec2 grain = floor(p * 55.0);
	float pick = fract(sin(dot(grain, vec2(12.9898, 78.233))) * 43758.5453);
	float glint = step(0.9965, pick) * smoothstep(0.75, 1.0, sin(pick * 900.0 + dot(from, vec3(170.0, 90.0, 140.0)))) * smoothstep(16.0, 5.0, far);
	EMISSION += vec3(1.5, 1.45, 1.35) * glint * (1.0 - bare);
	ROUGHNESS = 1.0;
	NORMAL_MAP = vec3(bend * (1.0 - bare) * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = mix(1.0, 0.35, smoothstep(6.0, 45.0, far));
	// The far shore.
	float away = smoothstep(150.0, 400.0, length(p));
	ALBEDO = mix(ALBEDO, vec3(0.86, 0.885, 0.93), away);
}

void light() {
	float n = dot(NORMAL, LIGHT);
	// Light goes some way into snow, so its shaded side is never dead.
	float lit = max(n, 0.0) * 0.86 + smoothstep(-0.5, 0.9, n) * 0.14;
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
