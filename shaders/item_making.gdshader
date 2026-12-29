shader_type canvas_item;
// The picture of something that is being made. It fills with colour from below, with a
// glowing edge where the work is going on. Above that only its shape can be seen.

uniform float done : hint_range(0.0, 1.0) = 0.0;
// 1 while somebody works on it, 0 while it waits.
uniform float working : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float wave = (sin(UV.x * 17.0 + TIME * 3.1) * 0.012 + sin(UV.x * 31.0 - TIME * 4.3) * 0.007) * working;
	float edge = mix(0.95, 0.04, done) + wave;
	float made = smoothstep(edge - 0.012, edge + 0.012, UV.y);
	float grey = dot(picture.rgb, vec3(0.3, 0.55, 0.15));
	vec3 ghost = vec3(0.86, 0.83, 0.72) * (0.30 + grey * 0.62);
	float glow = exp(-abs(UV.y - edge) * 34.0) * (0.35 + 0.65 * working) * step(0.002, done) * step(done, 0.998);
	COLOR.rgb = mix(ghost, picture.rgb, made) + vec3(1.0, 0.60, 0.25) * glow;
	COLOR.a = picture.a * mix(0.62, 1.0, max(made, glow));
}
