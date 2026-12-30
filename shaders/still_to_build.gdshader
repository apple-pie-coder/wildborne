shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled;
// The edges of what is still missing from something that is being built, see raising.gdshader.

instance uniform float share : hint_range(0.0, 1.0) = 0.0;
uniform vec4 colour : source_color = vec4(0.80, 0.92, 0.70, 0.3);

varying float under;

void vertex() {
	float mine = clamp((share - CUSTOM1.x) / max(CUSTOM1.y - CUSTOM1.x, 0.00001), 0.0, 1.0);
	under = -1.0;
	if (CUSTOM1.w > CUSTOM1.z) {
		under = mix(CUSTOM1.z - 0.05, CUSTOM1.w + 0.05, mine) - VERTEX.y;
	} else if (mine > 0.0) {
		// Nothing of it is left to draw.
		VERTEX = CUSTOM0.xyz;
	}
}

void fragment() {
	if (under > 0.0) {
		discard;
	}
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = colour.rgb;
	ALPHA = colour.a * mix(0.07, 1.0, rim * rim * rim);
}
