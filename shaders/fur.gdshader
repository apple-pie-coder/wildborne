shader_type spatial;
render_mode depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;
// One layer of fur. Several of these, each a little farther out, stand for the hair.
// COLOR.r of the mesh says how long the hair is there.

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float layer : hint_range(0.0, 1.0) = 0.5;
uniform float hair_metres = 0.03;
uniform float hairs = 420.0;
uniform float unit = 1.0;
// How much single hairs are banded: pale in the middle, dark at the tip.
uniform float banded : hint_range(0.0, 1.0) = 0.0;
instance uniform float wetness = 0.0;

varying float grown;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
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
	// Hairs lean together into tufts, more so towards their tips.
	vec2 tuft = UV * hairs / 11.0;
	vec2 lean = vec2(soft_noise(tuft), soft_noise(tuft + 31.0)) - 0.5;
	vec2 at = UV * hairs + lean * layer * layer * 9.0;
	vec2 cell = floor(at);
	float tall = hash(cell) * mix(1.0, 0.62 + 0.62 * soft_noise(tuft * 1.7 + 11.0), 0.7);
	float gap = length(fract(at) - 0.5) * 1.5;
	if (grown < 0.04 || tall < layer * 0.86 || gap > 1.05 - layer * 0.75) {
		discard;
	}
	vec3 tone = texture(coat, UV + lean * layer * 0.006).rgb * tint.rgb;
	float kind = hash(cell + 7.0);
	float long_hair = smoothstep(0.04, 0.45, grown);
	// Dark between the roots, light where the sun reaches.
	vec3 shaded = tone * mix(1.0, mix(0.50, 1.24, smoothstep(0.0, 0.9, layer)), long_hair) * mix(0.86, 1.12, kind);
	float tip = smoothstep(0.62, 0.88, layer / max(tall, 0.05)) * step(kind, 0.62);
	float band = smoothstep(0.30, 0.50, layer) * (1.0 - smoothstep(0.62, 0.80, layer));
	shaded *= mix(1.0, mix(1.0 + 0.45 * band, 0.30, tip), banded * long_hair);
	ALBEDO = shaded * mix(1.0, 0.6, wetness);
	ROUGHNESS = 0.95;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.0, 1.0), 0.15));
}
