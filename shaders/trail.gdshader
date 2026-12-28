shader_type spatial;
// Footprints pressed into the ground, and blood. One picture holds four marks side by side.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;

// Rises while the player crouches to read the ground.
uniform float attention : hint_range(0.0, 1.0) = 0.0;

varying flat vec3 mark;

void vertex() {
	mark = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	vec2 spot = vec2((UV.x + mark.x) * 0.25, UV.y);
	float shape = texture(marks, spot).a;
	bool blood = mark.x > 2.5;
	float strength = mark.y;
	if (blood) {
		// Fresh blood is bright and wet, old blood brown and dull.
		ALBEDO = mix(vec3(0.115, 0.006, 0.005), vec3(0.055, 0.018, 0.010), clamp(mark.z * 2.0, 0.0, 1.0));
		ROUGHNESS = mix(0.25, 0.85, clamp(mark.z * 3.0, 0.0, 1.0));
		SPECULAR = 0.5;
		shape *= 0.92;
	} else {
		float pressed = smoothstep(0.12, 0.55, shape);
		// Earth thrown up around it, which catches the light.
		float rim = smoothstep(0.05, 0.30, textureLod(marks, spot, 3.5).a) * (1.0 - pressed);
		ALBEDO = mix(vec3(0.17, 0.135, 0.085), vec3(0.010, 0.008, 0.006), pressed);
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
		shape = max(pressed * mix(0.86, 0.96, attention), rim * mix(0.45, 0.85, attention));
		strength = mix(strength, clamp(strength * 2.0, 0.0, 1.0), attention);
	}
	ALPHA = shape * strength * (1.0 - smoothstep(28.0, 50.0, -VERTEX.z));
}
