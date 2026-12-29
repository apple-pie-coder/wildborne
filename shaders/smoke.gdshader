shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// Thin smoke that is lit by the sky.

uniform float thickness = 0.24;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying float luck;

void vertex() {
	luck = INSTANCE_CUSTOM.z;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 at = UV - 0.5;
	float cloud = texture(noise, UV * 0.5 + vec2(luck * 5.0, luck * 9.0 + TIME * 0.05)).r;
	float body = smoothstep(0.5, 0.05, length(at)) * smoothstep(0.28, 0.75, cloud);
	ALBEDO = vec3(0.46, 0.46, 0.48);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALPHA = body * COLOR.a * thickness;
}
