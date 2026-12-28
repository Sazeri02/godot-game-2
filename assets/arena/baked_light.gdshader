shader_type spatial;
render_mode unshaded, cull_back;
// Material colour multiplied by light that was rendered offline (second UV set).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 albedo : source_color = vec3(1.0);
uniform sampler2D light_tex : source_color, filter_linear_mipmap;
uniform float white = 2.4;
uniform float grey = 0.0; // takes the stain colours out of the material
uniform float steady = 0.0; // thin poles have too little room in the light picture: give them even light
const vec3 EVEN = vec3(0.62, 0.60, 0.56);

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	a = mix(a, vec3(dot(a, vec3(0.3, 0.59, 0.11))), grey) * albedo;
	ALBEDO = a * mix(texture(light_tex, UV2).rgb * white, EVEN, steady);
}
