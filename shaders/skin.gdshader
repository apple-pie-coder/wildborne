shader_type spatial;
// Skin: light goes in, is coloured and comes out a little further on, so that shadows end in red.
// Hair and beard darken it where they grow, which also hides the skin between the hairs.
// COLOR on the head: 1 - where hair grows, 1 - where a beard grows, how much light gets there.
// The rest of the body has no colours and reads as white.

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hair_tint : source_color = vec3(0.3, 0.2, 0.12);
uniform vec3 beard_tint : source_color = vec3(0.3, 0.2, 0.12);
// How much of the scalp and of the jaw is covered, 0 to 1.
uniform float scalp = 0.0;
uniform float stubble = 0.0;
// Pores on one turn of the picture of the skin.
const float FINE = 34.0;

void fragment() {
	vec3 base = texture(skin, UV).rgb * 0.93;
	vec4 fine = texture(pores, UV * FINE);
	float hollow = COLOR.b;
	// Lips are redder than the rest, and wetter.
	float lips = smoothstep(0.17, 0.30, base.r - base.g * 1.25) * smoothstep(0.1, 0.3, base.r);
	// Many small dots rather than paint: denser towards the middle of where it grows.
	float dots = 0.55 + 0.9 * (fine.b - 0.75) * 2.0;
	float on_head = smoothstep(0.02, 0.75, 1.0 - COLOR.r) * scalp;
	float on_jaw = smoothstep(0.0, 1.0, 1.0 - COLOR.g) * stubble;
	base = mix(base, hair_tint * 0.62, clamp(on_head * mix(dots, 1.0, scalp * scalp), 0.0, 0.94));
	base = mix(base, beard_tint * 0.42, clamp(on_jaw * dots, 0.0, 0.9));
	// What is reflected in a hollow has touched skin before.
	ALBEDO = base * mix(vec3(0.62, 0.42, 0.36), vec3(1.0), smoothstep(0.1, 0.85, hollow));
	AO = mix(0.25, 1.0, hollow);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = mix(0.62, 0.42, lips);
	SPECULAR = 0.25;
	NORMAL_MAP = vec3(fine.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.32 * (1.0 - lips * 0.6);
}

float gloss(float rough, float facing_half, float to_half) {
	float a = rough * rough;
	float a2 = a * a;
	float d = facing_half * facing_half * (a2 - 1.0) + 1.0;
	float k = max(to_half * to_half, 0.1) * (rough * 4.0 + 2.0);
	return a2 / (PI * d * d * k);
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 between = normalize(LIGHT + VIEW);
	float facing_half = clamp(dot(NORMAL, between), 0.0, 1.0);
	float to_half = clamp(dot(LIGHT, between), 0.0, 1.0);
	// Red light gets furthest around the edge.
	vec3 around = vec3(0.26, 0.13, 0.09);
	vec3 lit = pow(clamp((vec3(facing) + around) / (1.0 + around), 0.0, 1.0), vec3(1.0) + around);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
	float open = clamp(facing, 0.0, 1.0);
	// A broad shine of the skin and a small one of what is on it.
	float shine = gloss(ROUGHNESS, facing_half, to_half) * 0.72 + gloss(ROUGHNESS * 0.62, facing_half, to_half) * 0.28;
	SPECULAR_LIGHT += vec3(0.022) * shine * open * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
