shader_type canvas_item;
render_mode unshaded;
// The last step before the HUD: rush at speed, sun in the lens, and the colour of a print from the show photographer:
// soft colour, blacks that never quite close, pale highlights, a little grain. Only red keeps its full strength.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float rush = 0.0; // 0 standing, 1 flat out
uniform vec3 sun = vec3(0.0); // place on screen, and how much of it the lens catches
uniform float sharpen = 0.0;
uniform vec3 shade_tint = vec3(0.985, 1.0, 1.02);
uniform vec3 light_tint = vec3(1.01, 1.0, 0.985);
uniform float contrast = 0.26;
uniform float saturation = 0.80;
uniform float vignette = 0.10;
uniform float lift = 0.022; // how far the blacks stay open
uniform float grain = 0.022;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 out_way = uv - vec2(0.5, 0.56);
	float edge = dot(out_way, out_way);
	vec3 c = texture(screen, uv).rgb;
	// Only the edges streak, so the horse and the fence ahead stay sharp.
	float pull = rush * smoothstep(0.24, 0.62, edge);
	if (pull > 0.004) {
		float start = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
		vec3 sum = c;
		for (int i = 0; i < 6; i++) {
			sum += texture(screen, uv - out_way * pull * 0.022 * (float(i) + start) / 6.0).rgb;
		}
		c = sum / 7.0;
	} else if (sharpen > 0.0) {
		vec3 around = texture(screen, uv + vec2(px.x, 0.0)).rgb + texture(screen, uv - vec2(px.x, 0.0)).rgb
				+ texture(screen, uv + vec2(0.0, px.y)).rgb + texture(screen, uv - vec2(0.0, px.y)).rgb;
		c = max(c + clamp((c - around * 0.25) * sharpen * 2.0, -0.09, 0.09), 0.0);
	}
	if (sun.z > 0.0) {
		vec2 to = (uv - sun.xy) * vec2(px.y / px.x, 1.0);
		float open = smoothstep(0.55, 0.95, dot(texture(screen, clamp(sun.xy, 0.01, 0.99)).rgb, vec3(0.333)));
		float d = length(to);
		c += vec3(1.0, 0.94, 0.84) * sun.z * (0.12 * exp(-d * 2.2) + 0.30 * open * exp(-d * 7.0));
	}
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float red = smoothstep(0.18, 0.42, c.r - max(c.g, c.b) * 1.25);
	c = mix(vec3(grey), c, mix(saturation, 1.0, red));
	c *= mix(shade_tint, light_tint, smoothstep(0.08, 0.75, grey));
	vec3 low = min(c, vec3(1.0));
	c = mix(c, low * low * (3.0 - 2.0 * low), contrast);
	c *= 1.0 - vignette * smoothstep(0.12, 0.62, edge);
	c = lift + c * (1.0 - lift);
	float speck = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233)) + fract(TIME) * 61.0) * 43758.5453) - 0.5;
	c += speck * grain * (1.0 - 0.6 * grey);
	COLOR = vec4(c, 1.0);
}
