shader_type canvas_item;
render_mode unshaded;
// The last step before the HUD: rush at speed, crispness, sun in the lens, colour grade and a soft vignette.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float rush = 0.0; // 0 standing, 1 flat out
uniform vec3 sun = vec3(0.0); // place on screen, and how much of it the lens catches
uniform float sharpen = 0.28;
uniform vec3 shade_tint = vec3(0.955, 1.0, 1.075);
uniform vec3 light_tint = vec3(1.045, 1.005, 0.94);
uniform float contrast = 0.12;
uniform float saturation = 1.0;
uniform float vignette = 0.26;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 out_way = uv - vec2(0.5, 0.56);
	float edge = dot(out_way, out_way);
	vec3 c = texture(screen, uv).rgb;
	// Only the edges streak, so the horse and the fence ahead stay sharp.
	float pull = rush * smoothstep(0.13, 0.50, edge);
	if (pull > 0.004) {
		float start = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
		vec3 sum = c;
		for (int i = 0; i < 6; i++) {
			sum += texture(screen, uv - out_way * pull * 0.075 * (float(i) + start) / 6.0).rgb;
		}
		c = sum / 7.0;
	} else {
		vec3 around = texture(screen, uv + vec2(px.x, 0.0)).rgb + texture(screen, uv - vec2(px.x, 0.0)).rgb
				+ texture(screen, uv + vec2(0.0, px.y)).rgb + texture(screen, uv - vec2(0.0, px.y)).rgb;
		c = max(c + clamp((c - around * 0.25) * sharpen * 2.0, -0.09, 0.09), 0.0);
	}
	if (sun.z > 0.0) {
		vec2 to = (uv - sun.xy) * vec2(px.y / px.x, 1.0);
		float open = smoothstep(0.55, 0.95, dot(texture(screen, clamp(sun.xy, 0.01, 0.99)).rgb, vec3(0.333)));
		float d = length(to);
		c += vec3(1.0, 0.80, 0.52) * sun.z * (0.16 * exp(-d * 2.2) + 0.45 * open * exp(-d * 7.0));
	}
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(grey), c, saturation);
	c *= mix(shade_tint, light_tint, smoothstep(0.08, 0.75, grey));
	vec3 low = min(c, vec3(1.0));
	c = mix(c, low * low * (3.0 - 2.0 * low), contrast);
	c *= 1.0 - vignette * smoothstep(0.12, 0.62, edge);
	COLOR = vec4(c, 1.0);
}
