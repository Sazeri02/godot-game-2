shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// A whole herd in one draw: each corner looks up where it is in this horse's step. See rough/tools/bake_herd.gd.
// INSTANCE_CUSTOM: how far through the stride, gait (0 grazing, 1 standing, 2 walk, 3 canter, 4 gallop, blended), coat, a random number.
uniform sampler2D steps : filter_nearest, repeat_disable;
uniform sampler2D bay : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D chestnut : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grey : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D black : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D hair : source_color, filter_linear_mipmap;
uniform float level;
varying flat float coat;
varying float wet;
varying flat float luck;

const int FROM[5] = int[](0, 10, 20, 34, 48);
const int COUNT[5] = int[](10, 10, 14, 14, 14);
const vec3 HAIR[4] = vec3[](vec3(0.030, 0.024, 0.020), vec3(0.42, 0.17, 0.06), vec3(0.55, 0.55, 0.56), vec3(0.018, 0.016, 0.016));

vec3 slope(float n) {
	vec2 e = vec2(mod(n, 32.0), floor(n / 32.0)) / 31.0 * 2.0 - 1.0;
	vec3 s = vec3(e.x, 1.0 - abs(e.x) - abs(e.y), e.y);
	if (s.y < 0.0) {
		s.xz = (1.0 - abs(s.zx)) * vec2(s.x >= 0.0 ? 1.0 : -1.0, s.z >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(s);
}

void step_in(int clip, float t, int v, float share, inout vec3 at, inout vec3 n) {
	float f = fract(t) * float(COUNT[clip]);
	vec4 a = texelFetch(steps, ivec2(v, FROM[clip] + int(f) % COUNT[clip]), 0);
	vec4 b = texelFetch(steps, ivec2(v, FROM[clip] + (int(f) + 1) % COUNT[clip]), 0);
	at += mix(a.xyz, b.xyz, fract(f)) * share;
	n += slope(a.w) * share;
}

void vertex() {
	float gait = clamp(INSTANCE_CUSTOM.y, 0.0, 4.0);
	luck = INSTANCE_CUSTOM.w;
	int one = int(min(gait, 3.0));
	float share = gait - float(one);
	vec3 at = vec3(0.0), n = vec3(0.0);
	float slow = TIME * 0.11 + luck * 7.0;
	step_in(one, one < 2 ? slow : INSTANCE_CUSTOM.x, VERTEX_ID, 1.0 - share, at, n);
	step_in(one + 1, one + 1 < 2 ? slow : INSTANCE_CUSTOM.x, VERTEX_ID, share, at, n);
	if (COLOR.r > 0.25) {
		// Mane and tail go with the wind and the pace.
		float loose = COLOR.r > 0.75 ? UV.y : UV.y;
		at += vec3(sin(TIME * 5.0 + UV.x * 9.0 + luck * 30.0) * 0.045, 0.0, sin(TIME * 4.0 + UV.x * 5.0) * 0.03) * loose * (0.4 + gait * 0.3);
	}
	VERTEX = at;
	NORMAL = normalize(n);
	coat = INSTANCE_CUSTOM.z;
	float up = (MODEL_MATRIX * vec4(at, 1.0)).y;
	wet = smoothstep(0.75, 0.0, up - level - 0.1);
}

void fragment() {
	int which = int(coat + 0.5);
	vec3 c;
	if (COLOR.r < 0.25) {
		c = which == 0 ? texture(bay, UV).rgb : which == 1 ? texture(chestnut, UV).rgb : which == 2 ? texture(grey, UV).rgb : texture(black, UV).rgb;
		c *= mix(0.80, 1.15, fract(luck * 13.7));
	} else if (COLOR.r < 0.75) {
		vec4 h = texture(hair, UV);
		c = HAIR[which] * (0.5 + h.r * 1.4);
		ALPHA = h.a;
		ALPHA_SCISSOR_THRESHOLD = 0.35;
	} else {
		float strand = fract(sin(floor(UV.x * 60.0) * 78.2) * 43758.5);
		c = HAIR[which] * mix(0.7, 1.3, strand);
		ALPHA = step(UV.y, 0.62 + 0.4 * strand);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	ALBEDO = c * mix(1.0, 0.42, wet);
	ROUGHNESS = mix(0.62, 0.22, wet);
	SPECULAR = mix(0.25, 0.6, wet);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
