shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Walls, floors and everything else of a house that is no roof: an imported material that wears
// out. Rain and snow are left out, because one side of a wall is always in the room.
// Made from the material by scripts/weather/weathered.gd.

#include "res://shaders/wear.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_picture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
uniform float roughness = 1.0;
uniform float specular = 0.5;

void vertex() {
	// Walls and posts that carry the lower edge of a roof may not stand out through it.
	if (INSTANCE_CUSTOM.w > 0.0) {
		VERTEX.y = min(VERTEX.y, INSTANCE_CUSTOM.w);
	}
	wear_spot = VERTEX;
	wear = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	if (wear_is_gone(UV2)) {
		discard;
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	ALBEDO = wear_colour(albedo.rgb * texture(albedo_picture, UV).rgb, clamp(up, 0.0, 1.0));
	NORMAL_MAP = texture(normal_picture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(roughness, 1.0, wear.x * 0.5);
	SPECULAR = specular;
}
