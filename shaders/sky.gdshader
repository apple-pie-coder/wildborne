shader_type sky;
render_mode use_half_res_pass;
// Sun-driven sky with drifting clouds, stars and a moon.

uniform vec3 sun_direction = vec3(0.3, 0.8, 0.2);
uniform vec3 moon_direction = vec3(-0.3, 0.5, -0.2);
uniform vec3 zenith : source_color = vec3(0.12, 0.27, 0.55);
uniform vec3 horizon : source_color = vec3(0.60, 0.70, 0.80);
uniform vec3 sun_colour : source_color = vec3(1.0, 0.85, 0.62);
uniform float glow = 0.4;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;
// A closed grey sheet instead of single clouds.
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform vec2 cloud_drift = vec2(0.0);
uniform vec3 cloud_light : source_color = vec3(1.0);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.5, 0.58);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

float clouds(vec2 p) {
	float n = texture(cloud_noise, p).r * 0.62 + texture(cloud_noise, p * 2.7 + 0.31).r * 0.26 + texture(cloud_noise, p * 7.1 - 0.17).r * 0.12;
	return smoothstep(1.0 - cloud_cover * 0.78, 1.18 - cloud_cover * 0.55, n + 0.12);
}

float star_field(vec3 d) {
	vec3 cell = floor(d * 170.0);
	float h = fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
	float spot = 1.0 - smoothstep(0.0, 0.42, length(fract(d * 170.0) - 0.5));
	return step(0.9935, h) * spot * (0.12 + 0.88 * pow(fract(h * 917.0), 3.0));
}

void sky() {
	if (AT_HALF_RES_PASS) {
		vec4 result = vec4(0.0);
		if (EYEDIR.y > 0.015) {
			vec2 p = EYEDIR.xz / (EYEDIR.y + 0.14) * 0.085 + cloud_drift;
			float density = mix(clouds(p), 1.0, overcast * 0.94);
			if (density > 0.0) {
				float towards_sun = clouds(p + normalize(sun_direction.xz + 0.001) * 0.013);
				float lit = clamp(1.0 - towards_sun * 0.75 + (1.0 - density) * 0.35, 0.0, 1.0);
				// Even a closed sheet has darker and lighter folds.
				float folds = texture(cloud_noise, p * 0.9).r * 0.6 + texture(cloud_noise, p * 2.9 + 0.4).r * 0.4;
				lit = mix(lit, smoothstep(0.25, 0.8, folds), overcast);
				vec3 colour = mix(cloud_shadow, cloud_light, lit);
				colour += sun_colour * pow(max(dot(EYEDIR, sun_direction), 0.0), 12.0) * (1.0 - density) * 0.8 * (1.0 - night) * (1.0 - overcast);
				result = vec4(colour, density * smoothstep(0.015, 0.16, EYEDIR.y));
			}
		}
		COLOR = result.rgb;
		ALPHA = result.a;
	} else {
		float up = max(EYEDIR.y, 0.0);
		vec3 colour = mix(horizon, zenith, 1.0 - exp(-up * 3.6));
		float facing = max(dot(EYEDIR, sun_direction), 0.0);
		float day = 1.0 - night;
		colour += sun_colour * (pow(facing, 6.0) * 0.20 + pow(facing, 64.0) * 0.45) * glow * exp(-up * 1.8);
		colour += sun_colour * smoothstep(0.99935, 0.99975, facing) * 16.0 * smoothstep(-0.02, 0.02, EYEDIR.y) * day;
		float moon = dot(EYEDIR, moon_direction);
		float disc = smoothstep(0.99955, 0.99970, moon);
		colour += vec3(0.80, 0.85, 0.95) * (disc * 1.6 + pow(max(moon, 0.0), 900.0) * 0.10) * night;
		colour += vec3(0.85, 0.90, 1.0) * star_field(EYEDIR) * night * (1.0 - disc) * smoothstep(0.02, 0.25, EYEDIR.y) * 2.4;
		colour = mix(colour, horizon * 0.55, smoothstep(0.0, -0.18, EYEDIR.y));
		if (!AT_CUBEMAP_PASS || true) {
			colour = mix(colour, HALF_RES_COLOR.rgb, HALF_RES_COLOR.a);
		}
		COLOR = colour;
	}
}
