shader_type spatial;
render_mode diffuse_burley;
// The country. COLOR says what the ground is: plough, stubble, leaves, mud. UV2.x: stones.
uniform sampler2DArray ground : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform float half_width = 36.0;
varying vec3 world;
varying vec4 kinds;
varying float stones;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kinds = COLOR;
	stones = UV2.x;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 4375.85); }

vec3 grain(vec2 p, float layer, float tile, float pick) {
	return mix(texture(ground, vec3(p * tile, layer)).rgb, texture(ground, vec3(mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * p * tile * 0.57, layer)).rgb, pick);
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	float big = texture(macro_tex, p * 0.009).r;
	float mid = texture(macro_tex, p * 0.063).r;
	float small = texture(macro_tex, p * 0.37).r;
	float pick = smoothstep(0.42, 0.58, mid);
	vec3 turf = grain(p, 0.0, 0.42, pick);
	// Grazed short here, rank and yellow there, and never one green for long.
	turf = mix(turf, dot(turf, vec3(0.3, 0.6, 0.1)) * vec3(1.34, 1.16, 0.74), smoothstep(0.40, 0.72, big * 0.6 + mid * 0.4) * 0.75);
	turf *= 0.72 + 0.6 * big + 0.35 * (small - 0.5);
	vec3 c = turf;
	float layer = 0.0;
	float rough = (small - 0.5) * 0.9 + (mid - 0.5) * 0.7;
	float plough = smoothstep(0.38, 0.62, kinds.r + rough * 0.5);
	float stubble = smoothstep(0.35, 0.65, kinds.g + rough * 0.5);
	float leaves = smoothstep(0.25, 0.75, kinds.b + rough * 0.8);
	float mud = smoothstep(0.30, 0.70, kinds.a + rough * 0.75);
	float stone = smoothstep(0.35, 0.65, stones + rough * 0.6);
	if (plough > 0.01) {
		vec3 e = grain(p, 1.0, 0.30, pick);
		// Furrows run across the hill, and across the way you are going.
		float furrow = sin(p.y * 7.0 + p.x * 0.35 + mid * 3.0);
		e *= 1.0 + 0.19 * furrow * (1.0 - smoothstep(25.0, 80.0, far));
		c = mix(c, e, plough);
		layer = plough > 0.5 ? 1.0 : layer;
	}
	if (stubble > 0.01) {
		vec3 e = grain(p, 2.0, 0.5, pick) * (0.86 + 0.24 * smoothstep(-0.3, 0.3, sin(p.x * 4.2 + mid * 2.0)));
		c = mix(c, mix(e, turf, 0.18 + 0.3 * smoothstep(0.5, 0.7, mid)), stubble);
		layer = stubble > 0.5 ? 2.0 : layer;
	}
	if (leaves > 0.01) {
		vec3 e = grain(p, 3.0, 0.36, pick);
		e = mix(vec3(dot(e, vec3(0.33))), e, 0.72);
		c = mix(c, e, leaves);
		layer = leaves > 0.5 ? 3.0 : layer;
	}
	if (stone > 0.01) {
		c = mix(c, grain(p, 5.0, 0.4, pick), stone);
		layer = stone > 0.5 ? 5.0 : layer;
	}
	if (mud > 0.01) {
		c = mix(c, grain(p, 4.0, 0.45, pick) * 1.1, mud * 0.92);
		layer = mud > 0.5 ? 4.0 : layer;
	}
	// Other people's fields beyond the thorn.
	float out_there = smoothstep(half_width + 4.0, half_width + 10.0, abs(p.x));
	if (out_there > 0.0) {
		vec2 q = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * p / vec2(150.0, 115.0);
		vec2 cell = floor(q);
		float which = hash(cell);
		vec3 field = turf;
		field = which < 0.22 ? vec3(0.21, 0.155, 0.115) * (0.8 + 0.4 * small) : (which < 0.42 ? vec3(0.36, 0.30, 0.17) * (0.85 + 0.3 * mid) : turf * mix(vec3(0.8, 0.95, 0.75), vec3(1.25, 1.15, 0.85), hash(cell + 7.0)));
		vec2 edge = min(fract(q), 1.0 - fract(q)) * vec2(150.0, 115.0);
		float hedge = 1.0 - smoothstep(1.2, 2.6, min(edge.x, edge.y));
		field = mix(field, vec3(0.055, 0.058, 0.032), hedge);
		c = mix(c, field, out_there);
	}
	// Under the trees only flecks of sun reach the ground.
	float fleck = smoothstep(0.50, 0.62, texture(macro_tex, p * vec2(0.16, 0.10)).r * 0.6 + small * 0.4);
	ALBEDO = c * mix(1.0, mix(0.42, 1.15, fleck), leaves);
	float wet = mud * smoothstep(0.55, 0.40, small);
	ROUGHNESS = mix(0.95, 0.80, wet);
	SPECULAR = mix(0.06, 0.12, wet);
	NORMAL_MAP = mix(texture(bumps, vec3(p * 0.42, layer)).rgb, vec3(0.5, 0.5, 1.0), wet * 0.4);
	NORMAL_MAP_DEPTH = 1.1 * (1.0 - smoothstep(10.0, 55.0, far));
}
