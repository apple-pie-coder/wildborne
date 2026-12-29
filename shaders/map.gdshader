shader_type canvas_item;
// Draws the measured land as an ink drawing on paper, sharp at every scale. Where nobody
// has been the paper stays empty.

uniform sampler2D land : filter_linear_mipmap, repeat_disable; // r ground, g depth of water
uniform sampler2D water : filter_linear_mipmap, repeat_disable; // half grey at the edge
uniform sampler2D tint : filter_linear_mipmap, repeat_disable; // rgb country, a woods
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec2 centre;
uniform vec2 view = vec2(1000.0, 800.0);
uniform float metres_per_pixel = 2.0;
uniform float world_size = 8192.0;
uniform bool is_measured = false;
// Round, of the next surroundings only: no drawn trees, and nothing is unknown there.
uniform bool is_small = false;

const vec3 PAPER = vec3(0.800, 0.722, 0.565);
const vec3 INK = vec3(0.215, 0.150, 0.090);
const vec3 WATER = vec3(0.420, 0.560, 0.610);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// Four smoothed reads give a curve through the points instead of straight pieces.
vec2 smooth_land(vec2 uv) {
	vec2 size = vec2(textureSize(land, 0));
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f * f - 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (p - 0.5 + w1 / g0) / size;
	vec2 b = (p + 1.5 + w3 / g1) / size;
	return (texture(land, vec2(a.x, a.y)).rg * g0.x + texture(land, vec2(b.x, a.y)).rg * g1.x) * g0.y
		+ (texture(land, vec2(a.x, b.y)).rg * g0.x + texture(land, vec2(b.x, b.y)).rg * g1.x) * g1.y;
}

// The same for the share of water.
float smooth_water(vec2 uv) {
	vec2 size = vec2(textureSize(water, 0));
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f * f - 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (p - 0.5 + w1 / g0) / size;
	vec2 b = (p + 1.5 + w3 / g1) / size;
	float lod = max(log2(metres_per_pixel * size.x / world_size), 0.0);
	return (textureLod(water, vec2(a.x, a.y), lod).r * g0.x + textureLod(water, vec2(b.x, a.y), lod).r * g1.x) * g0.y
		+ (textureLod(water, vec2(a.x, b.y), lod).r * g0.x + textureLod(water, vec2(b.x, b.y), lod).r * g1.x) * g1.y;
}

float level_line(float height, float step_, float width) {
	float value = height / step_;
	float change = max(fwidth(value), 0.00001);
	float line = 1.0 - smoothstep(width * 0.5 - 0.5, width * 0.5 + 0.7, abs(fract(value + 0.5) - 0.5) / change);
	// Where lines would touch they say nothing any more.
	return line * (1.0 - smoothstep(0.16, 0.34, change));
}

// Little trees, on a grid that grows with the scale so that they never crowd.
float trees(vec2 at) {
	float cell = 34.0 * exp2(ceil(max(log2(metres_per_pixel * 17.0 / 34.0), 0.0)));
	vec2 spot = floor(at / cell);
	float soft = metres_per_pixel / (cell * 0.36);
	float ink = 0.0;
	for (int i = -1; i < 2; i++) {
		vec2 own = spot + vec2(0.0, float(i));
		vec2 middle = (own + 0.5 + (vec2(hash(own), hash(own + 7.7)) - 0.5) * vec2(0.56, 0.7)) * cell;
		vec2 there = middle / world_size + 0.5;
		// What stands there decides, so that no tree is cut in half at the edge of the woods.
		if (hash(own + 3.1) > textureLod(tint, there, 0.0).a * 1.15 - 0.12 || textureLod(water, there, 0.0).r > 0.42) {
			continue;
		}
		vec2 p = (at - middle) / (cell * mix(0.30, 0.42, hash(own + 1.3)));
		// A narrow triangle on a short stem.
		float side = abs(p.x) - 0.42 * clamp((p.y + 1.0) / 1.7, 0.0, 1.0);
		float body = max(side, max(-p.y - 1.0, p.y - 0.7));
		float fill = 1.0 - smoothstep(-soft, soft, body);
		float stem = (1.0 - smoothstep(0.06, 0.06 + soft, abs(p.x))) * step(0.6, p.y) * step(p.y, 1.05);
		ink = max(ink, max(fill * mix(0.62, 0.95, smoothstep(-0.1, 0.35, p.x)), stem));
	}
	return ink;
}

