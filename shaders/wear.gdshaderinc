// What years of weather have done to one part of a house: it turns grey, moss grows on it, straw
// gets thin, boards and shingles come off one by one. For parts drawn by BuildingView, which gives
// each of them INSTANCE_CUSTOM: how much is worn away (0 is new, 1 broken), half the length of the
// hole for a window in the roof, a number of its own, and the height at which it ends under a roof.

// 0 only turns grey, 1 is straw, 2 is made of single pieces, 3 is stone.
uniform int wears_as = 0;

// Half the width of the hole for a window in a roof, see tools/assets/build_openings.py.
const float HOLE_WIDE = 0.375;

varying vec3 wear_spot;
varying flat vec3 wear;

float wear_dice(vec2 cell) {
	vec3 a = fract(vec3(cell.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float wear_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = at - cell;
	inside = inside * inside * (3.0 - 2.0 * inside);
	return mix(mix(wear_dice(cell), wear_dice(cell + vec2(1.0, 0.0)), inside.x), mix(wear_dice(cell + vec2(0.0, 1.0)), wear_dice(cell + vec2(1.0, 1.0)), inside.x), inside.y);
}

// `number` is what the model says about a piece: which one it is, 0 for one that never goes, and
// how much better than others it holds.
bool wear_is_gone(vec2 number) {
	if (wear.y > 0.0 && abs(wear_spot.x) < HOLE_WIDE && abs(wear_spot.z) < wear.y) {
		return true;
	}
	if (wear.x < 0.3) {
		return false;
	}
	if (wears_as == 1) {
		vec2 at = wear_spot.xz + wear.z * vec2(37.0, 91.0);
		return wear_noise(at * 1.9) * 0.72 + wear_noise(at * 8.0) * 0.28 < smoothstep(0.42, 1.0, wear.x) * 0.55;
	}
	if (wears_as == 2) {
		return number.x > 0.0 && fract(number.x + wear.z) > 1.0 - smoothstep(0.3, 1.0, wear.x) * 0.55 * (1.0 - number.y);
	}
	return false;
}

// `up` is 1 for what lies flat under the sky and 0 for a wall.
vec3 wear_colour(vec3 colour, float up) {
	if (wear.x < 0.015) {
		return colour;
	}
	vec2 at = wear_spot.xz + vec2(wear_spot.y * 0.7, wear_spot.y) + wear.z * vec2(37.0, 91.0);
	float patches = wear_noise(at * 1.4);
	float old = smoothstep(0.0, 0.95, wear.x * (0.7 + patches));
	float grey = dot(colour, vec3(0.35, 0.5, 0.15));
	vec3 aged = wears_as == 3 ? colour * 0.78 : grey * vec3(0.86, 0.90, 0.92) * 0.86;
	colour = mix(colour, aged, old * 0.8);
	float damp = max(up, smoothstep(0.7, 0.0, wear_spot.y) * 0.7);
	float moss = smoothstep(0.62 - 0.22 * wear.x, 0.86, wear_noise(at * 2.3 + 11.0) * 0.7 + wear_noise(at * 13.0) * 0.3) * smoothstep(0.18, 0.8, wear.x) * damp;
	return mix(colour, vec3(0.050, 0.075, 0.018) * (0.55 + grey * 2.5), moss * 0.75);
}
