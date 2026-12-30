shader_type spatial;
render_mode cull_disabled;
// Painted at the kitchen table: two colours and one shape.
uniform vec4 field : source_color;
uniform vec4 charge : source_color;
uniform int kind = 0;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.45);
	p.y *= 1.24;
	float on = 0.0;
	if (kind == 0) { on = step(abs(p.x), 0.10) + step(abs(p.y + 0.08), 0.10); }
	else if (kind == 1) { on = step(abs(p.y - abs(p.x) * 0.9), 0.11); }
	else if (kind == 2) { on = step(p.x, 0.0); }
	else if (kind == 3) { on = step(abs(p.x - p.y), 0.15); }
	else if (kind == 4) { on = mod(floor((p.x + 0.5) * 4.0) + floor((p.y + 0.6) * 4.0), 2.0); }
	else { on = step(length(p + vec2(0.0, 0.05)), 0.26) - step(length(p + vec2(-0.08, 0.10)), 0.22); }
	ALBEDO = mix(field.rgb, charge.rgb, clamp(on, 0.0, 1.0));
	float rim = max(abs(UV.x - 0.5) * 2.0, 0.0);
	ALBEDO *= 0.9 + 0.1 * sin(UV.y * 90.0 + sin(UV.x * 40.0));
	ALBEDO = FRONT_FACING ? ALBEDO : vec3(0.20, 0.13, 0.08);
	ROUGHNESS = 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
