shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Four scanned ground layers blended by slope, height and forest cover (COLOR.r).
// Colour textures carry height in alpha, normal textures carry roughness in alpha.

uniform sampler2D grass_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;
uniform float water_level = 0.0;

varying vec3 world_position;
varying vec3 world_normal;
varying float forest;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	forest = COLOR.r;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

// Two sizes of the same texture hide its repetition from a distance.
vec4 layered(sampler2D tex, vec2 uv, float far) {
	return mix(texture(tex, uv), texture(tex, uv * 0.23 + 0.37), 0.25 + 0.45 * far);
}

void fragment() {
	vec2 p = world_position.xz;
	float far = smoothstep(12.0, 90.0, length(VERTEX));
	vec3 broad = texture(variation, p * 0.0065).rgb;
	float patches = texture(variation, p * 0.041).r;

	vec4 grass_c = layered(grass_colour, p * 0.34, far);
	vec4 forest_c = layered(forest_colour, p * 0.38, far);
	vec4 shore_c = layered(shore_colour, p * 0.30, far);
	vec4 grass_n = layered(grass_normal, p * 0.34, far);
	vec4 forest_n = layered(forest_normal, p * 0.38, far);
	vec4 shore_n = layered(shore_normal, p * 0.30, far);

	vec3 side = pow(abs(world_normal), vec3(5.0));
	side /= side.x + side.y + side.z;
	vec4 rock_c = layered(rock_colour, world_position.zy * 0.16, far) * side.x + layered(rock_colour, p * 0.16, far) * side.y + layered(rock_colour, world_position.xy * 0.16, far) * side.z;
	vec4 rock_n = layered(rock_normal, world_position.zy * 0.16, far) * side.x + layered(rock_normal, p * 0.16, far) * side.y + layered(rock_normal, world_position.xy * 0.16, far) * side.z;

	// Height-aware weights let gravel fill the gaps between leaves instead of fading.
	float height = world_position.y - water_level;
	float w_rock = smoothstep(0.83, 0.70, world_normal.y + (patches - 0.5) * 0.10);
	float w_shore = smoothstep(1.05, 0.45, height + (patches - 0.5) * 0.7);
	float w_forest = smoothstep(0.30, 0.75, forest + (patches - 0.5) * 0.55);
	vec4 w = vec4((1.0 - w_forest) * (1.0 - w_shore), w_forest * (1.0 - w_shore), w_rock * 3.0, w_shore) + 0.0001;
	w.xyw *= 1.0 - w_rock;
	w *= 0.25 + vec4(grass_c.a, forest_c.a, rock_c.a, shore_c.a);
	float peak = max(max(w.x, w.y), max(w.z, w.w));
	w = max(w - peak * 0.55, 0.0);
	w /= w.x + w.y + w.z + w.w;

	vec3 grass = grass_c.rgb * mix(vec3(0.82, 0.84, 0.74), vec3(1.14, 1.08, 0.98), broad.g);
	grass = mix(grass, grass * vec3(1.35, 1.12, 0.72), smoothstep(0.50, 0.80, broad.r) * 0.6);
	vec3 colour = grass * w.x + forest_c.rgb * mix(0.78, 1.12, broad.b) * w.y + rock_c.rgb * mix(0.8, 1.15, patches) * w.z + shore_c.rgb * w.w;
	vec4 n = grass_n * w.x + forest_n * w.y + rock_n * w.z + shore_n * w.w;
	float wet = smoothstep(0.38, 0.02, height);
	ALBEDO = colour * mix(1.0, 0.50, wet);
	NORMAL_MAP = n.rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.45, far);
	ROUGHNESS = mix(clamp(n.a, 0.55, 1.0), 0.28, wet);
	SPECULAR = 0.35;
}
