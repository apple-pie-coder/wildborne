extends BuildTest
## Taking away again whatever the player made, with the real keys: X from the hand, and
## clicks after choosing it in the build menu.

const KINDS: Array[StringName] = [&"campfire", &"chest", &"storage_basket", &"bed", &"reed_mat", &"workbench", &"drying_rack", &"compost_heap", &"rain_barrel", &"well", &"garden_bed", &"snare", &"kiln", &"storage_jar", &"bedroll", &"basket_trap"]


## Like a finger on a key or a mouse button.
func _press(action: StringName) -> void:
	player.reads_devices = true
	for down: bool in [true, false]:
		var event := (InputMap.action_get_events(action)[0] as InputEvent).duplicate() as InputEvent
		event.set(&"pressed", down)
		Input.parse_input_event(event)
		await seconds(0.1)


func _until_idle() -> void:
	await wait_until(func() -> bool: return not player.actions.is_busy(), 4.0)
	await seconds(0.15)


func test_everything_set_down_can_be_taken_away_with_one_key() -> void:
	var at := await _go_to_open_ground()
	for kind in KINDS:
		var definition := load("res://data/stations/%s.tres" % kind) as StationDefinition
		for slot in player.inventory.size():
			player.inventory.take(slot, 999)
		var station := _station(kind, at + Vector3(0.0, 0.0, -1.5))
		await _look_from(at, station.focus_point())
		check(player.builder.removal != null and player.builder.removal.station == station, "%s: offered without a mallet" % kind)
		await _press(&"take_down")
		await _until_idle()
		check(game.stations.all().is_empty(), "%s: gone" % kind)
		for id in definition.salvage:
			equal(player.inventory.count_of(id), definition.salvage[id], "%s: %s comes back" % [kind, id])
		for left in game.stations.all():
			game.stations.remove(left)
		await seconds(0.05)


func test_what_is_in_use_stays_and_says_why() -> void:
	var at := await _go_to_open_ground()
	var said: Array[String] = []
	player.actions.notified.connect(func(text: String) -> void: said.append(text))
	var chest := _station("chest", at + Vector3(0.0, 0.0, -1.5))
	chest.state.storage.add(Session.catalogue.find(&"stick"), 3)
	await _look_from(at, chest.focus_point())
	await _press(&"take_down")
	await _until_idle()
	equal(said, ["Empty it first"] as Array[String], "a chest with sticks in it")
	equal(game.stations.all().size(), 1, "it stands")
	chest.state.storage.take(0, 3)
	await seconds(0.2)
	equal(player.builder.removal.kept_by, "", "empty now")
	await _press(&"take_down")
	await _until_idle()
	equal(game.stations.all().size(), 0, "and gone")
	said.clear()
	var fire := _station("campfire", at + Vector3(0.0, 0.0, -1.5))
	fire.state.fuel_minutes = 60.0
	fire.state.light()
	await _look_from(at, fire.focus_point())
	await _press(&"take_down")
	equal(said, ["Put out the fire first"] as Array[String], "a burning fire")
	await _until_idle()


func _small_house(at: Vector3) -> Building:
	var house := Building.new(Vector3(at.x - 1.2, at.y + 0.3, at.z - 4.6))
	Huts.add(house, &"foundation", 0, 0, 0)
	for edge: Array in [[0, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1], [1, 0, 0, 1]]:
		Huts.add(house, &"wall", edge[0], edge[1], edge[2], edge[3])
	game.buildings.add(house)
	game.buildings.focus_on(at)
	return house


func test_the_key_takes_the_mallet_from_the_pack() -> void:
	var at := await _go_to_open_ground()
	var said: Array[String] = []
	player.actions.notified.connect(func(text: String) -> void: said.append(text))
	var house := _small_house(at)
	var wall := house.find(BuildingPart.Layer.EDGE, Vector4i(0, 0, 1, 0))
	await _look_from(at, house.frame * Vector3(1.2, 1.2, 2.4))
	await _press(&"take_down")
	await _until_idle()
	equal(said, ["You need a mallet to take a house apart"] as Array[String], "without one")
	equal(house.size(), 5, "all of it stands")
	_have(&"mallet")
	await _press(&"take_down")
	await _until_idle()
	check(player.held_stack() != null and player.held_stack().item.id == &"mallet", "the mallet is in the hand")
	check(wall not in house.parts(), "and the wall is down")
	equal(player.inventory.count_of(&"boards"), wall.paid.get(&"boards", 0), "its boards are back")


func test_clicks_take_down_after_choosing_it_in_the_menu() -> void:
	var at := await _go_to_open_ground()
	var house := _small_house(at)
	_have(&"mallet")
	player.reads_devices = true
	await _press(&"build_menu")
	var panel := game.get_node("GameUI").get(&"_building") as BuildPanel
	check(panel.visible, "the menu is open")
	(panel.get(&"_remove") as Button).pressed.emit()
	await seconds(0.2)
	check(not panel.visible and player.builder.is_removing and player.builder.plan == null, "nothing to build any more")
	# The front wall by itself, then the foundation with the three walls on it.
	await _look_from(at, house.frame * Vector3(1.2, 1.2, 2.4))
	equal(player.builder.removal.falling.size(), 1, "one wall is red")
	await _press(&"use_item")
	await _until_idle()
	equal(house.size(), 4, "one click, one wall")
	await _look_from(at, house.frame * Vector3(1.2, 0.0, 2.0))
	equal(player.builder.removal.falling.size(), 4, "all that rests on the foundation is red")
	await _press(&"use_item")
	equal(house.size(), 4, "it asks first")
	await _press(&"use_item")
	await _until_idle()
	equal(game.buildings.buildings.size(), 0, "then all of it goes")
	# A chest can go the same way.
	var chest := _station("chest", at + Vector3(0.0, 0.0, -1.6))
	await _look_from(at, chest.focus_point())
	await _press(&"use_item")
	await _until_idle()
	equal(game.stations.all().size(), 0, "the chest as well")
	check(player.builder.is_removing, "it goes on until a part is chosen")
	player.builder.choose(game.buildings.find_part(&"wall"))
	await seconds(0.2)
	check(not player.builder.is_removing and player.builder.plan != null, "back to building")


func test_putting_the_mallet_away_ends_it() -> void:
	await _go_to_open_ground()
	await _hold_mallet()
	player.builder.start_removing()
	await seconds(0.2)
	check(player.builder.is_removing, "taking down")
	player.input.jump = true
	await seconds(0.3)
	player.input.jump = false
	await seconds(1.2)
	check(player.builder.is_removing, "a jump changes nothing")
	player.select_slot(posmod(player.held_slot + 1, Player.QUICK_SLOTS))
	await seconds(0.2)
	check(not player.builder.is_removing, "with another thing in the hand it is over")
