// What hair, beards, brows and lashes have in common. Light runs along a hair, so it shows two
// bands: a pale one from its surface and one in its own colour from inside.
// COLOR: tone of the card, way from the root to the tip, how much light gets there.
// Fine hairs melt away in the small versions of the picture; ALPHA keeps as much of them as there
// was. They are darker where they grow and a little lighter where the sun has been at them. The
// directions belong to the whole head of hair and not to one side of a card.

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(0.3, 0.2, 0.12);
// White hair and dark hair among it, 0 to 1.
uniform float greying = 0.0;
uniform float gloss = 1.0;

varying vec3 along;
varying float shift;

float band(vec3 hair, vec3 between, float sharp) {
	float dotted = dot(hair, between);
	return smoothstep(-1.0, 0.0, dotted) * pow(sqrt(max(1.0 - dotted * dotted, 0.0)), sharp);
}

#define STRANDS \
	vec4 hair = texture(strands, UV); \
	float small = max(textureQueryLod(strands, UV).x, 0.0); \
	ALPHA = clamp(hair.a * (1.0 + small * 0.30), 0.0, 1.0); \
	float tone = mix(0.42, 1.52, hair.r) * mix(0.94, 1.06, COLOR.r); \
	tone *= mix(0.62, 1.0, smoothstep(0.0, 0.35, COLOR.g)) * mix(1.0, 1.18, smoothstep(0.5, 1.0, COLOR.g)); \
	vec3 own = mix(tint, vec3(0.62, 0.61, 0.59), greying * step(0.52, fract(COLOR.r * 7.3 + hair.g * 1.7))); \
	ALBEDO = own * tone * mix(0.45, 1.0, COLOR.b); \
	AO = mix(0.35, 1.0, COLOR.b); \
	AO_LIGHT_AFFECT = 0.5; \
	ROUGHNESS = 0.75; \
	SPECULAR = 0.06; \
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL; \
	along = normalize(BINORMAL); \
	shift = hair.g * 2.0 - 1.0;

#define SHINE \
	vec3 between = normalize(LIGHT + VIEW); \
	float facing = dot(NORMAL, LIGHT); \
	float along_light = dot(along, LIGHT); \
	float lit = clamp((facing + 0.35) / 1.35, 0.0, 1.0) * mix(1.0, sqrt(max(1.0 - along_light * along_light, 0.0)), 0.5); \
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI; \
	float open = clamp(facing * 2.0 + 0.4, 0.0, 1.0); \
	float pale = band(normalize(along + NORMAL * (0.10 + shift * 0.10)), between, 90.0); \
	float deep = band(normalize(along + NORMAL * (-0.12 + shift * 0.14)), between, 16.0); \
	SPECULAR_LIGHT += (mix(vec3(0.010), ALBEDO, 0.10) * pale + ALBEDO * 0.26 * deep) * gloss * open * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
