shader_type spatial;
render_mode depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;
// One layer of fur. Several of these, each a little farther out, stand for the hair.
// COLOR.r of the mesh says how long the hair is there.

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer : hint_range(0.0, 1.0) = 0.5;
uniform float hair_metres = 0.03;
uniform float hairs = 420.0;
uniform float unit = 1.0;
instance uniform float wetness = 0.0;

varying float grown;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	grown = COLOR.r;
	vec3 out_way = NORMAL;
	VERTEX += out_way * hair_metres * layer * grown / unit;
	// Hair lies back and hangs down.
	vec3 down = normalize((inverse(MODEL_MATRIX) * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
	VERTEX += down * hair_metres * layer * layer * grown * 0.55 / unit;
}

void fragment() {
	vec2 at = UV * hairs;
	vec2 cell = floor(at);
	float tall = hash(cell);
	float gap = length(fract(at) - 0.5) * 1.5;
	if (grown < 0.04 || tall < layer * 0.92 || gap > 1.05 - layer * 0.75) {
		discard;
	}
	vec3 tone = texture(coat, UV).rgb;
	ALBEDO = tone * mix(1.0, mix(0.62, 1.22, layer), smoothstep(0.04, 0.45, grown)) * mix(0.9, 1.1, hash(cell + 7.0)) * mix(1.0, 0.6, wetness);
	ROUGHNESS = 0.95;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.0, 1.0), 0.15));
}
