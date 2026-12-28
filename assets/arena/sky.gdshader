shader_type sky;
// 8-bit panorama stored as sqrt(radiance / 4), so clouds near the sun keep detail.
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform float turn = 0.0;
uniform float energy = 1.0;
uniform float backdrop = 1.15; // the visible sky, without changing the light it gives
uniform vec3 haze : source_color = vec3(0.62, 0.55, 0.47);

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5 + turn, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	// The file holds only the half above the horizon.
	uv.y = min(uv.y * 2.0, 0.994);
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	c = c * c * 4.0 * energy;
	c = mix(c, haze * energy, smoothstep(0.03, -0.03, EYEDIR.y));
	vec3 seen = c / (1.0 + max(c.r, max(c.g, c.b)) * 0.30); // keep colour near the sun
	COLOR = AT_CUBEMAP_PASS ? c : mix(seen, vec3(dot(seen, vec3(0.33))), 0.10) * backdrop + vec3(0.050, 0.055, 0.065);
}
