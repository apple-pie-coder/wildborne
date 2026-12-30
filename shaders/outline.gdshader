shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled;
// Shows where something would stand: its edges clearly, its faces only faintly, so that one
// still sees what is behind it, also from close by.

uniform vec4 colour : source_color = vec4(0.80, 0.92, 0.70, 0.6);

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = colour.rgb;
	ALPHA = colour.a * mix(0.3, 1.0, rim * rim);
}
