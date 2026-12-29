shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.075, 0.075, 0.055);
uniform float clear = 0.86;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = world.xz * vec2(0.35, 0.8) + vec2(TIME * 0.35, 0.0);
	vec2 b = world.xz * vec2(0.9, 1.7) - vec2(-TIME * 0.5, TIME * 0.12);
	float h = texture(macro_tex, a).r + 0.6 * texture(macro_tex, b).r;
	vec3 n = normalize(vec3(-dFdx(h) * 6.0, -dFdy(h) * 6.0, 1.0));
	NORMAL = normalize(NORMAL + vec3(n.xy, 0.0) * 0.6);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = deep + vec3(0.10) * smoothstep(1.02, 1.12, h);
	ROUGHNESS = 0.16;
	SPECULAR = 0.35;
	EMISSION = vec3(0.42, 0.46, 0.50) * edge * 0.5;
	ALPHA = mix(clear, 1.0, edge);
}
