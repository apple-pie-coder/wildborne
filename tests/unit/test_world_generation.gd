extends TestCase

const VALLEY := ValleySampler.VERSION
const ISLAND := IslandSampler.VERSION

static var _made: Dictionary[String, TerrainSampler] = {}


func land(version: int, world_seed: int = 4711) -> TerrainSampler:
	var key := "%d:%d" % [version, world_seed]
	if not _made.has(key):
		_made[key] = LandGenerators.create(version, world_seed)
	return _made[key]


func test_same_seed_gives_the_same_land() -> void:
	for version: int in [VALLEY, ISLAND]:
		var first := land(version)
		var again := LandGenerators.create(version, 4711)
		var other := land(version, 4712)
		var differs := false
		var spread := first.half_size - 10.0
		for i in 200:
			var x := fposmod(i * 37.7, spread * 2.0) - spread
			var z := fposmod(i * 911.3, spread * 2.0) - spread
			check(first.sample(x, z) == again.sample(x, z), "version %d at %d, %d" % [version, x, z])
			differs = differs or first.sample(x, z) != other.sample(x, z)
		equal(first.spawn_point, again.spawn_point, "start")
		check(differs, "another seed gives other land")


## Version 1 must never change again: saved games stand on it.
func test_the_old_valley_is_exactly_as_it_was() -> void:
	var valley := land(VALLEY, 1234)
	var heights := ""
	for i in 600:
		heights += "%.2f," % valley.height((i * 37) % 500 - 250.0, (i * 91) % 500 - 250.0)
	equal(heights.md5_text(), "d2fdd1b0245a1a2cbb480196cdafc260", "heights")
	var placer := ResourcePlacer.new(valley, GameWorld.load_definitions())
	var lines: PackedStringArray = []
	for at: Vector2i in [Vector2i(0, 0), Vector2i(-2, 1), Vector2i(3, -4), Vector2i(-4, -1)]:
		for resource in placer.place(Rect2(at * 64, Vector2(64, 64))):
			lines.append("%s %.1f %.1f %d" % [resource.id, resource.transform.origin.x, resource.transform.origin.z, resource.variant])
	lines.sort()
	equal(lines.size(), 409, "number of things")
	equal("|".join(lines).md5_text(), "d003684bccc4bc5fb680d8a0d28770e8", "what grows where")


func test_many_seeds_have_a_fair_start() -> void:
	var lands: Array[TerrainSampler] = []
	lands.resize(64)
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		lands[i] = LandGenerators.create(ISLAND if i < 40 else VALLEY, i + 1), lands.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for here in lands:
		var title := "version %d, seed %d" % [here.version, here.world_seed]
		var at := here.spawn_point
		var above := at.y - here.sample(at.x, at.z).y
		check(above > 0.6 and above < 6.1, "%s starts dry, %.1f m above water" % [title, above])
		check(here.normal(at.x, at.z).y > 0.85, "%s starts on level ground" % title)
		var walk := Vector2(at.x, at.z).distance_to(here.lake_centre) - here.lake_radius
		check(walk < 150.0, "%s has water nearby (%d m)" % [title, walk])
		var middle := here.sample(here.lake_centre.x, here.lake_centre.y)
		check(middle.y - middle.x > 2.0, "%s has a deep lake (%.1f m)" % [title, middle.y - middle.x])
		check(not here.is_salt_water(here.lake_centre.x, here.lake_centre.y), "%s has water to drink" % title)


func test_mountains_close_the_valley() -> void:
	for i in 32:
		var direction := Vector2.from_angle(i * TAU / 32.0)
		var edge := direction * (252.0 / maxf(absf(direction.x), absf(direction.y)))
		check(land(VALLEY).height(edge.x, edge.y) > 14.0, "high ground at the edge, direction %d" % i)


func test_the_sea_surrounds_the_island() -> void:
	for world_seed: int in [4711, 4712, 1234]:
		var island := land(ISLAND, world_seed)
		for i in 64:
			var direction := Vector2.from_angle(i * TAU / 64.0)
			var edge := direction * ((island.half_size - 60.0) / maxf(absf(direction.x), absf(direction.y)))
			check(island.sample(edge.x, edge.y).x < -8.0, "deep sea, seed %d, direction %d" % [world_seed, i])
			check(island.is_salt_water(edge.x, edge.y), "and salty")


func test_every_biome_is_on_every_island() -> void:
	for world_seed: int in [4711, 4712, 1234]:
		var island := land(ISLAND, world_seed) as IslandSampler
		for biome in island.biomes:
			var at: Variant = island.nearest_place(biome, Vector2.ZERO)
			check(at is Vector2, "seed %d has %s" % [world_seed, biome.id])
			if at is Vector2:
				equal(island.biome_at(at.x, at.y).id, biome.id, "and it is found")


func test_biomes_are_valid() -> void:
	var known: Dictionary[StringName, bool] = {}
	for definition in GameWorld.load_definitions():
		known[definition.id] = true
	var grows: Dictionary[StringName, bool] = {}
	for biome in IslandSampler.load_biomes():
		equal(biome.validation_errors(), PackedStringArray(), "%s is valid" % biome.id)
		for id in biome.resource_chances:
			check(known.has(id), "%s grows '%s', which exists" % [biome.id, id])
			grows[id] = true
	equal(grows.size(), known.size(), "everything grows somewhere")


