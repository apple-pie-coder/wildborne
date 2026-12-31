extends TestCase
## What lies on shores and below the water, and what older saves need to know about it.

const NEW: Array[StringName] = [&"driftwood", &"mussel_bed", &"seaweed"]


## All of these kinds in squares along the shores of an island, found by walking out from the
## middle of the lake and of the island.
func _along_the_shores(sampler: IslandSampler) -> Array[PlacedResource]:
	var placer := ResourcePlacer.new(sampler, GameWorld.load_definitions())
	var squares: Dictionary[Vector2i, bool] = {}
	# In from the sea to the first land.
	for i in 48:
		var way := Vector2.from_angle(i * TAU / 48.0)
		var out := sampler.half_size - 70.0
		while out > 100.0 and sampler.height(way.x * out, way.y * out) < -0.9:
			out -= 6.0
		squares[Vector2i(floori(way.x * out / 64.0), floori(way.y * out / 64.0))] = true
	for from: Vector2 in [sampler.lake_centre]:
		for i in 10:
			var way := Vector2.from_angle(i * TAU / 10.0)
			var was_dry := sampler.height(from.x, from.y) > sampler.sample(from.x, from.y).y
			var out := 0.0
			while out < 1900.0 and squares.size() < 90:
				out += 8.0
				var at := from + way * out
				if not sampler.is_inside(at.x, at.y):
					break
				var here := sampler.sample(at.x, at.y)
				if (here.x > here.y) != was_dry:
					was_dry = here.x > here.y
					squares[Vector2i(floori(at.x / 64.0), floori(at.y / 64.0))] = true
	var found: Array[PlacedResource] = []
	for square in squares:
		found.append_array(placer.place(Rect2(square.x * 64.0, square.y * 64.0, 64, 64)).filter(func(one: PlacedResource) -> bool: return one.definition.id in NEW))
	return found


func test_each_lies_where_it_belongs() -> void:
	for world_seed: int in [1234, 77]:
		var island := LandGenerators.create(IslandSampler.VERSION, world_seed) as IslandSampler
		var count: Dictionary[StringName, int] = {&"driftwood": 0, &"mussel_bed": 0, &"seaweed": 0}
		for one in _along_the_shores(island):
			var at := one.transform.origin
			var here := island.sample(at.x, at.z)
			var above := here.x - (here.z if one.definition.id == &"driftwood" else here.y)
			count[one.definition.id] += 1
			match one.definition.id:
				&"driftwood":
					if above < -0.2 or above > 1.2:
						check(false, "driftwood %.2f m above the water" % above)
				&"mussel_bed":
					if above > -0.2 or above < -0.9:
						check(false, "mussels %.2f m above the water" % above)
				&"seaweed":
					if above > -0.45 or above < -1.45 or not island.is_salt_water(at.x, at.z):
						check(false, "seaweed %.2f m above the water, salt: %s" % [above, island.is_salt_water(at.x, at.z)])
		print("shore of ", world_seed, ": ", count)
		for kind in NEW:
			check(count[kind] >= 12, "%d %s along the shores of %d" % [count[kind], kind, world_seed])


## Whoever stands in the water must be able to reach it, except what only divers find.
func test_nothing_grows_out_of_reach() -> void:
	var movement := PlayerMovement.new()
	for definition in GameWorld.load_definitions():
		if definition.is_under_water() and definition.max_above_water > -1.0:
			check(-definition.min_height < movement.swim_depth + 0.3, "%s is in reach of somebody who stands" % definition.id)


func test_everything_new_can_be_made_and_used() -> void:
	var catalogue := Session.catalogue
	for id: StringName in [&"driftwood", &"mussels", &"roasted_mussels", &"mussel_shells", &"seaweed", &"dried_seaweed", &"resin", &"bucket", &"bucket_raw", &"bucket_clean", &"paddle", &"shell_knife", &"raft"]:
		check(catalogue.has(id), "%s exists" % id)
		check(catalogue.find(id).icon != null and catalogue.find(id).visual != null, "%s has a picture and a model" % id)
	var used: Dictionary[StringName, bool] = {}
	var made: Dictionary[StringName, bool] = {}
	for recipe in Session.recipes.all():
		for id in recipe.ingredients:
			used[id] = true
		for id in recipe.results:
			made[id] = true
	for id: StringName in [&"mussels", &"mussel_shells", &"seaweed", &"resin"]:
		check(used.has(id), "%s is good for something" % id)
	for id: StringName in [&"bucket", &"paddle", &"shell_knife", &"raft", &"roasted_mussels", &"mussel_shells", &"dried_seaweed", &"compost", &"fishing_rod"]:
		check(made.has(id), "%s can be made" % id)
	var inventory := Inventory.new()
	inventory.add(catalogue.find(&"driftwood"), 4)
	equal(inventory.count_of(&"log"), 4, "driftwood is wood")


func test_older_saves_keep_the_shore_free_of_what_was_built() -> void:
	var migrator := SaveMigrator.new()
	var old := {"world": {"places": {"closed": [], "free": [[1.0, 2.0]]},
		"stations": [{"kind": "campfire", "at": [10.0, 5.0, -20.0]}, {"kind": "chest", "at": "nonsense"}],
		"buildings": [{"at": [30.0, 5.0, 40.0]}, "nonsense"]}}
	var after := migrator.migrate(old, 10)
	check(not after.has("error"), "opens: %s" % after.get("error", ""))
	var spots := Discoveries.spots_in(after["payload"]["world"]["places"]["free"])
	equal(spots, PackedVector2Array([Vector2(1, 2), Vector2(10, -20), Vector2(30, 40)]), "room around all of it")
	equal(old["world"]["places"]["free"], [[1.0, 2.0]], "the old save is untouched")
	for nonsense: Variant in [{}, {"world": 3}, {"world": {"places": []}}, {"world": {"places": {"closed": [], "free": "x"}, "stations": 7}}]:
		check(not migrator.migrate(nonsense, 10).has("error"), "damaged data does no harm")
	check(SaveMigrator.CURRENT_VERSION >= 15, "and nobody took that step out again")
