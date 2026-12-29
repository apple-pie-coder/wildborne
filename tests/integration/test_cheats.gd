extends BuildTest
## Every cheat does in the game what it says, and nothing after it is switched off.

var _commands: CheatCommands


func before_each() -> void:
	await super()
	_commands = CheatCommands.new(game)


func after_each() -> void:
	await super()
	Session.cheats.load_data(null)


func _ui() -> GameUI:
	return game.get_node("GameUI") as GameUI


func _say(line: String) -> String:
	return _commands.run(line)


func _key(code: Key, unicode: int = 0) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.unicode = unicode
	event.pressed = true
	return event


func test_everything_and_off() -> void:
	player.survival.hunger = 20.0
	player.survival.health = 30.0
	player.survival.hurt(Injury.Kind.WOUND)
	check(_say("everything").begins_with("Everything is on"), "all at once")
	equal([player.survival.hunger, player.survival.health, player.survival.injuries.size()], [100.0, 100.0, 0], "body and wounds are well at once")
	_say("hurt 90")
	equal(player.survival.health, 100.0, "nothing hurts")
	for i in 30:
		player.inventory.add(Session.catalogue.find(&"stone"), 20)
	equal(player.burden_kg(), 0.0, "stones weigh nothing")
	check(player.inventory.find_tool(&"mallet") != Inventory.NO_SLOT or not game.pickups.near(player.global_position, 3.0).is_empty(), "there is a mallet to build with")
	equal(_say("off"), "All cheats are off", "and all off")
	check(player.burden_kg() > 50.0, "the stones are heavy again")
	_say("hurt 10")
	near(player.survival.health, 90.0, "a blow counts again", 0.5)
	_say("nohunger")
	check(Session.cheats.is_on(&"nohunger") and not Session.cheats.is_on(&"nothirst"), "one alone")
	_say("nohunger off")
	check(not Session.cheats.are_any(), "off by name")
	_say("god")
	check(Session.cheats.has_everything(), "other words for it work too")


func test_building_for_nothing() -> void:
	await _go_to_open_ground()
	_say("empty")
	_say("freebuild")
	check(player.builder.take_mallet(), "a mallet is there")
	player.builder.choose(game.buildings.find_part(&"foundation"))
	check(player.builder.missing().is_empty(), "nothing is missing")
	await seconds(0.3)
	check(player.builder.build(), "a blow with the mallet")
	check(await wait_until(func() -> bool: return not game.buildings.buildings.is_empty(), 3.0), "a foundation out of nothing")
	var building := game.buildings.buildings[0]
	check(building.parts()[0].paid.is_empty(), "it cost nothing")
	_say("freebuild off")
	check(not player.builder.missing().is_empty(), "the next one costs something again")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 2.0)
	var before := player.inventory.to_data()
	player.builder._finish_taking(building, building.parts()[0], 1)
	equal(game.buildings.buildings.size(), 0, "taken down")
	equal(player.inventory.count_of(&"stone") + player.inventory.count_of(&"log"), 0, "and gives nothing back")
	check(not before.is_empty(), "the mallet is still there")


func test_free_things_in_the_crafting_window() -> void:
	_say("empty")
	var ui := _ui()
	ui.open_crafting(null)
	var panel := ui._crafting
	panel._go_to(Session.recipes.find(&"roasted_meat"))
	check(panel._make.disabled, "meat takes a fire and meat")
	ui.open(GameUI.Screen.NONE)
	_say("freecraft")
	_say("instant")
	ui.open_crafting(null)
	panel._go_to(Session.recipes.find(&"roasted_meat"))
	check(not panel._make.disabled and "nothing" in panel._problem.text, "now it takes nothing: %s" % panel._problem.text)
	equal(panel._recipes_of(CraftingPanel.READY).size(), Session.recipes.all().size(), "all of it is ready to be made")
	panel._start()
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"roasted_meat") > 0, 1.0), "and is there at once")
	panel._go_to(Session.recipes.find(&"stone_axe"))
	panel._start()
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"stone_axe") == 1, 1.0), "an axe too")
	ui.open(GameUI.Screen.NONE)
	player.reads_devices = false


