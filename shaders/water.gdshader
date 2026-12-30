shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_always;

#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/stars.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow : source_color = vec3(0.10, 0.20, 0.17);
uniform vec3 deep : source_color = vec3(0.012, 0.045, 0.055);
uniform float clarity = 2.4;
// Rivers carry their direction and speed in the vertex colour.
uniform bool flows = false;
// Only drawn beyond the loaded chunks.
uniform bool distant_only = false;
// Lakes and rivers do in winter, the sea does not.
uniform bool freezes = false;

// How far the wind has pushed the waves so far.
global uniform vec2 wind_travel;
global uniform float wind_strength;
global uniform vec3 near_ground;
// The dark sky mirrored in the water. Too faint for the reflection of the sky itself.
global uniform vec3 night_sheen;
// Towards the moon, and how bright it is: 0 by day and behind clouds.
global uniform vec4 moon_now;
// Fires, torches and lanterns: where they are with their strength, and their colours below.
// Made by scripts/world/water_lights.gd.
global uniform sampler2D lights_now : filter_nearest, repeat_disable;
const int LIGHTS = 8;

varying vec3 world_position;
varying vec2 stream;
// Metres of ice, and snow on it.
varying vec2 frost;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stream = flows ? (COLOR.rg - 0.5) * 6.0 : vec2(0.0);
	frost = vec2(0.0);
	if (freezes) {
		// The same sums as in scripts/world/ice.gd.
		float still = 1.0 - smoothstep(0.3, 1.15, length(stream));
		frost = vec2(ice_on(world_position) * mix(1.2, 0.85, COLOR.b) * still, weather_on(world_position).x);
	}
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

float scene_distance(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth, uv).r, 1.0);
	return -view.z / view.w;
}

vec2 dice(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

// Lines that run along the borders of irregular cells.
float cracks(vec2 at, float wide) {
	vec2 cell = floor(at);
	vec2 inside = fract(at);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 step_ = vec2(float(x), float(y));
			float far = length(step_ + dice(cell + step_) - inside);
			if (far < first) {
				second = first;
				first = far;
			} else if (far < second) {
				second = far;
			}
		}
	}
	return 1.0 - smoothstep(0.0, wide, second - first);
}

// How many of the ripples too small to be seen are tilted so that they mirror a light into the eye.
// `lean` is the slope of the waves that can be seen, `rough` how much the others stray from it.
float glint(vec3 to_light, vec3 to_eye, vec2 lean, float rough) {
	vec3 half_way = normalize(to_light + to_eye);
	vec2 off = half_way.xz / max(half_way.y, 0.03) - lean;
	return exp(-dot(off, off) / (2.0 * rough * rough)) / (rough * rough) * (0.02 + 0.98 * pow(1.0 - clamp(dot(half_way, to_eye), 0.0, 1.0), 5.0));
}

// The moon, the stars and the fires on the water.
vec3 lights_on_water(vec3 at, vec3 to_eye, vec2 lean, float rough) {
	vec3 sum = vec3(0.0);
	if (moon_now.w > 0.0) {
		sum += vec3(0.80, 0.87, 1.0) * moon_now.w * min(glint(moon_now.xyz, to_eye, lean, rough + 0.006) * 0.0030, 3.0);
		vec3 mirrored = reflect(-to_eye, normalize(vec3(lean.x, 1.0, lean.y)));
		sum += vec3(0.85, 0.90, 1.0) * star_field(vec3(mirrored.x, abs(mirrored.y), mirrored.z)) * moon_now.w * smoothstep(0.05, 0.02, rough) * 0.35;
	}
	for (int i = 0; i < LIGHTS; i++) {
		vec4 light = texelFetch(lights_now, ivec2(i, 0), 0);
		if (light.w <= 0.0) {
			break;
		}
		vec3 way = light.xyz - at;
		float far = length(way);
		if (way.y > 0.0) {
			// Up close a flame is large and blurs its own image.
			float wide = sqrt(rough * rough + 0.03 / (far * far));
			sum += texelFetch(lights_now, ivec2(i, 1), 0).rgb * light.w * min(glint(way / far, to_eye, lean, wide) * 0.11 / (1.0 + far * far * 0.02), 4.0);
		}
	}
	return sum;
}