void fragment() {
	vec2 at = centre + (UV - 0.5) * view * metres_per_pixel;
	vec2 uv = at / world_size + 0.5;
	vec2 pixel = UV * view;
	float grain = noise(pixel * 0.9) * 0.5 + noise(pixel * 0.23 + 9.0) * 0.5;
	float stain = noise(at / world_size * 9.0 + 3.0) * 0.6 + noise(at / world_size * 31.0) * 0.4;
	vec3 paper = PAPER * (0.90 + 0.10 * grain) * (0.88 + 0.16 * stain);
	vec3 colour = paper;
	if (is_measured) {
		vec2 here = smooth_land(uv);
		float texel = 1.0 / float(textureSize(land, 0).x);
		float gap = world_size * texel;
		float east = smooth_land(uv + vec2(texel, 0.0)).r;
		float south = smooth_land(uv + vec2(0.0, texel)).r;
		vec2 slope = vec2(east - here.r, south - here.r) / gap;
		float depth = max(here.g, 0.0);
		float share = smooth_water(uv) - 0.5;
		float change = max(fwidth(share), 0.00001);
		vec4 country = texture(tint, uv);
		float wet = smoothstep(-0.5, 0.5, share / min(change, 0.12));
		// The light comes from the upper left, as on every drawn map.
		float light = clamp(1.0 + dot(slope, vec2(0.75, 0.75)) * 0.55, 0.60, 1.14);
		vec3 ground = mix(paper, paper * (0.42 + country.rgb * 1.02), 0.72) * light;
		ground = mix(ground, ground * INK * 1.4, level_line(here.r, 20.0, 1.0) * 0.34);
		ground = mix(ground, ground * INK * 1.2, level_line(here.r, 100.0, 1.6) * 0.42);
		float woods = is_small ? 0.0 : trees(at) * (1.0 - wet);
		ground = mix(ground, ground * vec3(0.72, 0.80, 0.60), is_small ? smoothstep(0.2, 0.8, country.a) * 0.6 : 0.0);
		ground = mix(ground, mix(vec3(0.20, 0.27, 0.15), INK, 0.25), woods * 0.72);
		vec3 sea = mix(paper * WATER * 1.75, paper * WATER * 1.12, smoothstep(0.0, 26.0, depth));
		float rings = max(level_line(depth, 3.0, 0.9) * step(depth, 10.0) * step(1.5, depth), 0.0);
		sea = mix(sea, sea * 0.55, rings * 0.42 * (1.0 - smoothstep(2.0, 10.0, depth)));
		vec3 drawn = mix(ground, sea, wet);
		drawn = mix(drawn, INK, (1.0 - smoothstep(0.45, 1.65, abs(share) / change)) * smoothstep(0.004, 0.02, change / metres_per_pixel * 2.0) * 0.88);
		float known = texture(seen, uv).r + (noise(at / 26.0) - 0.5) * 0.34 + (noise(at / 7.0) - 0.5) * 0.12;
		float shown = is_small ? 1.0 : smoothstep(0.34, 0.60, known);
		colour = mix(paper, drawn, shown);
		// The wash of the brush gathers at the end of the known.
		colour *= 1.0 - (is_small ? 0.0 : 0.20) * shown * (1.0 - smoothstep(0.60, 0.86, known));
	}
	// The sheet ends where the world does.
	vec2 off = abs(uv - 0.5) - 0.5;
	float beyond = max(off.x, off.y) * world_size / metres_per_pixel;
	colour = mix(colour, INK, (1.0 - smoothstep(0.6, 1.6, abs(beyond + 5.0))) * 0.55);
	colour *= 1.0 - 0.25 * smoothstep(-26.0, 0.0, beyond);
	colour = mix(colour, vec3(0.050, 0.047, 0.038), step(0.0, beyond));
	COLOR = vec4(colour, 1.0);
	if (is_small) {
		float edge = length(pixel - view * 0.5) - view.x * 0.5 + 2.0;
		COLOR.rgb *= 1.0 - 0.30 * smoothstep(-26.0, 0.0, edge);
		COLOR.a = 0.94 * smoothstep(1.0, -1.0, edge);
	}
}
