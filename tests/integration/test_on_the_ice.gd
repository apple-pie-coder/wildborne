extends BuildTest
## Frozen lakes: walking on them, breaking in, cutting holes, and what the ice does to rafts,
## nets and animals.

const NET := preload("res://data/stations/fishing_net.tres")
const RAFT := preload("res://data/stations/raft.tres")

var said: Array[String] = []


func before_each() -> void:
	await super()
	said.clear()
	game.notified.connect(func(text: String) -> void: said.append(text))
	player.actions.notified.connect(func(text: String) -> void: said.append(text))


## As much ice on still water as this, everywhere.
func _freeze(metres: float) -> void:
	var ground := game.world.weather.ground
	for i in ground.ice.size():
		ground.ice[i] = metres
	game.ice_field.rebuild(player.global_position)


## On the lake at the start, over this much water, standing on ice if it holds.
func _on_the_lake(metres: float, depth: float = 2.4) -> Vector3:
	var land := game.world.sampler
	var from := Vector2(land.spawn_point.x, land.spawn_point.z)
	var at := land.lake_centre
	for i in 400:
		var spot := from.lerp(land.lake_centre, i / 400.0)
		if game.world.water_depth(spot.x, spot.y) >= depth:
			at = spot
			break
	var level := game.world.water_level_at(at.x, at.y)
	player.place_at(Vector3(at.x, level + Ice.TOP + 0.02, at.y), 0.0)
	_freeze(metres)
	game.world.focus_on(player.global_position)
	await seconds(0.4)
	return Vector3(at.x, level, at.y)


func test_thick_ice_carries() -> void:
	var at := await _on_the_lake(0.25)
	check(player.is_on_floor(), "stands on the lake")
	near(player.global_position.y, at.y + Ice.TOP, "on top of the ice", 0.05)
	player.camera_rig.yaw = 0.0
	player.input.move = Vector2(0.0, -1.0)
	await seconds(2.5)
	player.input.move = Vector2.ZERO
	check(at.z - player.global_position.z > 3.0, "and walks across it: %.1f m" % (at.z - player.global_position.z))
	equal(player.mode, PlayerMovement.Mode.GROUND, "with dry feet")
	var here := player.global_position
	check(game.ice_field.under_feet > 0.15, "ice under the feet: %.2f m, %.2f m of water, %.2f m above it" % [game.ice_field.under_feet, game.world.water_depth(here.x, here.z), here.y - at.y])
	check(said.is_empty(), "and nothing cracks: %s" % [said])
	near(player.survival.wetness, 0.0, "dry", 0.05)


func test_thin_ice_cracks_and_breaks() -> void:
	await _on_the_lake(0.034)
	check(player.is_on_floor(), "it holds for a moment")
	check(await wait_until(func() -> bool: return said.any(func(text: String) -> bool: return text.contains("cracking")), 3.0), "a warning: %s" % [said])
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.SWIMMING, 8.0), "then it gives way")
	equal(game.world.ice.holes.size(), 1, "a hole is left")
	await seconds(1.0)
	check(player.survival.wetness > 0.8, "wet: %.2f" % player.survival.wetness)
	# Out again at the edge.
	player.input.jump = true
	await seconds(0.1)
	player.input.jump = false
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.ledge != null or player.ledge != null, 3.0), "an edge to climb out at")
	if player.ledge == null:
		player.input.interact_held = true
		await seconds(0.2)
		player.input.interact_held = false
	check(await wait_until(func() -> bool: return player.ledge == null and player.mode == PlayerMovement.Mode.GROUND, 6.0), "out of the water")


func test_heavy_loads_need_thicker_ice() -> void:
	check(Ice.needed(80.0) < Ice.needed(120.0), "a load counts")
	near(Ice.needed(320.0), Ice.needed(80.0) * 2.0, "four times the weight, twice the ice", 0.001)
	await _on_the_lake(0.052)
	await seconds(2.0)
	equal(player.mode, PlayerMovement.Mode.GROUND, "carries somebody with little on them")
	for i in 40:
		player.inventory.add(Session.catalogue.find(&"stone"), 10)
	check(player.burden_kg() > 60.0, "%.0f kg on the back" % player.burden_kg())
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.SWIMMING, 10.0), "but not with all that")


func test_a_hole_for_water_and_fish() -> void:
	var at := await _on_the_lake(0.16)
	_have(&"wooden_bowl")
	_have(&"stone_pickaxe")
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = -0.9
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.ICE, 3.0), "ice ahead")
	check(player.actions.target.title.contains("16 cm") or player.actions.target.title.contains("cm"), "that tells how thick it is: %s" % player.actions.target.title)
	check(await interact_until(func() -> bool: return not game.world.ice.holes.is_empty(), 14.0), "a hole after some blows")
	check(player.inventory.count_of(&"ice") > 0, "and blocks of ice: %d" % player.inventory.count_of(&"ice"))
	equal(player.mode, PlayerMovement.Mode.GROUND, "beside it one stands dry")
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.WATER, 3.0), "water to drink or to fill a bowl with")
	_have(&"fishing_rod")
	for slot in player.inventory.size():
		var stack := player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"fishing_rod":
			player.select_slot(slot)
	var spot: Variant = player.angler._spot_ahead()
	check(spot is Vector3, "and to fish in: %s" % [spot])
	if spot is Vector3:
		check(game.world.ice.hole_at((spot as Vector3).x, (spot as Vector3).z) != null, "right in the hole")
	check(at.y > -100.0, "")


