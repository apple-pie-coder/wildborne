// The stars, for the sky and for calm water that mirrors them.

float star_field(vec3 d) {
	vec3 cell = floor(d * 170.0);
	float h = fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
	float spot = 1.0 - smoothstep(0.0, 0.42, length(fract(d * 170.0) - 0.5));
	return step(0.9935, h) * spot * (0.12 + 0.88 * pow(fract(h * 917.0), 3.0));
}
