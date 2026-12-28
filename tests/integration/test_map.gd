extends GameTest
## The map in the running game: seeing land, marking places, following marks and travelling.

var ui: GameUI


func start_game() -> void:
	await super()
	ui = game.get_node("GameUI") as GameUI


func _here() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)


func _wait_for_the_map() -> void:
	game.atlas.survey.begin()
	# Other threads work in real time, whatever the frames say.
	var give_up := Time.get_ticks_msec() + 60000
	while not game.atlas.survey.is_done and Time.get_ticks_msec() < give_up:
		await tree.process_frame
	check(game.atlas.survey.is_done, "the land was measured")


## Dry land some way off, known to the player.
func _place_far_off(gap: float) -> Vector2:
	game.atlas.explored.reveal(_here(), gap * 2.0)
	for i in 64:
		var at := _here() + Vector2.from_angle(i * 0.3) * gap
		if game.world.water_depth(at.x, at.y) <= 0.0 and game.world.sampler.normal(at.x, at.y, 1.0).y > 0.95 and not game.atlas.route(_here(), at).is_empty():
			return at
	check(false, "there is a place to go")
	return _here()


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await tree.process_frame


func test_walking_fills_the_map() -> void:
	var land := game.atlas.explored
	check(land.knows(_here()), "the start is known")
	check(not land.knows(_here() + Vector2(700, 0)), "the land beyond is not")
	var before := land.share()
	player.place_at(Vector3(700.0, game.world.height_at(700.0, 300.0) + 0.1, 300.0), 0.0)
	await seconds(0.5)
	check(land.knows(Vector2(700, 300)), "now it is")
	check(land.share() > before, "and more than before")


func test_the_map_opens_and_the_world_goes_on() -> void:
	await _press(&"map")
	equal(ui.screen, GameUI.Screen.MAP, "open")
	check(not tree.paused, "time goes on")
	await _press(&"map")
	equal(ui.screen, GameUI.Screen.NONE, "closed again")
	player.reads_devices = false
	await _press(&"mark_place")
	equal(game.atlas.markers.all.size(), 1, "a key marks the place without the map")
	check(game.atlas.markers.all[0].at.distance_to(_here()) < 0.5, "right here")


func test_marks_are_made_and_changed_on_the_sheet() -> void:
	await _wait_for_the_map()
	ui.open(GameUI.Screen.MAP)
	await tree.process_frame
	await tree.process_frame
	var panel := ui._map
	var view := panel.view
	var click := func(pixel: Vector2) -> void:
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = pixel
			view._gui_input(event)
	click.call(Vector2(300, 200))
	equal(game.atlas.markers.all.size(), 1, "a click makes a mark")
	var mark := game.atlas.markers.all[0]
	check(view.pixel_of(mark.at).distance_to(Vector2(300, 200)) < 0.1, "where the click was")
	equal(view.chosen, mark, "and it can be changed at once")
	check(panel._name.is_editing(), "its name can be typed")
	panel._name.text = "Berries"
	click.call(Vector2(600, 400))
	equal(mark.title, "Berries", "a click beside it keeps the name")
	equal([view.chosen, game.atlas.markers.all.size()], [null, 1], "and makes no new one")
	click.call(Vector2(302, 203))
	equal(view.chosen, mark, "a click on it chooses it again")
	var before := mark.at
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(300, 200)
	view._gui_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(400, 260)
	motion.relative = Vector2(100, 60)
	view._gui_input(motion)
	press = press.duplicate()
	press.pressed = false
	press.position = Vector2(400, 260)
	view._gui_input(press)
	check(mark.at.distance_to(before) > 50.0, "it can be dragged")
	panel._icons[&"food"].pressed.emit()
	panel._colours[2].pressed.emit()
	equal([mark.icon, mark.colour], [&"food", 2], "icon and colour")
	panel._follow.pressed.emit()
	equal(game.atlas.markers.followed, mark, "followed")
	panel.choose(null)
	equal(panel._rows.get_child_count(), 1, "it is in the list")
	(panel._rows.get_child(0) as Button).pressed.emit()
	equal(view.chosen, mark, "and can be chosen there")
	ui.open(GameUI.Screen.NONE)