func test_without_a_hole_no_water_and_no_fish() -> void:
	await _on_the_lake(0.2)
	for slot in player.inventory.size():
		player.inventory.take(slot)
	player.camera_rig.pitch = -0.8
	await seconds(0.5)
	check(player.actions.target == null or player.actions.target.kind != ActionTarget.Kind.WATER, "nobody drinks through ice")
	check(player.actions.target != null and not player.actions.target.allowed, "a tool is needed: %s" % [player.actions.target.reason if player.actions.target != null else "none"])
	equal(player.angler._spot_ahead(), false, "no line through it")


func test_rafts_freeze_in() -> void:
	var at := await _on_the_lake(0.0)
	var raft := game.stations.place(RAFT, at, 0.0) as Raft
	player.place_at(raft.to_global(Vector3(0.3, Raft.DECK + 0.03, 0.8)), 0.0)
	_have(&"paddle")
	await seconds(0.4)
	check(not Raft.is_iced_in(game.world, raft.global_position), "free in open water")
	_freeze(0.2)
	await seconds(0.3)
	check(Raft.is_iced_in(game.world, raft.global_position), "held by the ice")
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.task == &"paddle", 3.0), "the paddle is offered")
	equal(player.actions.target.allowed, false, "but it does not go: %s" % player.actions.target.reason)


func test_ice_is_the_same_after_loading() -> void:
	var at := await _on_the_lake(0.2)
	game.world.ice.open(Vector2(at.x + 1.6, at.z), 0.5)
	await seconds(0.2)
	equal(game.save_game(1), "", "saved")
	Session.pending = Session.store.read(1).get("payload", {})
	await end_game()
	await start_game()
	near(game.world.ice.thickness_of(at.x, at.z, at.y), 0.2 * Ice.depth_share(game.world.water_depth(at.x, at.z)), "as thick as before", 0.02)
	equal(game.world.ice.holes.size(), 1, "with its hole")
	await seconds(1.0)
	equal(player.mode, PlayerMovement.Mode.GROUND, "and it still carries")
	near(player.global_position.y, at.y + Ice.TOP, "on top of it", 0.06)


func test_no_ice_on_the_sea_and_on_rapids() -> void:
	_freeze(0.4)
	var land := game.world.sampler
	var seen := 0
	for ring: int in range(85, 130, 5):
		for i in 12:
			var at := Vector2.from_angle(i * TAU / 12.0) * ring * 24.0
			var here := land.sample(at.x, at.y)
			if here.y > here.x + 0.5 and land.is_salt_water(at.x, at.y):
				seen += 1
				equal(game.world.ice.thickness_at(at.x, at.y), 0.0, "salt water stays open")
	check(seen > 5, "looked at the sea: %d" % seen)
	equal(Ice.still_share(Ice.QUICK + 0.1), 0.0, "rapids stay open")
	equal(Ice.still_share(0.0), 1.0, "a lake does not")


func test_animals_cross_only_what_carries_them() -> void:
	var at := await _on_the_lake(0.2)
	var hare: SpeciesDefinition = game.wildlife.habitat.species[game.wildlife.habitat.index_of(&"hare")]
	var deer: SpeciesDefinition = game.wildlife.habitat.species[game.wildlife.habitat.index_of(&"deer")]
	check(game.world.ice.carries(at.x, at.z, deer.weight_kg()), "a deer walks on thick ice")
	_freeze(0.03)
	check(game.world.ice.carries(at.x, at.z, hare.weight_kg()), "a hare on thin ice as well: %.1f kg" % hare.weight_kg())
	check(not game.world.ice.carries(at.x, at.z, deer.weight_kg()), "a deer does not: %.0f kg" % deer.weight_kg())


func test_ice_can_be_wished_for() -> void:
	var commands := CheatCommands.new(game)
	check(commands.run("ice 20").contains("20 cm"), "as thick as one likes")
	var lake := game.world.sampler.lake_centre
	check(game.world.ice.thickness_at(lake.x, lake.y) > 0.1, "the lake is frozen: %.2f m" % game.world.ice.thickness_at(lake.x, lake.y))
	check(commands.run("ice 0").contains("open"), "and gone")
	equal(game.world.ice.thickness_at(lake.x, lake.y), 0.0, "no ice")
	check(commands.run("ice much").contains("Use"), "nonsense does no harm")


## Diving goes on below the ice, and only a hole leads out.
func test_below_the_ice() -> void:
	var at := await _on_the_lake(0.0, 3.0)
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.SWIMMING, 3.0), "swims in open water")
	player.diver.dive()
	player.input.sinks = true
	await seconds(1.5)
	player.input.sinks = false
	_freeze(0.2)
	player.input.jump = true
	await seconds(3.5)
	check(player.diver.is_under, "no way up through the ice")
	check(player.global_position.y + PlayerDiver.BODY_HEIGHT < at.y, "the head stays below it")
	check(player.diver.breath < 0.95, "and breath goes on running out")
	var here := player.global_position
	game.world.ice.open(Vector2(here.x, here.z), 0.6)
	check(await wait_until(func() -> bool: return not player.diver.is_under, 3.0), "a hole leads up to the air")


func test_nothing_is_set_up_on_ice() -> void:
	var at := await _on_the_lake(0.3)
	var there := at + Vector3(1.5, Ice.TOP, 0.0)
	for id: String in ["campfire", "chest", "bed", "still"]:
		equal(game.stations.problem_at(load("res://data/stations/%s.tres" % id) as StationDefinition, there), "Nothing keeps standing on ice", id)
	_freeze(0.0)
	equal(game.stations.problem_at(load("res://data/stations/campfire.tres") as StationDefinition, there), "The ground is too wet", "without ice")
