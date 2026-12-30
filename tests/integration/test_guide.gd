extends BuildTest
## The guide, followed step by step.

var guide: Guide
var ui: GameUI


func before_each() -> void:
	Settings.write(&"show_guide", true)
	Settings.write(&"knows_controls", false)
	await super()
	guide = game.guide
	ui = game.get_node("GameUI") as GameUI


func after_each() -> void:
	Settings.write(&"knows_controls", false)
	await super()


func _step() -> StringName:
	return guide.current_step().get("id", &"")


## Waits until the guide has ticked a step off.
func _ticked(id: StringName, limit: float = 1.5) -> void:
	check(await wait_until(func() -> bool: return guide.finished.has(id), limit), "'%s' is ticked off, the guide is at '%s'" % [id, _step()])


func _make(recipe: StringName) -> void:
	var speed := game.world.clock.day_length_minutes
	equal(player.crafting.add(Session.recipes.find(recipe), 1, player.inventory), "", "%s begins" % recipe)
	game.world.clock.day_length_minutes = 1.0
	check(await wait_until(func() -> bool: return player.crafting.jobs.is_empty(), 8.0), "%s is done" % recipe)
	game.world.clock.day_length_minutes = speed


## Gives what the step says it needs and makes its item. What the guide says must be enough.
func _follow_making() -> void:
	var step := guide.current_step()
	for round_ in 12:
		var lack := guide.next_lack(step)
		if lack.is_empty():
			break
		if lack["recipe"] != null:
			await _make((lack["recipe"] as RecipeDefinition).id)
		else:
			_have(lack["item"], lack["missing"])
	equal(guide.next_lack(step), {}, "nothing is missing for %s" % step["id"])
	await _make(guide.recipe_for(step["make"]).id)
	await _ticked(step["id"])


func test_the_first_chapter_teaches_the_keys() -> void:
	equal(_step(), &"walk", "it begins with walking")
	check(ui._hud.guide_card.visible, "the card is there")
	player.input.move = Vector2(0.0, -1.0)
	await _ticked(&"walk", 6.0)
	player.input.move = Vector2.ZERO
	player.camera_rig.yaw += 1.2
	await _ticked(&"look")
	await wait_until(func() -> bool: return guide.target != null, 2.0)
	check(guide.target != null and not guide.target_name.is_empty(), "it points to something to gather")
	await stand_by(nearest(&"nettles").focus_point(), 1.0)
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"plant_fibre") > 0, 8.0), "gathered")
	await _ticked(&"gather")
	for screen: Array in [[GameUI.Screen.INVENTORY, &"pack"], [GameUI.Screen.CRAFTING, &"craft"], [GameUI.Screen.MAP, &"map"]]:
		equal(_step(), screen[1], "one after the other")
		ui.open(screen[0])
		ui.open(GameUI.Screen.NONE)
		player.reads_devices = false
		await _ticked(screen[1])
	equal(guide.chapter, 1, "the next chapter follows by itself")
	check(Settings.read(&"knows_controls"), "the next world does not explain the keys again")


