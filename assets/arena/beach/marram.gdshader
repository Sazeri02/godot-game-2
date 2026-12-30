shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, depth_prepass_alpha;
// Marram grass on the dunes, leaning off the wind, with the sun coming through it.
uniform sampler2D tufts : source_color, filter_linear_mipmap, repeat_disable;
varying flat float which;
varying flat float tone;
varying float high;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	high = 1.0 - UV.y;
	float gust = sin(TIME * 1.3 + root.x * 0.21 + root.z * 0.3) * 0.5 + sin(TIME * 3.7 + root.x * 1.7) * 0.18;
	VERTEX.x += high * high * (0.16 + 0.09 * gust);
	VERTEX.z += high * high * 0.05 * gust;
	which = floor(fract(root.x * 7.31 + root.z * 3.17) * 4.0);
	tone = fract(root.x * 1.7 + root.z * 5.3);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 c = texture(tufts, vec2((UV.x + which) / 4.0, UV.y));
	ALBEDO = c.rgb * mix(vec3(0.72, 0.80, 0.82), vec3(1.05, 0.98, 0.95), tone) * (0.5 + 0.7 * high);
	ALPHA = c.a;
	BACKLIGHT = c.rgb * high * 0.55;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