func test_zoom_keeps_the_place_under_the_mouse() -> void:
	ui.open(GameUI.Screen.MAP)
	await tree.process_frame
	var view := ui._map.view
	var pixel := Vector2(200, 150)
	var place := view.place_at(pixel)
	view.zoom(1.5, pixel)
	check(view.place_at(pixel).distance_to(place) < 0.5, "out")
	view.zoom(0.5, pixel)
	check(view.place_at(pixel).distance_to(place) < 0.5, "and in")
	for i in 60:
		view.zoom(1.3)
	check(view.metres_per_pixel * minf(view.size.x, view.size.y) < 9000.0, "never farther than the whole world")
	for i in 60:
		view.zoom(0.7)
	check(view.metres_per_pixel > 0.3, "never closer than makes sense")
	ui.open(GameUI.Screen.NONE)


func test_following_ends_at_the_mark() -> void:
	var told: Array[String] = []
	game.notified.connect(func(text: String) -> void: told.append(text))
	var mark := game.atlas.markers.add(_here() + Vector2(60, 0), "Camp")
	game.atlas.markers.followed = mark
	await seconds(0.5)
	equal(game.atlas.markers.followed, mark, "still on the way")
	player.place_at(Vector3(mark.at.x, game.world.height_at(mark.at.x, mark.at.y) + 0.1, mark.at.y), 0.0)
	await seconds(0.6)
	equal(game.atlas.markers.followed, null, "arrived")
	check(told.has("You reach Camp"), "and told so")
	equal(game.atlas.markers.all.size(), 1, "the mark itself stays")


func test_travelling_costs_what_walking_costs() -> void:
	await _wait_for_the_map()
	var mark := game.atlas.markers.add(_place_far_off(420.0), "Far camp")
	var plan := game.traveller.plan_to(mark.at)
	equal(plan.problem, "", "it is possible")
	var body := player.survival
	var before := [game.world.clock.total_minutes, body.hunger, body.thirst]
	ui.open(GameUI.Screen.MAP)
	equal(game.traveller.begin(mark), "", "off we go")
	check(not game.is_safe_to_save(), "no saving on the way")
	check(not game.save_game().is_empty(), "not even by hand")
	check(await wait_until(func() -> bool: return not game.traveller.is_travelling, 20.0), "it ends")
	check(_here().distance_to(mark.at) < 25.0, "at the mark: %.1f m away" % _here().distance_to(mark.at))
	check(absf(game.world.clock.total_minutes - before[0] - plan.minutes) < 3.0, "after the time it was said to take")
	check(plan.minutes >= 420.0 / Traveller.METRES_PER_MINUTE, "which is that of a walk")
	check(absf(before[1] - body.hunger - plan.hunger) < 0.5, "food")
	check(absf(before[2] - body.thirst - plan.thirst) < 0.5, "water")
	equal(ui.screen, GameUI.Screen.NONE, "the map closes")
	player.reads_devices = false
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.GROUND, 3.0), "standing on the ground")
	check(game.world.water_depth(_here().x, _here().y) < 0.3, "with dry feet")
	await seconds(1.5)
	check(Session.store.exists(1), "and the game was saved")


