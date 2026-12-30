extends GameTest
## Finding places, searching them, reading, learning, and keeping all of it.


func _first(kind: StringName) -> Place:
	for place in game.world.places.places:
		if place.definition.id == kind:
			return place
	return null


func _find_of(place: Place, kind: PlaceFind.Kind) -> PlacedFind:
	for placed in game.places.finds_at(place):
		if placed.find.kind == kind:
			return placed
	return null


func _go_to(at: Vector3) -> void:
	var spot := at
	spot.y = game.world.height_at(at.x, at.z) + 0.05
	game._set_the_stage(spot)
	player.place_at(spot, 0.0)
	await seconds(0.4)


func _known(id: StringName) -> bool:
	return player.knowledge.knows(Session.recipes.find(id))


func test_a_camp_is_found_searched_and_read() -> void:
	var camp := _first(&"camp")
	var ui := game.get_node("GameUI") as GameUI
	check(not game.places.discoveries.has_found(camp), "nobody knows of it")
	await _go_to(camp.frame.origin + Vector3(4.0, 0.0, 3.0))
	check(await wait_until(func() -> bool: return game.places.discoveries.has_found(camp), 3.0), "coming close is enough")
	check(ui.find_children("*", "NoticeCard", true, false)[0].is_waiting(), "and one is told")
	check(player.skills.points(&"exploring") >= Practice.FIND_PLACE, "finding a place is practice")
	var chest := _find_of(camp, PlaceFind.Kind.CONTAINER)
	var expected := chest.find.loot.roll(WORLD_SEED, chest.id)
	await stand_by(chest.focus_point(), 1.3)
	check(await interact_until(func() -> bool: return game.places.discoveries.searched.has(chest.id), 6.0), "the chest was searched with the usual key")
	for id in expected:
		var lying := 0
		for pickup in game.pickups.get_children():
			if pickup is ItemPickup and (pickup as ItemPickup).stack.item.id == id:
				lying += (pickup as ItemPickup).stack.count
		check(player.inventory.count_of(id) + lying >= expected[id], "%d %s came out of it" % [expected[id], id])
	equal(game.places.search(chest), {} as Dictionary[StringName, int], "and nothing a second time")
	check(not _known(&"clay_pot"), "the clay pot is still unknown")
	var page := _find_of(camp, PlaceFind.Kind.PAGE)
	await stand_by(page.focus_point(), 0.9)
	check(await interact_until(func() -> bool: return game.places.discoveries.read.size() == 1, 6.0), "the page was read")
	equal([ui.screen, _known(&"clay_pot"), _known(&"kiln")], [GameUI.Screen.JOURNAL, true, true], "the journal opens, and one knows more")
	check(not game.places.discoveries.rumours.is_empty(), "the page told of another place")
	check(not game.places.is_there(page), "the page is taken")


func test_what_was_found_is_kept() -> void:
	var camp := _first(&"camp")
	var far := _first(&"mine")
	game.places.discoveries.find_place(camp)
	var chest := _find_of(camp, PlaceFind.Kind.CONTAINER)
	game.places.search(chest)
	game.places.read_page(_find_of(camp, PlaceFind.Kind.PAGE))
	game.places.discoveries.hear_of(far)
	player.skills.practise(&"farming", 100.0)
	var before := [game.places.discoveries.to_data(), player.skills.to_data(), player.knowledge.to_data()]
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal(game.places.discoveries.to_data(), before[0], "places, chests, pages and rumours")
	equal([player.skills.to_data(), player.skills.level(&"farming")], [before[1], 2], "skills")
	var learned := player.knowledge.to_data()
	learned.sort()
	(before[2] as Array).sort()
	equal(learned, before[2], "recipes")
	check(not game.places.is_there(_find_of(_first(&"camp"), PlaceFind.Kind.CONTAINER)), "the chest stays empty")


func test_a_save_from_version_7_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_7.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal([game.buildings.buildings.size(), game.buildings.buildings[0].size(), game.stations.all().size()], [1, 4, 2], "the house, the fire and the chest stand")
	near(player.survival.hunger, 61.0, "as hungry", 0.5)
	check(player.inventory.count_of(&"stone_axe") >= 1, "with the same things")
	var house := game.buildings.buildings[0].frame.origin
	check(game.world.places.near(Vector2(house.x, house.z), 20.0).is_empty(), "no camp appeared in the living room")
	check(game.world.places.find(&"camp:0") == null and game.world.places.find(&"camp:1") != null, "that one camp is gone, the others are there")
	var chest := game.stations.all().filter(func(station: Station) -> bool: return station.state.definition.id == &"chest")[0] as Station
	equal(chest.state.storage.count_of(&"boards"), 7, "with its boards")
	await _go_to(chest.global_position + Vector3(3.0, 0.0, 0.0))
	check(not game.world.all_resources().any(func(resource: PlacedResource) -> bool: return resource.definition.placement_order >= ResourceDefinition.LATE and resource.transform.origin.distance_to(chest.global_position) < 6.0), "and no clay under it")
	check(game.world.all_resources().any(func(resource: PlacedResource) -> bool: return resource.definition.id == &"clay_bank"), "though there is clay elsewhere")
	equal(game.save_game(), "", "it can be saved again")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "and opened again")
	await start_game()
	check(game.world.places.find(&"camp:0") == null, "the camp stays away for good")


