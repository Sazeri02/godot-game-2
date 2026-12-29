shader_type spatial;
render_mode unshaded, cull_disabled;
// Lorry park, barn and stables: colour and light were worked out offline and sit in the vertices.
void fragment() {
	ALBEDO = COLOR.rgb * 1.6;
}
