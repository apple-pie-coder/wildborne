shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Rain or snow in a box around the camera. Every drop has a fixed place in a box that
// repeats through the whole world, so walking goes through it and it never pops.
// VERTEX is the place in the box from 0 to 1, UV the corner, UV2.x the luck of the drop.

uniform bool is_snow = false;
uniform vec3 box = vec3(24.0, 15.0, 24.0);
// How far everything has fallen and blown, repeating after eight boxes.
uniform vec3 travel;
uniform vec3 velocity = vec3(0.0, -9.0, 0.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 light = vec3(0.6);
// Nothing falls below these heights: roofs around the camera.
uniform sampler2D roofs : filter_nearest, repeat_disable;
uniform vec3 roof_frame;

varying float strength;

void vertex() {
	float luck = UV2.x;
	// Eighths, so that the way through eight boxes always ends where it began.
	float pace = (8.0 + floor(luck * 3.99)) / 8.0;
	vec3 at = fract(VERTEX + (travel * pace - CAMERA_POSITION_WORLD) / box) * box - box * 0.5;
	vec3 world = CAMERA_POSITION_WORLD + at;
	if (is_snow) {
		world += vec3(sin(TIME * 1.3 + luck * 40.0), 0.0, cos(TIME * 1.1 + luck * 57.0)) * 0.22;
	}
	float far = length(at);
	vec2 spot = (world.xz - roof_frame.xy) * roof_frame.z;
	bool covered = all(greaterThan(spot, vec2(0.0))) && all(lessThan(spot, vec2(1.0))) && world.y < textureLod(roofs, spot, 0.0).r;
	strength = smoothstep(0.4, 1.6, far) * smoothstep(box.x * 0.5, box.x * 0.36, far);
	vec3 towards = normalize(CAMERA_POSITION_WORLD - world);
	vec2 corner = UV - 0.5;
	if (fract(luck * 31.7) > amount || covered || strength < 0.01) {
		VERTEX = vec3(0.0, -10000.0, 0.0);
	} else if (is_snow) {
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), towards));
		float size = mix(0.024, 0.052, fract(luck * 13.1)) + far * 0.0016;
		VERTEX = world + (side * corner.x + cross(towards, side) * corner.y) * size;
	} else {
		vec3 way = normalize(velocity);
		vec3 side = normalize(cross(way, towards));
		// Never thinner than a pixel, only fainter.
		float wide = 0.0022 + far * 0.0011;
		VERTEX = world + way * corner.y * mix(0.28, 0.55, luck) + side * corner.x * wide;
	}
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	ALBEDO = light;
	if (is_snow) {
		ALPHA = strength * smoothstep(1.0, 0.25, length(from_middle));
	} else {
		ALPHA = strength * (1.0 - abs(from_middle.x)) * smoothstep(1.0, 0.2, abs(from_middle.y)) * 0.34;
	}
}
