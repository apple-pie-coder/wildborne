class_name GraphicsQuality
extends RefCounted
## What each quality level means for the wilderness. One choice sets everything, and each
## of the four parts can be set apart from it.

enum Splits { TWO, FOUR }

## The parts and what belongs to each, by level: low, medium, high, ultra.
const PARTS: Dictionary[StringName, Array] = {
	&"plants": [
		{"grass": 0.35, "grass_tiles": 2, "twigs": 7.0}, {"grass": 0.65, "grass_tiles": 3, "twigs": 11.0}, {"grass": 1.0, "grass_tiles": 4, "twigs": 16.0}, {"grass": 1.5, "grass_tiles": 4, "twigs": 24.0},
	],
	&"view": [
		{"view": 160.0, "forest": 500.0, "detail": 4.0}, {"view": 224.0, "forest": 800.0, "detail": 2.0},
		{"view": 288.0, "forest": 1100.0, "detail": 1.0}, {"view": 384.0, "forest": 1500.0, "detail": 0.7},
	],
	&"shadows": [
		{"reach": 55.0, "atlas": 2048, "splits": Splits.TWO, "fires": true, "fire_atlas": 2048}, {"reach": 85.0, "atlas": 2048, "splits": Splits.FOUR, "fires": true, "fire_atlas": 2048},
		{"reach": 130.0, "atlas": 4096, "splits": Splits.FOUR, "fires": true, "fire_atlas": 4096}, {"reach": 180.0, "atlas": 8192, "splits": Splits.FOUR, "fires": true, "fire_atlas": 4096},
		{"reach": 0.0, "atlas": 256, "splits": Splits.TWO, "fires": false, "fire_atlas": 0},
	],
	&"picture_effects": [
		{"ssao": false, "glow": false, "fur": 0, "cloud_shadows": false}, {"ssao": false, "glow": true, "fur": 5, "cloud_shadows": true},
		{"ssao": true, "glow": true, "fur": 10, "cloud_shadows": true}, {"ssao": true, "glow": true, "fur": 14, "cloud_shadows": true},
	],
}
## The last level of the shadows is none at all.
const NO_SHADOWS := 4


## The level of a part: its own, or that of the quality as a whole.
static func level_of(part: StringName) -> int:
	var own := int(Settings.read(part)) - 1
	return clampi(own if own >= 0 else int(Settings.read(&"quality")), 0, PARTS[part].size() - 1)


static func chosen() -> Dictionary:
	var all := {}
	for part in PARTS:
		all.merge(PARTS[part][level_of(part)])
	return all


static func apply(world: GameWorld) -> void:
	var choice := chosen()
	(world.get_node("GrassField") as GrassField).configure(choice["grass"], choice["grass_tiles"])
	AnimalView.fur_layers = choice["fur"]
	CloudShadow.is_drawn = choice["cloud_shadows"]
	TreeSteps.close_reach = choice["twigs"]
	world.view_distance = choice["view"]
	world.distant.forest_radius = choice["forest"]
	world.get_viewport().mesh_lod_threshold = choice["detail"]
	var sun := world.get_node("Sun") as DirectionalLight3D
	sun.shadow_enabled = choice["reach"] > 0.0
	sun.directional_shadow_max_distance = maxf(choice["reach"], 1.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if choice["splits"] == Splits.TWO else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(choice["atlas"], true)
	world.get_viewport().positional_shadow_atlas_size = choice["fire_atlas"]
	FireView.show_shadows(choice["fires"], world.get_tree())
	var environment := (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	environment.ssao_enabled = choice["ssao"]
	environment.glow_enabled = choice["glow"]
