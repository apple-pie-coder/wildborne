shader_type canvas_item;
// Red closing in from the edges of the screen after a wound.
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 from_middle = (UV - 0.5) * 2.0;
	float edge = smoothstep(0.55, 1.35, length(from_middle * vec2(0.92, 1.0)));
	COLOR = vec4(0.42, 0.02, 0.01, edge * strength);
}
