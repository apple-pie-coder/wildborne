extends GameTest
## Which models of the trees are drawn while somebody walks through the forest.


func after_each() -> void:
	TreeSteps.close_reach = 0.0
	await super()


func _shown() -> Vector3i:
	var sum := Vector3i.ZERO
	for chunk: ResourceChunk in game.world._chunks.values():
		sum += chunk.shown()
	return sum


func _look_from(at: Vector3) -> void:
	for chunk: ResourceChunk in game.world._chunks.values():
		chunk.look_from(at)


func _nearest_fir() -> PlacedResource:
	var best: PlacedResource
	for one in game.world.all_resources():
		if one.definition.id == &"fir" and not game.world.is_harvested(one):
			if best == null or one.transform.origin.distance_to(player.global_position) < best.transform.origin.distance_to(player.global_position):
				best = one
	return best


func test_close_models_only_around_the_eyes() -> void:
	game.world.set_process(false)
	TreeSteps.close_reach = 16.0
	var fir := _nearest_fir()
	var at := fir.transform.origin + Vector3(1.5, 1.6, 0.0)
	for chunk: ResourceChunk in game.world._chunks.values():
		chunk.forget_view()
	_look_from(at)
	var here := _shown()
	check(here.x >= 1, "the fir beside the eyes shows its needles: %s" % here)
	check(here.x < 60, "but not the whole forest does")
	check(here.y > here.x and here.z > 0, "near and far ones around it: %s" % here)
	_look_from(at + Vector3.UP * 0.01 + Vector3(4000.0, 0.0, 0.0))
	var gone := _shown()
	equal(gone.x, 0, "from far away no needles")
	equal(gone.y, 0, "and no near models")
	check(gone.z >= here.z, "only far ones (%d)" % gone.z)


func test_no_tree_is_forgotten_on_a_walk() -> void:
	game.world.set_process(false)
	TreeSteps.close_reach = 16.0
	var trees: Array[PlacedResource] = []
	for one in game.world.all_resources():
		if one.definition.is_tree() and not game.world.is_harvested(one):
			trees.append(one)
	check(trees.size() > 100, "there is a forest (%d trees)" % trees.size())
	var start := player.global_position
	for step in 40:
		_look_from(start + Vector3(step * 2.3, 0.0, step * 0.7))
		var count := _shown()
		check(count.y + count.z >= trees.size(), "every tree has a model after %d steps: %s for %d" % [step, count, trees.size()])


func test_another_quality_counts_at_once() -> void:
	var fir := _nearest_fir()
	player.place_at(fir.transform.origin + Vector3(2.0, 0.3, 0.0), 0.0)
	TreeSteps.close_reach = 0.0
	await seconds(0.3)
	equal(_shown().x, 0, "without close models none is drawn")
	TreeSteps.close_reach = 16.0
	await seconds(0.3)
	check(_shown().x > 0, "and with them they come without a step")


func test_a_felled_tree_is_gone_in_every_model() -> void:
	game.world.set_process(false)
	TreeSteps.close_reach = 16.0
	var fir := _nearest_fir()
	var chunk := game.world._chunk_of(fir)
	for one: ResourceChunk in game.world._chunks.values():
		one.forget_view()
	_look_from(fir.transform.origin)
	game.world.mark_harvested(fir)
	var key := ResourceBatch.key_of(fir)
	var spot := fir.transform.origin - chunk.global_position
	for drawn: MultiMeshInstance3D in [chunk._close.get(key), chunk._near[key], chunk._far[key]]:
		check(drawn != null, "the model is there")
		for i in drawn.multimesh.instance_count:
			var place := drawn.multimesh.get_instance_transform(i)
			if Vector2(place.origin.x, place.origin.z).distance_to(Vector2(spot.x, spot.z)) < 0.05:
				near(place.basis.get_scale().length(), 0.0, "nothing is left to see of it")


func test_the_forest_ends_before_its_tiles_do() -> void:
	var distant := game.world.distant
	for mesh: Mesh in distant._far_meshes.values():
		for i in mesh.get_surface_count():
			near((mesh.surface_get_material(i) as ShaderMaterial).get_shader_parameter(&"ends_at"), distant.forest_radius, "trees fade out up to where the forest ends")
	distant.forest_radius = distant.forest_radius * 0.8
	for mesh: Mesh in distant._far_meshes.values():
		near((mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"ends_at"), distant.forest_radius, "also with another quality")
