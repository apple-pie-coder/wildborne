// How steep rock gets its picture. It is laid on from the side that a slope really faces, one of
// eight, and not from north and east only, so nothing is stretched. Layers and ledges, too large
// for the picture and too small for the shape of the land, come from noise that is drawn out sideways.

// Where a place on a slope lies on the two nearest of the eight sides.
struct RockSide {
	vec2 along_a;
	vec2 along_b;
	// How much of the second one, and how much of the view from above.
	float second;
	float top;
};

RockSide rock_side(vec3 normal) {
	RockSide side;
	float turn = atan(normal.x, normal.z) / (PI * 0.25);
	float a = floor(turn) * PI * 0.25;
	side.along_a = vec2(cos(a), -sin(a));
	side.along_b = vec2(cos(a + PI * 0.25), -sin(a + PI * 0.25));
	side.second = smoothstep(0.3, 0.7, fract(turn));
	side.top = smoothstep(0.62, 0.80, normal.y);
	return side;
}

vec2 rock_place(vec3 at, vec2 along) {
	return vec2(dot(at.xz, along), -at.y);
}

// The same picture in two sizes, in patches, hides that it repeats.
vec4 rock_read(sampler2D picture, vec2 at, vec2 dx, vec2 dy, float larger) {
	return mix(textureGrad(picture, at * 0.17, dx * 0.17, dy * 0.17), textureGrad(picture, at.yx * vec2(0.053, -0.053) + 0.37, dx.yx * 0.053, dy.yx * 0.053), larger);
}

// Noise that changes along a wall as well as up it. xy shift the picture a little, z chooses its size.
vec3 rock_patches(sampler2D noise, vec3 at) {
	vec3 broad = texture(noise, vec2(dot(at.xz, vec2(0.011, 0.008)), at.y * 0.013 + 0.7)).rgb;
	float patchy = texture(noise, vec2(dot(at.xz, vec2(0.023, 0.017)), at.y * 0.029 + 0.1)).b;
	return vec3((broad.xy - 0.5) * 0.6, smoothstep(0.40, 0.60, patchy));
}

// Height of the ledges at a place, 0 to 1, the same from every side. The layers dip a little to one
// side, are thick and thin by turns, and break off.
float rock_ledges(sampler2D noise, vec3 at) {
	float level = at.y + dot(at.xz, vec2(0.11, -0.07)) + (texture(noise, at.xz * 0.0043).g - 0.5) * 7.0;
	float wide = texture(noise, vec2(dot(at.xz, vec2(0.0071, 0.0052)), level * 0.013)).r;
	float fine = texture(noise, vec2(dot(at.xz, vec2(-0.031, 0.043)), level * 0.061)).b;
	float cracks = texture(noise, vec2(dot(at.xz, vec2(0.083, 0.061)), level * 0.027 + 0.5)).g;
	return wide * 0.42 + fine * 0.33 + cracks * 0.25;
}

// How much of them shows. Whole walls are smooth.
float rock_ledges_here(sampler2D noise, vec3 at, float up) {
	return (1.0 - smoothstep(0.55, 0.85, up)) * mix(0.45, 1.0, smoothstep(0.38, 0.58, texture(noise, vec2(dot(at.xz, vec2(0.004, 0.003)), at.y * 0.006 + 0.2)).b));
}
