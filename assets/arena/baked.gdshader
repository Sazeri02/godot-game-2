shader_type spatial;
render_mode unshaded, cull_back;
// Surface whose colour and light were rendered offline into one picture.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform float white = 1.6;

void fragment() {
	ALBEDO = texture(picture, UV).rgb * white;
}
