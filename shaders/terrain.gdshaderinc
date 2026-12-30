// What the ground looks like. terrain.gdshader draws it whole, terrain_opening.gdshader leaves
// out the mouth of a cave.
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/rock.gdshaderinc"

uniform sampler2D grass_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;

varying vec3 world_position;
varying vec3 world_normal;
varying vec4 cover;
varying vec2 detail;
varying vec2 lying;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	cover = COLOR;
	detail = UV2;
	lying = weather_on(world_position);
}

// Two sizes of the same texture hide its repetition from a distance.
vec4 layered(sampler2D tex, vec2 uv, float far) {
	return mix(texture(tex, uv), texture(tex, uv * 0.23 + 0.37), 0.25 + 0.45 * far);
}

#ifdef OPENING
// The way into a cave: three points along its middle with half its width, and its heights.
uniform mat4 to_cave;
uniform vec4 way_a;
uniform vec4 way_b;
uniform vec4 way_c;
uniform vec3 way_height;

bool in_passage(vec3 p, vec4 a, vec4 b, float tall_a, float tall_b) {
	vec3 along = b.xyz - a.xyz;
	float t = clamp(dot(p - a.xyz, along) / dot(along, along), 0.0, 1.0);
	vec3 off = p - a.xyz - along * t;
	off.y /= mix(tall_a, tall_b, t);
	return length(off) < mix(a.w, b.w, t) + 0.35;
}
#endif

