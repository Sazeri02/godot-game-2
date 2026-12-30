shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// House fronts from photographs, with the evening light that was on them. The gap between the houses opposite lets one
// more band of sun onto the big palace, which the photograph could not have.
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 strength = vec3(1.0);
uniform vec4 band = vec4(0.0); // from x to x, and the height the photograph's own sun begins
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(photo, UV).rgb;
	float lit = smoothstep(band.x - 0.15, band.x + 0.15, world.x) * smoothstep(band.y + 0.15, band.y - 0.15, world.x)
			* smoothstep(band.z + 1.4, band.z - 0.6, world.y) * step(0.1, band.z);
	c *= mix(vec3(1.0), vec3(2.9, 2.35, 1.75), lit);
	ALBEDO = c * strength;
}
