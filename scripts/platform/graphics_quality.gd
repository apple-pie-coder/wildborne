class_name GraphicsQuality
extends RefCounted
## What each quality level means for the wilderness.

const LEVELS: Array[Dictionary] = [
	{"grass": 0.35, "grass_tiles": 2, "shadows": 55.0, "atlas": 2048, "ssao": false, "glow": false, "detail": 4.0, "view": 160.0, "forest": 500.0, "fur": 0},
	{"grass": 0.65, "grass_tiles": 3, "shadows": 85.0, "atlas": 2048, "ssao": false, "glow": true, "detail": 2.0, "view": 224.0, "forest": 800.0, "fur": 5},
	{"grass": 1.0, "grass_tiles": 4, "shadows": 130.0, "atlas": 4096, "ssao": true, "glow": true, "detail": 1.0, "view": 288.0, "forest": 1100.0, "fur": 10},
	{"grass": 1.5, "grass_tiles": 4, "shadows": 180.0, "atlas": 8192, "ssao": true, "glow": true, "detail": 0.7, "view": 384.0, "forest": 1500.0, "fur": 14},
]


static func apply(level: int, world: GameWorld) -> void:
	var choice := LEVELS[clampi(level, 0, LEVELS.size() - 1)]
	(world.get_node("GrassField") as GrassField).configure(choice["grass"], choice["grass_tiles"])
	AnimalView.fur_layers = choice["fur"]
	world.view_distance = choice["view"]
	world.distant.forest_radius = choice["forest"]
	(world.get_node("Sun") as DirectionalLight3D).directional_shadow_max_distance = choice["shadows"]
	RenderingServer.directional_shadow_atlas_set_size(choice["atlas"], true)
	var environment := (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	environment.ssao_enabled = choice["ssao"]
	environment.glow_enabled = choice["glow"]
	world.get_viewport().mesh_lod_threshold = choice["detail"]
