shader_type spatial;
render_mode unshaded;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.10, 0.13, 0.12);
uniform vec3 sky : source_color = vec3(0.62, 0.70, 0.80);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float a = texture(macro_tex, p * 0.55 + vec2(TIME * 0.05, TIME * 0.03)).r;
	float b = texture(macro_tex, p * 0.8 - vec2(TIME * 0.04, -TIME * 0.06)).r;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	float glance = pow(1.0 - clamp(view.y + (a - b) * 0.9, 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, sky, clamp(glance + smoothstep(0.10, 0.22, a - b) * 0.35, 0.0, 1.0));
}
