shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap, specular_schlick_ggx;
// Leaves, needles and grass. COLOR.r is how far it sways, .g its phase, .b shading.

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cutoff : hint_range(0.0, 1.0) = 0.42;
uniform float sway = 0.12;
uniform float flutter = 0.03;
uniform float translucency = 0.35;
uniform float hue_variation = 0.12;
// Zero keeps it visible at any distance.
uniform float fade_distance = 0.0;

global uniform vec2 wind_direction;
global uniform float wind_strength;

varying float shade;
varying vec3 instance_tint;
varying float fade;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 0.9 + dot(root.xz, vec2(0.045, 0.06))) * 0.5 + sin(TIME * 2.1 + root.x * 0.21) * 0.25 + 0.55;
	float leaf = sin(TIME * (4.5 + COLOR.g * 3.0) + COLOR.g * 40.0 + world.x * 1.7);
	vec3 push = vec3(wind_direction.x, 0.0, wind_direction.y) * gust * sway * COLOR.r * wind_strength;
	push += vec3(leaf, leaf * 0.6, -leaf) * flutter * min(COLOR.r * 2.0, 1.0) * wind_strength;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	shade = COLOR.b;
	float a = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	instance_tint = mix(vec3(1.0), vec3(1.0 + a * 0.9, 1.0 + a * 0.25, 0.82), hue_variation) * mix(0.84, 1.10, fract(a * 7.3));
	fade = 1.0;
	if (fade_distance > 0.0) {
		fade = 1.0 - smoothstep(fade_distance * 0.72, fade_distance, distance(root, CAMERA_POSITION_WORLD));
		VERTEX *= mix(0.4, 1.0, fade);
	}
}

void fragment() {
	vec4 c = texture(picture, UV);
	// Mipmaps thin leaves out with distance. Growing alpha back keeps crowns full.
	vec2 texels = UV * vec2(textureSize(picture, 0));
	float level = max(0.0, 0.5 * log2(max(dot(dFdx(texels), dFdx(texels)), dot(dFdy(texels), dFdy(texels)))));
	float alpha = c.a * (1.0 + level * 0.13) * step(0.02, fade);
	// Dissolves right in front of the lens, so branches never fill the screen.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	alpha *= step(grain, smoothstep(0.35, 1.5, -VERTEX.z));
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALBEDO = c.rgb * tint * instance_tint * mix(0.42, 1.0, shade);
	// Shading normals follow the crown, not the card, so do not flip them.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.82;
	SPECULAR = 0.22;
	AO = mix(0.5, 1.0, shade);
	BACKLIGHT = c.rgb * tint * vec3(1.0, 1.0, 0.45) * translucency * shade;
}
