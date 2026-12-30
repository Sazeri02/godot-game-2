shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;
// Small surf: each wave rises out of flat water, steepens, spills along its length and runs in white.
#include "tide.gdshaderinc"
uniform sampler2D ripple_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sky_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun = vec3(-0.272, 0.072, -0.960);
uniform vec3 sun_colour = vec3(1.0, 0.62, 0.30);
varying vec3 world;
varying vec3 up;
varying float crest;
varying float white;
varying float front;

const float BETWEEN = 15.0;

// height, whiteness, how far in front of the crest (-1..1)
vec3 wave(vec2 p) {
	float bow = (textureLod(foam_tex, vec2(p.x / 150.0, 0.21), 2.0).b - 0.5) * 16.0 + (textureLod(foam_tex, vec2(p.x / 47.0, 0.61), 1.0).b - 0.5) * 4.0;
	float s = (p.y + bow) / BETWEEN - TIME * 0.155;
	float id = floor(s);
	float f = fract(s) - 0.5;
	float some = textureLod(foam_tex, vec2(p.x / 58.0 + id * 0.37, id * 0.173), 1.0).b;
	float at = p.y + bow * 0.3; // how far in this wave is
	float grown = smoothstep(-96.0, -58.0, at) * smoothstep(-19.0, -33.0, at);
	float breaking = smoothstep(-62.0, -40.0, at + (some - 0.5) * 60.0);
	float height = grown * (0.35 + 0.95 * some) * mix(1.0, 0.62, breaking);
	float lean = f > 0.0 ? 13.0 + 10.0 * grown : 5.0;
	float shape = exp(-abs(f) * lean) * (1.0 - exp(-abs(f) * lean * 4.0) * 0.12);
	return vec3(height * shape, breaking * smoothstep(-0.24, 0.0, f) * smoothstep(0.16, 0.05, f), f);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 here = wave(world.xz);
	float dx = wave(world.xz + vec2(0.8, 0.0)).x - here.x;
	float dz = wave(world.xz + vec2(0.0, 0.35)).x - here.x;
	up = normalize(vec3(-dx / 0.8, 1.0, -dz / 0.35));
	VERTEX.y += here.x;
	world.y += here.x;
	crest = here.x;
	white = here.y;
	front = here.z;
	NORMAL = up;
}

vec3 sky_at(vec3 way) {
	way.y = abs(way.y) + 0.012;
	way = normalize(way);
	vec3 c = textureLod(sky_tex, vec2(atan(way.x, -way.z) / TAU + 0.5, min(acos(way.y) / PI * 2.0, 0.985)), 2.0).rgb;
	return c * c * 3.2;
}

void fragment() {
	vec2 p = world.xz;
	vec3 from = normalize(world - CAMERA_POSITION_WORLD);
	vec2 flow = vec2(TIME * 0.02, TIME * 0.05);
	vec2 rip = (texture(ripple_tex, p / 3.3 + flow).rg - 0.5) + (texture(ripple_tex, p / 1.7 - flow.yx).rg - 0.5) * 0.7;
	vec3 n = normalize(up + vec3(-rip.x, 0.0, rip.y) * 0.26);
	float mirror = 0.03 + 0.97 * pow(1.0 - clamp(dot(-from, n), 0.0, 1.0), 4.5);
	vec3 way = reflect(from, n);
	vec3 glitter = sun_colour * pow(max(dot(way, to_sun), 0.0), 110.0) * 3.5;
	// Low sun behind a rising wave comes through it green.
	float through = smoothstep(0.10, 0.75, crest) * smoothstep(-0.05, 0.04, front) * max(dot(from, to_sun) * 0.6 + 0.5, 0.0);
	vec3 body = vec3(0.020, 0.050, 0.055) + vec3(0.06, 0.17, 0.13) * through;
	vec3 fo = texture(foam_tex, p / vec2(5.2, 3.4) + vec2(0.0, -TIME * 0.10)).rgb;
	float lace = texture(foam_tex, p / vec2(9.0, 7.0)).r;
	float foam = clamp(smoothstep(0.22, 0.62, white * (0.55 + fo.g)) + lace * 0.35 * smoothstep(-60.0, -34.0, p.y), 0.0, 1.0);
	float lit = 0.62 + 0.38 * fo.g;
	ALBEDO = mix(body, vec3(0.66, 0.67, 0.67) * lit, foam);
	EMISSION = (sky_at(way) * mirror + glitter * mirror * 1.6) * (1.0 - foam * 0.9) + sun_colour * foam * 0.16 * smoothstep(0.05, 0.6, crest);
	ROUGHNESS = 1.0;
	// Fades into the flat sea at its edges.
	ALPHA = smoothstep(0.004, 0.05, crest) * smoothstep(-100.0, -84.0, p.y);
}
