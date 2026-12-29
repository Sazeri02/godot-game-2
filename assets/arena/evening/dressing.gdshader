shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Pots, boards, straw and foliage beside the fences, all from one picture.
// COLOR.rgb shades, COLOR.a lets the sun through (leaves), UV2.x moves in the breeze.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX.x += sin(TIME * 1.7 + VERTEX.x * 3.0 + VERTEX.z * 2.0) * 0.012 * UV2.x * UV2.x;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	// Dark, dull yew: the picture on its own is a garden-centre blue.
	float leaf = smoothstep(0.0, 0.06, c.g - c.r);
	ALBEDO = mix(c.rgb, vec3(dot(c.rgb, vec3(0.33))) * vec3(0.78, 0.92, 0.56), leaf * 0.85) * COLOR.rgb * 0.90;
	BACKLIGHT = c.rgb * COLOR.a * 0.55;
	ROUGHNESS = 0.85;
	// The mesh says which way each part is lit, whichever side is seen.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Smaller copies of a picture thin its leaves out, so give them back.
	vec2 texel = UV * vec2(textureSize(sheet, 0));
	float far = max(0.0, 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel)))));
	ALPHA = c.a * (1.0 + far * 0.22);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
