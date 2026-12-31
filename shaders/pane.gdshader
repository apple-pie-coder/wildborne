shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Thin hide in a window. Light on its far side shines through: by day into the room, and at night
// a fire out of it.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness = 0.6;

varying flat float worn;

void vertex() {
	worn = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 colour = albedo.rgb * texture(albedo_picture, UV).rgb;
	// It tears from the middle.
	vec2 at = UV - 0.5;
	float tear = length(at * vec2(1.0, 0.8)) + 0.05 * sin(atan(at.y, at.x) * 5.0);
	if (tear < (worn - 0.55) * 0.9) {
		discard;
	}
	colour = mix(colour, colour * vec3(0.62, 0.58, 0.50), worn);
	ALBEDO = colour * 0.8;
	BACKLIGHT = colour * vec3(0.85, 0.72, 0.50);
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
}