func test_trees_fall_at_once_and_axes_stay_sharp() -> void:
	_say("give stone axe")
	_say("instant")
	_say("nowear")
	player.select_slot(player.inventory.find_tool(&"axe"))
	var uses := player.held_stack().durability
	var tree_ := nearest(&"fir")
	await stand_by(tree_.transform.origin, 1.4)
	player.actions._current_slot = player.held_slot
	player.actions._work_on(tree_)
	check(game.world.is_harvested(tree_), "one blow")
	equal(player.held_stack().durability, uses, "and the axe is as before")
	_say("give torch")
	player.select_slot(range(Player.QUICK_SLOTS).filter(func(slot: int) -> bool: return player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == &"torch")[0])
	var minutes := player.held_stack().durability
	player.burn_light(5000.0, 1.0)
	equal([player.held_stack().item.id, player.held_stack().durability], [&"torch", minutes], "a torch does not burn down")
	_say("nowear off")
	player.burn_light(5.0)
	equal(player.held_stack().durability, minutes - 5, "and now it does")


func test_flying() -> void:
	await _go_to_open_ground()
	var ground := player.global_position.y
	_say("fly")
	player.input.jump = true
	await seconds(1.5)
	player.input.jump = false
	check(player.global_position.y > ground + 6.0, "up: %.1f m" % (player.global_position.y - ground))
	await seconds(1.0)
	var height := player.global_position.y
	await seconds(1.0)
	near(player.global_position.y, height, "and stays there", 0.1)
	check(player.can_work(), "the hands are free")
	check("asleep" in _say("sleep").to_lower() or game.sleeper.is_asleep, "one can even sleep up here")
	await seconds(0.6)
	game.sleeper.end("You get up")
	near(player.global_position.y, height, "without falling down", 0.2)
	await wait_until(func() -> bool: return not player.animator.is_rising(), 3.0)
	player.reads_devices = false
	var from := player.global_position
	player.input.move = Vector2(0.0, -1.0)
	await seconds(1.0)
	player.input.move = Vector2.ZERO
	check(player.global_position.distance_to(from) > 5.0, "ahead")
	player.input.sinks = true
	await seconds(4.0)
	player.input.sinks = false
	near(player.global_position.y, game.world.ground_under(player.global_position), "down, but not into the ground", 0.3)
	player.input.jump = true
	await seconds(2.0)
	player.input.jump = false
	_say("fly off")
	await seconds(0.4)
	near(player.global_position.y, game.world.ground_under(player.global_position), "switched off, it is set down", 0.6)
	equal(player.survival.health, 100.0, "without a scratch")
	check(player.is_on_floor(), "on firm ground")


func test_flying_ends_on_the_water_of_a_lake() -> void:
	_say("go lake")
	_say("fly")
	player.input.jump = true
	await seconds(1.5)
	player.input.jump = false
	check("dry ground" in _say("give everything"), "no chests under water: %s" % _say("give everything"))
	_say("fly off")
	await seconds(0.8)
	check(player.global_position.y > game.world.water_level_around(player.global_position) - 2.0, "the head is above the water")
	equal(player.mode, PlayerMovement.Mode.SWIMMING, "one swims")


func test_through_a_wall_only_while_flying() -> void:
	await _go_to_open_ground()
	_say("build hut")
	var building := game.buildings.buildings[0]
	game.buildings.focus_on(player.global_position)
	await seconds(0.3)
	var inside: Vector3 = building.frame * building.parts().filter(func(part: PlacedPart) -> bool: return part.part.layer == BuildingPart.Layer.FLOOR)[0].centre()
	_say("fly")
	player.place_at(inside + Vector3(0.0, 0.6, 0.0), 0.0)
	await seconds(0.2)
	player.camera_rig.yaw = 0.3
	player.input.move = Vector2(0.0, -1.0)
	await seconds(1.6)
	player.input.move = Vector2.ZERO
	check(player.global_position.distance_to(inside) > 6.0, "straight through: %.1f m" % player.global_position.distance_to(inside))


