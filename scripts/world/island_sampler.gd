class_name IslandSampler
extends TerrainSampler
## Generator version 2: an island of about seven kilometres in the open sea, with
## climate, biomes, lakes and rivers that run downhill.

const VERSION := 2
const BIOME_FOLDER := "res://data/biomes"
## Warmth lost per metre of height.
const COOLING := 0.0021
const BANK := 0.35
## Chance of copper in the hill of the big island off the coast.
const ISLET_COPPER := 0.13

var plan: IslandPlan
var biomes: Array[BiomeDefinition] = []

var _woods := FastNoiseLite.new()
var _wobble := FastNoiseLite.new()


static func load_biomes() -> Array[BiomeDefinition]:
	var found: Array[BiomeDefinition] = []
	for file in ResourceLoader.list_directory(BIOME_FOLDER):
		if file.ends_with(".tres"):
			found.append(load(BIOME_FOLDER.path_join(file)) as BiomeDefinition)
	found.sort_custom(func(a: BiomeDefinition, b: BiomeDefinition) -> bool: return String(a.id) < String(b.id))
	return found


func _init(p_seed: int) -> void:
	world_seed = p_seed
	version = VERSION
	half_size = IslandPlan.HALF
	biomes = load_biomes()
	_setup(_woods, 14, 0.0085, 3)
	_setup(_wobble, 15, 0.021, 2)
	plan = IslandPlan.new(p_seed, _setup)
	_measure_start_lake()
	spawn_point = _find_spawn_point()


func sample(x: float, z: float) -> Vector3:
	var weather := plan.climate_at(x, z)
	var wet := plan.wetness_at(x, z)
	var land := plan.raw_height(x, z, weather, wet.r)
	var water := SEA_LEVEL
	var shore := SEA_LEVEL
	if wet.g > 0.0:
		var level := plan.lake_level(x, z)
		# The lake fills a real hollow, so its shore follows the land. Only where the land
		# falls away beyond the rim, a low bank keeps the water in.
		land = maxf(land, level + BANK - 40.0 * smoothstep(0.08, 0.92, wet.g))
		if wet.g > 0.08:
			water = level
			shore = level
	var square: Variant = plan.rivers_near.get(Vector2i(floori(x / IslandPlan.SQUARE), floori(z / IslandPlan.SQUARE)))
	if square == null:
		return Vector3(land, water, shore)
	var river := _nearest_river(x, z, square)
	var beyond := river.x
	if beyond > IslandPlan.RIVER_REACH - 10.0:
		return Vector3(land, water, shore)
	var level := river.y
	var width := river.z
	var bed := level + BANK - (BANK + 0.55 + width * 0.22) * smoothstep(1.2, -width * 0.8, beyond)
	if land < maxf(water, level - 0.5) or (land < level + BANK and level < SEA_LEVEL + 0.1):
		land = minf(land, bed)
	elif beyond < 1.2:
		land = bed
	else:
		var valley := clampf(absf(land - level) * 1.7, 9.0, IslandPlan.RIVER_REACH - 12.0)
		land = lerpf(level + BANK, land, smoothstep(1.2, valley, beyond))
	if beyond < 2.6:
		water = maxf(water, level)
	if beyond < 12.0:
		shore = maxf(shore, level)
	return Vector3(land, water, shore)


func warmth(x: float, z: float, ground: float) -> float:
	return plan.climate_at(x, z).r - maxf(ground - 12.0, 0.0) * COOLING


func warmth_map() -> Dictionary:
	return {"image": plan.warmth_image(), "corner": Vector2.ONE * -(IslandPlan.HALF + IslandPlan.STEP * 0.5), "size": IslandPlan.SIDE * IslandPlan.STEP, "cooling": COOLING}


## Weights of all biomes at a spot, in the order of `biomes`. They add up to 1.
func biome_weights(x: float, z: float, ground: float) -> PackedFloat32Array:
	var weather := plan.climate_at(x, z)
	var warmth := weather.r - maxf(ground - 12.0, 0.0) * COOLING + _woods.get_noise_2d(z, x) * 0.035
	var weights := PackedFloat32Array()
	var total := 0.0
	for biome in biomes:
		var weight := biome.fit(warmth, weather.g, weather.b)
		weights.append(weight)
		total += weight
	if total <= 0.0001:
		weights[0] = 1.0
		return weights
	for i in weights.size():
		weights[i] /= total
	return weights


func biome_at(x: float, z: float) -> BiomeDefinition:
	var weights := biome_weights(x, z, height(x, z))
	var best := 0
	for i in weights.size():
		if weights[i] > weights[best]:
			best = i
	return biomes[best]


func biome_id(x: float, z: float) -> StringName:
	return biome_at(x, z).id


func region_name(x: float, z: float) -> String:
	return biome_at(x, z).display_name


## The closest dry spot in the heart of a biome, or null.
func nearest_place(biome: BiomeDefinition, from: Vector2) -> Variant:
	var index := biomes.find(biome)
	for ring in range(0, 130):
		for step in maxi(ring * 6, 1):
			var at := from + Vector2.from_angle(step * TAU / maxi(ring * 6, 1)) * ring * 48.0
			if maxf(absf(at.x), absf(at.y)) > half_size - 200.0:
				continue
			var here := sample(at.x, at.y)
			if here.x > here.y + 0.3 and biome_weights(at.x, at.y, here.x)[index] > 0.85 and normal(at.x, at.y).y > 0.8:
				return at
	return null


