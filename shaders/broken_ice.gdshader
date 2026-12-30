shader_type spatial;
render_mode cull_disabled, shadows_disabled;

// Loose pieces of ice and the crushed rim of a hole. Snow lies on top as on the ice around;
// the sides show clear ice with bands of air in it.
#include "res://shaders/weather.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_position;
varying vec3 world_normal;
varying float snow;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	snow = weather_on(world_position).x;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = world_position.xz;
	float fine = texture(ripples, p * 2.3).x;
	float rough = texture(ripples, p * 0.85 + 0.4).y * 0.6 + fine * 0.4;
	float top = smoothstep(0.45, 0.8, abs(world_normal.y));
	float bands = 0.5 + 0.5 * sin(world_position.y * 520.0 + fine * 9.0 + p.x * 14.0);
	vec3 side = mix(vec3(0.16, 0.33, 0.38), vec3(0.58, 0.74, 0.79), bands * 0.45 + smoothstep(0.4, 0.75, rough) * 0.4);
	vec3 face = mix(vec3(0.34, 0.47, 0.52), vec3(0.72, 0.80, 0.84), smoothstep(0.35, 0.68, rough));
	float covered = smoothstep(0.15, 0.6, snow + (rough - 0.5) * 1.1) * 0.9;
	face = mix(face, SNOW_COLOUR, covered);
	ALBEDO = mix(side, face, top);
	ROUGHNESS = mix(0.22 + rough * 0.25, 0.9, covered * top);
	SPECULAR = 0.35;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(ripples, p * 1.7).rgb, 0.45 * top);
	// The rim breaks up towards the outside, where its colour is 0.
	if (COLOR.a < 0.995) {
		if (rough * 0.75 + COLOR.a * 0.95 < 0.72) {
			discard;
		}
	}
}
