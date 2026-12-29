shader_type spatial;
// Wings and fillers that live in a trailer: faded paint, bare wood where they get knocked, mud at the foot.
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 paint;
varying float height;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = VERTEX.y;
	paint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
}

void fragment() {
	float big = texture(wear, at.xy * 0.35 + at.zz * 0.31).r;
	float small = texture(wear, at.zy * 1.9 + at.xx * 1.7).r;
	vec3 c = mix(paint, vec3(dot(paint, vec3(0.33)) * 0.8 + 0.10), 0.14 + 0.16 * big);
	c *= mix(0.80, 1.02, big);
	c = mix(c, vec3(0.30, 0.225, 0.15), smoothstep(0.74, 0.79, small) * smoothstep(0.52, 0.66, big) * 0.6);
	float mud = smoothstep(0.42, 0.0, height + (small - 0.5) * 0.45);
	c = mix(c, vec3(0.20, 0.155, 0.10), mud * 0.62);
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.9, mud);
	SPECULAR = 0.35;
}
