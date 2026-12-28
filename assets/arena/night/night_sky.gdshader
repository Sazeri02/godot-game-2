shader_type sky;
// City skyline from the horizon to 40 degrees up, stored as sqrt(radiance / 1.6). Reflections see the stadium's lamps instead.
uniform sampler2D skyline : filter_linear, repeat_enable, hint_default_black;
uniform float backdrop = 1.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	float up = asin(clamp(EYEDIR.y, -1.0, 1.0));
	if (AT_CUBEMAP_PASS) {
		// Two rows of lamps along the roofs, a pale roof behind them, dim seats and lit sand.
		float row = abs(EYEDIR.z) > 0.001 ? EYEDIR.y / abs(EYEDIR.z) : 100.0;
		float along = abs(EYEDIR.x) / max(abs(EYEDIR.z), 0.001);
		float over = 1.0 - smoothstep(1.0, 1.3, along);
		vec3 c = vec3(0.020, 0.030, 0.060);
		c = mix(c, vec3(0.16, 0.17, 0.20), smoothstep(0.24, 0.30, row) * (1.0 - smoothstep(0.42, 0.46, row)) * over);
		c += vec3(9.0, 9.4, 10.0) * smoothstep(0.41, 0.44, row) * (1.0 - smoothstep(0.48, 0.52, row)) * over;
		c = mix(c, vec3(0.10, 0.09, 0.09), 1.0 - smoothstep(0.10, 0.20, EYEDIR.y));
		c = mix(c, vec3(0.52, 0.45, 0.37), smoothstep(0.0, -0.05, EYEDIR.y));
		COLOR = c;
	} else {
		vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5, 1.0 - clamp(up / radians(40.0), 0.004, 0.996));
		vec3 c = textureLod(skyline, uv, 0.0).rgb;
		c *= c * 1.6;
		c += mix(vec3(0.020, 0.026, 0.050), vec3(0.006, 0.012, 0.034), smoothstep(0.0, 0.9, up));
		vec2 grid = vec2(atan(EYEDIR.x, -EYEDIR.z) * cos(up), up) * 130.0;
		vec2 cell = floor(grid);
		float star = step(0.985, hash(cell)) * (1.0 - smoothstep(0.03, 0.16, length(fract(grid) - 0.5)));
		c += star * hash(cell + 7.0) * 0.5 * smoothstep(0.30, 0.75, up);
		// Streets, below the skyline picture.
		c = mix(c, vec3(0.016, 0.018, 0.030), smoothstep(0.004, -0.004, up));
		COLOR = c * backdrop;
	}
}
