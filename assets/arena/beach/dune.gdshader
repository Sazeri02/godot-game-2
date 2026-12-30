shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ribs_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	float m = texture(macro_tex, p * 0.05).r;
	vec3 sand = mix(texture(sand_tex, p / 3.1).rgb, texture(sand_tex, p.yx / 4.3).rgb, 0.5) * vec3(1.42, 1.42, 1.50);
	// Roots and litter darken the sand where the grass is thick.
	float grown = smoothstep(1.1, 2.6, world.y + (m - 0.5) * 3.0);
	ALBEDO = mix(sand, sand * vec3(0.50, 0.55, 0.42), grown * 0.8) * (0.85 + 0.3 * m);
	NORMAL_MAP = vec3((texture(ribs_tex, p / 2.3).rg * 2.0 - 1.0) * 0.4 + 0.5, 1.0);
	ROUGHNESS = 1.0;
}