func test_faster_and_higher() -> void:
	await _go_to_open_ground()
	player.input.move = Vector2(0.0, -1.0)
	await seconds(0.6)
	var usual := Vector2(player.velocity.x, player.velocity.z).length()
	_say("speed 3")
	await seconds(0.6)
	check(Vector2(player.velocity.x, player.velocity.z).length() > usual * 2.0, "three times as fast")
	player.input.move = Vector2.ZERO
	_say("speed off")
	await seconds(1.0)
	_say("jump 6")
	var ground := player.global_position.y
	player.input.jump = true
	var highest := [ground]
	await wait_until(func() -> bool:
		highest[0] = maxf(highest[0], player.global_position.y)
		return false, 1.2)
	player.input.jump = false
	check(highest[0] > ground + 3.0, "a jump over a house: %.1f m" % (highest[0] - ground))
	await wait_until(func() -> bool: return player.is_on_floor(), 4.0)
	equal(player.survival.health, 100.0, "that does not hurt")


func test_animals_leave_one_alone() -> void:
	var wolf := game.wildlife.summon(&"wolf", player.global_position + Vector3(6.0, 0.0, 0.0), 1).members[0] as Animal
	_say("peace")
	await seconds(0.2)
	game._be_noticed()
	check(game.wildlife.presence.is_spared, "hunters spare the player")
	var before := game.wildlife.presence.noticed_by(wolf.kind, player.global_position + Vector3(4.0, 0.0, 0.0), Vector3.LEFT)
	check(before.length() > 0.1, "the wolf still sees somebody")
	_say("unseen")
	await seconds(0.1)
	equal(game.wildlife.presence.noticed_by(wolf.kind, player.global_position + Vector3(4.0, 0.0, 0.0), Vector3.LEFT), Vector3.ZERO, "and now it does not")
	_say("kill")
	check(wolf.is_dead(), "it is dead")


func test_the_sun_stands_still() -> void:
	_say("time 22:00")
	_say("stoptime")
	var minutes := game.world.clock.total_minutes
	var lived := game.world.clock.lived_minutes()
	await seconds(2.0)
	equal(game.world.clock.total_minutes, minutes, "the clock does not move")
	check(game.world.clock.lived_minutes() > lived + 1.0, "but work and plants go on")
	_say("stoptime off")
	await seconds(1.0)
	check(game.world.clock.total_minutes > minutes, "it moves again")
	game.day_night.show_sky(game.world.clock, game.world.weather.now)
	var dark := game.day_night.sun.light_energy
	_say("daylight")
	await seconds(0.2)
	check(game.day_night.sun.light_energy > 1.0 and dark < 0.1, "a sun at ten in the evening")


func test_gifts() -> void:
	_say("empty")
	check("added" in _say("give Stone Axe 1"), "in plain words")
	equal(player.inventory.count_of(&"stone_axe"), 1, "an axe")
	_say("give stick 12")
	equal(player.inventory.count_of(&"stick"), 12, "and an amount")
	check("Did you mean" in _say("give stone_aks"), "a slip is understood")
	check("Did you mean" in _say("nohungr"), "in commands too: %s" % _say("nohungr"))
	_say("empty")
	check("kinds of food" in _say("give food"), "a group")
	check(not player.inventory.is_empty(), "is there")
	var stations := game.stations.all().size()
	_say("give everything")
	var chests := game.stations.all().slice(stations)
	var found := {}
	for chest: Station in chests:
		check(not chest.state.label.is_empty(), "each chest has a name")
		for slot in chest.state.storage.size():
			var stack := chest.state.storage.stack_at(slot)
			if stack != null:
				found[stack.item.id] = true
	equal(found.size(), Session.catalogue.ids().size(), "everything there is lies in the chests")


