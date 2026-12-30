shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap, specular_schlick_ggx;
// Seaweed under water. It moves with the swell and not with the wind, and no snow lies on it.
// COLOR.r is how far it sways, .g its phase, .b shading, as in foliage.gdshader.

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cutoff : hint_range(0.0, 1.0) = 0.4;
uniform float sway = 0.16;

varying float shade;
varying vec3 instance_tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float swell = TIME * 0.8 + dot(root.xz, vec2(0.35, 0.21)) + COLOR.g * 2.5;
	vec3 push = vec3(sin(swell), sin(swell * 1.7) * 0.18, cos(swell * 0.83)) * sway * COLOR.r;
	// A second, quicker wave runs up along each blade.
	push.xz += vec2(sin(swell * 2.3 - COLOR.r * 5.0)) * sway * 0.3 * COLOR.r;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	shade = COLOR.b;
	float a = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	instance_tint = mix(vec3(0.92, 0.96, 0.9), vec3(1.12, 0.98, 0.8), a);
}

void fragment() {
	vec4 c = texture(picture, UV);
	vec2 texels = UV * vec2(textureSize(picture, 0));
	float level = max(0.0, 0.5 * log2(max(dot(dFdx(texels), dFdx(texels)), dot(dFdy(texels), dFdy(texels)))));
	ALPHA = c.a * (1.0 + level * 0.13);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALBEDO = c.rgb * tint * instance_tint * mix(0.45, 1.0, shade);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.62;
	SPECULAR = 0.10;
	BACKLIGHT = c.rgb * 0.5 * shade;
}
