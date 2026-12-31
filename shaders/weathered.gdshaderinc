// See weathered.gdshader. With DISSOLVES it is for trunks, whose models change with the distance,
// with WEARS for roofs, which wear out.
#include "res://shaders/weather.gdshaderinc"
#ifdef DISSOLVES
#include "res://shaders/step.gdshaderinc"
#endif
#ifdef WEARS
#include "res://shaders/wear.gdshaderinc"
#endif

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_picture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
uniform float roughness = 1.0;
uniform float specular = 0.5;

varying vec2 lying;
varying float always;
#ifdef DISSOLVES
varying flat vec2 share;
#endif

void vertex() {
	lying = weather_on((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	always = INSTANCE_CUSTOM.x;
#ifdef WEARS
	always = 0.0;
	wear_spot = VERTEX;
	wear = INSTANCE_CUSTOM.xyz;
#endif
#ifdef DISSOLVES
	share = step_share(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, IN_SHADOW_PASS);
	if (share.x >= share.y) {
		VERTEX = vec3(0.0);
	}
#endif
}

void fragment() {
#ifdef DISSOLVES
	if (step_hides(share, FRAGCOORD.xy)) {
		discard;
	}
#endif
#ifdef WEARS
	if (wear_is_gone(UV2)) {
		discard;
	}
#endif
	vec3 colour = albedo.rgb * texture(albedo_picture, UV).rgb;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
#ifdef WEARS
	colour = wear_colour(colour, clamp(up, 0.0, 1.0));
#endif
	float grain = dot(texture(albedo_picture, UV * 1.7 + 0.31).rgb, vec3(0.4)) - 0.18;
	float amount = max(lying.x, always * 0.55);
	// A little snow stays on top only, a lot also clings to the sides.
	float level = mix(0.95, 0.38, smoothstep(0.0, 0.7, amount));
	float snow = smoothstep(level, level + 0.16, up + grain * 0.35) * smoothstep(0.02, 0.12, amount);
	float wet = lying.y * smoothstep(-0.4, 0.5, up);
	ALBEDO = mix(colour * mix(1.0, 0.62, wet), SNOW_COLOUR, snow * 0.96);
	NORMAL_MAP = texture(normal_picture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth * mix(1.0, 0.25, snow);
	ROUGHNESS = mix(mix(roughness, roughness * 0.45, wet), 0.75, snow);
	SPECULAR = specular;
}
