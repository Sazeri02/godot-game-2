shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
// The tide. One sheet that only ever rises; how deep it is anywhere comes from the picture of the ground.
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec4 area; // least x and z, and the size
uniform sampler2D ripple_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sky_tex : filter_linear_mipmap, repeat_enable;
uniform float level;
uniform vec3 to_sun;
varying vec3 world;

vec3 sky_at(vec3 way, float soft) {
	way.y = abs(way.y) + 0.012;
	way = normalize(way);
	vec3 c = textureLod(sky_tex, vec2(atan(way.x, -way.z) / TAU + 0.5, min(acos(way.y) / PI * 2.0, 0.985)), soft).rgb;
	return c * c * 3.2;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float far = length(p - CAMERA_POSITION_WORLD.xz);
	vec2 flow = vec2(TIME * 0.03, -TIME * 0.09);
	mat2 r = mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96));
	vec2 swell = texture(ripple_tex, p / 23.0 + flow * 0.3).rg - 0.5;
	float bed = textureLod(ground, clamp((p - area.xy) / area.zw, vec2(0.002), vec2(0.998)), 0.0).r;
	// Each wave runs a little up the sand and falls back.
	float surge = sin(TIME * 0.9 + p.x * 0.05 + swell.x * 9.0) * 0.045 + swell.y * 0.10;
	float deep = level + surge - bed;
	if (deep < 0.0) {
		discard;
	}
	vec3 from = normalize(world - CAMERA_POSITION_WORLD);
	float open = smoothstep(0.1, 1.2, deep);
	vec2 rip = (texture(ripple_tex, p / 3.3 + flow).rg - 0.5) * smoothstep(140.0, 25.0, far) + (texture(ripple_tex, r * p / 1.3 - flow.yx * 1.6).rg - 0.5) * 0.7 * smoothstep(60.0, 10.0, far);
	vec2 tilt = rip * 0.11 * (0.4 + open) + swell * 0.20 * open;
	vec3 up = normalize(vec3(-tilt.x, 1.0, tilt.y));
	float glance = 1.0 - clamp(dot(-from, up), 0.0, 1.0);
	float mirror = 0.03 + 0.97 * pow(glance, 4.6);
	vec3 way = reflect(from, up);
	vec3 seen = sky_at(way, 1.5);
	vec3 glitter = vec3(1.0, 0.62, 0.30) * pow(max(dot(normalize(way), to_sun), 0.0), mix(300.0, 80.0, clamp(far / 90.0, 0.0, 1.0))) * 3.0;
	vec3 body = mix(vec3(0.13, 0.115, 0.08), vec3(0.028, 0.056, 0.058), smoothstep(0.1, 1.6, deep));
	vec3 f1 = texture(foam_tex, p / vec2(4.6, 3.7) + flow * 0.6).rgb;
	vec3 f2 = texture(foam_tex, r * p / 7.9 - flow * 0.5).rgb;
	float lace = max(f1.r, f2.r * 0.9);
	float patchy = smoothstep(0.30, 0.62, f2.b);
	float foam = smoothstep(0.05, 0.0, deep - f1.g * 0.03) * (0.18 + 0.9 * lace);
	foam = max(foam, lace * smoothstep(0.42, 0.03, deep) * patchy * 0.9);
	foam = max(foam, lace * smoothstep(0.45, 0.7, f2.b) * 0.12);
	foam *= smoothstep(160.0, 40.0, far);
	vec3 c = mix(body * (1.0 - mirror) + seen * mirror + glitter * mirror * 1.6, vec3(0.74, 0.72, 0.68), foam);
	float haze = smoothstep(120.0, 400.0, far);
	ALBEDO = mix(c, sky_at(vec3(from.x, 0.01, from.z), 2.0) * 0.72, haze * 0.8);
	ALPHA = max(max(smoothstep(0.0, 1.1, deep) * 0.93, mirror), foam);
}
