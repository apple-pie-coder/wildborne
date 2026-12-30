shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap, specular_schlick_ggx;
// Leaves, needles and grass. COLOR.r is how far it sways, .g its phase, .b shading.

#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/step.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cutoff : hint_range(0.0, 1.0) = 0.42;
uniform float sway = 0.12;
uniform float flutter = 0.03;
uniform float translucency = 0.35;
uniform float hue_variation = 0.12;
// Zero keeps it visible at any distance.
uniform float fade_distance = 0.0;
// Only drawn beyond the loaded chunks.
uniform bool distant = false;
// How far away the last trees stand. Zero does not end them.
uniform float ends_at = 0.0;
// Leaves that turn in autumn, into this colour, and then fall.
uniform float turns = 0.0;
uniform vec3 autumn_tint : source_color = vec3(0.86, 0.52, 0.12);
// Green parts that die back in winter, and how flat they lie then.
uniform float wilts = 0.0;
uniform float lies_down = 0.0;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform vec3 near_ground;
// The house that the eyes are in: middle x and z, and the direction of its x axis. Then half its
// width and depth, floor and top. Less than nothing if they are outdoors.
global uniform vec4 house_place;
global uniform vec4 house_size;

varying float shade;
varying vec3 instance_tint;
varying float fade;
varying vec2 weather;
varying float wetness;
varying float turned;
varying flat vec2 share;
// How far a leaf is outside that house.
varying vec3 past_walls;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 0.9 + dot(root.xz, vec2(0.045, 0.06))) * 0.5 + sin(TIME * 2.1 + root.x * 0.21) * 0.25 + 0.55;
	float leaf = sin(TIME * (4.5 + COLOR.g * 3.0) + COLOR.g * 40.0 + world.x * 1.7);
	vec3 push = vec3(wind_direction.x, 0.0, wind_direction.y) * gust * sway * COLOR.r * wind_strength;
	push += vec3(leaf, leaf * 0.6, -leaf) * flutter * min(COLOR.r * 2.0, 1.0) * wind_strength;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	vec2 off = world.xz + push.xz - house_place.xy;
	past_walls = vec3(abs(vec2(dot(off, house_place.zw), dot(off, vec2(-house_place.w, house_place.z)))) - house_size.xy, max(house_size.z - world.y, world.y - house_size.w));
	shade = COLOR.b;
	weather = INSTANCE_CUSTOM.xy;
	float a = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	instance_tint = mix(vec3(1.0), vec3(1.0 + a * 0.9, 1.0 + a * 0.25, 0.82), hue_variation) * mix(0.84, 1.10, fract(a * 7.3));
	vec2 lying = weather_on(root);
	// Snow slides off sooner than it melts below, and wind shakes it out.
	weather.x = max(weather.x, smoothstep(0.03, 0.45, lying.x));
	weather.y = max(weather.y, season_look.w * wilts);
	wetness = lying.y;
	// Every tree and every bough has its own time.
	float when = fract(a * 3.7) * 0.45 + fract(COLOR.g * 5.3) * 0.55;
	turned = turns * smoothstep(when - 0.25, when + 0.15, season_look.x * 1.3 - 0.15);
	if (turns > 0.0 && when * 0.94 + 0.03 < season_look.y) {
		VERTEX = vec3(0.0);
	}
	VERTEX.y *= 1.0 - max(season_look.w * lies_down, fade_distance > 0.0 ? 0.85 * smoothstep(0.05, 0.9, lying.x) : 0.0);
	share = step_share(root, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, IN_SHADOW_PASS);
	if (ends_at > 0.0) {
		share.y *= 1.0 - smoothstep(ends_at * 0.9, ends_at, distance(root.xz, viewer.xz));
	}
	if (share.x >= share.y) {
		VERTEX = vec3(0.0);
	}
	fade = 1.0;
	if (distant && distance(root.xz, near_ground.xy) < near_ground.z) {
		VERTEX = vec3(0.0, -1000.0, 0.0);
	}
	if (fade_distance > 0.0) {
		fade = 1.0 - smoothstep(fade_distance * 0.72, fade_distance, distance(root, CAMERA_POSITION_WORLD));
		VERTEX *= mix(0.4, 1.0, fade);
	}
}

void fragment() {
	vec4 c = texture(picture, UV);
	// Mipmaps thin leaves out with distance. Growing alpha back keeps crowns full.
	vec2 texels = UV * vec2(textureSize(picture, 0));
	float level = max(0.0, 0.5 * log2(max(dot(dFdx(texels), dFdx(texels)), dot(dFdy(texels), dFdy(texels)))));
	float alpha = c.a * (1.0 + level * 0.13) * step(0.02, fade);
	// Dissolves right in front of the lens, so branches never fill the screen.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	alpha *= step(grain, smoothstep(0.35, 1.5, -VERTEX.z)) * float(grain >= share.x && grain < share.y);
	// Boughs do not reach through walls into the room.
	alpha *= step(0.0, max(past_walls.x, max(past_walls.y, past_walls.z)));
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec3 leaf = c.rgb * tint * instance_tint * mix(0.42, 1.0, shade);
	leaf = mix(leaf, vec3(dot(leaf, vec3(0.5))) * vec3(1.55, 1.20, 0.58), weather.y * 0.7);
	leaf = mix(leaf, dot(c.rgb, vec3(0.6, 0.9, 0.3)) * autumn_tint * mix(0.8, 1.35, fract(instance_tint.r * 37.0)) * mix(0.42, 1.0, shade) * 1.6, turned);
	leaf *= mix(1.0, 0.74, wetness);
	// Snow rests on what faces the sky.
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float bright = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	// Blades of grass have no upper side. They are white from the tips down.
	up.y = fade_distance > 0.0 ? mix(0.25, 0.95, shade) : up.y;
	float snow = weather.x * smoothstep(0.22, 0.85, up.y + (bright - 0.18) * 1.6) * smoothstep(0.35, 0.8, shade);
	// The needles below still show through.
	ALBEDO = mix(leaf, vec3(0.70, 0.75, 0.82) * clamp(0.50 + bright * 2.2, 0.5, 1.0), snow * 0.72);
	// Shading normals follow the crown, not the card, so do not flip them.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = mix(0.82, 0.48, wetness * (1.0 - snow));
	SPECULAR = 0.22;
	AO = mix(fade_distance > 0.0 ? 0.8 : 0.5, 1.0, shade);
	BACKLIGHT = c.rgb * tint * mix(vec3(1.0, 1.0, 0.45), autumn_tint * 1.4, turned) * translucency * shade;
}