func test_looking_after_yourself() -> void:
	guide._finish_chapter(0)
	guide.follow(1)
	equal(_step(), &"drink", "first water")
	check(await wait_until(func() -> bool: return guide.target != null, 2.5), "it finds water")
	if guide.target != null:
		var shore: Vector3 = guide.target
		check(game.world.water_depth(shore.x, shore.z) > 0.0, "there is water where it points")
	player.survival.thirst = 40.0
	await stand_by(guide.target if guide.target != null else player.global_position, 1.3)
	check(await interact_until(func() -> bool: return player.survival.thirst > 45.0, 8.0), "drunk")
	await _ticked(&"drink")
	_have(&"wild_berries", 2)
	for slot in player.inventory.size():
		var stack := player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"wild_berries":
			player.actions.use_slot(slot)
	await _ticked(&"eat", 5.0)
	var lack := guide.next_lack(guide.current_step())
	equal(lack["item"], &"plant_fibre", "cord needs fibre")
	check(await wait_until(func() -> bool: return guide.target_name == "Nettles", 2.5), "and it points to nettles")
	for id: StringName in [&"cord", &"knife"]:
		equal(_step(), id, "the order")
		await _follow_making()
	equal(_step(), &"fire_kit", "then what a fire takes")
	while not guide.next_lack(guide.current_step()).is_empty():
		var lacks := guide.next_lack(guide.current_step())
		_have(lacks["item"], lacks["missing"])
	await _ticked(&"fire_kit")
	await _go_to_open_ground()
	var fire := await build_ahead(&"campfire_kit")
	await _ticked(&"fire_place", 4.0)
	_have(&"stick", 3)
	_have(&"plant_fibre", 1)
	equal(fire.state.add_fuel(&"stick", player.inventory, Session.catalogue), "", "fuel")
	equal(fire.state.kindle(player.inventory), "", "lit")
	await _ticked(&"fire_light")
	equal(guide.next_lack(guide.current_step())["item"], &"reed_root", "something to cook")
	check(await wait_until(func() -> bool: return guide.target != null, 12.0), "the pin leads to land with reeds")
	if guide.target != null:
		var land: Vector3 = guide.target
		check(game.world.sampler.biome_at(land.x, land.z).resource_chances.has(&"reeds"), "which is %s, %d m away" % [guide.target_name, player.global_position.distance_to(land)])
	game.stations.work_finished.emit(fire, Session.recipes.find(&"roasted_root"))
	await _ticked(&"cook")
	await _follow_making()
	equal(_step(), &"sleep", "only sleep is left")


