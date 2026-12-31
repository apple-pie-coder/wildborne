shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// A bolt of lightning: brightest in the middle of each ribbon.

uniform float strength = 1.0;

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float core = smoothstep(0.55, 0.95, middle);
	ALBEDO = (vec3(0.50, 0.62, 1.0) * middle * middle * 0.9 + vec3(1.0) * core * 5.0) * strength * COLOR.a;
}