func test_knowing_and_growing() -> void:
	var hidden: Array[RecipeDefinition] = Session.recipes.all().filter(func(one: RecipeDefinition) -> bool: return one.must_learn)
	_say("learn " + String(hidden[0].id))
	check(player.knowledge.knows(hidden[0]) and not hidden.all(player.knowledge.knows), "one recipe")
	_say("learn " + Session.recipes.title(hidden[1]))
	check(player.knowledge.knows(hidden[1]), "by its name in the game")
	_say("learn everything")
	check(hidden.all(player.knowledge.knows), "all recipes")
	_say("skill hunting 7")
	equal([player.skills.level(&"hunting"), player.skills.level(&"farming")], [7, 0], "one skill")
	_say("skill everything 10")
	check(player.skills.definitions.all(func(skill: SkillDefinition) -> bool: return player.skills.level(skill.id) == 10), "all skills")
	_say("skill hunting 0")
	equal(player.skills.level(&"hunting"), 0, "and back")
	_say("map")
	check(game.world.places.places.all(game.places.discoveries.has_found), "every place is known")
	await _go_to_open_ground()
	var bed := _station("garden_bed", player.global_position + Vector3(2.0, 0.0, 0.0))
	check("Nothing is sown" in _say("grow"), "nothing to grow yet")
	bed.state.garden.crop = CropDefinition.find(&"turnip")
	_say("grow")
	check(bed.state.garden.is_ripe(), "the turnips are ripe")
	var fire := _station("campfire", player.global_position + Vector3(-2.0, 0.0, 0.0))
	_say("fires")
	check(fire.state.is_lit and fire.state.fuel_minutes >= fire.state.definition.most_fuel_minutes - 1.0, "the fire burns")
	_say("give stone axe")
	var slot := player.inventory.find_tool(&"axe")
	player.inventory.wear(slot, 10)
	_say("mend")
	var stack := player.inventory.stack_at(slot)
	equal(stack.durability, stack.item.max_durability, "the axe is like new")


func test_going_places() -> void:
	check("no house" in _say("go home"), "there is no home yet")
	await _go_to_open_ground()
	_say("build hut")
	var home := game.buildings.buildings[0].frame.origin
	game.atlas.markers.add(Vector2(100.0, 50.0), "Clay Bank")
	_say("go clay bank")
	check(Vector2(player.global_position.x - 100.0, player.global_position.z - 50.0).length() < 1.0, "to a marker")
	_say("go home")
	check(player.global_position.distance_to(home) < 12.0, "home")
	await seconds(0.5)
	check(player.is_on_floor() and player.global_position.y > game.world.ground_under(player.global_position) - 0.1, "on the floor of the house")
	for kind: String in ["mine", "cave", "camp"]:
		check("You are at" in _say("go " + kind), "to a %s" % kind)
		await seconds(0.3)
		check(player.global_position.y > game.world.height_at(player.global_position.x, player.global_position.z) - 1.0, "above the ground at a %s" % kind)


func test_cheats_are_saved_with_the_game() -> void:
	await _go_to_open_ground()
	_say("nohunger")
	_say("fly")
	_say("speed 2")
	equal(game.save_game(), "", "saved")
	await end_game()
	Session.cheats.load_data(null)
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "read again")
	await start_game()
	check(Session.cheats.is_on(&"nohunger") and Session.cheats.is_on(&"fly") and Session.cheats.number(&"speed") == 2.0, "still on")
	check(player.can_fly and player.survival.rules.hunger_loss_per_hour == 0.0, "and at work")
	# A save from before there were any.
	var old: Dictionary = Session.store.read(1)["payload"]
	(old["world"] as Dictionary).erase("cheats")
	Session.adopt(1, old)
	check(not Session.cheats.are_any(), "an older save has none")
	check(not player.can_fly, "and the running game follows")


