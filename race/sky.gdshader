shader_type sky;
// Fog with the sun behind it. The file holds the half above the horizon as sqrt(radiance / 3.2).
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform float turn = 0.0;
uniform vec3 haze : source_color = vec3(0.75, 0.77, 0.78);

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5 + turn, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	uv.y = min(uv.y * 2.0, 0.994);
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	c = c * c * 3.2;
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(vec3(grey), c, 0.75);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(c, vec3(0.22, 0.21, 0.13), smoothstep(0.02, -0.04, EYEDIR.y));
	} else {
		// The eye shuts down for the sun: the disc stays, the glare round it folds back.
		c = c / (1.0 + 0.62 * dot(c, vec3(0.33))) * vec3(0.93, 0.97, 1.05);
		COLOR = mix(c * 1.12 + 0.04, haze, exp(-max(EYEDIR.y, 0.0) * 9.0) * 0.8);
	}
}