func test_work_makes_better() -> void:
	var stone := nearest(&"loose_stone")
	await stand_by(stone.transform.origin, 0.9)
	var before := player.skills.points(&"gathering")
	check(await interact_until(func() -> bool: return game.world.is_harvested(stone), 6.0), "a stone was picked up")
	check(player.skills.points(&"gathering") > before, "that is practice")
	var told: Array[StringName] = []
	player.knowledge.learned.connect(func(recipes: Array[RecipeDefinition]) -> void:
		for recipe in recipes:
			told.append(recipe.id))
	player.skills.practise(&"hunting", Skills.points_for(2))
	equal(told, [&"tallow"] as Array[StringName], "a new level brings a new recipe")
	# What nobody has explained cannot be made, whatever one carries: not in the hands, and not
	# on the spot.
	const UNKNOWN := "You do not know how to make that yet"
	var kiln := Session.recipes.find(&"kiln")
	var lantern := Session.recipes.find(&"lantern")
	for recipe: RecipeDefinition in [kiln, lantern]:
		for id in recipe.ingredients:
			player.inventory.add(Session.catalogue.find(id), recipe.ingredients[id])
	equal(player.sites.choose(kiln), UNKNOWN, "no kiln before one has learned it")
	equal(player.crafting.add(lantern, 1, player.inventory), UNKNOWN, "and no lantern")
	player.knowledge.learn([&"kiln", &"lantern"])
	equal(player.sites.choose(kiln), "", "but afterwards a place for the kiln is looked for")
	player.sites.cancel()
	equal(player.crafting.add(lantern, 1, player.inventory), "", "and the lantern begun")


func test_copper_from_the_rock_to_the_axe() -> void:
	var mine := _first(&"mine")
	var vein := _find_of(mine, PlaceFind.Kind.VEIN)
	game._set_the_stage(vein.transform.origin)
	# Somewhere before it where one can stand.
	var local := mine.to_local * vein.transform.origin
	for i in 16:
		var spot := local + Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0)) * 1.9
		spot.y = mine.definition.cave.floor_at(spot.x, spot.z)
		if is_finite(spot.y) and mine.definition.cave.holds(spot + Vector3.UP * 1.7, 0.0) and mine.definition.cave.holds(spot + Vector3.UP * 0.3, 0.0):
			player.place_at(mine.frame * spot + Vector3.UP * 0.05, 0.0)
			break
	await seconds(0.5)
	check(game.world.is_underground(player.global_position), "deep in the mine")
	check(not HarvestRules.check(vein.resource.definition, player.inventory, 0)["allowed"], "not with an axe")
	player.inventory.add(Session.catalogue.find(&"stone_pickaxe"), 1)
	look_at_point(vein.focus_point())
	await seconds(0.3)
	check(await interact_until(func() -> bool: return game.world.is_harvested(vein.resource), 30.0), "the vein is broken out")
	check(player.inventory.count_of(&"copper_ore") >= 1, "copper ore: %d" % player.inventory.count_of(&"copper_ore"))
	equal(game.save_game() if game.is_safe_to_save() else "", "", "saving down here works")


func test_the_view_from_the_tower() -> void:
	var tower := _first(&"watchtower")
	const LAND := 1.9
	const FLIGHT := 2.1
	await _go_to(tower.frame * Vector3(-LAND, 0.0, LAND + 2.6))
	var seen: Array[Place] = []
	game.places.viewed.connect(func(place: Place) -> void: seen.append(place))
	var share := game.atlas.explored.share()
	# Up along the four sides, corner by corner.
	var corners: Array[Vector3] = [Vector3(-LAND, 0.0, LAND)]
	for i in 4:
		corners.append(Vector3(LAND, 0.0, LAND).rotated(Vector3.UP, i * PI / 2.0) + Vector3.UP * FLIGHT * (i + 1))
	for corner in corners:
		var goal := tower.frame * corner
		var give_up := 0
		while give_up < 300 and Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length() > 0.3:
			var way := goal - player.global_position
			player.camera_rig.yaw = atan2(-way.x, -way.z)
			player.input.move = Vector2(0, -1)
			give_up += 1
			await tree.physics_frame
		player.input.move = Vector2.ZERO
		check(give_up < 300, "reached the corner at %.1f m, stands at %s" % [corner.y, (tower.to_local * player.global_position).snapped(Vector3.ONE * 0.1)])
	await seconds(0.8)
	check(player.global_position.y > tower.frame.origin.y + 7.8, "up on the platform: %.1f" % (player.global_position.y - tower.frame.origin.y))
	equal(seen, [tower] as Array[Place], "one looks around once")
	check(game.atlas.explored.share() > share * 3.0, "and half the land is on the map")


