// The clouds, for the sky that shows them and for the shadows they throw.
// The same sums as in scripts/weather/clouds.gd.

uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

float clouds(vec2 p) {
	float n = texture(cloud_noise, p).r * 0.62 + texture(cloud_noise, p * 2.7 + 0.31).r * 0.26 + texture(cloud_noise, p * 7.1 - 0.17).r * 0.12;
	return smoothstep(1.0 - cloud_cover * 0.78, 1.18 - cloud_cover * 0.55, n + 0.12);
}
