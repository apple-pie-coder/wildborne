shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Brows and lashes: too fine to be cut out, so they are laid over the skin.

#include "res://shaders/strands.gdshaderinc"

void fragment() {
	STRANDS
}

void light() {
	SHINE
}
