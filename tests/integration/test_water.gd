extends BuildTest
## Water that makes ill, water that does not, and what holds it.

const BARREL := preload("res://data/stations/rain_barrel.tres")
const WELL := preload("res://data/stations/well.tres")

var ui: GameUI


func before_each() -> void:
	await super()
	ui = game.get_node("GameUI") as GameUI


func _slot(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


## To the edge of the lake at the start, looking at the water.
func _go_to_the_lake() -> void:
	CheatCommands.new(game).run("go start")
	var lake := game.world.sampler.lake_centre
	var spot := Vector2(player.global_position.x, player.global_position.z)
	var way := (lake - spot).normalized()
	while game.world.water_depth(spot.x + way.x, spot.y + way.y) < 0.1:
		spot += way * 0.5
	player.place_at(Vector3(spot.x, game.world.height_at(spot.x, spot.y) + 0.05, spot.y), 0.0)
	look_at_point(Vector3(lake.x, player.global_position.y, lake.y))
	game.world.focus_on(player.global_position)


func test_still_water_upsets_the_stomach_and_says_so() -> void:
	await _go_to_the_lake()
	player.survival.thirst = 5.0
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.WATER, 4.0), "water ahead")
	check("ill" in player.actions.target.title, "warns before the first drink: %s" % player.actions.target.title)
	var told: Array[String] = []
	game.notified.connect(func(text: String) -> void: told.append(text))
	check(await interact_until(func() -> bool: return player.survival.stomach() == SurvivalState.Stomach.UNEASY, 12.0), "uneasy after a few drinks")
	check(not player.survival.is_ill(), "not ill yet")
	check(told.any(func(text: String) -> bool: return "Boil" in text), "and told what to do")
	check(await interact_until(func() -> bool: return player.survival.is_ill(), 14.0), "ill in the end")
	await seconds(0.2)
	check(ui._hud._ailments.visible, "the display shows it")


func test_a_barrel_fills_in_the_rain_and_fills_vessels() -> void:
	var at := player.actions.placement_spot()
	var barrel := game.stations.place(BARREL, at, 0.0)
	barrel.state.advance(60.0, 0.0)
	equal(barrel.state.drinks(), 0, "nothing without rain")
	barrel.state.advance(60.0, 0.6)
	var drinks := barrel.state.drinks()
	check(drinks >= 3 and drinks <= 8, "an hour of rain brings %d drinks" % drinks)
	barrel.state.advance(6000.0, 1.0)
	equal(barrel.state.drinks(), BARREL.most_water, "and then it is full")
	player.survival.thirst = 50.0
	look_at_point(barrel.global_position)
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.station == barrel, 3.0), "in reach")
	equal([player.actions.target.verb, player.actions.target.is_clean], ["Drink", true], "a thirsty one drinks")
	check(await interact_until(func() -> bool: return player.survival.thirst > 60.0, 4.0), "a drink")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	near(player.survival.taint, 0.0, "clean")
	var left := barrel.state.drinks()
	check(left < BARREL.most_water, "taken from the barrel")
	_have(&"waterskin")
	_have(&"wooden_bowl", 2)
	player.survival.thirst = 100.0
	player.select_slot(_slot(&"waterskin"))
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.fills != null, 2.0), "offers to fill the skin")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"waterskin_clean") == 1, 4.0), "filled")
	equal([player.inventory.stack_at(_slot(&"waterskin_clean")).durability, barrel.state.drinks()], [4, left - 4], "four drinks went over")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	ui.use_station(barrel)
	equal(ui.screen, GameUI.Screen.WATER, "its own screen")
	ui._water._fill.pressed.emit()
	ui.open(GameUI.Screen.NONE)
	player.reads_devices = false
	equal(player.inventory.count_of(&"clean_water"), 1, "a bowl through the screen")
	equal(player.inventory.count_of(&"bowl_of_water"), 1, "which does for cooking")
	var again := StationState.new(BARREL, Session.recipes)
	again.load_data(JSON.parse_string(JSON.stringify(barrel.state.to_data())), Session.catalogue)
	equal(again.drinks(), barrel.state.drinks(), "the water is in the save")


