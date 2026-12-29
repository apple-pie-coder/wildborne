shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_always;

#include "res://shaders/weather.gdshaderinc"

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

// How far the wind has pushed the waves so far.
global uniform vec2 wind_travel;
global uniform float wind_strength;
global uniform vec3 near_ground;
// The dark sky mirrored in the water. Too faint for the reflection of the sky itself.
global uniform vec3 night_sheen;

varying vec3 world_position;
varying vec2 stream;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stream = flows ? (COLOR.rg - 0.5) * 6.0 : vec2(0.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

float scene_distance(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth, uv).r, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec2 p = world_position.xz;
	if (distant_only && distance(p, near_ground.xy) < near_ground.z) {
		discard;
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
	float see_through = exp(-thickness * clarity * 0.42);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 below = textureLod(screen, bent, thickness * 0.4).rgb;
	vec3 body = mix(deep, shallow, exp(-thickness * 0.55));
	ALBEDO = body * (1.0 - see_through);
	EMISSION = below * mix(vec3(0.62, 0.80, 0.76), vec3(1.0), see_through) * see_through * (1.0 - fresnel);
	float grazing = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	EMISSION += night_sheen * (0.15 + 0.85 * grazing) * (0.7 + (n.x + n.y - 1.0) * 1.6) * smoothstep(0.0, 0.6, thickness);
	// A thin moving line where the water meets the shore.
	float lap = 0.10 + 0.05 * sin(TIME * 1.1 + (n.x + n.y) * 9.0 + p.x * 0.4);
	float foam = smoothstep(lap, 0.0, thickness) * smoothstep(0.42, 0.62, c.x + n.y * 0.25);
	ALBEDO = mix(ALBEDO, vec3(0.62, 0.66, 0.64), foam * 0.55);
	ROUGHNESS = mix(0.06, 0.24, distant);
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.0, 0.05, thickness);
}