func _slot(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


## The smallest house, built with exactly what the guide asks for.
func test_the_guide_leads_to_a_finished_house() -> void:
	guide._finish_chapter(0)
	guide.follow(2)
	_have(&"log", 1)
	await _ticked(&"fell")
	await _follow_making()
	equal(_step(), &"ground", "now the house")
	await _hold_mallet()
	var at := await _go_to_open_ground()
	var steps: Array[Array] = [
		[&"ground", &"foundation", [[0, 0, 0, 0], [1, 0, 0, 0]]],
		[&"doorway", &"doorway", [[0, 0, 1, 0]]],
		[&"walls", &"wall", [[1, 0, 1, 0], [0, 0, 0, 0], [1, 0, 0, 0], [0, 0, 0, 1], [2, 0, 0, 1]]],
		[&"roof", &"roof", [[0, 2, 0, 0], [1, 2, 0, 0]]],
		[&"door", &"door", [[0, 0, 1, 0]]],
		[&"gables", &"gable", [[0, 2, 0, 1], [2, 2, 0, 1]]],
	]
	for step in steps:
		equal(_step(), step[0], "the order of building")
		await _stock_up()
		for place: Array in step[2]:
			var spot := Vector4i(place[0], place[1], place[2], place[3])
			if game.buildings.buildings.is_empty():
				player.builder.choose(game.buildings.find_part(&"foundation"))
				await _look_from(at, at + Vector3(0.0, 0.0, -2.6))
				check(player.builder.build(), "the first piece: %s" % player.builder.plan.problem)
				await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
				if game.buildings.buildings.is_empty():
					check(false, "the foundation stands")
					return
				continue
			var hut := game.buildings.buildings[0]
			var middle := hut.frame * Vector3(1.2 if step[0] == &"ground" else 2.4, 0.03, 1.2)
			var aim := hut.frame * (BuildingGrid.edge_centre(spot) + Vector3.UP * 1.2)
			match step[0]:
				&"ground":
					aim = hut.frame * Vector3(spot.x * 2.4 + 1.2, 0.0, 1.2)
				&"roof":
					aim = hut.frame * Vector3(spot.x * 2.4 + 1.2, 3.0, 1.2)
				&"gables":
					aim = hut.frame * Vector3(spot.x * 2.4, 2.9, 1.2)
			await _build_at(step[1], middle, aim, spot)
		await _ticked(step[0])
	var room := game.buildings.room_at(game.buildings.buildings[0].frame * Vector3(2.4, 0.03, 1.2))
	print("    a hut of two cells: value %.2f, roofs %s" % [room.value(), game.buildings.buildings[0].parts().filter(func(one: PlacedPart) -> bool: return one.part.id == &"roof").map(func(one: PlacedPart) -> int: return one.turn)])
	check(room.value() > 0.75, "a sound house: %.2f" % room.value())
	equal(_step(), &"home", "only sleeping in it is left")
	player.place_at(game.buildings.buildings[0].frame * Vector3(2.4, 0.05, 1.2), 0.0)
	await seconds(0.2)
	game.world.clock.advance_minutes(fposmod(22.0 - game.world.clock.hour(), 24.0) * 60.0)
	check(game.sleeper.begin(0.6), "asleep: %s" % game.sleeper.problem())
	game.sleeper._slept = 6.0
	game.sleeper.end("Morning")
	await _ticked(&"home")
	equal(_step(), &"undo", "nothing is for ever")
	game.sleeper.end("")
	var house := game.buildings.buildings[0]
	await _look_from(house.frame * Vector3(2.4, 0.03, 1.2), house.frame * Vector3(4.8, 1.0, 1.2))
	player.input.take_down_pressed = true
	await seconds(0.2)
	check(not player.builder.doomed.is_empty(), "the gable rests on that wall, so it asks")
	player.input.take_down_pressed = true
	await wait_until(func() -> bool: return house.find(BuildingPart.Layer.EDGE, Vector4i(2, 0, 0, 1)) == null, 4.0)
	await _ticked(&"undo")


## What the guide lists for the step, no more.
func _stock_up() -> void:
	for round_ in 20:
		var lack := guide.next_lack(guide.current_step())
		if lack.is_empty():
			return
		if lack["recipe"] != null:
			await _make((lack["recipe"] as RecipeDefinition).id)
		else:
			_have(lack["item"], lack["missing"])


func test_steps_count_in_any_order_and_can_be_skipped() -> void:
	guide.note(&"fished")
	await _ticked(&"fish")
	equal(_step(), &"walk", "the card stays where it was")
	guide.skip_step()
	equal(_step(), &"look", "skipped")
	guide.follow(4)
	equal(_step(), &"hoe", "another chapter")
	for i in 8:
		guide.skip_step()
	check(guide.chapter != 4 and guide.chapter >= 0, "a skipped chapter leads to the next open one")
	for index in GuideBook.CHAPTERS.size():
		guide.follow(index)
		for i in 12:
			guide.skip_step()
	equal(guide.chapter, -1, "everything is done")
	equal(guide.current_step(), {}, "no step")
	check(not guide.is_wanted(), "and the card goes")
	ui.open_guide()
	check(ui._guide.is_visible_in_tree(), "the list still opens")
	ui.open(GameUI.Screen.NONE)


func test_it_can_be_hidden() -> void:
	var card: GuideCard = ui._hud.guide_card
	Settings.write(&"show_guide", false)
	await seconds(0.1)
	check(not card.visible, "gone")
	guide.note(&"walked")
	await seconds(0.8)
	check(guide.finished.has(&"walk") and not card.visible, "it goes on quietly")
	Settings.write(&"show_guide", true)
	await seconds(0.1)
	check(card.visible, "and back")


func test_progress_is_saved_and_old_worlds_catch_up_silently() -> void:
	guide.note(&"walked")
	guide.note(&"looked")
	await _ticked(&"look")
	guide.follow(3)
	equal(game.save_game(), "", "saved")
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "opened")
	await end_game()
	await start_game()
	guide = game.guide
	equal(guide.chapter, 3, "the same chapter")
	check(guide.finished.has(&"look") and not guide.finished.has(&"kill"), "the same steps")
	# A world from before the guide knows nothing, but the pack tells.
	_have(&"stone_knife")
	var said: Array[String] = []
	guide.load_data(null)
	guide.step_done.connect(func(step: Dictionary) -> void: said.append(step["title"]))
	guide.look()
	check(guide.finished.has(&"knife"), "a knife counts")
	equal(said, [] as Array[String], "without a word")
	for bad: Variant in [7, {"finished": 3, "deeds": [null, 4], "chapter": "x"}, {"chapter": 99}]:
		guide.load_data(bad)
		check(guide.chapter in range(-1, GuideBook.CHAPTERS.size()), "damaged data does no harm")
	guide.load_data(null)
	guide.look()


