shader_type spatial;
render_mode unshaded, cull_disabled;
// Material colour times the light worked out offline for this wall (second UV set, stored as light / 3.2).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 albedo : source_color = vec3(1.0);
uniform sampler2D light_tex : filter_linear_mipmap;
uniform vec3 strength = vec3(1.0);
uniform vec3 least = vec3(0.20, 0.25, 0.30);
uniform vec3 glow = vec3(0.0);

void fragment() {
	// Even the darkest corner sees some sky.
	vec3 light = max(pow(texture(light_tex, UV2).rgb, vec3(2.2)) * 3.2, least) * strength;
	ALBEDO = texture(albedo_tex, UV).rgb * albedo * light + glow;
}
