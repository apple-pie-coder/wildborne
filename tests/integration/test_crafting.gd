extends GameTest
## Crafting, fire and clothing in the running game.


func _have(id: StringName, amount: int = 1) -> void:
	equal(player.inventory.add(Session.catalogue.find(id), amount), 0, "room for %s" % id)


func _slot_of(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


## Sets up a burning fire in front of the player.
func _make_fire() -> Station:
	_have(&"campfire_kit")
	_have(&"firewood", 4)
	_have(&"plant_fibre", 1)
	check(player.actions.place_slot(_slot_of(&"campfire_kit")), "placing starts")
	await wait_until(func() -> bool: return not game.stations.all().is_empty(), 3.0)
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	var fire := game.stations.all()[0]
	for i in 4:
		equal(fire.state.add_fuel(&"firewood", player.inventory, Session.catalogue), "", "wood %d" % i)
	equal(fire.state.kindle(player.inventory), "", "lit")
	return fire


## The way a new player takes: gather, make a knife, an axe and a fire.
func test_a_new_player_can_make_a_knife_an_axe_and_a_fire() -> void:
	for slot in player.inventory.size():
		player.inventory.take(slot)
	game.world.clock.day_length_minutes = 2.0
	for need: Array in [[&"loose_stone", &"stone", 8], [&"nettles", &"plant_fibre", 13], [&"fallen_branch", &"stick", 8]]:
		while player.inventory.count_of(need[1]) < need[2]:
			var spot := nearest(need[0])
			if spot == null:
				check(false, "enough %s near the start" % need[0])
				return
			await stand_by(spot.transform.origin, 0.9)
			check(player.actions.start(player.actions._describe(spot)), "gathering %s" % need[0])
			await wait_until(func() -> bool: return game.world.is_harvested(spot) and not player.actions.is_busy(), 4.0)
	for step: Array in [[&"cord", 3], [&"stone_flake", 1], [&"stone_knife", 1], [&"stone_axe", 1], [&"campfire_kit", 1]]:
		equal(player.crafting.add(Session.recipes.find(step[0]), step[1], player.inventory), "", "making %s" % step[0])
		check(await wait_until(func() -> bool: return player.crafting.jobs.is_empty(), 20.0), "%s is done" % step[0])
	check(player.inventory.find_tool(&"knife") != Inventory.NO_SLOT, "a knife")
	check(player.inventory.find_tool(&"axe") != Inventory.NO_SLOT, "an axe")
	check(_slot_of(&"campfire_kit") != Inventory.NO_SLOT, "a fire to set up")


func test_a_fire_is_placed_lit_warms_and_cooks() -> void:
	game.world.clock.day_length_minutes = 4.0
	var fire := await _make_fire()
	equal(player.inventory.count_of(&"campfire_kit"), 0, "the kit is used up")
	game._feel_climate()
	check(game.felt_c > game.air_c + 15.0, "warm at %.0f degrees" % game.felt_c)
	await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.STATION, 2.0)
	var opened: Array[Station] = []
	player.actions.station_opened.connect(func(station: Station) -> void: opened.append(station))
	player.input.interact_held = true
	await seconds(0.5)
	player.input.interact_held = false
	equal(opened, [fire] as Array[Station], "opens once")
	_have(&"reed_root", 2)
	equal(fire.state.queue.add(Session.recipes.find(&"roasted_root"), 2, player.inventory), "", "on the fire")
	check(await wait_until(func() -> bool: return fire.state.output.count_of(&"roasted_root") == 2, 8.0), "roasted")
	fire.state.collect(player.inventory)
	player.survival.hunger = 40.0
	check(player.actions.use_slot(_slot_of(&"roasted_root")), "eaten")
	await wait_until(func() -> bool: return player.survival.hunger > 50.0, 3.0)
	check(player.survival.hunger > 50.0, "filling")


