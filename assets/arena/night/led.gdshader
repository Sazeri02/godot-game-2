shader_type spatial;
render_mode unshaded, cull_back;
// LED boards: sponsors slide past, and gold waves run round the ring when the crowd cheers. UV.x counts panels of 8 m.
uniform sampler2D names : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cheer = 0.0;
uniform float level = 1.25;
const vec3 BACK[5] = vec3[](vec3(0.012, 0.035, 0.17), vec3(0.20, 0.012, 0.03), vec3(0.008, 0.08, 0.17), vec3(0.008, 0.10, 0.06), vec3(0.10, 0.065, 0.02));
const vec3 INK[5] = vec3[](vec3(1.0, 0.70, 0.30), vec3(1.0, 0.86, 0.66), vec3(0.72, 0.90, 1.0), vec3(0.95, 0.90, 0.72), vec3(1.0, 0.66, 0.26));

void fragment() {
	float u = UV.x + TIME * 0.045;
	float panel = floor(u);
	int row = int(mod(panel, 5.0));
	vec2 at = vec2(fract(u), clamp(UV.y, 0.02, 0.98));
	float ink = textureGrad(names, vec2(at.x, (float(row) + at.y) / 6.0), dFdx(UV) / vec2(1.0, 6.0), dFdy(UV) / vec2(1.0, 6.0)).r;
	vec3 c = mix(BACK[row] * (0.75 + 0.5 * at.y), INK[row], ink);
	float edge = smoothstep(0.0, 0.004, min(at.x, 1.0 - at.x));
	c *= edge;
	float wave = pow(0.5 + 0.5 * sin(UV.x * 5.0 - TIME * 7.0), 3.0);
	float win = textureGrad(names, vec2(at.x, (5.0 + at.y) / 6.0), dFdx(UV) / vec2(1.0, 6.0), dFdy(UV) / vec2(1.0, 6.0)).r;
	c = mix(c, mix(vec3(0.42, 0.20, 0.03) * (0.25 + wave), vec3(1.0, 0.93, 0.78), win), cheer);
	// Diodes show up close and blend together farther off.
	vec2 dots = abs(fract(UV * vec2(500.0, 56.0)) - 0.5);
	float near = 1.0 - smoothstep(0.15, 0.5, max(fwidth(UV.x) * 500.0, fwidth(UV.y) * 56.0));
	c *= mix(1.0, 1.55 * (1.0 - smoothstep(0.18, 0.5, length(dots))), near * 0.7);
	ALBEDO = c * level;
}
