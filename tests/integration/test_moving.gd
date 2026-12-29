extends GameTest
## The body fits the ground and the things it works with.


## How the feet are drawn: the space of the skeleton only knows them without the last touch.
func _shoes() -> Array[BoneAttachment3D]:
	var skeleton := player.animator._skeleton
	var shoes: Array[BoneAttachment3D] = []
	for side: String in ["LeftToes", "RightToes"]:
		var shoe := BoneAttachment3D.new()
		skeleton.add_child(shoe)
		shoe.bone_name = side
		shoes.append(shoe)
	return shoes


## Height of the ball of a foot over the ground, 0 when it stands.
func _gap(shoe: BoneAttachment3D, ground: Callable) -> float:
	var skeleton := player.animator._skeleton
	var sole := skeleton.get_bone_global_rest(skeleton.find_bone("LeftToes")).origin.y
	return shoe.global_position.y - sole - float(ground.call(shoe.global_position))


func _slope(wanted: float) -> Vector3:
	var world := game.world
	var home := world.sampler.spawn_point
	for i in 6000:
		var at := Vector2(home.x, home.z) + Vector2.from_angle(i * 2.4) * (8.0 + i * 0.02)
		var normal := world.sampler.normal(at.x, at.y)
		if absf(normal.angle_to(Vector3.UP) - wanted) < 0.05 and world.water_depth(at.x, at.y) < 0.01:
			return Vector3(at.x, world.height_at(at.x, at.y), at.y)
	return Vector3.ZERO


func test_feet_reach_the_ground_on_a_slope() -> void:
	var spot := _slope(0.45)
	check(spot != Vector3.ZERO, "there is a slope near the start")
	var normal := game.world.sampler.normal(spot.x, spot.z)
	var up := atan2(normal.x, normal.z)
	var shoes := _shoes()
	var ground := func(at: Vector3) -> float: return game.world.height_at(at.x, at.z)
	for turn: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		player.place_at(spot + Vector3.UP * 0.05, up + turn)
		await seconds(0.8)
		for shoe in shoes:
			near(_gap(shoe, ground), 0.0, "%s, turned by %d degrees" % [shoe.bone_name, roundi(rad_to_deg(turn))], 0.06)
	var rose := absf(player.animator._feet._legs[0].offset - player.animator._feet._legs[1].offset)
	check(rose > 0.0, "the feet stand at different heights")


func test_feet_stand_on_the_boards_of_stairs() -> void:
	var frame := Transform3D(Basis.IDENTITY, player.global_position + Vector3(0, 0.3, -8.0))
	var open := Building.new(frame.origin, 0.0)
	for x in 2:
		Huts.add(open, &"foundation", x, 0, 0)
	equal(Huts.add(open, &"stairs", 0, 0, 0), "", "stairs fit")
	game.buildings.add(open)
	game.buildings.focus_on(player.global_position)
	await seconds(0.3)
	var middle := open.frame * Vector3(1.2, 0.0, 1.2)
	player.place_at(middle + Vector3.UP * 0.75, 0.0)
	await seconds(0.8)
	var shoes := _shoes()
	await seconds(0.2)
	for leg in player.animator._feet._legs:
		check(leg.normal.y > 0.99, "a foot lies flat on its board")
	var heights := shoes.map(func(shoe: BoneAttachment3D) -> float: return shoe.global_position.y - open.frame.origin.y)
	var sole := player.animator._skeleton.get_bone_global_rest(player.animator._skeleton.find_bone("LeftToes")).origin.y
	for height: float in heights:
		var steps := (height - sole) / 0.2
		near(steps, roundf(steps), "a shoe on a board, %.2f m up" % height, 0.3)


func test_a_running_jump_is_a_leap() -> void:
	player.input.jump = true
	await seconds(0.1)
	equal(player.animator._player.current_animation, "jump", "from standing")
	check(not player.animator._feet.wanted, "feet are free in the air")
	player.input.clear()
	await seconds(1.2)
	player.input.move = Vector2(0, -1)
	await seconds(1.0)
	player.input.jump = true
	await seconds(0.1)
	equal(player.animator._player.current_animation, "leap", "from a run")
	player.input.jump = false
	await wait_until(func() -> bool: return player.is_on_floor(), 2.0)
	await seconds(0.1)
	equal(player.animator._player.current_animation, "run", "and runs on")


func test_a_sleeper_lies_on_the_mat() -> void:
	game.world.clock.total_minutes = 21.0 * 60.0
	var spot := player.global_position + Vector3(1.4, 0.0, 0.3)
	spot.y = game.world.height_at(spot.x, spot.z)
	var mat := game.stations.place(load("res://data/stations/reed_mat.tres") as StationDefinition, spot, 0.7)
	await seconds(0.2)
	var hips := BoneAttachment3D.new()
	player.animator._skeleton.add_child(hips)
	hips.bone_name = "Hips"
	check(game.fall_asleep(mat), "falls asleep")
	await seconds(2.8)
	var off := (hips.global_position - mat.lying_spot()) * Vector3(1, 0, 1)
	near(off.length(), 0.0, "hips over the middle of the mat", 0.12)
	check(hips.global_position.y - spot.y < 0.35, "lying")
	var bed_end := hips.global_position
	player.input.move = Vector2(0, -1)
	game.sleeper.end("")
	await tree.physics_frame
	await tree.physics_frame
	near(hips.global_position.distance_to(bed_end), 0.0, "gets up from where they lay", 0.12)
	check(player.animator.is_rising(), "getting up")
	await seconds(1.8)
	check(not player.animator.is_rising(), "up again")
	near(player.animator.position.length(), 0.0, "back on their own feet", 0.02)


func test_a_swing_has_room() -> void:
	var rock := nearest(&"boulder")
	stand_by(rock.transform.origin, 1.5)
	player.inventory.add(Session.catalogue.find(&"stone_pickaxe"), 1)
	await seconds(0.3)
	var way := (rock.transform.origin - player.global_position) * Vector3(1, 0, 1)
	player.global_position += way.normalized() * 0.3
	await seconds(0.3)
	var before := player.global_position
	player.make_room(rock.transform.origin)
	await seconds(0.5)
	var chest := player.global_position + Vector3.UP * 0.8
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + way.normalized() * 3.0, GameLayers.SOLID))
	check(hit.is_empty() or chest.distance_to(hit["position"]) > Player.SWING_ROOM - 0.12, "far enough for the pickaxe")
	check(player.global_position.distance_to(before) < 0.9, "without walking off")
