shader_type spatial;
render_mode unshaded;
// Cobbles in the court, grass beyond it. Light comes from the offline picture.
uniform sampler2D cobble_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : filter_linear_mipmap, repeat_disable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float m = texture(macro_tex, p * 0.06).r;
	vec3 stone = texture(cobble_tex, p / 2.6).rgb * (0.75 + 0.5 * m);
	// Sand carried out on hooves and boots.
	float out_of = max(abs(p.x) - 25.0, abs(p.y) - 18.0);
	stone = mix(stone, vec3(0.42, 0.33, 0.22), smoothstep(1.8, 0.0, out_of + (m - 0.5) * 3.0) * 0.6);
	vec3 grass = texture(grass_tex, p * 0.5).rgb * vec3(0.36, 0.38, 0.26);
	float lawn = max(smoothstep(24.6, 25.4, p.y + (m - 0.5) * 2.0), smoothstep(44.0, 45.0, max(abs(p.x), abs(p.y))));
	ALBEDO = mix(stone, grass, lawn) * max(pow(texture(light_tex, p / vec2(120.0, 100.0) + 0.5).rgb, vec3(2.2)) * 3.2, vec3(0.30, 0.33, 0.38));
}
