shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Other riders walking round the court, from twelve sides. The instance's -Z is the way they go.
// INSTANCE_CUSTOM: horse (0 bay, 1 grey), beat of the walk (0 to 4), brightness.
uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform vec3 light = vec3(1.0);
varying flat vec2 tile;
varying flat float bright;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz);
	vec2 side = vec2(to.y, -to.x);
	vec2 way = -normalize(MODEL_MATRIX[2].xz);
	float turned = atan(dot(vec2(way.y, -way.x), to), dot(way, to));
	tile = vec2(mod(floor(turned / (PI / 6.0) + 12.5), 12.0), floor(INSTANCE_CUSTOM.x + 0.5) * 4.0 + mod(floor(INSTANCE_CUSTOM.y), 4.0));
	vec3 at = root + vec3(side.x, 0.0, side.y) * VERTEX.x * 3.4 + vec3(0.0, VERTEX.y * 2.8 - 0.06, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	bright = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec4 c = texture(sheet, (tile + clamp(UV, 0.01, 0.99)) / vec2(12.0, 8.0));
	ALBEDO = c.rgb * light * bright * mix(1.15, 0.75, UV.y);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
