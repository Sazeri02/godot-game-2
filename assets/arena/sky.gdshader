shader_type sky;
// 8-bit panorama stored as sqrt(radiance / 3.2), so clouds near the sun keep detail.
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform float energy = 1.0; // light given to the scene
uniform float backdrop = 1.7; // brightness of the visible sky
uniform vec3 haze : source_color = vec3(0.86, 0.80, 0.70);
uniform vec3 ground : source_color = vec3(0.30, 0.34, 0.18);

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	// The file holds only the half above the horizon.
	uv.y = min(uv.y * 2.0, 0.994);
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	c = c * c * 3.2;
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(c, ground, smoothstep(0.02, -0.04, EYEDIR.y)) * energy;
	} else {
		c *= backdrop;
		float grey = dot(c, vec3(0.25, 0.60, 0.15));
		c = mix(vec3(grey), c, 0.58) * vec3(1.02, 1.01, 0.98) + vec3(0.05, 0.06, 0.07);
		float low = exp(-max(EYEDIR.y, 0.0) * 7.0);
		COLOR = mix(c, haze, low * 0.62);
	}
}
