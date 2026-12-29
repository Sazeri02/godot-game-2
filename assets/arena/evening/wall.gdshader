shader_type spatial;
render_mode unshaded, cull_disabled;
// Material colour times the light worked out offline for this wall (second UV set, stored as light / 3.2).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 albedo : source_color = vec3(1.0);
uniform sampler2D light_tex : filter_linear_mipmap;
uniform vec3 strength = vec3(1.0);
uniform vec3 least = vec3(0.20, 0.25, 0.30);
uniform vec3 glow = vec3(0.0);
uniform float weathered = 0.0; // pulls loud brick and stone toward one worn colour

void fragment() {
	// Even the darkest corner sees some sky.
	vec3 light = max(pow(texture(light_tex, UV2).rgb, vec3(2.2)) * 3.2, least) * strength;
	light = mix(vec3(dot(light, vec3(0.3, 0.5, 0.2))), light, 0.55);
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 whole = textureLod(albedo_tex, UV, 5.0).rgb;
	c = mix(c, whole, weathered);
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 1.0 - 0.6 * weathered);
	ALBEDO = c * albedo * light + glow;
}
