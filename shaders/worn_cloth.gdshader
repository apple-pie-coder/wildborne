shader_type spatial;
// Clothes that have been worn for long: faded, dirty in patches, rubbed through at last.
// Patches go by the picture's own axes, because a body moves inside its clothes.
render_mode cull_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float specular : hint_range(0.0, 1.0) = 0.4;
// 0 is new, 1 is rags.
uniform float wear : hint_range(0.0, 1.0) = 0.0;
// Patches along one side of the picture, and whether it can get holes at all.
uniform float patches = 7.0;
uniform float tears : hint_range(0.0, 1.0) = 1.0;

float dice(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float cloudy(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = fract(at);
	inside = inside * inside * (3.0 - 2.0 * inside);
	return mix(mix(dice(cell), dice(cell + vec2(1.0, 0.0)), inside.x), mix(dice(cell + vec2(0.0, 1.0)), dice(cell + vec2(1.0)), inside.x), inside.y);
}

void fragment() {
	vec4 picture = texture(albedo_picture, UV) * albedo;
	vec2 at = UV * patches;
	float fine = cloudy(at * 5.3 + 4.0);
	float rough_spots = cloudy(at) * 0.62 + cloudy(at * 2.3 + 9.0) * 0.26 + fine * 0.12;
	float holes = cloudy(at * 0.9 + 31.0) * 0.66 + cloudy(at * 2.9 + 17.0) * 0.22 + fine * 0.12;
	float grey = dot(picture.rgb, vec3(0.3, 0.59, 0.11));
	vec3 colour = mix(picture.rgb, mix(vec3(grey), picture.rgb, 0.5) * vec3(1.12, 1.04, 0.94), wear * 0.8);
	colour *= 1.0 - 0.6 * wear * smoothstep(0.45, 0.72, rough_spots);
	// Rubbed through from the middle of the wear on, and frayed around it.
	float gone = 1.0 - 0.36 * tears * smoothstep(0.5, 1.0, wear);
	if (tears > 0.0 && holes > gone) {
		discard;
	}
	float frayed = tears * smoothstep(gone - 0.055, gone, holes) * step(gone, 0.999);
	colour = mix(colour, vec3(0.26, 0.19, 0.12) * (0.5 + 0.9 * fine), frayed * 0.75);
	ALBEDO = colour;
	ROUGHNESS = mix(roughness, 1.0, wear * 0.8);
	SPECULAR = specular * (1.0 - 0.7 * wear);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= 0.45;
	}
}
