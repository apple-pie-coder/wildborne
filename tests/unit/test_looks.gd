extends TestCase
## Who the survivor can be: everything that is offered exists, fits and is remembered.


func test_every_choice_has_its_files() -> void:
	for body in Looks.BODIES:
		var looks := Looks.new()
		looks.body = body
		var definition := looks.definition()
		check(definition != null and definition.id == body, "%s is described" % body)
		check(ResourceLoader.exists(definition.model_path()), "%s has a body" % body)
		for tone in Looks.SKINS:
			for age in Looks.AGES:
				check(ResourceLoader.exists(definition.skin_path(tone, age)), "%s, skin %s %s" % [body, tone, age])
		for hair in Looks.HAIR:
			check(hair == &"" or ResourceLoader.exists(definition.part_path("hair_" + hair)), "%s, hair %s" % [body, hair])
		for beard in Looks.BEARDS:
			# Stubble is a shade on the skin and has no whiskers of its own.
			check(beard in [&"", &"stubble"] or ResourceLoader.exists(definition.part_path("beard_" + beard)), "%s, beard %s" % [body, beard])
	for picture in ["strands", "eye", "pores"]:
		check(ResourceLoader.exists("%s/%s.png" % [BodyDefinition.FOLDER, picture]), "the picture of %s" % picture)
	for eyes in Looks.EYES:
		check(Figure.EYE_TINTS.has(eyes), "eyes %s" % eyes)
	for colour in Looks.HAIR_COLOURS:
		check(Figure.HAIR_TINTS.has(colour), "hair colour %s" % colour)
	for age in Looks.AGES:
		check(Figure.AGEING.has(age), "age %s" % age)


func test_looks_are_remembered() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 40:
		var looks := Looks.anybody(dice)
		var again := Looks.from_data(JSON.parse_string(JSON.stringify(looks.to_data())))
		check(looks.is_same_as(again), "somebody %d is the same after saving" % i)
		check(looks.body == &"man" or looks.beard == &"", "nobody has a beard by surprise")
		check(looks.voice != &"", "a surprise is never silent")


func test_nonsense_in_a_file_does_no_harm() -> void:
	var usual := Looks.new()
	for nonsense: Variant in [null, 4, "man", [], {"body": 3, "hair": "horns", "skin": ["fair"], "eyes": null}]:
		check(Looks.from_data(nonsense).is_same_as(usual), "%s makes the usual survivor" % str(nonsense))
	var partly := Looks.from_data({"body": "woman", "hair": "horns"})
	equal(partly.body, &"woman", "what can be read is kept")
	equal(partly.hair, usual.hair, "what cannot is as usual")


## Everything with a shape of its own follows the face, and the skin of no head is left behind.
func test_figures_are_put_together() -> void:
	for body in Looks.BODIES:
		for hair in Looks.HAIR:
			var looks := Looks.new()
			looks.body = body
			looks.hair = hair
			looks.face = &"face_2"
			looks.age = &"old"
			looks.beard = &"full" if body == &"man" else &""
			var figure := Figure.of(looks)
			tree.root.add_child(figure)
			var meshes := figure.skeleton.find_children("*", "MeshInstance3D", false, false)
			equal(meshes.size(), 2 + (0 if hair == &"" else 1) + (0 if looks.beard == &"" else 1), "%s with %s: parts" % [body, hair])
			for part: MeshInstance3D in meshes:
				check(part.skin != null and part.get_node(part.skeleton) == figure.skeleton, "%s with %s: %s moves with the body" % [body, hair, part.name])
				if part.name != "Survivor":
					near(part.get_blend_shape_value(part.find_blend_shape_by_name("face_2")), 1.0, "%s with %s: %s has the face" % [body, hair, part.name])
			figure.leave_out_head(true)
			for part: MeshInstance3D in meshes:
				equal(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, part.name != "Survivor", "%s: only the head is left out" % part.name)
			figure.free()


func test_garments_fit_every_body() -> void:
	for body in Looks.BODIES:
		var looks := Looks.new()
		looks.body = body
		var figure := Figure.of(looks)
		tree.root.add_child(figure)
		var worn: Array[StringName] = []
		for id in Session.catalogue.ids():
			var item := Session.catalogue.find(id)
			if item.worn_model_part != &"":
				worn.append(item.worn_model_part)
		worn.append(&"PackStrapsOver")
		check(worn.size() >= 7, "there are garments (%d)" % worn.size())
		figure.wear(worn)
		for part in worn:
			check(figure.worn_meshes(part).size() == 1, "%s wears %s" % [body, part])
		figure.wear([&"LeatherJacket"] as Array[StringName])
		equal(figure.worn_meshes(&"ReedCape").size(), 0, "what is taken off is gone")
		equal(figure.worn_meshes(&"LeatherJacket").size(), 1, "the rest stays")
		figure.free()


## Old worlds go on with the survivor they had.
func test_old_worlds_keep_their_survivor() -> void:
	var payload := {"world": {"minutes": 480.0}, "player": {"at": [0, 0, 0]}}
	var result := SaveMigrator.new().migrate(payload, 16)
	check(not result.has("error"), "version 16 opens")
	var looks := Looks.from_data(result["payload"]["player"]["looks"])
	check(looks.is_same_as(Looks.new()), "it is the same survivor")
