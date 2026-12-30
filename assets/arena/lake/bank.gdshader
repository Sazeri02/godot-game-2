shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// The snow the plough threw up round the ring.
uniform sampler2D snow_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	ALBEDO = vec3(0.86, 0.885, 0.93) * (0.72 + 0.28 * COLOR.r);
	NORMAL_MAP = vec3((texture(snow_tex, UV / 1.9).rg * 2.0 - 1.0) * 0.9 + (texture(snow_tex, UV.yx / 0.7).rg * 2.0 - 1.0) * 0.6, 0.0) * 0.5 + 0.5;
	ROUGHNESS = 1.0;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (max(n, 0.0) * 0.86 + smoothstep(-0.5, 0.9, n) * 0.14) * ATTENUATION * LIGHT_COLOR / PI;
}
