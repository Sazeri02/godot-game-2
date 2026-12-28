shader_type spatial;
render_mode unshaded, cull_back;
// Material colour multiplied by light that was rendered offline (second UV set).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 albedo : source_color = vec3(1.0);
uniform sampler2D light_tex : source_color, filter_linear_mipmap;
uniform float white = 2.4;

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * albedo * texture(light_tex, UV2).rgb * white;
}
