extends BuildTest
## Below the surface: going down and up, breath, and getting hold of what is there.

const NET := preload("res://data/stations/fishing_net.tres")

var said: Array[String] = []


func before_each() -> void:
	await super()
	said.clear()
	game.notified.connect(func(text: String) -> void: said.append(text))
	player.actions.notified.connect(func(text: String) -> void: said.append(text))


## Swimming in the lake at the start, over at least this much water.
func _swim_out(depth: float = 3.0) -> void:
	var land := game.world.sampler
	var lake := land.lake_centre
	var from := Vector2(land.spawn_point.x, land.spawn_point.z)
	var at := lake
	for i in 200:
		var spot := from.lerp(lake, i / 200.0)
		if game.world.water_depth(spot.x, spot.y) >= depth:
			at = spot
			break
	player.place_at(Vector3(at.x, game.world.water_level_at(at.x, at.y) - 1.2, at.y), 0.0)
	game.world.focus_on(player.global_position)
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.SWIMMING, 3.0), "swims")
	await seconds(0.6)


func _depth() -> float:
	return game.world.water_level_around(player.global_position) - player.global_position.y


func test_down_and_up_again() -> void:
	await _swim_out()
	var eye := player.camera_rig.camera.global_position
	check(eye.y > game.world.water_level_around(eye), "looks over the water")
	player.input.crouch_pressed = true
	player.input.sinks = true
	check(await wait_until(func() -> bool: return player.diver.is_under, 1.0), "the key for crouching goes under")
	await seconds(1.6)
	check(_depth() > 1.2, "and further down: %.2f m" % _depth())
	eye = player.camera_rig.camera.global_position
	check(eye.y < game.world.water_level_around(eye), "the view is under water")
	player.input.sinks = false
	check(player.diver.breath < 1.0, "breath gets less")
	var before := player.global_position
	player.camera_rig.pitch = 0.0
	player.camera_rig.yaw = 0.0
	player.input.move = Vector2(0.0, -1.0)
	await seconds(2.0)
	player.input.move = Vector2.ZERO
	check(before.z - player.global_position.z > 1.8, "swims ahead below the surface: %.2f m" % (before.z - player.global_position.z))
	check(player.diver.is_under, "and stays there")
	player.input.jump = true
	check(await wait_until(func() -> bool: return not player.diver.is_under, 8.0), "the key for jumping goes up")
	player.input.jump = false
	await seconds(0.5)
	equal(player.mode, PlayerMovement.Mode.SWIMMING, "swims at the surface as before")
	near(_depth(), player.movement.float_depth, "as deep in the water as before", 0.2)
	check(await wait_until(func() -> bool: return player.diver.breath >= 1.0, 6.0), "and gets its breath back")


func test_nobody_goes_through_the_ground() -> void:
	await _swim_out(2.4)
	check(player.diver.dive(), "goes under")
	player.input.sinks = true
	await seconds(0.3)
	player.input.move = Vector2(0.0, -1.0)
	player.camera_rig.pitch = -1.2
	await seconds(4.0)
	var at := player.global_position
	check(player.diver.is_under, "under water")
	check(at.y > game.world.height_at(at.x, at.z) - 0.08, "above the ground by %.2f m" % (at.y - game.world.height_at(at.x, at.z)))
	var eye := player.camera_rig.camera.global_position
	check(eye.y > game.world.height_at(eye.x, eye.z), "and so is the view")


func test_who_stays_under_drowns() -> void:
	await _swim_out()
	player.diver.dive()
	player.input.sinks = true
	player.diver.breath = PlayerDiver.LOW + 0.005
	await seconds(1.0)
	check(said.any(func(text: String) -> bool: return text.contains("running out of air")), "a warning in time")
	equal(player.survival.health, 100.0, "no harm yet")
	player.diver.breath = 0.0
	await seconds(1.0)
	check(player.survival.health < 100.0, "without air it hurts: %.1f" % player.survival.health)
	player.input.sinks = false
	player.input.jump = true
	check(await wait_until(func() -> bool: return not player.diver.is_under, 6.0), "up")
	var left := player.survival.health
	await seconds(1.0)
	check(player.survival.health >= left - 0.1, "and it is over")


func test_swimming_against_the_shore_stands_up() -> void:
	await _swim_out(2.2)
	var land := game.world.sampler
	var way := Vector2(land.spawn_point.x - player.global_position.x, land.spawn_point.z - player.global_position.z).normalized()
	player.diver.dive()
	player.camera_rig.yaw = atan2(-way.x, -way.y)
	player.camera_rig.pitch = -0.1
	player.input.move = Vector2(0.0, -1.0)
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.GROUND, 25.0), "out on the beach: mode %d, depth %.2f" % [player.mode, _depth()])
	check(not player.diver.is_under, "no longer diving")
	await seconds(0.3)
	near(player.global_position.y, game.world.height_at(player.global_position.x, player.global_position.z), "with the feet on the ground", 0.12)


func test_things_that_float_are_within_reach() -> void:
	await _swim_out(2.6)
	var at := player.global_position
	game.pickups.drop_all(Session.catalogue.find(&"driftwood"), 3, at + Vector3(0.0, 0.0, -1.0))
	await seconds(0.3)
	var lying := game.pickups.near(at + Vector3.UP * 1.2, 2.6)
	check(not lying.is_empty(), "driftwood floats there")
	if lying.is_empty():
		return
	near(lying[0].global_position.y, game.world.water_level_around(at), "on the water", 0.1)
	look_at_point(lying[0].global_position)
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.PICKUP, 3.0), "in reach")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"driftwood") > 0, 4.0), "and in the pack")
	equal(player.mode, PlayerMovement.Mode.SWIMMING, "while swimming")