func test_placing_is_refused_where_nothing_can_stand() -> void:
	var campfire := load("res://data/stations/campfire.tres") as StationDefinition
	var fir := nearest(&"fir").transform.origin
	check(not game.stations.problem_at(campfire, fir).is_empty(), "not inside a tree")
	var lake := game.world.sampler.lake_centre
	check(not game.stations.problem_at(campfire, Vector3(lake.x, game.world.height_at(lake.x, lake.y), lake.y)).is_empty(), "not in the lake")
	var fire := await _make_fire()
	check(not game.stations.problem_at(campfire, fire.global_position + Vector3(0.5, 0, 0)).is_empty(), "not on top of another one")


func test_everything_in_work_survives_saving_and_loading() -> void:
	var fire := await _make_fire()
	_have(&"reed_root", 5)
	_have(&"plant_fibre", 9)
	_have(&"reed_hat")
	player.equipment.put_on(player.inventory, _slot_of(&"reed_hat"))
	fire.state.queue.add(Session.recipes.find(&"roasted_root"), 5, player.inventory)
	player.crafting.add(Session.recipes.find(&"cord"), 3, player.inventory)
	player.survival.warmth = 44.0
	game.world.clock.advance_minutes(20.0)
	await seconds(0.2)
	var at := fire.global_position
	var before := [player.inventory.to_data(), fire.state.output.count_of(&"roasted_root"), fire.state.queue.jobs[0].count, player.crafting.jobs[0].count]
	var progress := fire.state.queue.jobs[0].progress
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal(game.stations.all().size(), 1, "one fire")
	fire = game.stations.all()[0]
	check(fire.global_position.distance_to(at) < 0.01 and fire.state.is_lit, "at its place and burning")
	equal([JSON.parse_string(JSON.stringify(player.inventory.to_data())), fire.state.output.count_of(&"roasted_root"), fire.state.queue.jobs[0].count, player.crafting.jobs[0].count],
		[JSON.parse_string(JSON.stringify(before[0])), before[1], before[2], before[3]], "nothing gained, nothing lost")
	near(fire.state.queue.jobs[0].progress, progress, "progress", 1.0)
	equal(player.equipment.worn_at(ItemDefinition.WearSlot.HEAD).item.id, &"reed_hat", "the hat is on")
	near(player.survival.warmth, 44.0, "warmth", 2.0)


func test_a_bowl_is_filled_and_comes_back_empty() -> void:
	_have(&"wooden_bowl", 2)
	player.select_slot(_slot_of(&"wooden_bowl"))
	var commands := DebugCommands.new(game)
	commands.run("go start")
	var lake := game.world.sampler.lake_centre
	var way := (lake - Vector2(player.global_position.x, player.global_position.z)).normalized()
	var spot := Vector2(player.global_position.x, player.global_position.z)
	while game.world.water_depth(spot.x + way.x, spot.y + way.y) < 0.1:
		spot += way * 0.5
	player.place_at(Vector3(spot.x, game.world.height_at(spot.x, spot.y) + 0.05, spot.y), 0.0)
	look_at_point(Vector3(lake.x, player.global_position.y, lake.y))
	game.world.focus_on(player.global_position)
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.fills != null, 4.0), "offers to fill the bowl")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"bowl_of_water") == 1, 5.0), "filled")
	player.survival.thirst = 30.0
	check(player.actions.use_slot(_slot_of(&"bowl_of_water")), "drinking")
	await wait_until(func() -> bool: return player.survival.thirst > 40.0, 4.0)
	equal([player.inventory.count_of(&"wooden_bowl"), player.inventory.count_of(&"bowl_of_water")], [2, 0], "two bowls again")


