shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The rock of caves and of the outcrops they open in. COLOR tells how open a spot is (r), how
// much daylight reaches it from the mouth (g), how wet it is (b) and whether it lies outside (a).

#include "res://shaders/weather.gdshaderinc"

// How much of the light from the sky is left for everything else, see DayNight.
global uniform float sky_reach;
uniform sampler2D rock_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 place;
varying vec3 facing;
varying vec4 cave;
varying vec2 lying;

void vertex() {
	place = VERTEX;
	facing = NORMAL;
	cave = COLOR;
	lying = weather_on((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * COLOR.a;
}

// Turns a bump on one of three walls into a direction on the surface itself.
vec3 bump(vec4 picture, float depth) {
	return vec3((picture.xy * 2.0 - 1.0) * depth, 0.0);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 side = pow(abs(n), vec3(5.0));
	side /= side.x + side.y + side.z;
	vec2 px = place.zy * 0.30;
	vec2 py = place.xz * 0.30;
	vec2 pz = place.xy * 0.30;
	vec4 rock_x = texture(rock_colour, px);
	vec4 rock_y = texture(rock_colour, py);
	vec4 rock_z = texture(rock_colour, pz);
	vec4 rock = rock_x * side.x + rock_y * side.y + rock_z * side.z;
	vec4 nx = texture(rock_normal, px);
	vec4 ny = texture(rock_normal, py);
	vec4 nz = texture(rock_normal, pz);
	// A second, finer layer, because one stands closer to these walls than to a mountain.
	float fine = texture(rock_colour, place.zy * 1.35).a * side.x + texture(rock_colour, place.xz * 1.35).a * side.y + texture(rock_colour, place.xy * 1.35).a * side.z;
	float broad = texture(variation, place.xz * 0.05 + place.y * 0.031).r;
	float patches = texture(variation, place.xy * 0.13 + place.z * 0.071).g;

	vec4 floor_c = texture(ground_colour, place.xz * 0.36);
	vec4 floor_n = texture(ground_normal, place.xz * 0.36);
	float trodden = smoothstep(0.72, 0.90, n.y + (floor_c.a - rock.a) * 0.22 + (patches - 0.5) * 0.12) * (1.0 - cave.a * 0.6);

	vec3 stone = rock.rgb * mix(0.72, 1.18, broad) * mix(0.80, 1.14, fine) * tint;
	// Lime runs down the walls where water does.
	stone = mix(stone, vec3(0.42, 0.38, 0.31) * mix(0.7, 1.15, fine), smoothstep(0.55, 0.85, cave.b + (patches - 0.5) * 0.6) * 0.45 * (1.0 - cave.a));
	vec3 earth = floor_c.rgb * vec3(0.74, 0.68, 0.60);
	vec3 colour = mix(stone, earth, trodden);

	float wet = max(cave.b * smoothstep(0.35, 0.75, patches + cave.b * 0.5) * (1.0 - cave.a), lying.y * smoothstep(-0.3, 0.5, n.y));
	float level = mix(0.95, 0.38, smoothstep(0.0, 0.7, lying.x));
	float snow = smoothstep(level, level + 0.16, n.y + (rock.a - 0.5) * 0.35) * smoothstep(0.02, 0.12, lying.x);
	colour *= mix(1.0, 0.55, wet);
	colour *= mix(0.62, 1.0, max(cave.r, cave.a));
	ALBEDO = mix(colour, SNOW_COLOUR, snow * 0.96);

	vec3 tilt = vec3(0.0, bump(nx, 1.0).y, bump(nx, 1.0).x) * side.x + vec3(bump(ny, 1.0).x, 0.0, bump(ny, 1.0).y) * side.y + vec3(bump(nz, 1.0).x, bump(nz, 1.0).y, 0.0) * side.z;
	tilt = mix(tilt, vec3(bump(floor_n, 1.0).x, 0.0, bump(floor_n, 1.0).y), trodden) * (1.0 - 0.7 * snow);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * normalize(n + tilt * 0.95)), 0.0)).xyz);
	ROUGHNESS = mix(mix(0.92, 0.30, wet), 0.7, snow);
	SPECULAR = 0.35;
	// Inside, light from the sky only comes through the mouth. The sky itself is dimmed for
	// eyes in the dark, and that must not dim the walls twice.
	AO = cave.r * mix(0.02 + cave.g, 1.0, cave.a) / max(sky_reach, 0.04);
}
