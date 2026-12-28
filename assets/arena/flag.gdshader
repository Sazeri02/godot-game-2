shader_type spatial;
render_mode cull_disabled;
// Cloth flag: the hoist (UV.x = 0) stays on the pole.
varying vec3 tone;

void vertex() {
	float phase = float(INSTANCE_ID) * 1.7;
	float w = UV.x;
	float a = sin(w * 7.0 - TIME * 5.2 + phase) + 0.45 * sin(w * 13.0 - TIME * 8.3 + UV.y * 2.0 + phase);
	VERTEX.z += a * 0.10 * w;
	VERTEX.y -= 0.10 * w * w + 0.02 * a * w;
	NORMAL = normalize(vec3(-cos(w * 7.0 - TIME * 5.2 + phase) * 0.45 * w, 0.0, 1.0));
	tone = COLOR.rgb;
}

void fragment() {
	float band = step(0.36, UV.y) * step(UV.y, 0.64);
	ALBEDO = mix(tone, vec3(0.72, 0.70, 0.64), band);
	ROUGHNESS = 0.85;
	BACKLIGHT = ALBEDO * 0.35;
}