func test_a_basket_carries_and_a_torch_burns_down() -> void:
	_have(&"pack_basket")
	var before := player.burden_kg()
	player.actions.use_slot(_slot_of(&"pack_basket"))
	near(player.burden_kg(), before - 12.0, "twelve kilos lighter")
	check(player.animator._clothes().any(func(part: MeshInstance3D) -> bool: return part.name == &"PackStraps" and part.visible), "the straps are on")
	_have(&"torch")
	var slot := _slot_of(&"torch")
	player.select_slot(slot)
	player.burn_light(10.4)
	player.burn_light(0.7)
	near(player.inventory.stack_at(slot).durability, 289.0, "eleven minutes shorter", 1.0)
	check(player.burn_light(400.0), "burned out")
	equal(player.inventory.count_of(&"torch"), 0, "gone")


func test_boulders_break_under_a_pickaxe() -> void:
	var boulder := nearest(&"boulder")
	await stand_by(boulder.transform.origin, boulder.bulk() + 1.0)
	check(not HarvestRules.check(boulder.definition, player.inventory, 0)["allowed"], "not with an axe")
	_have(&"stone_pickaxe")
	check(player.actions.start(player.actions._describe(boulder)), "first blow")
	check(await interact_until(func() -> bool: return game.world.is_harvested(boulder), 25.0), "broken")
	check(player.inventory.count_of(&"stone") >= 5, "stones from it")


func test_the_crafting_screen() -> void:
	var ui := game.get_node("GameUI") as GameUI
	_have(&"plant_fibre", 12)
	ui.open_crafting(null)
	await tree.process_frame
	check(ui._crafting.visible and not tree.paused, "open while the world goes on")
	var panel := ui._crafting
	var row: RecipeRow = panel._rows.filter(func(one: RecipeRow) -> bool: return one.recipe.id == &"cord")[0]
	row.grab_focus()
	panel._change_amount(1)
	panel._change_amount(1)
	panel._start()
	equal(player.crafting.jobs[0].count, 3, "three cords in work")
	equal(player.inventory.count_of(&"plant_fibre"), 3, "paid for")
	panel._cancel(player.crafting.jobs[0])
	equal(player.inventory.count_of(&"plant_fibre"), 12, "all of it back")
	panel._chosen = Session.recipes.find(&"stone_axe")
	panel._refresh()
	check(panel._make.disabled and not panel._problem.text.is_empty(), "says what is missing")
	for i in 30:
		panel._change_amount(1)
	equal(panel._amount, 1, "no more than possible")
	ui.open(GameUI.Screen.NONE)
	var fire := await _make_fire()
	ui.open_crafting(fire)
	await tree.process_frame
	check(panel._fire.visible and panel._rows.all(func(one: RecipeRow) -> bool: return one.recipe.station == &"campfire"), "a fire shows its own recipes")
	await seconds(1.5)
	panel._fire._toggle_flame()
	check(not fire.state.is_lit, "put out")
	panel._fire._take_apart()
	await tree.process_frame
	check(game.stations.all().is_empty() and ui.screen == GameUI.Screen.NONE, "taken apart")
	equal([player.inventory.count_of(&"firewood"), player.inventory.count_of(&"stone")], [3, 6], "whole pieces come back")


func test_a_save_from_version_2_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_2.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal(Session.world_name, "Old Island", "its name")
	near(Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(-46.0, -79.67)), 0.0, "where the player stood", 0.5)
	equal([player.inventory.count_of(&"stone"), player.inventory.count_of(&"stick"), player.inventory.count_of(&"plant_fibre"), player.inventory.count_of(&"wild_berries")], [7, 9, 11, 5], "the pack")
	equal(player.inventory.stack_at(0).durability, 78, "the worn hatchet")
	near(player.survival.hunger, 72.0, "hunger", 1.0)
	for id: StringName in [&"fir:-9:-18", &"fallen_branch:-7:-12"]:
		var found: Array = game.world.all_resources().filter(func(resource: PlacedResource) -> bool: return resource.id == id)
		check(found.size() == 1 and game.world.is_harvested(found[0]), "%s is still gone" % id)
	equal(player.crafting.add(Session.recipes.find(&"cord"), 1, player.inventory), "", "and crafting works")
	equal(game.save_game(), "", "it can be saved again")