func test_rivers_run_downhill_to_the_sea() -> void:
	for world_seed: int in [4711, 4712, 1234]:
		var island := land(ISLAND, world_seed) as IslandSampler
		var data := island.plan.segments
		var wet := 0
		var tested := 0
		check(data.size() > 200 * IslandPlan.SEGMENT_SIZE, "seed %d has rivers" % world_seed)
		for i in range(0, data.size(), IslandPlan.SEGMENT_SIZE):
			check(data[i + 5] <= data[i + 4] + 0.001, "seed %d: piece %d runs uphill, %.3f to %.3f" % [world_seed, i / IslandPlan.SEGMENT_SIZE, data[i + 4], data[i + 5]])
			if i % (IslandPlan.SEGMENT_SIZE * 7) == 0:
				tested += 1
				var here := island.sample((data[i] + data[i + 2]) * 0.5, (data[i + 1] + data[i + 3]) * 0.5)
				wet += int(here.x < here.y)
		check(wet > tested * 0.93, "seed %d: %d of %d river places hold water" % [world_seed, wet, tested])


## Standing water has to be held by land. Walks outward from lakes until it is dry.
func test_lakes_do_not_float() -> void:
	var island := land(ISLAND, 1234) as IslandSampler
	var torn := 0
	var shores := 0
	for i in 6000:
		var x := fposmod(i * 131.7, 6000.0) - 3000.0
		var z := fposmod(i * 977.3, 6000.0) - 3000.0
		var here := island.sample(x, z)
		if here.x >= here.y or here.y < 0.3:
			continue
		for way: Vector2 in [Vector2(3, 0), Vector2(0, 3), Vector2(-3, 0), Vector2(0, -3)]:
			var next := island.sample(x + way.x, z + way.y)
			shores += 1
			# Water next to water stands at about the same level.
			torn += int(next.x < next.y and absf(next.y - here.y) > 1.2)
	check(shores > 200, "water was found")
	check(torn < shores * 0.01, "%d of %d steps on water jump in level" % [torn, shores])


func test_placement_does_not_depend_on_how_it_is_cut_up() -> void:
	var definitions := GameWorld.load_definitions()
	for version: int in [VALLEY, ISLAND]:
		var start := land(version).spawn_point
		var area := Rect2(floorf(start.x / 64.0) * 64.0, floorf(start.z / 64.0) * 64.0, 64, 64)
		var first := _by_id(ResourcePlacer.new(land(version), definitions).place(area))
		var fresh := LandGenerators.create(version, 4711)
		# Loading something else before must not matter.
		ResourcePlacer.new(fresh, definitions).place(Rect2(128, -64, 64, 64))
		TerrainChunk.compute(fresh, Vector2i(-2, 3))
		var second := _by_id(ResourcePlacer.new(fresh, definitions).place(area))
		check(first.size() > 20, "something grows here")
		equal(first.keys(), second.keys(), "same things")
		for id: StringName in first:
			equal(first[id], second[id], "same place for %s" % id)


func test_ids_are_unique_across_the_whole_world() -> void:
	for version: int in [VALLEY, ISLAND]:
		var placer := ResourcePlacer.new(land(version), GameWorld.load_definitions())
		var seen: Dictionary[StringName, bool] = {}
		var total := 0
		for z in range(-4, 4):
			for x in range(-4, 4):
				for resource in placer.place(Rect2(x * 64.0, z * 64.0, 64, 64)):
					seen[resource.id] = true
					total += 1
					var at := resource.transform.origin
					if not resource.definition.collides_as_mesh and at.y < land(version).sample(at.x, at.z).y + minf(resource.definition.min_height, 0.0) - 0.3:
						check(false, "%s is under water" % resource.id)
		equal(seen.size(), total, "unique ids")


func test_chunk_edges_meet() -> void:
	var island := land(ISLAND, 1234)
	for at: Vector2i in [Vector2i(0, 0), Vector2i(-7, 12), Vector2i(20, -31), Vector2i(-25, -8), Vector2i(3, 2)]:
		var here: PackedFloat32Array = TerrainChunk.compute(island, at)["heights"]
		var right: PackedFloat32Array = TerrainChunk.compute(island, at + Vector2i(1, 0))["heights"]
		var below: PackedFloat32Array = TerrainChunk.compute(island, at + Vector2i(0, 1))["heights"]
		for i in TerrainChunk.POINTS:
			check(here[i * TerrainChunk.POINTS + TerrainChunk.SIZE] == right[i * TerrainChunk.POINTS], "edge to the right of %s at %d" % [at, i])
			check(here[TerrainChunk.SIZE * TerrainChunk.POINTS + i] == below[i], "edge below %s at %d" % [at, i])


func test_distant_land_can_be_built() -> void:
	var tile := DistantLand.compute_land(land(ISLAND, 1234), Vector2i(0, 0))
	check((tile["heights"] as PackedFloat32Array).size() >= 33 * 33, "a tile of far ground")


func _by_id(placed: Array[PlacedResource]) -> Dictionary:
	var result := {}
	for resource in placed:
		result[resource.id] = resource.transform
	return result