func test_kelp_and_oysters() -> void:
	var land := game.world.sampler
	var placer := ResourcePlacer.new(land, GameWorld.load_definitions())
	var wanted: Dictionary[StringName, Vector3] = {}
	for ring: int in range(80, 170):
		for i in 24:
			var at := Vector2.from_angle(i * TAU / 24.0 + ring) * ring * 24.0
			var here := land.sample(at.x, at.y) if land.is_inside(at.x, at.y) else Vector3.ZERO
			if here.y - here.x < 3.0 or here.y - here.x > 6.5 or wanted.size() == 2:
				continue
			for one in placer.place(Rect2(at.x - 8.0, at.y - 8.0, 16, 16)):
				if one.definition.id in [&"kelp", &"oyster_bed"] and not wanted.has(one.definition.id):
					wanted[one.definition.id] = one.transform.origin
	equal(wanted.size(), 2, "both grow in the sea")
	var gives: Dictionary[StringName, StringName] = {&"kelp": &"seaweed", &"oyster_bed": &"oysters"}
	for id: StringName in wanted:
		var at := wanted[id]
		check(land.is_salt_water(at.x, at.z), "%s in salt water" % id)
		player.diver.stop()
		player.place_at(Vector3(at.x + 0.9, game.world.water_level_at(at.x, at.z) - 1.2, at.z), 0.0)
		game.world.focus_on(player.global_position)
		check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.SWIMMING, 3.0), "swims")
		await seconds(0.4)
		player.diver.dive()
		player.input.sinks = true
		check(await wait_until(func() -> bool: return player.global_position.y < at.y + 1.0, 8.0), "down to %s" % id)
		look_at_point(at)
		player.camera_rig.pitch = -0.5
		check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.resource != null and player.actions.target.resource.definition.id == id, 3.0), "%s in reach" % id)
		if id == &"oyster_bed":
			check(not player.actions.target.allowed, "a knife is needed")
			_have(&"stone_knife")
			check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.allowed, 3.0), "with one it goes")
		check(await interact_until(func() -> bool: return player.inventory.count_of(gives[id]) > 0, 8.0), "%s gives %s" % [id, gives[id]])
		player.input.sinks = false


func test_diving_ends_with_the_water() -> void:
	await _swim_out()
	player.diver.dive()
	await seconds(1.0)
	var spawn := game.world.sampler.spawn_point
	player.place_at(Vector3(spawn.x, game.world.height_at(spawn.x, spawn.z) + 0.1, spawn.z), 0.0)
	await seconds(0.6)
	check(not player.diver.is_under, "on land nobody dives")
	equal(player.mode, PlayerMovement.Mode.GROUND, "but stands")
	near(player.global_position.y, game.world.height_at(spawn.x, spawn.z), "on the ground", 0.1)


func test_heavy_things_sink_and_can_be_fetched() -> void:
	await _swim_out(2.8)
	_have(&"stone_axe")
	_have(&"stick", 3)
	for id: StringName in [&"stone_axe", &"stick"]:
		for slot in player.inventory.size():
			var stack := player.inventory.stack_at(slot)
			if stack != null and stack.item.id == id:
				player.actions.drop_slot(slot)
				break
	check(said.any(func(text: String) -> bool: return text.contains("sinks to the bottom")), "one is told: %s" % [said])
	var axe: ItemPickup
	for lying in game.pickups.all():
		var here := lying.global_position
		if lying.stack.item.id == &"stone_axe":
			axe = lying
			near(here.y, game.world.height_at(here.x, here.z), "the axe lies on the ground", 0.15)
		elif lying.stack.item.id == &"stick":
			near(here.y, game.world.water_level_around(here), "sticks float", 0.1)
	if axe == null:
		check(false, "the axe is somewhere")
		return
	var had := player.inventory.count_of(&"stone_axe")
	player.diver.dive()
	player.input.sinks = true
	await wait_until(func() -> bool: return player.global_position.y < axe.global_position.y + 0.9, 6.0)
	look_at_point(axe.global_position)
	player.camera_rig.pitch = -0.7
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.PICKUP, 3.0), "a diver reaches it")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"stone_axe") > had, 4.0), "and has it back")


## On ice everything lies on top, until it melts.
func test_what_lies_on_ice_falls_in_when_it_melts() -> void:
	await _swim_out(2.6)
	var at := player.global_position
	var ground := game.world.weather.ground
	for i in ground.ice.size():
		ground.ice[i] = 0.2
	var level := game.world.water_level_at(at.x, at.z)
	var stone := game.pickups.drop(ItemStack.new(Session.catalogue.find(&"stone"), 2), Vector3(at.x + 2.0, level + 0.5, at.z))
	near(stone.global_position.y, level + Ice.TOP, "on the ice", 0.03)
	for i in ground.ice.size():
		ground.ice[i] = 0.0
	game.pickups.settle_on_water()
	near(stone.global_position.y, game.world.height_at(stone.global_position.x, stone.global_position.z), "at the bottom", 0.1)
