shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

// Cracks that run out from where somebody stands on thin ice.
uniform float amount : hint_range(0.0, 1.0) = 0.5;

float dice(float at) {
	return fract(sin(at * 91.345) * 47453.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float drawn = 0.0;
	// Water shows dark in the middle of the widest ones.
	float core = 0.0;
	for (int i = 0; i < 9; i++) {
		float own = float(i) / 9.0 + dice(float(i)) * 0.07;
		float bend = sin(far * (9.0 + dice(float(i) + 7.0) * 9.0) + float(i) * 2.1) * 0.020 + sin(far * 31.0 + float(i)) * 0.006;
		float gap = abs(fract(turn - own - bend + 0.5) - 0.5) * TAU * far;
		float reach = amount * (0.45 + 0.55 * dice(float(i) + 3.0));
		float wide = 0.030 * (1.0 - far / max(reach, 0.01)) + 0.005;
		drawn = max(drawn, (1.0 - smoothstep(0.0, wide, gap)) * step(far, reach));
		core = max(core, (1.0 - smoothstep(0.0, wide * 0.55, gap)) * step(far, reach));
	}
	for (int ring = 0; ring < 3; ring++) {
		float own = amount * (0.22 + 0.2 * float(ring));
		float gap = abs(far - own - 0.03 * sin(turn * TAU * 5.0 + float(ring) * 2.0) - 0.012 * sin(turn * TAU * 17.0));
		drawn = max(drawn, (1.0 - smoothstep(0.0, 0.014, gap)) * step(0.42, dice(floor(turn * 9.0) + float(ring) * 13.0)) * 0.8);
	}
	ALBEDO = mix(vec3(0.80, 0.88, 0.92), vec3(0.03, 0.09, 0.12), core);
	ROUGHNESS = mix(0.5, 0.15, core);
	ALPHA = max(drawn * 0.8, core * 0.95);
}
