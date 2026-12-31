shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Hair and beards: bundles of hairs on narrow cards.

#include "res://shaders/strands.gdshaderinc"

void fragment() {
	STRANDS
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(strands, 0));
}

void light() {
	SHINE
}
