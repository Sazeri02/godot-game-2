shader_type sky;
// 8-bit panorama stored as sqrt(radiance / 3.2), upper half only.
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform vec3 ground : source_color = vec3(0.50, 0.42, 0.32);

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5, min(acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI * 2.0, 0.994));
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	c = c * c * 3.2;
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(c, ground, smoothstep(0.02, -0.04, EYEDIR.y));
	} else {
		COLOR = mix(c * 0.80, vec3(1.05, 0.80, 0.56), exp(-max(EYEDIR.y, 0.0) * 9.0) * 0.45);
	}
}
