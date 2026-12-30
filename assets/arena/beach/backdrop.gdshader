shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The bay, from the photograph the sky came from, at the sharpness the sky picture can't hold.
uniform sampler2D photo : filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 c = texture(photo, UV).rgb;
	ALBEDO = c * c * 3.2;
	ALPHA = smoothstep(0.0, 0.12, UV.y);
}
