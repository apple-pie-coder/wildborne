shader_type spatial;
// Trunks of distant trees. Left out where real chunks are loaded.

uniform vec3 colour : source_color = vec3(0.22, 0.17, 0.13);

uniform float ends_at = 0.0;

global uniform vec3 near_ground;
global uniform vec4 viewer;

void vertex() {
	if (distance(MODEL_MATRIX[3].xz, near_ground.xy) < near_ground.z || (ends_at > 0.0 && distance(MODEL_MATRIX[3].xz, viewer.xz) > ends_at * 0.95)) {
		VERTEX = vec3(0.0, -1000.0, 0.0);
	}
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = 0.95;
}
