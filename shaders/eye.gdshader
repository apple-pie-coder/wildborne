shader_type spatial;
// An eye: the iris lies behind a clear, wet surface, the white is never quite white, and the lids
// throw their shadow on both. COLOR.b: how much light gets there.

uniform sampler2D parts : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 inner : source_color = vec3(0.45, 0.28, 0.13);
uniform vec3 outer : source_color = vec3(0.24, 0.14, 0.07);
// Both eyes lie in one picture: where their middles are, and how big they are there.
const vec2 FIRST = vec2(0.2915, 0.7065);
const vec2 SECOND = vec2(0.7050, 0.2960);
const float SIZE = 0.283;
const float IRIS = 0.45;
const float PUPIL = 0.40;
const float DEEP = 0.10;

void fragment() {
	vec2 middle = distance(UV, FIRST) < distance(UV, SECOND) ? FIRST : SECOND;
	vec2 at = (UV - middle) / SIZE;
	float far = length(at);
	float is_iris = 1.0 - smoothstep(IRIS - 0.035, IRIS + 0.02, far);
	// Looking at it from the side, one sees further under the clear surface.
	vec3 seen = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.35));
	vec2 deep = at - seen.xy / seen.z * DEEP * (1.0 - smoothstep(0.0, IRIS, far)) * vec2(1.0, -1.0);
	float r = length(deep) / IRIS;
	vec4 part = texture(parts, deep * (0.42 / IRIS) * 0.5 + 0.5);
	vec3 iris = mix(inner, outer, smoothstep(0.35, 0.85, r)) * mix(0.32, 1.35, part.r);
	iris *= 1.0 - 0.75 * smoothstep(0.78, 1.0, r);
	iris *= smoothstep(PUPIL - 0.05, PUPIL + 0.10, r);
	float white = texture(parts, at * 0.5 + 0.5).g;
	vec3 ball = mix(vec3(0.42, 0.13, 0.09), vec3(0.62, 0.57, 0.53), white) * mix(vec3(1.0), vec3(0.78, 0.52, 0.46), smoothstep(0.55, 1.0, abs(at.x)));
	float open = smoothstep(0.05, 0.75, COLOR.b);
	ALBEDO = mix(ball, iris, is_iris) * mix(vec3(0.20, 0.13, 0.12), vec3(1.0), open);
	AO = open;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = mix(0.24, 0.07, is_iris);
	SPECULAR = 0.5 * open;
}
