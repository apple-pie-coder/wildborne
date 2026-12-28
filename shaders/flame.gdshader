shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// One tongue of flame on a card that turns to the camera but stays upright.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth : hint_depth_texture, filter_linear;

varying float luck;
varying float age;

void vertex() {
	luck = INSTANCE_CUSTOM.z;
	age = INSTANCE_CUSTOM.y;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 away = normalize(vec3(CAMERA_POSITION_WORLD.x - centre.x, 0.0, CAMERA_POSITION_WORLD.z - centre.z));
	// A little towards the viewer, so that flames lick around the logs in front.
	centre += away * 0.17 * size;
	vec3 side = cross(vec3(0.0, 1.0, 0.0), away);
	vec3 world = centre + (side * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y) * size;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 at = vec2(UV.x - 0.5, 1.0 - UV.y);
	float wave = texture(noise, vec2(UV.x * 0.55 + luck * 7.0, UV.y * 0.6 + TIME * 0.9 + luck * 3.0)).r - 0.5;
	at.x += wave * 0.55 * at.y;
	float width = mix(0.36, 0.03, pow(at.y, 0.8)) * smoothstep(0.0, 0.18, at.y);
	float body = smoothstep(width, width * 0.15, abs(at.x)) * smoothstep(1.0, 0.55, at.y + wave * 0.5);
	float hot = body * (1.0 - at.y * 0.75) * (1.0 - age * 0.6);
	vec3 colour = mix(vec3(0.85, 0.11, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.08, 0.45, hot));
	colour = mix(colour, vec3(1.0, 0.80, 0.38), smoothstep(0.45, 0.95, hot));
	// Softens where the card meets the logs.
	float behind = texture(depth, SCREEN_UV).r;
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);
	float soft = clamp((VERTEX.z - there.z / there.w) / 0.05, 0.0, 1.0);
	// Half covering, half glowing: visible against bright grass and still bright at night.
	float strength = body * COLOR.a * soft * 0.8;
	ALBEDO = colour * 1.7;
	PREMUL_ALPHA_FACTOR = strength;
	ALPHA = strength * 0.6;
}