func test_the_console_by_keys() -> void:
	var ui := _ui()
	var console := ui._console
	Input.parse_input_event(_key(KEY_QUOTELEFT, 96))
	await seconds(0.2)
	equal(ui.screen, GameUI.Screen.CONSOLE, "the key below Esc opens it")
	check(console._line.has_focus(), "ready to type")
	console._write("noh")
	check(console._rows[0].visible and console._rows[0].text == "nohunger", "it knows what comes next")
	console._on_line_input(_key(KEY_TAB))
	equal(console._line.text, "nohunger", "Tab fills it in")
	console._line.text_submitted.emit(console._line.text)
	check(Session.cheats.is_on(&"nohunger") and console._chips[&"nohunger"].button_pressed, "Enter does it, and its button lights up")
	check(console._line.text.is_empty() and "No hunger: on" in console.answer(), "with an answer")
	console._on_line_input(_key(KEY_UP))
	equal(console._line.text, "nohunger", "the last line comes back")
	console._write("give stone a")
	check("give stone_axe" in console._rows[0].text, "things too: %s" % console._rows[0].text)
	console._on_line_input(_key(KEY_DOWN))
	console._enter()
	check(player.inventory.count_of(&"stone_axe") > 0, "chosen with the arrows")
	console._line.text_changed.emit("^noc")
	equal(console._line.text, "noc", "what the key itself writes is left out")
	console._write("give")
	console._take(0)
	equal(console._line.text, "give ", "it waits for what to give")
	Input.parse_input_event(_key(KEY_QUOTELEFT, 96))
	await seconds(0.2)
	equal(ui.screen, GameUI.Screen.NONE, "the same key closes it")
	player.reads_devices = false


func test_the_console_by_buttons() -> void:
	var ui := _ui()
	ui.open(GameUI.Screen.PAUSE)
	var button: Button = ui._pause.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == "Cheats")[0]
	button.pressed.emit()
	await tree.process_frame
	equal(ui.screen, GameUI.Screen.CONSOLE, "from the pause menu")
	check(not tree.paused, "the game goes on behind it")
	ui._console._everything.pressed.emit()
	check(Session.cheats.has_everything() and not ui._console._off.disabled, "everything")
	ui._console._chips[&"fly"].pressed.emit()
	check(player.can_fly, "flying")
	ui._console._chips[&"speed"].pressed.emit()
	equal(Session.cheats.number(&"speed"), 2.0, "twice as fast")
	await tree.process_frame
	check((ui._hud._cheats as Label).visible, "the screen says that cheats are on")
	ui._console._off.pressed.emit()
	check(not Session.cheats.are_any(), "all off")
	ui._console.say("help")
	for command in CheatCommands.COMMANDS:
		check(command[1] in ui._console.answer(), "help names %s" % command[0])
	ui.open(GameUI.Screen.NONE)
	player.reads_devices = false


func test_the_land_holds_at_top_speed() -> void:
	await _go_to_open_ground()
	_say("everything")
	_say("speed 10")
	for way: String in ["on foot", "in the air"]:
		_say("fly " + ("on" if way == "in the air" else "off"))
		player.camera_rig.yaw = atan2(player.global_position.x, player.global_position.z)
		player.input.sprint = true
		player.input.move = Vector2(0.0, -1.0)
		var from := Vector2(player.global_position.x, player.global_position.z)
		var deepest := [0.0]
		var waited := [0]
		await wait_until(func() -> bool:
			var at := player.global_position
			deepest[0] = maxf(deepest[0], game.world.ground_under(at) - at.y)
			waited[0] += int(not game.world.is_solid_at(at.x, at.z))
			return false, 5.0)
		player.input.clear()
		var far := Vector2(player.global_position.x, player.global_position.z).distance_to(from)
		print("top speed %s: %.0f m in 5 s, waited %d of 300 steps, %.2f m into the ground" % [way, far, waited[0], deepest[0]])
		check(far > 100.0, "%s it goes far: %.0f m" % [way, far])
		check(deepest[0] < 2.5, "%s nobody falls through the land: %.2f m" % [way, deepest[0]])
		await seconds(1.0)
	check(not player.survival.is_dead, "alive")
