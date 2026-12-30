extends TestCase
## Ground that was dug: what is kept, what a tile looks like with it, and saving.


func _points(from: Vector2i, wide: int, height: float) -> Dictionary[Vector2i, float]:
	var found: Dictionary[Vector2i, float] = {}
	for z in wide:
		for x in wide:
			found[from + Vector2i(x, z)] = height
	return found


func test_points_are_kept_and_found_again() -> void:
	var earth := Earthwork.new()
	check(earth.is_empty(), "nothing at first")
	earth.work(_points(Vector2i(-3, 62), 5, 7.5), 100.0)
	equal(earth.size(), 25, "every point once")
	near(earth.height_of(Vector2i(-3, 62)), 7.5, "its height")
	near(earth.height_of(Vector2i(1, 66)), 7.5, "in another tile as well")
	check(is_nan(earth.height_of(Vector2i(2, 66))), "nothing beside it")
	earth.work(_points(Vector2i(-3, 62), 1, 6.0), 200.0)
	equal(earth.size(), 25, "worked twice is still one point")
	near(earth.height_of(Vector2i(-3, 62)), 6.0, "the last one counts")


func test_every_tile_that_shows_a_point_is_told() -> void:
	var touched := Earthwork.tiles_showing([Vector2i(30, 30)])
	equal(touched, [Vector2i(0, 0)] as Array[Vector2i], "in the middle of a tile only that one")
	equal(Earthwork.tiles_showing([Vector2i(64, 64)]).size(), 4, "a corner belongs to four")
	equal(Earthwork.tiles_showing([Vector2i(1, 30)]).size(), 2, "one row further still bends the light on the next")
	var earth := Earthwork.new()
	var before := earth.revision
	earth.work({Vector2i(64, 30): 2.0} as Dictionary[Vector2i, float], 0.0)
	check(earth.has_changed(Vector2i(0, 0), before), "the tile on one side")
	check(earth.has_changed(Vector2i(1, 0), before), "and on the other")
	check(not earth.has_changed(Vector2i(5, 5), before), "but no other")
	equal((earth.around(Vector2i(0, 0))["points"] as Dictionary).keys(), [Vector2i(64, 30)], "seen from its own corner")
	equal((earth.around(Vector2i(1, 0))["points"] as Dictionary).keys(), [Vector2i(0, 30)], "whichever tile asks")


func test_a_tile_takes_the_new_shape() -> void:
	var land: TerrainSampler = LandGenerators.create(LandGenerators.CURRENT, 1234)
	LandMesh.prepare(TerrainChunk.SIZE)
	var earth := Earthwork.new()
	var plain := TerrainChunk.compute(land, Vector2i.ZERO)
	var same := TerrainChunk.compute(land, Vector2i.ZERO, earth)
	equal(same["heights"], plain["heights"], "nothing dug changes nothing")
	check((same["rises"] as PackedFloat32Array).is_empty(), "and costs nothing")
	earth.work(_points(Vector2i(62, 10), 5, 30.0), 0.0)
	var left := TerrainChunk.compute(land, Vector2i.ZERO, earth)
	var right := TerrainChunk.compute(land, Vector2i(1, 0), earth)
	var side := TerrainChunk.POINTS
	near(left["heights"][12 * side + 63], 30.0, "the dug height")
	equal(left["heights"][40 * side + 20], plain["heights"][40 * side + 20], "elsewhere as before")
	for z in side:
		if not is_equal_approx(left["heights"][z * side + side - 1], right["heights"][z * side]):
			check(false, "no gap between two tiles in row %d" % z)
	var normals: PackedVector3Array = left["arrays"][Mesh.ARRAY_NORMAL]
	var others: PackedVector3Array = right["arrays"][Mesh.ARRAY_NORMAL]
	for z in side:
		if not normals[z * side + side - 1].is_equal_approx(others[z * side]):
			check(false, "no seam in the light in row %d" % z)
	near(left["bare"][12 * side + 63], 1.0, "bare soil")
	var colours: PackedColorArray = left["arrays"][Mesh.ARRAY_COLOR]
	near(colours[12 * side + 63].a, 0.0, "without grass")
	equal(left["water"], plain["water"], "the water stays where it is")


func test_grass_comes_back() -> void:
	equal(Earthwork.bareness(0.0), 1.0, "bare at first")
	equal(Earthwork.bareness(2.0 * WorldClock.MINUTES_PER_DAY), 1.0, "and for some days")
	check(Earthwork.bareness(6.0 * WorldClock.MINUTES_PER_DAY) < 0.7, "then something grows")
	equal(Earthwork.bareness(10.0 * WorldClock.MINUTES_PER_DAY), 0.0, "until nobody sees it any more")
	var earth := Earthwork.new()
	earth.work(_points(Vector2i(5, 5), 2, 3.0), 0.0)
	earth.now = 5.0 * WorldClock.MINUTES_PER_DAY
	equal(earth.bare_tiles().size(), 1, "this tile has to be looked at again")
	earth.now = 30.0 * WorldClock.MINUTES_PER_DAY
	equal(earth.bare_tiles().size(), 0, "later no more")


func test_dug_ground_is_saved() -> void:
	var earth := Earthwork.new()
	earth.work(_points(Vector2i(-70, 60), 9, 12.345), 1234.0)
	var again := Earthwork.new()
	again.load_data(JSON.parse_string(JSON.stringify(earth.to_data())))
	equal(again.size(), 81, "all of it")
	near(again.height_of(Vector2i(-66, 64)), 12.345, "to the millimetre", 0.0006)
	equal(JSON.stringify(again.to_data()), JSON.stringify(earth.to_data()), "nothing changes by loading")
	for nonsense: Variant in [null, 5, "x", {}, [5], [{"tile": [0, 0]}], [{"tile": [0], "points": [1, 2, 3]}], [{"tile": [0, 0], "points": [1, 2]}], [{"tile": [0, 0], "points": [-1, 0, 0, 99999, 0, 0, 5, "x", 3, 5, 1e12, 0]}], [{"tile": [1e9, 0], "points": [1, 2, 3]}]]:
		var broken := Earthwork.new()
		broken.load_data(nonsense)
		equal(broken.size(), 0, "%s is ignored" % [nonsense])


func test_a_save_from_version_11_opens() -> void:
	var result := SaveMigrator.new().migrate({"world": {"seed": "5"}, "player": {}}, 11)
	equal(result["payload"]["world"]["earth"], [], "nobody has dug yet")
