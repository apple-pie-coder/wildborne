extends GameTest


func test_a_new_game_starts_ready_to_play() -> void:
	check(player.is_on_floor(), "standing on the ground")
	check(not player.survival.is_dead, "alive")
	equal(player.held_stack().item.id, &"worn_hatchet", "hatchet in hand")
	equal(game.world.clock.day(), 1, "day one")
	near(player.global_position.y, game.world.height_at(player.global_position.x, player.global_position.z), "feet on the ground", 0.15)


func test_moving_at_each_pace() -> void:
	var covered: Dictionary[String, float] = {}
	for pace: String in ["walk", "run", "sprint"]:
		player.place_at(game.world.sampler.spawn_point + Vector3.UP * 0.1, 0.0)
		player.survival.stamina = 100.0
		await seconds(0.3)
		var start := player.global_position
		player.input.move = Vector2(0, -1)
		player.input.walk = pace == "walk"
		player.input.sprint = pace == "sprint"
		await seconds(1.5)
		covered[pace] = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
		if pace == "sprint":
			check(player.survival.stamina < 95.0, "sprinting tires")
			equal(player.animator._player.current_animation, "sprint", "sprint animation")
		player.input.clear()
	near(covered["walk"], 1.7 * 1.5, "walking distance", 0.6)
	near(covered["run"], 3.8 * 1.5, "running distance", 1.0)
	near(covered["sprint"], 6.2 * 1.5, "sprinting distance", 1.6)


func test_jump_and_crouch() -> void:
	var ground := player.global_position.y
	player.input.jump = true
	var highest := ground
	for i in 40:
		await tree.physics_frame
		highest = maxf(highest, player.global_position.y)
	near(highest - ground, 0.9, "jump height", 0.25)
	await seconds(0.6)
	check(player.is_on_floor(), "landed, and holding the button does not bounce")
	player.input.jump = false
	player.input.crouch_pressed = true
	await seconds(0.2)
	check(player.is_crouching, "crouching")
	near((player.body_shape.shape as CapsuleShape3D).height, Player.CROUCH_HEIGHT, "smaller body")
	player.input.crouch_pressed = true
	await seconds(0.2)
	check(not player.is_crouching, "standing again")


func test_falls_hurt_and_can_kill() -> void:
	player.global_position.y += 7.0
	await seconds(0.2)
	await wait_until(func() -> bool: return player.is_on_floor(), 4.0)
	var after_short := player.survival.health
	check(after_short < 100.0 and after_short > 20.0, "seven metres hurt (%d left)" % after_short)
	player.global_position.y += 40.0
	await wait_until(func() -> bool: return player.survival.is_dead, 6.0)
	check(player.survival.is_dead, "forty metres kill")
	check(not game.save_game().is_empty(), "a dead player cannot be saved")


func test_swimming_and_getting_out() -> void:
	var lake := game.world.sampler.lake_centre
	player.place_at(Vector3(lake.x, game.world.water_level_at(lake.x, lake.y) + 0.5, lake.y), 0.0)
	await seconds(2.5)
	equal(player.mode, PlayerMovement.Mode.SWIMMING, "swimming")
	near(player.global_position.y, game.world.water_level_at(player.global_position.x, player.global_position.z) - player.movement.float_depth, "head above water", 0.25)
	var before := player.survival.stamina
	player.survival.stamina = 100.0
	player.input.move = Vector2(0, -1)
	await seconds(2.0)
	check(player.survival.stamina < 100.0, "swimming tires (was %d)" % before)
	# Swim and walk to the start, which is on dry land.
	var reached := await wait_until(func() -> bool:
		look_at_point(game.world.sampler.spawn_point)
		player.survival.stamina = 100.0
		return player.mode == PlayerMovement.Mode.GROUND and game.world.water_depth(player.global_position.x, player.global_position.z) < 0.01, 90.0)
	check(reached, "walked out of the lake")


func test_trees_and_the_edge_of_the_world_are_solid() -> void:
	var fir := nearest(&"fir")
	var trunk := fir.transform.origin
	await stand_by(trunk, 2.6)
	player.input.move = Vector2(0, -1)
	var closest := 99.0
	for i in 90:
		look_at_point(trunk)
		await tree.physics_frame
		closest = minf(closest, Vector2(player.global_position.x - trunk.x, player.global_position.z - trunk.z).length())
	check(closest > 0.35, "stopped by the trunk (%.2f m)" % closest)
	check(closest < 1.2, "and did reach it (%.2f m)" % closest)
	player.place_at(Vector3(9000.0, 300.0, 0.0), 0.0)
	await seconds(0.2)
	check(absf(player.global_position.x) <= game.world.sampler.half_size, "kept inside the world")
	player.global_position = game.world.sampler.spawn_point - Vector3.UP * 20.0
	await seconds(0.3)
	check(player.global_position.y > -1.0, "brought back from below the ground")
