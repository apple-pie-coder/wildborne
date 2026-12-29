shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Moves differences that a colour-blind eye does not see into colours that it does see.
// The simulation follows Machado, Oliveira and Fernandes (2009), the correction Fidaner.

uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;
// 1 red, 2 green, 3 blue is hard to see.
uniform int kind = 2;
uniform float strength : hint_range(0.0, 1.0) = 0.8;

const mat3 RED = mat3(vec3(0.152286, 0.114503, -0.003882), vec3(1.052583, 0.786281, -0.048116), vec3(-0.204868, 0.099216, 1.051998));
const mat3 GREEN = mat3(vec3(0.367322, 0.280085, -0.011820), vec3(0.860646, 0.672501, 0.042940), vec3(-0.227968, 0.047413, 0.968881));
const mat3 BLUE = mat3(vec3(1.255528, -0.078411, 0.004733), vec3(-0.076749, 0.930809, 0.691367), vec3(-0.178779, 0.147602, 0.303900));

void fragment() {
	vec3 shown = texture(picture, SCREEN_UV).rgb;
	vec3 c = pow(max(shown, vec3(0.0)), vec3(2.2));
	vec3 seen = kind == 1 ? RED * c : (kind == 2 ? GREEN * c : BLUE * c);
	vec3 lost = (c - seen) * strength;
	if (kind == 3) {
		c += vec3(lost.r + 0.7 * lost.b, lost.g + 0.7 * lost.b, 0.0);
	} else {
		c += vec3(0.0, 0.7 * lost.r + lost.g, 0.7 * lost.r + lost.b);
	}
	COLOR = vec4(pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0);
}
