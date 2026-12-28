extends TestCase

var sampler := TerrainSampler.new(4711)


func test_same_seed_gives_the_same_land() -> void:
	var again := TerrainSampler.new(4711)
	var other := TerrainSampler.new(4712)
	var differs := false
	for i in 200:
		var x := (i * 37) % 500 - 250.0
		var z := (i * 91) % 500 - 250.0
		check(sampler.height(x, z) == again.height(x, z), "height at %d, %d" % [x, z])
		differs = differs or sampler.height(x, z) != other.height(x, z)
	equal(sampler.spawn_point, again.spawn_point, "start")
	check(differs, "another seed gives other land")


func test_many_seeds_have_a_fair_start() -> void:
	for world_seed in range(1, 41):
		var land := TerrainSampler.new(world_seed)
		var at := land.spawn_point
		check(at.y > 0.6 and at.y < 6.0, "seed %d starts dry, at %s" % [world_seed, at])
		check(land.normal(at.x, at.z).y > 0.85, "seed %d starts on level ground" % world_seed)
		var walk := Vector2(at.x, at.z).distance_to(land.lake_centre) - land.lake_radius
		check(walk < 60.0, "seed %d has water nearby (%d m)" % [world_seed, walk])
		check(land.height(land.lake_centre.x, land.lake_centre.y) < -3.0, "seed %d has a deep lake" % world_seed)


func test_mountains_close_the_valley() -> void:
	for i in 32:
		var direction := Vector2.from_angle(i * TAU / 32.0)
		var edge := direction * (252.0 / maxf(absf(direction.x), absf(direction.y)))
		check(sampler.height(edge.x, edge.y) > 14.0, "high ground at the edge, direction %d" % i)


func test_placement_does_not_depend_on_how_it_is_cut_up() -> void:
	var definitions := GameWorld.load_definitions()
	var placer := ResourcePlacer.new(sampler, definitions)
	var first := _by_id(placer.place(Rect2(0, 0, 64, 64)))
	var second := _by_id(ResourcePlacer.new(TerrainSampler.new(4711), definitions).place(Rect2(0, 0, 64, 64)))
	check(first.size() > 20, "something grows here")
	equal(first.keys(), second.keys(), "same things")
	for id: StringName in first:
		equal(first[id], second[id], "same place for %s" % id)


func test_ids_are_unique_across_the_whole_world() -> void:
	var placer := ResourcePlacer.new(sampler, GameWorld.load_definitions())
	var seen: Dictionary[StringName, bool] = {}
	var total := 0
	for z in range(-4, 4):
		for x in range(-4, 4):
			for resource in placer.place(Rect2(x * 64.0, z * 64.0, 64, 64)):
				seen[resource.id] = true
				total += 1
				if not resource.definition.collides_as_mesh and resource.transform.origin.y < 0.0:
					check(false, "%s is under water" % resource.id)
	equal(seen.size(), total, "unique ids")


func test_chunk_edges_meet() -> void:
	var left: PackedFloat32Array = TerrainChunk.compute(sampler, Vector2i(0, 0))["heights"]
	var right: PackedFloat32Array = TerrainChunk.compute(sampler, Vector2i(1, 0))["heights"]
	for z in TerrainChunk.POINTS:
		equal(left[z * TerrainChunk.POINTS + TerrainChunk.SIZE], right[z * TerrainChunk.POINTS], "edge height at %d" % z)


func _by_id(placed: Array[PlacedResource]) -> Dictionary:
	var result := {}
	for resource in placed:
		result[resource.id] = resource.transform
	return result