func test_rain_washes_tracks_away_and_snow_keeps_them() -> void:
	var trails := game.wildlife.trails
	var dry := SkyState.new()
	var rain := SkyState.new()
	rain.falling = 0.8
	rain.shift_c = 12.0
	var frost := SkyState.new()
	frost.falling = 0.8
	frost.shift_c = -30.0
	near(trails.weathering(dry, player.global_position), 1.0, "a dry day")
	check(trails.weathering(rain, player.global_position) > 4.0, "rain washes them away")
	check(trails.weathering(frost, player.global_position) > 6.0, "snow falls into them")
	game.world.weather.ground.snow.fill(0.6)
	check(trails.weathering(dry, player.global_position) < 0.6, "in snow that lies they last")


func test_a_sprain_makes_the_way_longer() -> void:
	var before := game.player.survival.foot_pace()
	player.survival.fall(player.survival.rules.safe_fall_speed + 2.0)
	check(player.survival.foot_pace() < before, "limping")
	player.input.move = Vector2(0, -1)
	await seconds(1.2)
	var limping := Vector2(player.velocity.x, player.velocity.z).length()
	player.survival.injuries.clear()
	await seconds(0.8)
	var sound := Vector2(player.velocity.x, player.velocity.z).length()
	player.input.clear()
	check(limping < sound * 0.8 and limping > 0.5, "%.1f instead of %.1f metres a second" % [limping, sound])


func test_a_skin_empties_drink_by_drink() -> void:
	_have(&"waterskin_clean")
	player.survival.thirst = 10.0
	for i in 4:
		check(player.actions.use_slot(_slot(&"waterskin_clean")), "drink %d" % (i + 1))
		await wait_until(func() -> bool: return not player.actions.is_busy(), 4.0)
		player.survival.thirst = minf(player.survival.thirst, 60.0)
	equal([player.inventory.count_of(&"waterskin_clean"), player.inventory.count_of(&"waterskin")], [0, 1], "an empty skin is left")


func test_a_well_needs_water_below() -> void:
	await _go_to_the_lake()
	var near_lake := player.global_position
	check("No water" not in game.stations.problem_at(WELL, near_lake), "low ground beside a lake")
	var high := near_lake
	for i in 400:
		var to := Vector2(near_lake.x, near_lake.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 40.0
		if game.world.height_at(to.x, to.y) > high.y and game.world.sampler.normal(to.x, to.y).y > 0.95:
			high = Vector3(to.x, game.world.height_at(to.x, to.y), to.y)
	check("No water" in game.stations.problem_at(WELL, high), "none on a height of %d m" % roundi(high.y))
	var well := game.stations.place(WELL, near_lake + Vector3(3, 0, 0), 0.0)
	well.state.advance(0.0, 0.0, 15.0, 60.0)
	equal(well.state.drinks(), 5, "it seeps in")


func test_food_ages_in_the_pack_in_a_chest_and_on_the_ground() -> void:
	var chest := game.stations.place(load("res://data/stations/chest.tres") as StationDefinition, player.actions.placement_spot(), 0.0)
	var meat := Session.catalogue.find(&"raw_meat")
	player.inventory.add(meat, 2)
	chest.state.storage.add(meat, 2)
	var lying := game.pickups.drop(ItemStack.new(meat, 2), player.global_position + Vector3(1, 0, 0))
	game.larder.remember_time()
	game.world.clock.advance_minutes(600.0)
	game.larder.advance()
	var ages: Array[float] = [player.inventory.stack_at(_slot(&"raw_meat")).staleness, chest.state.storage.stack_at(0).staleness, lying.stack.staleness]
	check(ages[0] > 0.02 and is_equal_approx(ages[0], ages[2]), "the same in the pack and on the ground: %s" % [ages])
	near(ages[1] / ages[0], chest.state.definition.food_ages, "the chest keeps it longer", 0.02)
	var told: Array[String] = []
	game.notified.connect(func(text: String) -> void: told.append(text))
	for i in 40:
		game.world.clock.advance_minutes(600.0)
		game.larder.advance()
	equal([player.inventory.count_of(&"raw_meat"), player.inventory.count_of(&"spoiled_food"), lying.stack.item.id], [0, 2, &"spoiled_food"], "gone bad")
	check(told.any(func(text: String) -> bool: return "gone bad" in text), "and told")
