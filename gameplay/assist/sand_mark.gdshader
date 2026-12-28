shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
// A raked mark on the sand: soft edges, broken up by the grain, lit like the ground around it.

uniform vec4 tint : source_color = vec4(0.93, 0.9, 0.82, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.6;
// 0 is a solid bar, 1 is only the outline.
uniform float hollow : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(2.0, 0.3);

varying vec2 ground;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 edge = (0.5 - abs(UV - 0.5)) * size;
	float inside = min(edge.x, edge.y);
	float body = smoothstep(0.0, 0.06, inside);
	float line = body * (1.0 - smoothstep(0.07, 0.13, inside));
	float broken = 0.72 + 0.28 * grain(ground * 24.0);
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	ALPHA = mix(body, max(line, body * 0.16), hollow) * broken * strength;
}
