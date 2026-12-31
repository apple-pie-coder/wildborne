shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, depth_test_disabled, depth_draw_never, cull_front, shadows_disabled;
// Fills the box around a house and lets every point inside it get as much light as the sky
// sends there through windows and doors. See scripts/building/daylight.gd for the numbers.

#include "res://shaders/multiplied.gdshaderinc"

uniform sampler2D depth_picture : hint_depth_texture, filter_nearest, repeat_disable;
// One layer for each floor: light, height of the roof, inside or not. Then one for each floor
// with the side that most of its light comes from.
uniform sampler2DArray rooms : filter_linear, repeat_disable;
uniform sampler2DArray rooms_exact : filter_nearest, repeat_disable;
// What it was before a door opened, and how far that has faded into the new light.
uniform sampler2DArray rooms_before : filter_linear, repeat_disable;
uniform float faded = 1.0;
uniform mat4 to_house;
uniform vec2 corner;
uniform vec2 extent;
uniform int storeys = 0;
uniform float floors[8];
// How much light there is outside, 0 at night and 1 by day.
uniform float outside = 1.0;
// Fires and lamps inside, in the space of the house, with their strength.
uniform vec4 fires[6];
uniform int fire_count = 0;

// What is seen at a spot of the screen, in the space of the camera.
vec3 seen_at(vec2 uv, mat4 unproject) {
	vec4 view = unproject * vec4(uv * 2.0 - 1.0, max(textureLod(depth_picture, uv, 0.0).r, 0.000001), 1.0);
	return view.xyz / view.w;
}

// The shorter of two steps, so that the edge of a thing in front does not count.
vec3 shorter(vec3 a, vec3 b) {
	return dot(a, a) < dot(b, b) ? a : b;
}

void fragment() {
	float depth = textureLod(depth_picture, SCREEN_UV, 0.0).r;
	vec3 view = seen_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	mat4 to_room = to_house * INV_VIEW_MATRIX;
	vec3 at = (to_room * vec4(view, 1.0)).xyz;
	vec3 eye = to_room[3].xyz;
	vec2 dot_size = 1.0 / VIEWPORT_SIZE;
	vec3 across = shorter(seen_at(SCREEN_UV + vec2(dot_size.x, 0.0), INV_PROJECTION_MATRIX) - view, view - seen_at(SCREEN_UV - vec2(dot_size.x, 0.0), INV_PROJECTION_MATRIX));
	vec3 along = shorter(seen_at(SCREEN_UV + vec2(0.0, dot_size.y), INV_PROJECTION_MATRIX) - view, view - seen_at(SCREEN_UV - vec2(0.0, dot_size.y), INV_PROJECTION_MATRIX));
	vec3 facing = cross(across, along);
	facing = normalize(mat3(to_room) * (facing * -sign(dot(facing, view))) + vec3(0.0, 0.0000001, 0.0));
	vec2 uv = (at.xz - corner) / extent;
	vec3 light = vec3(1.0);
	if (depth > 0.000001 && uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		for (int i = storeys - 1; i >= 0; i--) {
			float high = at.y - floors[i];
			vec4 exact = textureLod(rooms_exact, vec3(uv, float(i)), 0.0);
			if (high < -0.09 || exact.b < 0.5) {
				continue;
			}
			vec2 here = textureLod(rooms, vec3(uv, float(i)), 0.0).rg;
			vec2 from = textureLod(rooms, vec3(uv, float(i + storeys)), 0.0).rg;
			if (faded < 1.0) {
				here.r = mix(textureLod(rooms_before, vec3(uv, float(i)), 0.0).r, here.r, faded);
				from = mix(textureLod(rooms_before, vec3(uv, float(i + storeys)), 0.0).rg, from, faded);
			}
			from = from * 2.0 - 1.0;
			float top = here.g * 16.0;
			// The upper side of the roof is outdoors.
			if (high > top + 0.3 || (high > top - 0.5 && facing.y > 0.2)) {
				continue;
			}
			// So are the steps between its slabs, which face down: a little closer to the eye is
			// above the roof.
			if (high > top - 0.05) {
				vec3 nearer = at + normalize(eye - at) * 0.35;
				vec4 there = textureLod(rooms_exact, vec3((nearer.xz - corner) / extent, float(i)), 0.0);
				if (there.b < 0.5 || nearer.y - floors[i] > there.g * 16.0 + 0.1) {
					continue;
				}
			}
			float field = here.r * 2.0 * mix(1.0, 0.75, smoothstep(1.8, 4.5, high));
			// What faces the window gets more than what has it behind.
			field *= 1.0 + dot(facing.xz, from) * (facing.y > -0.3 ? 0.85 : 0.5) + facing.y * length(from) * 0.15;
			// Darkness outside makes the difference smaller, and fires light what is around them.
			field = mix(max(field, 0.45), field, outside);
			float sky = mix(0.05, 1.0, outside);
			float fire = 0.0;
			for (int f = 0; f < fire_count; f++) {
				vec3 way = fires[f].xyz - at;
				fire += fires[f].w * 1.6 / (0.6 + dot(way, way) * 0.55);
			}
			// The glow of a fire comes back from the walls, also to where its flames do not shine.
			light = (sky * field + fire) / (sky + fire) * mix(vec3(1.0), vec3(1.08, 1.0, 0.68), fire / (sky + fire));
			break;
		}
	}
	ALBEDO = multiplied(light);
}
