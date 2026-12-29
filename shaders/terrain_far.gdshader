shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The same ground as terrain.gdshader, seen from so far away that one reading of
// each texture is enough. Left out where real chunks are loaded.

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D grass_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D shore_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;

global uniform vec3 near_ground;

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
	// Coarse ground cuts corners. Close to the real chunks it hides a little lower.
	VERTEX.y -= 3.0 * (1.0 - smoothstep(near_ground.z, near_ground.z + 120.0, distance(world_position.xz, near_ground.xy)));
}

void fragment() {
	vec2 p = world_position.xz;
	if (distance(p, near_ground.xy) < near_ground.z) {
		discard;
	}
	vec3 broad = texture(variation, p * 0.0065).rgb;
	float patches = texture(variation, p * 0.041).r;
	vec3 grass = texture(grass_colour, p * 0.08).rgb * mix(vec3(0.82, 0.84, 0.74), vec3(1.14, 1.08, 0.98), broad.g);
	grass = mix(grass, grass * vec3(1.35, 1.12, 0.72), smoothstep(0.50, 0.80, broad.r) * 0.6);
	grass = mix(grass, vec3(dot(grass, vec3(0.45))) * vec3(1.55, 1.22, 0.62), max(detail.y * 0.75, season_look.w * 0.62));
	vec3 forest = texture(forest_colour, p * 0.09).rgb * mix(0.78, 1.12, broad.b);
	vec3 rock = mix(texture(rock_colour, p * 0.03).rgb, texture(rock_colour, world_position.xy * 0.03 + world_position.zz * 0.02).rgb, 0.5) * mix(0.8, 1.15, patches);
	float w_rock = smoothstep(0.86, 0.72, world_normal.y + (patches - 0.5) * 0.10);
	// From afar a wood is a dark carpet of crowns, not its floor.
	vec3 crowns = vec3(0.036, 0.058, 0.026) * mix(0.8, 1.3, patches);
	vec3 colour = mix(grass, mix(forest, crowns, 0.75), smoothstep(0.30, 0.75, cover.r + (patches - 0.5) * 0.55));
	colour = mix(colour, forest * vec3(0.52, 0.47, 0.36), smoothstep(0.25, 0.8, cover.b + (patches - 0.5) * 0.7) * 0.8);
	colour = mix(colour, texture(shore_colour, p * 0.07).rgb, smoothstep(1.4, 0.5, detail.x));
	colour = mix(colour, rock, w_rock);
	colour *= mix(1.0, 0.68, lying.y);
	float snow = max(smoothstep(0.35, 0.65, cover.g + (patches - 0.5) * 0.35), smoothstep(0.03, 0.20, lying.x + (patches - 0.5) * 0.08)) * smoothstep(0.62, 0.82, world_normal.y + (patches - 0.5) * 0.12);
	ALBEDO = mix(colour, SNOW_COLOUR * mix(0.90, 1.05, broad.b), snow);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
