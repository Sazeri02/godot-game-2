shader_type spatial;
render_mode diffuse_burley;
// World-space ground, tiled at two scales so repeats do not show.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tile = 0.45;
uniform float normal_strength = 1.0;
uniform float macro_amount = 0.35;
uniform float saturation = 1.0;
uniform float harrow = 0.0; // raked lines, for sand
uniform float mown = 0.0; // light and dark mower stripes, for turf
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
	float fade = 1.0 - smoothstep(14.0, 60.0, length(VERTEX));
	float line = sin((p.y + sin(p.x * 0.11) * 0.7) * 34.0);
	n.y += line * harrow * 0.10 * fade * smoothstep(0.3, 0.6, m);
	a *= 1.0 + line * harrow * 0.035 * fade;
	a = mix(vec3(dot(a, vec3(0.3, 0.59, 0.11))), a, saturation) * tint;
	a *= 1.0 + (m - 0.5) * macro_amount * 2.0 + (m2 - 0.5) * macro_amount;
	a *= 1.0 + mown * sign(sin(p.x * 0.785)) * 0.10;
	ALBEDO = a;
	ROUGHNESS = 0.94;
	SPECULAR = 0.25;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = normal_strength * mix(0.35, 1.0, fade);
}
