shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Material colour times the light worked out offline (second UV set, stored as light / 3.2).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 albedo : source_color = vec3(1.0);
uniform sampler2D light_tex : filter_linear_mipmap;
uniform vec3 strength = vec3(1.0);
uniform vec3 least = vec3(0.05);
uniform float sway = 0.0;

void vertex() {
	VERTEX.z += sin(TIME * 1.3 + VERTEX.x * 1.7 + VERTEX.y * 1.1) * 0.045 * sway * step(VERTEX.y, 14.0);
}

void fragment() {
	vec3 light = max(pow(texture(light_tex, UV2).rgb, vec3(2.2)) * 3.2, least);
	ALBEDO = texture(albedo_tex, UV).rgb * albedo * light * strength;
}
