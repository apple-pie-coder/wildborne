shader_type spatial;
// Trunks of distant trees. Left out where real chunks are loaded.

uniform vec3 colour : source_color = vec3(0.22, 0.17, 0.13);

global uniform vec3 near_ground;

void vertex() {
	if (distance(MODEL_MATRIX[3].xz, near_ground.xy) < near_ground.z) {
		VERTEX = vec3(0.0, -1000.0, 0.0);
	}
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = 0.95;
}
