shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Stall canvas. Where the mesh is opaque the stripe is plain cloth, elsewhere it takes the colour of the stall.
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(0.80, 0.76, 0.66), step(0.5, COLOR.a));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.95;
	BACKLIGHT = ALBEDO * 0.6;
}
