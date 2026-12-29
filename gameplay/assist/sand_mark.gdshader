shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
// Chalk dust scuffed into the ground by hand: no outline, thin where the ground shows through, and
// lit like the ground around it.

uniform vec4 tint : source_color = vec4(0.93, 0.91, 0.85, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.6;
// How much of the ground the chalk covers.
uniform float cover : hint_range(0.0, 1.0) = 0.4;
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
	vec2 out_from = abs(UV - 0.5) * 2.0;
	float reach = pow(pow(out_from.x, 3.5) + pow(out_from.y, 2.2), 0.4);
	float patchy = 0.6 * grain(ground * 2.3) + 0.4 * grain(ground * 6.1);
	float body = smoothstep(0.0, 0.5, 1.0 - reach + (patchy - 0.5) * 0.45) * smoothstep(1.0, 0.86, max(out_from.x, out_from.y));
	// Dragged across the track with the side of a boot, then crumbled by the turf.
	vec2 along = (UV - 0.5) * size;
	float drag = 0.55 * grain(vec2(along.x * 2.2 + 7.0, along.y * 17.0) + ground * 0.4) + 0.45 * grain(ground * 34.0);
	float chalk = smoothstep(1.0 - cover - 0.28, 1.0 - cover + 0.28, drag * 0.7 + patchy * 0.3);
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	ALPHA = body * chalk * strength;
}
