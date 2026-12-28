class_name ValleySampler
extends TerrainSampler
## Generator version 1: a valley of 512 metres, closed by mountains. Kept exactly as
## it was for games that began in version 0.1. Do not change anything here.

const VERSION := 1

var pond_centre: Vector2

var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _woods := FastNoiseLite.new()


func _init(p_seed: int) -> void:
	world_seed = p_seed
	version = VERSION
	half_size = 256.0
	_setup(_hills, 1, 0.0042, 4)
	_setup(_detail, 2, 0.035, 3)
	_setup(_ridges, 3, 0.0085, 4)
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_setup(_woods, 4, 0.0095, 3)
	var random := RandomNumberGenerator.new()
	random.seed = hash([world_seed, "lakes"])
	var angle := random.randf_range(0.0, TAU)
	lake_centre = Vector2.from_angle(angle) * random.randf_range(55.0, 85.0)
	lake_radius = random.randf_range(44.0, 58.0)
	pond_centre = Vector2.from_angle(angle + random.randf_range(2.2, 3.9)) * random.randf_range(105.0, 140.0)
	spawn_point = _find_spawn_point()


func sample(x: float, z: float) -> Vector3:
	return Vector3(height(x, z), SEA_LEVEL, SEA_LEVEL)


func height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var hills := _hills.get_noise_2d(x, z)
	var land := 7.5 + hills * 13.0 + _detail.get_noise_2d(x, z) * 0.9
	# The land climbs into mountains towards the edge, which closes the valley.
	var edge := smoothstep(150.0, 262.0, pow(pow(absf(x), 4.0) + pow(absf(z), 4.0), 0.25))
	land += edge * edge * (46.0 + 44.0 * _ridges.get_noise_2d(x, z)) + edge * 9.0
	land = maxf(land, 1.1 + _detail.get_noise_2d(z, x) * 0.5)
	var wobble := _detail.get_noise_2d(x * 0.55 + 90.0, z * 0.55) * 11.0
	land = _carve(land, at.distance_to(lake_centre) + wobble, lake_radius, -6.5)
	return _carve(land, at.distance_to(pond_centre) + wobble * 0.5, 17.0, -2.4)


func cover(x: float, z: float, _ground: float) -> Color:
	var density := forest_density(x, z)
	return Color(density, 0.0, 0.0, lerpf(1.0, 0.10, smoothstep(0.25, 0.8, density)))


func resource_chance(definition: ResourceDefinition, x: float, z: float, _ground: float) -> float:
	return lerpf(definition.meadow_chance, definition.forest_chance, forest_density(x, z))


func allows_altitude(definition: ResourceDefinition, ground: float) -> bool:
	return ground <= definition.max_height


## 0 in open meadow, 1 deep in the woods.
func forest_density(x: float, z: float) -> float:
	var density := smoothstep(-0.22, 0.30, _woods.get_noise_2d(x, z))
	var clearing := smoothstep(9.0, 26.0, Vector2(x - spawn_point.x, z - spawn_point.z).length())
	return density * clearing


func _carve(land: float, distance: float, radius: float, bed: float) -> float:
	var shore := smoothstep(radius * 1.75, radius * 0.92, distance)
	var basin := smoothstep(radius * 1.02, radius * 0.35, distance)
	return lerpf(lerpf(land, minf(land, 0.55), shore), bed, basin)


func _find_spawn_point() -> Vector3:
	# Walk outward from the lake and take the flattest dry spot near its shore.
	var best := Vector3(0.0, height(0.0, 0.0), 0.0)
	var best_score := -INF
	for direction in 24:
		var heading := Vector2.from_angle(direction * TAU / 24.0)
		for distance in range(int(lake_radius), int(lake_radius) + 46, 3):
			var at := lake_centre + heading * distance
			var ground := height(at.x, at.y)
			if ground < 1.0 or ground > 5.0:
				continue
			var flatness := normal(at.x, at.y, 3.0).y
			var score := flatness * 60.0 - at.length() * 0.05 - absf(ground - 2.0) * 1.5
			if score > best_score:
				best_score = score
				best = Vector3(at.x, ground, at.y)
	return best