func test_the_hunting_chapter() -> void:
	guide._finish_chapter(0)
	guide.follow(3)
	await _follow_making()
	equal(_step(), &"tracks", "after the spear")
	guide.note(&"read_tracks")
	await _ticked(&"tracks")
	var ahead := await _go_to_open_ground() + Vector3(0.0, 0.0, -1.4)
	var hare: Animal = game.wildlife.summon(&"hare", ahead, 1).members[0]
	hare.die(true)
	await _ticked(&"kill")
	_have(&"stone_knife")
	await stand_by(hare.global_position, 1.0)
	player.camera_rig.pitch = -0.8
	await seconds(0.3)
	check(await interact_until(func() -> bool: return game.wildlife.carcasses.is_empty(), 20.0), "cut up")
	await _ticked(&"butcher")
	_note_roast()
	await _ticked(&"roast")
	equal(guide.next_lack(guide.current_step()).is_empty(), false, "a snare has to be made")
	await _follow_making_without_tick()
	await _go_to_open_ground()
	check(player.actions.place_slot(_slot(&"snare")), "set")
	await _ticked(&"snare", 4.0)
	equal(_step(), &"bow", "then the bow")
	check("Ducks" in ui._hud.guide_card.advice_for({"item": &"feather", "missing": 2, "recipe": null}, false), "it says where feathers come from")
	for id: StringName in [&"bow", &"rod"]:
		await _follow_making()
	equal(_step(), &"fish", "and fishing at the end")


func _note_roast() -> void:
	game.stations.work_finished.emit(_station("campfire", player.global_position + Vector3(4, 0, 4)), Session.recipes.find(&"roasted_meat"))


func _follow_making_without_tick() -> void:
	var step := guide.current_step()
	for round_ in 12:
		var lack := guide.next_lack(step)
		if lack.is_empty():
			break
		if lack["recipe"] != null:
			await _make((lack["recipe"] as RecipeDefinition).id)
		else:
			_have(lack["item"], lack["missing"])
	await _make(guide.recipe_for(step["make"]).id)


## Every step of the chapter about the sea is ticked off by doing it, and the pins lead there.
func test_the_guide_leads_under_water() -> void:
	for i in GuideBook.CHAPTERS.size():
		if GuideBook.CHAPTERS[i]["id"] == &"deep":
			guide.follow(i)
	equal(_step(), &"dive", "it begins with diving")
	check(await wait_until(func() -> bool: return guide.target != null, 4.0), "and shows the water")
	player.diver.dived.emit(player.global_position)
	check(await _is_at(&"oysters"), "then to the bottom")
	check(await wait_until(func() -> bool: return guide.target != null, 40.0), "it finds a bed of oysters")
	if guide.target != null:
		var at := guide.target as Vector3
		var here := game.world.sampler.sample(at.x, at.z)
		check(game.world.sampler.is_salt_water(at.x, at.z) and here.y > here.x + 1.0, "in the sea, %.1f m deep" % (here.y - here.x))
	player.actions.collected.emit(Session.catalogue.find(&"oysters"), 2)
	check(await _is_at(&"net"), "then a net")
	guide.note(&"placed:fishing_net")
	check(await _is_at(&"haul"), "which is hauled in")
	var net := game.stations.place(load("res://data/stations/fishing_net.tres"), player.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
	net.state.output.add(Session.catalogue.find(&"raw_fish"), 2)
	player.actions._empty_trap(net)
	check(await _is_at(&"still"), "then the still")
	guide.note(&"placed:still")
	check(await _is_at(&"ship"), "then a ship")
	check(await wait_until(func() -> bool: return guide.target != null, 4.0), "that it knows")
	guide.note(&"found:sunken_ship")
	check(await _is_at(&"outer"), "and the outer island")
	check(await wait_until(func() -> bool: return guide.target is Vector3 and game.world.sampler.islet_at((guide.target as Vector3).x, (guide.target as Vector3).z) == 0, 4.0), "with its camp")
	guide.note(&"found:castaway")
	check(await _is_at(&"ice"), "and ice at last")
	player.actions.ice_hit.emit(player.global_position, true)
	check(await wait_until(func() -> bool: return guide.finished.has(&"ice"), 3.0), "all done")


func _is_at(step: StringName) -> bool:
	return await wait_until(func() -> bool: return _step() == step, 4.0)
