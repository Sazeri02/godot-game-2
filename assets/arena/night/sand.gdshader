shader_type spatial;
render_mode diffuse_burley;
// Harrowed sand under floodlights: fine grooves, ridden-in lines, damp patches, and the glow of the LED boards at its edge.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec3 tint : source_color = vec3(0.60, 0.548, 0.480);
uniform float ring = 1.0; // 0 for the plain floor outside the boards
uniform float cheer = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	mat2 r = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83));
	float m = texture(macro_tex, p * 0.023).r;
	float m2 = texture(macro_tex, p * 0.12).r;
	float pick = smoothstep(0.42, 0.58, m2);
	vec3 a = mix(texture(albedo_tex, p * 0.5).rgb, texture(albedo_tex, r * p * 0.31).rgb, pick);
	vec3 n = mix(texture(normal_tex, p * 0.5).rgb, texture(normal_tex, r * p * 0.31).rgb, pick);
	a = mix(vec3(dot(a, vec3(0.3, 0.59, 0.11))), a, 0.6) * tint;
	// The harrow goes up and down the ring in 3.2 m passes, bending a little as a tractor does.
	float drift = (m - 0.5) * 0.5 + sin(p.x * 0.07) * 0.12;
	float pass = (p.y + drift) / 3.2;
	float lane = abs(fract(pass) - 0.5) * 2.0;
	float turn = mod(floor(pass), 2.0) * 2.0 - 1.0;
	float wear = texture(wear_tex, p / vec2(80.0, 60.0) + 0.5).r;
	wear = smoothstep(0.12, 0.7, wear + (m2 - 0.5) * 0.6) * ring;
	float groove = sin((p.y + drift) * 105.0 + (m2 - 0.5) * 9.0);
	float fine = (1.0 - smoothstep(3.0, 11.0, far)) * (1.0 - wear * 0.85) * ring;
	a *= 1.0 + groove * 0.04 * fine;
	a *= 1.0 + ring * (turn * 0.035 - smoothstep(0.93, 1.0, lane) * 0.07) * (1.0 - wear * 0.6);
	a *= 1.0 + (m - 0.5) * 0.34 + (m2 - 0.5) * 0.22;
	// Pools where the lamps overlap.
	a *= 0.90 + 0.30 * sin(p.x * 0.24 + 0.6) * sin(p.y * 0.21) + 0.05 * sin(p.x * 0.45 + p.y * 0.3);
	// The masts aim at the middle, so the light falls off toward the boards.
	a *= mix(1.12, 0.62, smoothstep(0.25, 1.05, length(p / vec2(40.0, 30.0)) * 0.82 + (m - 0.5) * 0.3));
	// Quartz grains catch a lamp now and then.
	float grain = fract(sin(dot(floor(p * 90.0), vec2(12.9898, 78.233))) * 43758.5453);
	a += vec3(0.9, 0.95, 1.0) * step(0.9972, grain) * (1.0 - smoothstep(4.0, 15.0, far)) * 0.6;
	// Hooves push up darker, damper sand along the lines everybody rides.
	float churn = texture(macro_tex, p * 0.9).r;
	a *= mix(1.0, 0.76 + 0.28 * smoothstep(0.25, 0.75, churn), wear);
	vec2 gap = vec2(40.0, 30.0) - abs(p);
	vec2 near = exp(-max(gap, 0.0) / 0.9);
	vec3 glow = mix(vec3(0.05, 0.10, 0.22), vec3(0.90, 0.46, 0.10), cheer) * (near.x + near.y) * ring;
	ALBEDO = a;
	EMISSION = a * glow * 0.8;
	ROUGHNESS = mix(0.84, 0.62, smoothstep(0.5, 0.75, m));
	SPECULAR = 0.36;
	n.y += groove * 0.09 * fine;
	n.xy = mix(n.xy, vec2(0.5) + (vec2(texture(macro_tex, p * 0.9 + vec2(0.012, 0.0)).r, texture(macro_tex, p * 0.9 + vec2(0.0, 0.012)).r) - churn) * 3.0, wear * 0.45);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(0.4, 1.15, 1.0 - smoothstep(10.0, 50.0, far));
}
