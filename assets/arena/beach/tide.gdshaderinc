// Where the sea has got to. The sand falls away toward -z, and every few seconds a wave runs up it and drains back.
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable; // slow noise, fine noise, lace
uniform float tide = -13.5;

float run_up(float t) {
	float f = fract(t);
	return f < 0.30 ? sin(f / 0.30 * 1.5708) : pow(max(1.0 - (f - 0.30) / 0.70, 0.0), 1.35);
}

// x: the edge of the water now, y: how far it came last time. Both are z.
vec2 shore(float x) {
	float wander = textureLod(foam_tex, vec2(x / 74.0, 0.31), 1.0).b * 7.0 - 3.5 + textureLod(foam_tex, vec2(x / 23.0, 0.77), 1.0).b * 2.2;
	float late = textureLod(foam_tex, vec2(x / 130.0, 0.13), 2.0).b;
	float one = run_up(TIME / 8.4 + late * 1.3);
	float two = run_up(TIME / 6.1 + late * 2.1 + 0.4) * 0.62;
	float from = tide + wander - 1.6;
	return vec2(from + 4.6 * max(one, two), from + 4.6);
}
