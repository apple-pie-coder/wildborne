shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, blend_premul_alpha;
// Lies over the whole picture while the lens is below the surface: the water thickens with
// the distance, gets darker further down, and the sun plays on whatever it reaches.

uniform sampler2D depth_picture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
// Height of the surface.
uniform float level = 0.0;
// How bright something in the air is.
uniform vec3 light = vec3(0.6);
uniform vec3 tint : source_color = vec3(0.16, 0.34, 0.31);
// Share of the light that is lost on every metre.
uniform float murk = 0.16;
// How much the sun plays on the ground, 0 under clouds, ice and at night.
uniform float play = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float caustics(vec2 at) {
	vec2 a = texture(ripples, at * 0.115 + vec2(TIME * 0.018, TIME * 0.011)).xy;
	vec2 b = texture(ripples, at.yx * 0.152 - vec2(TIME * 0.014, -TIME * 0.019)).xy;
	float line = 1.0 - clamp(abs(a.x + b.y - 1.0) * 3.4, 0.0, 1.0);
	float other = 1.0 - clamp(abs(a.y + b.x - 1.0) * 3.4, 0.0, 1.0);
	return pow(line, 5.0) + pow(other, 5.0) * 0.8;
}

void fragment() {
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(texture(depth_picture, SCREEN_UV).r, 0.00001), 1.0);
	vec3 way = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz - CAMERA_POSITION_WORLD;
	float far = length(way);
	vec3 along = way / far;
	float over = max(level - CAMERA_POSITION_WORLD.y, 0.0);
	bool hits_ground = true;
	if (along.y > 0.0005 && over / along.y < far) {
		far = over / along.y;
		hits_ground = false;
	}
	float seen = exp(-far * murk);
	// Red goes first, blue goes last.
	vec3 fades = vec3(0.24, 0.070, 0.075);
	float down = max(over - along.y * min(far, 4.0), 0.0);
	// Brighter where one looks up to the light.
	vec3 glow = light * tint * exp(-down * fades) * (0.75 + 0.75 * smoothstep(-0.2, 1.0, along.y));
	vec3 at = CAMERA_POSITION_WORLD + along * far;
	float deep = max(level - at.y, 0.0);
	vec3 shine = vec3(0.0);
	if (hits_ground) {
		// Light falls from above: undersides get none of it.
		vec3 face = normalize(cross(dFdx(at), dFdy(at)) + vec3(0.0, 0.000001, 0.0));
		face *= dot(face, along) > 0.0 ? -1.0 : 1.0;
		shine = smoothstep(0.05, 0.6, face.y) * light * caustics(at.xz + at.y * 0.35) * play * exp(-deep * vec3(0.42, 0.24, 0.23)) * smoothstep(0.0, 0.5, deep) * seen * 0.42;
	}
	ALBEDO = glow * (1.0 - seen) + shine;
	// What is seen loses light on its way down as well.
	ALPHA = 1.0 - seen * (hits_ground ? exp(-deep * 0.075) * 0.94 : 0.96);
}