void fragment() {
	vec2 p = world_position.xz;
	if (distant_only && distance(p, near_ground.xy) < near_ground.z) {
		discard;
	}
	bool from_below = !FRONT_FACING;
	float cover = 0.0;
	if (frost.x > 0.0005) {
		// Grows together from patches.
		float patchy = texture(ripples, p * 0.021).x * 0.6 + texture(ripples, p * 0.13).y * 0.4;
		cover = smoothstep(0.0, 0.12, frost.x / 0.018 - patchy * 1.1 - 0.05);
	}
	vec2 drift = wind_travel;
	vec3 a = texture(ripples, p * 0.055 + drift * 0.012).xyz;
	vec3 b = texture(ripples, p.yx * 0.13 - drift * 0.021).xyz;
	vec3 c = texture(ripples, p * 0.41 + drift.yx * 0.034).xyz;
	vec3 n = (a + b + c) / 3.0;
	float speed = length(stream);
	if (speed > 0.05) {
		// Two copies drift with the stream and take turns, so neither is stretched for long.
		float t = TIME * 0.45;
		vec2 one = fract(t) * stream / 0.45;
		vec2 two = fract(t + 0.5) * stream / 0.45;
		vec3 first = texture(ripples, (p - one) * 0.20).xyz;
		vec3 second = texture(ripples, (p - two) * 0.20 + 0.5).xyz;
		n = mix(n, mix(first, second, abs(fract(t) * 2.0 - 1.0)), clamp(speed * 1.2, 0.0, 0.85));
	}
	float distant = smoothstep(20.0, 140.0, length(VERTEX));
	if (weather_now.x > 0.01 && distant < 0.3) {
		n.xy += rain_rings(p, TIME) * 0.35 * min(weather_now.x * 2.0, 1.0) * (1.0 - distant * 3.0);
	}
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(0.55, 0.16, distant) * clamp(wind_strength, 0.35, 1.8);

	float surface = -VERTEX.z;
	vec2 bent = SCREEN_UV + (n.xy - 0.5) * 0.045 * clamp(scene_distance(SCREEN_UV, INV_PROJECTION_MATRIX) - surface, 0.0, 1.0);
	float behind = scene_distance(bent, INV_PROJECTION_MATRIX);
	if (behind < surface) {
		bent = SCREEN_UV;
		behind = scene_distance(bent, INV_PROJECTION_MATRIX);
	}
	float thickness = max(behind - surface, 0.0);
	if (from_below) {
		// The sky shows only straight above, further out the surface is a mirror.
		float up = clamp(dot(normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz), vec3(0.0, 1.0, 0.0)) + (n.x + n.y - 1.0) * 0.55, 0.0, 1.0);
		vec3 sky = textureLod(screen, SCREEN_UV + (n.xy - 0.5) * 0.12, 1.5).rgb;
		vec3 light = textureLod(screen, vec2(0.5), 7.0).rgb;
		ALBEDO = vec3(0.0);
		EMISSION = mix(light * vec3(0.10, 0.24, 0.25) + deep * 0.3, sky * vec3(0.80, 0.95, 0.95), smoothstep(0.52, 0.80, up));
		EMISSION = mix(EMISSION, light * vec3(0.36, 0.52, 0.54) * (0.7 + 0.5 * n.x) * exp(-frost.x * 5.0), cover);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		ALPHA = 1.0;
	} else {
	float see_through = exp(-thickness * clarity * 0.42);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 below = textureLod(screen, bent, thickness * 0.4).rgb;
	vec3 body = mix(deep, shallow, exp(-thickness * 0.55));
	ALBEDO = body * (1.0 - see_through);
	EMISSION = below * mix(vec3(0.62, 0.80, 0.76), vec3(1.0), see_through) * see_through * (1.0 - fresnel);
	float grazing = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	EMISSION += night_sheen * (0.15 + 0.85 * grazing) * (0.7 + (n.x + n.y - 1.0) * 1.6) * smoothstep(0.0, 0.6, thickness);
	vec2 lean = (n.xy * 2.0 - 1.0) * mix(0.55, 0.16, distant) * clamp(wind_strength, 0.35, 1.8);
	EMISSION += lights_on_water(world_position, normalize(CAMERA_POSITION_WORLD - world_position), lean, mix(0.018, 0.19, smoothstep(3.0, 55.0, length(VERTEX))) * clamp(wind_strength, 0.6, 1.8)) * smoothstep(0.0, 0.3, thickness);
	// A thin moving line where the water meets the shore.
	float lap = 0.10 + 0.05 * sin(TIME * 1.1 + (n.x + n.y) * 9.0 + p.x * 0.4);
	float foam = smoothstep(lap, 0.0, thickness) * smoothstep(0.42, 0.62, c.x + n.y * 0.25);
	ALBEDO = mix(ALBEDO, vec3(0.62, 0.66, 0.64), foam * 0.55);
	ROUGHNESS = mix(0.06, 0.24, distant);
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.0, 0.05, thickness);
	if (cover > 0.0) {
		float far = 1.0 - smoothstep(25.0, 90.0, length(VERTEX));
		float cloudy = texture(ripples, p * 0.045 + 0.3).x * 0.65 + texture(ripples, p * 0.31).y * 0.35;
		float lines = max(cracks(p * 0.23 + (n.xy - 0.5) * 0.35, 0.022), cracks(p * 0.71 + 5.0, 0.035) * 0.45) * far * smoothstep(0.02, 0.05, frost.x);
		// Clear and dark while it is thin, white from the air in it later on.
		float white = clamp(smoothstep(0.02, 0.22, frost.x) * 0.55 + smoothstep(0.42, 0.75, cloudy) * 0.30, 0.0, 1.0);
		vec3 ice = mix(mix(body * 0.9, vec3(0.10, 0.20, 0.23), 0.5), vec3(0.50, 0.62, 0.68), white);
		ice = mix(ice, vec3(0.78, 0.86, 0.90), lines * 0.75);
		// The wind sweeps parts of it bare, in long tongues, and lays small drifts on the rest.
		float swept = texture(ripples, p * vec2(0.0062, 0.017) + 0.61).x * 0.6 + texture(ripples, p * vec2(0.021, 0.055)).y * 0.4;
		float drifts = texture(ripples, p * vec2(0.09, 0.21) + 0.17).x;
		float snowed = smoothstep(0.10, 0.45, frost.y + (cloudy - 0.5) * 0.55 - smoothstep(0.50, 0.62, swept) * 0.9) * min(frost.x * 30.0, 1.0);
		ice = mix(ice, SNOW_COLOUR * mix(0.90, 1.06, smoothstep(0.30, 0.70, drifts)), snowed);
		ALBEDO = mix(ALBEDO, ice, cover);
		EMISSION *= 1.0 - cover * mix(0.72, 1.0, max(white, snowed));
		ROUGHNESS = mix(ROUGHNESS, mix(0.16 + white * 0.22, 0.92, snowed), cover);
		// Ice lies still: only a trace of the waves is left in it.
		NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0) + vec3(cloudy - 0.5, drifts - 0.5, 0.0) * mix(0.10, 0.38, snowed), cover);
		ALPHA = mix(ALPHA, 1.0, cover * smoothstep(0.0, 0.012, thickness));
	}
	}
}
