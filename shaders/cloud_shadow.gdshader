shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Lies over the whole picture and darkens the land under the clouds. The sun itself is already
// weaker where the player stands under one, so this shows only how much darker or
// brighter it is elsewhere. See scripts/weather/cloud_shadow.gd.

#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/multiplied.gdshaderinc"

uniform sampler2D depth_picture : hint_depth_texture, filter_nearest, repeat_disable;
// What the clouds look like straight towards the sun from where the world begins, and how
// far they change with every metre.
uniform vec2 towards_sun = vec2(0.0);
uniform float per_metre = 0.0002;
// Share of the light that a thick cloud takes away, and what is left of it at the player.
uniform float takes = 0.5;
uniform float here = 1.0;
// How fast the land disappears in the haze.
uniform float haze = 0.001;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_picture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.000001), 1.0);
	view.xyz /= view.w;
	vec3 at = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float light = 1.0 - takes * clouds(towards_sun + at.xz * per_metre);
	// The haze itself stays as bright as it is. Sunlit land is about half as bright.
	float clear = exp(-length(view.xyz) * haze);
	float land = clear * 0.5;
	ALBEDO = multiplied(vec3(depth <= 0.000001 ? 1.0 : (land * light + 1.0 - clear) / (land * here + 1.0 - clear)));
}
