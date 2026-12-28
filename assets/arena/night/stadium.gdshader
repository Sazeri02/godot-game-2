shader_type spatial;
render_mode unshaded, cull_disabled;
// Colour and light rendered offline together, stored in the vertices as sqrt(radiance / 4).
uniform float gain = 2.6;
varying vec3 stored;

void vertex() {
	stored = COLOR.rgb;
}

void fragment() {
	// A little grain hides the steps that 8-bit colour leaves in dark, smooth surfaces.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	vec3 c = max(stored + grain / 200.0, 0.0);
	ALBEDO = min(c * c * 4.0 * gain, vec3(4.0));
}
