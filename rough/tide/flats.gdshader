shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Sand with the sea coming over it. Dry on the banks, ribbed and shining lower down.
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ribs_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_tex : filter_linear_mipmap, repeat_enable;
uniform float level;
uniform float highest; // how far up the water has been
uniform vec3 to_sun;
varying vec3 world;

vec3 sky_at(vec3 way, float soft) {
	way.y = abs(way.y) + 0.012;
	way = normalize(way);
	vec3 c = textureLod(sky_tex, vec2(atan(way.x, -way.z) / TAU + 0.5, min(acos(way.y) / PI * 2.0, 0.985)), soft).rgb;
	return c * c * 3.2;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	mat2 r = mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96));
	float m = texture(macro_tex, p * 0.017).r;
	float m2 = texture(macro_tex, p * vec2(0.045, 0.09) + 0.3).r;
	vec3 sand = mix(texture(sand_tex, p / 3.1).rgb, texture(sand_tex, r * p / 4.3).rgb, smoothstep(0.42, 0.58, m));
	float high = world.y - level;
	float wet = smoothstep(0.55, 0.05, high + (m2 - 0.5) * 0.7);
	float dune = smoothstep(1.3, 2.0, world.y + (m - 0.5));
	float pool = smoothstep(0.50, 0.38, m2) * smoothstep(0.9, 0.2, high) * (1.0 - dune);
	float ribbed = smoothstep(0.66, 0.42, m) * (1.0 - dune);
	vec3 rib = texture(ribs_tex, r * p / 1.7).xyz * 2.0 - 1.0;
	vec3 rib2 = texture(ribs_tex, p / 7.3).xyz * 2.0 - 1.0;
	vec2 bend = rib.xy * mix(0.10, 0.36, ribbed) * (1.0 - pool * 0.8) + rib2.xy * 0.12;
	vec3 c = sand * vec3(1.40, 1.38, 1.42) * mix(0.86, 1.08, m2);
	c = mix(c, vec3(0.115, 0.125, 0.045) * (0.6 + 0.9 * m2), dune * smoothstep(0.42, 0.60, texture(macro_tex, p * 0.16).r) * 0.75);
	c *= mix(1.0, 0.55, max(wet, pool));
	vec3 from = normalize(world - CAMERA_POSITION_WORLD);
	vec3 up = normalize(vec3(-bend.x * mix(0.10, 0.02, pool), 1.0, bend.y * mix(0.10, 0.02, pool)));
	float glance = 1.0 - clamp(dot(-from, up), 0.0, 1.0);
	float holds = max(wet * 0.65, pool);
	float mirror = (0.03 + 0.97 * pow(glance, 4.0)) * holds;
	vec3 way = reflect(from, up);
	float far = length(VERTEX);
	ALBEDO = c * (1.0 - mirror);
	EMISSION = sky_at(way, 2.5) * mirror + vec3(1.0, 0.62, 0.30) * pow(max(dot(normalize(way), to_sun), 0.0), 220.0) * 3.0 * mirror;
	ROUGHNESS = 1.0;
	NORMAL_MAP = vec3(bend * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0 / (1.0 + far * 0.03);
}