func cover(x: float, z: float, ground: float) -> Color:
	var weights := biome_weights(x, z, ground)
	var woods := _woodiness(x, z)
	var result := Color(0.0, 0.0, 0.0, 0.0)
	for i in weights.size():
		var weight := weights[i]
		if weight < 0.01:
			continue
		var biome := biomes[i]
		var shade := biome.forest_floor * lerpf(1.0, woods, biome.clumping)
		result.r += weight * shade
		result.g += weight * biome.snow
		result.b += weight * biome.mud
		result.a += weight * biome.grass * lerpf(1.0, 0.12, smoothstep(0.25, 0.8, shade))
	return result


func resource_chance(definition: ResourceDefinition, x: float, z: float, ground: float) -> float:
	var weights := biome_weights(x, z, ground)
	var chance := 0.0
	for i in weights.size():
		if weights[i] > 0.01:
			chance += weights[i] * biomes[i].resource_chances.get(definition.id, 0.0) \
				* (lerpf(1.0, _woodiness(x, z) * 1.35, biomes[i].clumping) if definition.grows_in_woods else 1.0)
	if definition.id == &"copper_vein" and ground > 14.0 and islet_at(x, z) == 0:
		chance = maxf(chance, ISLET_COPPER)
	return minf(chance, 1.0)


func dryness(x: float, z: float) -> float:
	return smoothstep(0.50, 0.26, plan.climate_at(x, z).g)


func highest_chance(definition: ResourceDefinition) -> float:
	var highest := 0.0
	for biome in biomes:
		highest = maxf(highest, biome.resource_chances.get(definition.id, 0.0) * 1.35)
	return minf(highest, 1.0)


## The sea is salt. Marsh pools share its level but are filled by rain and rivers.
func is_salt_water(x: float, z: float) -> bool:
	return sample(x, z).y <= SEA_LEVEL + 0.01 and (plan.wetness_at(x, z).r < 0.35 or plan.climate_at(x, z).a < 0.5)


func islet_at(x: float, z: float) -> int:
	return plan.islet_at(x, z)


func lake_level(x: float, z: float) -> float:
	return plan.lake_level(x, z) if plan.wetness_at(x, z).g > 0.08 else SEA_LEVEL


func current(x: float, z: float) -> Vector2:
	var square: Variant = plan.rivers_near.get(Vector2i(floori(x / IslandPlan.SQUARE), floori(z / IslandPlan.SQUARE)))
	if square == null:
		return Vector2.ZERO
	var river := _nearest_river(x, z, square)
	if river.x > 1.5 or plan.wetness_at(x, z).g > 0.6:
		return Vector2.ZERO
	var i := int(river.w) * IslandPlan.SEGMENT_SIZE
	var way := Vector2(plan.segments[i + 2] - plan.segments[i], plan.segments[i + 3] - plan.segments[i + 1])
	var fall := maxf(plan.segments[i + 4] - plan.segments[i + 5], 0.0) / maxf(way.length(), 0.1)
	return way.normalized() * clampf(0.45 + fall * 9.0, 0.45, 2.6)


## x: distance beyond the water's edge, negative in the river. y: water level.
## z: half width. w: index of the segment.
func _nearest_river(x: float, z: float, near: PackedInt32Array) -> Vector4:
	# Bends the straight pieces, so banks look washed out by water.
	var px := x + _wobble.get_noise_2d(x * 1.3 + 70.0, z * 1.3) * 5.0
	var pz := z + _wobble.get_noise_2d(x * 1.3, z * 1.3 - 70.0) * 5.0
	var data := plan.segments
	var best := Vector4(INF, 0.0, 0.0, 0.0)
	for index in near:
		var i := index * IslandPlan.SEGMENT_SIZE
		var ax := data[i]
		var az := data[i + 1]
		var dx := data[i + 2] - ax
		var dz := data[i + 3] - az
		var t := clampf(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz + 0.0001), 0.0, 1.0)
		var ox := px - ax - dx * t
		var oz := pz - az - dz * t
		var width := lerpf(data[i + 6], data[i + 7], t)
		var beyond := sqrt(ox * ox + oz * oz) - width
		if beyond < best.x:
			best = Vector4(beyond, lerpf(data[i + 4], data[i + 5], t), width, index)
	return best


## 0 in clearings, 1 deep in the woods.
func _woodiness(x: float, z: float) -> float:
	var density := smoothstep(-0.26, 0.24, _woods.get_noise_2d(x, z))
	return density * smoothstep(9.0, 26.0, Vector2(x - spawn_point.x, z - spawn_point.z).length())


func _measure_start_lake() -> void:
	lake_centre = plan.start_lake
	var total := 0.0
	for direction in 16:
		var heading := Vector2.from_angle(direction * TAU / 16.0)
		var reach := 5.0
		while reach < 200.0:
			var here := sample(lake_centre.x + heading.x * reach, lake_centre.y + heading.y * reach)
			if here.x > here.y:
				break
			reach += 5.0
		total += reach
	lake_radius = total / 16.0


func _find_spawn_point() -> Vector3:
	# Walk outward from the lake and take the flattest dry spot near its shore.
	var best := Vector3(lake_centre.x, height(lake_centre.x, lake_centre.y), lake_centre.y)
	var best_score := -INF
	for direction in 24:
		var heading := Vector2.from_angle(direction * TAU / 24.0)
		var ashore := INF
		for distance in range(20, 640, 4):
			var at := lake_centre + heading * distance
			var here := sample(at.x, at.y)
			if here.x < here.y:
				ashore = INF
				continue
			ashore = minf(ashore, distance)
			if distance > ashore + 60.0:
				break
			var above := here.x - here.y
			if above < 0.7 or above > 6.0 or here.x < here.z + 0.6:
				continue
			var score := normal(at.x, at.y, 3.0).y * 60.0 - (distance - ashore) * 0.10 - ashore * 0.02 - absf(above - 1.6) * 1.5
			if score > best_score:
				best_score = score
				best = Vector3(at.x, here.x, at.y)
	return best
