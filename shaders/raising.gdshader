shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Something big while it is being built on the spot. Logs, boards and stones are set down
// one after the other, each in its own part of the work. What is all of one piece, such as
// the clay dome of a kiln, is laid up from the ground. The marks come from
// scripts/building/assembling.gd: CUSTOM0 is the middle of each piece, CUSTOM1 when its part
// begins and ends, and for large ones how low and high they are.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_picture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
uniform float roughness = 1.0;
uniform float specular = 0.3;
instance uniform float share : hint_range(0.0, 1.0) = 1.0;
instance uniform float lifts = 0.55;
// Where the hands are that bring the next piece, in the axes of the model. Far away for none.
instance uniform vec3 hands = vec3(0.0, -1000.0, 0.0);

varying float over;

void vertex() {
	float mine = clamp((share - CUSTOM1.x) / max(CUSTOM1.y - CUSTOM1.x, 0.00001), 0.0, 1.0);
	bool is_large = CUSTOM1.w > CUSTOM1.z;
	over = -1.0;
	if (is_large) {
		float rough = sin(VERTEX.x * 11.0 + VERTEX.z * 7.0) + sin(VERTEX.z * 13.0 - VERTEX.x * 5.0);
		over = mine >= 1.0 ? -1.0 : VERTEX.y + rough * 0.018 - mix(CUSTOM1.z - 0.05, CUSTOM1.w + 0.05, mine);
	} else {
		float gap = (1.0 - mine) * (1.0 - mine);
		VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * smoothstep(0.0, 0.25, mine);
		vec3 from = hands.y > -900.0 ? hands - CUSTOM0.xyz : vec3(0.0, lifts, 0.0);
		// Out of the hands and a little over the top, never from far away.
		from *= min(1.0, 1.4 / max(length(from), 0.001));
		VERTEX += from * gap;
		VERTEX.y += 0.12 * sin(gap * 3.1416);
	}
}

void fragment() {
	if (over > 0.0) {
		discard;
	}
	ALBEDO = albedo.rgb * texture(albedo_picture, UV).rgb;
	NORMAL_MAP = texture(normal_picture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