void fragment() {
#ifdef OPENING
	vec3 local = (to_cave * vec4(world_position, 1.0)).xyz;
	if (local.z < 1.7 && (in_passage(local, way_a, way_b, way_height.x, way_height.y) || in_passage(local, way_b, way_c, way_height.y, way_height.z))) {
		discard;
	}
#endif
	vec2 p = world_position.xz;
	float far = smoothstep(12.0, 90.0, length(VERTEX));
	vec3 broad = texture(variation, p * 0.0065).rgb;
	float patches = texture(variation, p * 0.041).r;

	vec4 grass_c = layered(grass_colour, p * 0.34, far);
	vec4 forest_c = layered(forest_colour, p * 0.38, far);
	vec4 shore_c = layered(shore_colour, p * 0.30, far);
	vec4 grass_n = layered(grass_normal, p * 0.34, far);
	vec4 forest_n = layered(forest_normal, p * 0.38, far);
	vec4 shore_n = layered(shore_normal, p * 0.30, far);

	vec3 facing = normalize(world_normal);
	vec4 rock_c = vec4(0.0);
	vec3 rock_bumps = facing;
	float rock_rough = 0.9;
	if (facing.y < 0.93) {
		RockSide side = rock_side(facing);
		vec3 dx = dFdx(world_position);
		vec3 dy = dFdy(world_position);
		vec3 patchy = rock_patches(variation, world_position);
		float larger = mix(patchy.z * 0.85, 0.25 + patchy.z * 0.6, far);
		vec2 at_a = rock_place(world_position, side.along_a) + patchy.xy;
		vec2 at_b = rock_place(world_position, side.along_b) + patchy.xy;
		vec4 colour_side = mix(rock_read(rock_colour, at_a, rock_place(dx, side.along_a), rock_place(dy, side.along_a), larger), rock_read(rock_colour, at_b, rock_place(dx, side.along_b), rock_place(dy, side.along_b), larger), side.second);
		vec4 bumps_side = mix(rock_read(rock_normal, at_a, rock_place(dx, side.along_a), rock_place(dy, side.along_a), larger), rock_read(rock_normal, at_b, rock_place(dx, side.along_b), rock_place(dy, side.along_b), larger), side.second);
		vec4 bumps_top = rock_read(rock_normal, p, dx.xz, dy.xz, larger);
		rock_c = mix(colour_side, rock_read(rock_colour, p, dx.xz, dy.xz, larger), side.top);
		rock_rough = mix(bumps_side.a, bumps_top.a, side.top);
		// Ledges: light catches their upper edges, and it is dark below them.
		vec2 across = normalize(vec2(facing.z, -facing.x));
		float ledge = rock_ledges(variation, world_position);
		float above = rock_ledges(variation, world_position + vec3(0.0, 0.7, 0.0));
		float steep = rock_ledges_here(variation, world_position, facing.y);
		vec2 tilt_side = bumps_side.xy * 2.0 - 1.0;
		vec2 tilt_top = bumps_top.xy * 2.0 - 1.0;
		vec3 lean = vec3(across.x, 0.0, across.y) * tilt_side.x + vec3(0.0, tilt_side.y, 0.0);
		lean = mix(lean, vec3(tilt_top.x, 0.0, -tilt_top.y), side.top);
		lean.y += (ledge - above) * mix(2.6, 6.0, far) * steep;
		rock_bumps = normalize(facing + lean * mix(1.25, 0.8, far));
		rock_c.rgb *= mix(1.0, mix(0.52, 1.22, smoothstep(0.36, 0.58, ledge)), steep * mix(0.8, 1.0, far));
	}

	// Height-aware weights let gravel fill the gaps between leaves instead of fading.
	float height = detail.x;
	float forest = cover.r;
	float w_rock = smoothstep(0.83, 0.70, world_normal.y + (patches - 0.5) * 0.10);
	// Dug soil shows no rock, however steep its banks are.
	w_rock *= 1.0 - smoothstep(0.90, 1.0, cover.b);
	float w_shore = smoothstep(1.05, 0.45, height + (patches - 0.5) * 0.7);
	float w_forest = smoothstep(0.30, 0.75, forest + (patches - 0.5) * 0.55);
	vec4 w = vec4((1.0 - w_forest) * (1.0 - w_shore), w_forest * (1.0 - w_shore), w_rock * 3.0, w_shore) + 0.0001;
	w.xyw *= 1.0 - w_rock;
	w *= 0.25 + vec4(grass_c.a, forest_c.a, rock_c.a, shore_c.a);
	float peak = max(max(w.x, w.y), max(w.z, w.w));
	w = max(w - peak * 0.55, 0.0);
	w /= w.x + w.y + w.z + w.w;

	vec3 grass = grass_c.rgb * mix(vec3(0.82, 0.84, 0.74), vec3(1.14, 1.08, 0.98), broad.g);
	grass = mix(grass, grass * vec3(1.35, 1.12, 0.72), smoothstep(0.50, 0.80, broad.r) * 0.6);
	grass = mix(grass, grass * vec3(0.86, 1.10, 0.80), season_look.z * 0.5);
	// Parched grassland turns to straw, and so does all grass in winter.
	grass = mix(grass, vec3(dot(grass, vec3(0.45))) * vec3(1.55, 1.22, 0.62), max(detail.y * 0.75, season_look.w * 0.62));
	vec3 colour = grass * w.x + forest_c.rgb * mix(0.78, 1.12, broad.b) * w.y + rock_c.rgb * mix(0.8, 1.15, patches) * w.z + shore_c.rgb * w.w;
	vec4 n = grass_n * w.x + forest_n * w.y + vec4(0.5, 0.5, 1.0, rock_rough) * w.z + shore_n * w.w;
	float wet = smoothstep(0.38, 0.02, height);
	float mud = smoothstep(0.25, 0.8, cover.b + (patches - 0.5) * 0.7) * (1.0 - w_rock);
	colour = mix(colour, forest_c.rgb * vec3(0.52, 0.47, 0.36), mud * 0.8);
	wet = max(wet, mud * smoothstep(1.1, 0.1, height) * 0.85);
	// Rain soaks the ground, and gathers in puddles where it is flat.
	float puddle = smoothstep(0.68, 0.76, lying.y * 0.86 + (broad.r - 0.5) * 0.55 + (patches - 0.5) * 0.35 - w.x * 0.10) * smoothstep(0.975, 0.995, world_normal.y) * (1.0 - far);
	float damp = lying.y * mix(0.55, 0.75, w_forest);
	// Snow lies where it is flat enough, first in the hollows of the ground.
	float fallen = smoothstep(0.03, 0.20, lying.x + (patches - 0.5) * 0.10 * smoothstep(0.4, 0.1, lying.x) - (forest_c.a - 0.5) * 0.08);
	float snow = max(smoothstep(0.35, 0.65, cover.g + (patches - 0.5) * 0.35 - (forest_c.a - 0.5) * 0.12), fallen) * smoothstep(0.58, 0.78, world_normal.y + (patches - 0.5) * 0.12) * (1.0 - wet);
	puddle *= 1.0 - snow;
	colour *= mix(1.0, 0.50, max(wet, damp));
	colour = mix(colour, colour * vec3(0.62, 0.66, 0.70), puddle);
	ALBEDO = mix(colour, SNOW_COLOUR * mix(0.90, 1.05, broad.b), snow);
	vec3 bumps = mix(n.rgb, vec3(0.5, 0.5, 1.0), puddle);
	if (puddle > 0.05 && weather_now.x > 0.01) {
		bumps.xy += rain_rings(p, TIME) * 0.20 * puddle * min(weather_now.x * 2.5, 1.0);
	}
	vec2 tilt = (bumps.xy * 2.0 - 1.0) * mix(1.0, 0.45, far) * mix(1.0, 0.25, snow);
	vec3 up = normalize(facing + vec3(tilt.x, 0.0, -tilt.y) * facing.y);
	up = normalize(mix(up, rock_bumps, w.z * (1.0 - snow * 0.75)));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = mix(mix(mix(clamp(n.a, 0.55, 1.0), 0.28, max(wet, damp * 0.7)), 0.05, puddle), 0.62, snow);
	SPECULAR = 0.35;
}