func test_no_journey_when_it_would_be_unfair() -> void:
	await _wait_for_the_map()
	var way := game.traveller
	var body := player.survival
	var goal := _place_far_off(420.0)
	equal(way.plan_to(_here() + Vector2(5, 0)).problem, "You are already there", "too close")
	check(way.plan_to(Vector2(3900, 3900)).problem.contains("never been"), "unknown land")
	equal(way.plan_to(goal).problem, "", "possible at first")
	body.thirst = 20.0
	check(way.plan_to(goal).problem.contains("drinking"), "thirsty")
	body.thirst = 100.0
	body.hunger = 15.0
	check(way.plan_to(goal).problem.contains("eating"), "hungry")
	body.hunger = 100.0
	body.warmth = 10.0
	check(way.plan_to(goal).problem.contains("cold"), "cold")
	body.warmth = 100.0
	var pack := game.wildlife.summon(&"wolf", player.global_position + Vector3(20, 0, 0), 3)
	for wolf in pack.members:
		wolf.hunts_person = true
		wolf.state = AnimalMind.State.STALK
	check(way.plan_to(goal).problem.contains("hunts"), "hunted")
	equal(way.begin(game.atlas.markers.add(goal)), "Not while something hunts you", "and it does not begin")
	check(not way.is_travelling, "nobody went anywhere")


func test_a_journey_can_be_stopped_on_the_way() -> void:
	await _wait_for_the_map()
	var from := _here()
	var mark := game.atlas.markers.add(_place_far_off(700.0))
	ui.open(GameUI.Screen.MAP)
	equal(game.traveller.begin(mark), "", "off we go")
	check(await wait_until(func() -> bool: return game.traveller.share() > 0.4, 10.0), "on the way")
	await _press(&"pause")
	check(not game.traveller.is_travelling, "stopped")
	check(_here().distance_to(from) > 100.0, "somewhere on the way")
	check(_here().distance_to(mark.at) > 100.0, "but not there")
	equal(ui.screen, GameUI.Screen.NONE, "back in the world, not in the menu")
	check(player.survival.thirst < 99.5, "the part that was walked has cost something")


func test_leaving_the_window_ends_a_journey_before_the_pause() -> void:
	await _wait_for_the_map()
	var mark := game.atlas.markers.add(_place_far_off(420.0))
	ui.open(GameUI.Screen.MAP)
	equal(game.traveller.begin(mark), "", "off we go")
	await tree.process_frame
	ui.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not game.traveller.is_travelling, "the journey is over")
	equal(ui.screen, GameUI.Screen.PAUSE, "and the game is paused")
	ui.open(GameUI.Screen.NONE)


func test_hunters_can_stop_a_journey_at_night() -> void:
	await _wait_for_the_map()
	var mark := game.atlas.markers.add(_place_far_off(420.0))
	check(game.traveller.begin(mark).is_empty(), "off we go")
	await tree.process_frame
	var told: Array[String] = []
	game.journey_ended.connect(func(reason: String) -> void: told.append(reason))
	var wolf := game.wildlife.habitat.species[game.wildlife.habitat.index_of(&"wolf")]
	game.wildlife.traveller_met.emit(wolf)
	check(not game.traveller.is_travelling, "the journey is over")
	equal(told.size(), 1, "told once")
	check(told[0].contains("wolf"), "and why")
	check(not game.wildlife.presence.is_travelling, "animals see the player again")


func test_the_map_is_saved_with_the_game() -> void:
	var mark := game.atlas.markers.add(Vector2(123, -45), "Old oak", &"wood", 2)
	game.atlas.markers.followed = mark
	game.atlas.explored.reveal(Vector2(1500, 1500), 300.0)
	var share := game.atlas.explored.share()
	equal(game.save_game(1), "", "saved")
	await end_game()
	var loaded := Session.store.read(1)
	Session.pending = loaded["payload"]
	await start_game()
	var again := game.atlas.markers
	equal(again.all.size(), 1, "one mark")
	equal([again.all[0].title, again.all[0].icon, again.all[0].colour, again.all[0].at], ["Old oak", &"wood", 2, Vector2(123, -45)], "with everything")
	equal(again.followed, again.all[0], "still followed")
	check(game.atlas.explored.knows(Vector2(1500, 1500)), "the land is still known")
	check(absf(game.atlas.explored.share() - share) < 0.001, "all of it")
