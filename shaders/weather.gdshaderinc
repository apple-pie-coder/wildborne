// What the weather has left on the ground, for every shader that shows something outdoors.
// Places differ only by how warm they are, see scripts/weather/ground_weather.gd.

global uniform sampler2D climate_map : filter_linear, repeat_disable;
// Corner of the map, one divided by its size, and how much a metre upwards cools.
global uniform vec4 climate_frame;
// Red is snow, green is wet, blue is metres of ice on a lake, from the coldest places on the left to the warmest.
global uniform sampler2D ground_weather : filter_linear, repeat_disable;
// Leaves turned, leaves fallen, fresh green, grass asleep.
global uniform vec4 season_look;
// Rain and snow in the air, thunder light, and seconds that rain has been falling.
global uniform vec4 weather_now;

// Snow and wet at a place in the world. Meant for vertex shaders.
vec2 weather_on(vec3 world) {
	float warmth = textureLod(climate_map, (world.xz - climate_frame.xy) * climate_frame.z, 0.0).r - max(world.y - 12.0, 0.0) * climate_frame.w;
	return textureLod(ground_weather, vec2(clamp(warmth, 0.0, 1.0) * (31.0 / 32.0) + 0.5 / 32.0, 0.5), 0.0).rg;
}

// Metres of ice on standing water at a place. See scripts/world/ice.gd for what takes away from it.
float ice_on(vec3 world) {
	float warmth = textureLod(climate_map, (world.xz - climate_frame.xy) * climate_frame.z, 0.0).r - max(world.y - 12.0, 0.0) * climate_frame.w;
	return textureLod(ground_weather, vec2(clamp(warmth, 0.0, 1.0) * (31.0 / 32.0) + 0.5 / 32.0, 0.5), 0.0).b;
}

const vec3 SNOW_COLOUR = vec3(0.70, 0.74, 0.80);

// Rings that raindrops leave on standing water, as a tilt of its surface.
vec2 rain_rings(vec2 at, float time) {
	vec2 tilt = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 place = at * (layer == 0 ? 2.6 : 3.7) + float(layer) * 7.31;
		vec2 cell = floor(place);
		vec2 inside = fract(place) - 0.5;
		float luck = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
		float beat = time * (0.9 + luck * 0.5) + luck * 17.0;
		float turn = fract(sin(dot(cell + floor(beat), vec2(269.5, 183.3))) * 43758.5453);
		vec2 away = inside - (vec2(turn, fract(turn * 57.3)) - 0.5) * 0.5;
		float far = length(away);
		float age = fract(beat);
		float ring = sin((far - age * 0.42) * 55.0) * smoothstep(0.07, 0.0, abs(far - age * 0.42)) * (1.0 - age);
		tilt += away / max(far, 0.001) * ring;
	}
	return tilt;
}