func test_animals_go_round_what_stands() -> void:
	var cottage := _first(&"cottage")
	var middle := cottage.frame.origin
	await _go_to(middle + Vector3(12.0, 0.0, 0.0))
	var kind: SpeciesDefinition = Habitat.load_species().filter(func(one: SpeciesDefinition) -> bool: return one.id == &"deer")[0]
	var around := Footing.Around.new()
	game.wildlife.footing.look_around(around, middle + Vector3(8.0, 0.0, 0.0), kind)
	check(around.rounds.size() > 0, "walls are known")
	var pushed := game.wildlife.footing.push_out(around, middle + Vector3(0.3, 0.0, 0.2), kind)
	check(Vector2(pushed.x - middle.x, pushed.z - middle.z).length() > 1.5, "a deer does not stand in the wall")
	check(not game.wildlife._may_appear(kind, middle, 500.0), "and none appears inside")


func test_the_guide_leads_there() -> void:
	game.guide.follow(GuideBook.CHAPTERS.find_custom(func(chapter: Dictionary) -> bool: return chapter["id"] == &"explore"))
	equal(game.guide.current_chapter()["id"], &"explore", "the chapter about the island")
	game.guide._seek()
	check(game.guide.target is Vector3 and (game.guide.target as Vector3).distance_to(_first(&"camp").frame.origin) < 3.0, "the pin shows the nearest camp")
	await _go_to(_first(&"camp").frame.origin + Vector3(4.0, 0.0, 3.0))
	check(await wait_until(func() -> bool: return game.guide.finished.has(&"camp"), 4.0), "found")
	game.guide._seek()
	check(game.guide.target is Vector3 and (game.guide.target as Vector3).distance_to(_find_of(_first(&"camp"), PlaceFind.Kind.CONTAINER).focus_point()) < 0.1, "now it shows the chest")
	var den := _first(&"cave_den")
	game._set_the_stage(den.frame * Vector3(0.0, -1.0, -7.0))
	player.place_at(den.on_ground(Vector3(0.0, 0.0, -7.0), game.world) + Vector3.UP * 0.05, 0.0)
	check(await wait_until(func() -> bool: return game.guide.finished.has(&"cave"), 4.0), "going into a cave counts in any order")


func test_silence_warns() -> void:
	var clear := SkyState.new()
	var wet := SkyState.new()
	wet.falling = 0.6
	equal([Ambience.are_birds_quiet(0.0, clear, clear), Ambience.are_birds_quiet(0.0, clear, wet), Ambience.are_birds_quiet(0.0, wet, clear), Ambience.are_birds_quiet(0.8, clear, clear)],
			[false, true, true, true], "birds sing on a fine day, and not before rain, in the rain or beside a wolf")
	equal(game.wildlife.danger_at(player.global_position), 0.0, "all is well")
	game.wildlife.summon(&"wolf", player.global_position + Vector3(30.0, 0.0, 0.0), 1)
	await seconds(0.2)
	check(game.wildlife.danger_at(player.global_position) > 0.6, "a wolf is close: %.2f" % game.wildlife.danger_at(player.global_position))


func test_notes_are_kept() -> void:
	var ui := game.get_node("GameUI") as GameUI
	ui.open(GameUI.Screen.JOURNAL)
	ui._journal.show_tab(JournalPanel.Tab.NOTES)
	await tree.process_frame
	var sheet := ui._journal.find_children("*", "TextEdit", true, false)[0] as TextEdit
	sheet.text = "Clay below the big fir.\nÄpfel, 茶."
	sheet.text_changed.emit()
	equal(game.notes, sheet.text, "what is written is remembered at once")
	sheet.text = "x".repeat(Game.NOTES_LENGTH + 50)
	sheet.text_changed.emit()
	equal(game.notes.length(), Game.NOTES_LENGTH, "there is an end to the sheet")
	sheet.text = "Clay below the big fir.\nÄpfel, 茶."
	sheet.text_changed.emit()
	ui.open(GameUI.Screen.NONE)
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal(game.notes, "Clay below the big fir.\nÄpfel, 茶.", "and still there")
