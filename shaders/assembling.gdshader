shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// A house part or a station while it is being put up: every log and board of it flies in
// by itself and settles. Made by scripts/building/assembling.gd, which writes the middle of
// each piece into CUSTOM0 and its turn, from 0 to 1, into the last number.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_picture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
uniform float roughness = 1.0;
uniform float specular = 0.3;
// 0 nothing is there yet, 1 everything stands.
instance uniform float share : hint_range(0.0, 1.0) = 1.0;
// Models of one piece rise out of the ground instead.
instance uniform float lifts = 0.8;

mat3 turned(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	float o = 1.0 - c;
	return mat3(
		vec3(o * axis.x * axis.x + c, o * axis.x * axis.y + axis.z * s, o * axis.z * axis.x - axis.y * s),
		vec3(o * axis.x * axis.y - axis.z * s, o * axis.y * axis.y + c, o * axis.y * axis.z + axis.x * s),
		vec3(o * axis.z * axis.x + axis.y * s, o * axis.y * axis.z - axis.x * s, o * axis.z * axis.z + c));
}

void vertex() {
	// Each piece needs this share of the whole time.
	const float FLIGHT = 0.34;
	float mine = clamp((share - CUSTOM0.w * (1.0 - FLIGHT)) / FLIGHT, 0.0, 1.0);
	float left = 1.0 - mine;
	// Falls in, and springs back a little where it lands.
	float gap = left * left * (1.0 + 0.0) - sin(min(mine * 1.25, 1.0) * 3.1416) * 0.05 * step(0.8, mine);
	float seed = fract(sin(dot(CUSTOM0.xyz, vec3(12.99, 78.23, 37.72))) * 43758.5);
	vec3 axis = normalize(vec3(seed - 0.5, 0.35, fract(seed * 7.3) - 0.5));
	mat3 turn = turned(axis, gap * (seed - 0.5) * 2.2);
	float grown = smoothstep(0.0, 0.22, mine);
	VERTEX = CUSTOM0.xyz + turn * (VERTEX - CUSTOM0.xyz) * grown;
	VERTEX += vec3((seed - 0.5) * 0.9, lifts, (fract(seed * 3.7) - 0.5) * 0.9) * gap;
	NORMAL = turn * NORMAL;
	TANGENT = turn * TANGENT;
}

void fragment() {
	ALBEDO = albedo.rgb * texture(albedo_picture, UV).rgb;
	NORMAL_MAP = texture(normal_picture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
