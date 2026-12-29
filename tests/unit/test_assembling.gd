extends TestCase
## Taking models apart into the logs and boards they are made of.


func test_house_parts_come_apart_into_their_pieces() -> void:
	for part in BuildingField.load_parts():
		var mesh := part.visual.get_mesh()
		var surfaces: Array[Array] = []
		var total := 0
		for i in mesh.get_surface_count():
			surfaces.append(mesh.surface_get_arrays(i))
			total += (surfaces[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var pieces := Assembling.pieces_of(surfaces)
		equal(pieces.size(), total, "%s: every vertex has a piece" % part.id)
		var different := {}
		for id in pieces:
			different[id] = true
		if part.id in [&"wall", &"floor", &"roof"]:
			check(different.size() >= 4, "%s is made of several boards or logs: %d" % [part.id, different.size()])
		print("PIECES %s %d of %d vertices" % [part.id, different.size(), total])


func test_the_marked_model_is_the_same_model() -> void:
	var source := BuildingField.load_parts()[0].visual.get_mesh()
	var start := Time.get_ticks_usec()
	var marked := Assembling.of(source)
	print("PIECES marking takes %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	equal(marked.get_surface_count(), source.get_surface_count(), "surfaces")
	check(marked.get_aabb().is_equal_approx(source.get_aabb()), "size")
	var marks: PackedFloat32Array = marked.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	equal(marks.size(), (source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4, "a mark for every vertex")
	check(Assembling.of(source) == marked, "made only once")
