extends BuildTest
## Life in a house: a shut door is a wall, the floor carries, and that stays so whatever
## happened to the house before.


## Runs at the door from both sides, straight, slanting and jumping. How often somebody got through.
func _breaches(house: Building, seconds_: float = 0.6) -> int:
	var count := 0
	for from: float in [1.3, -1.3]:
		for offset: float in [-0.3, 0.1]:
			for slant: float in [0.0, 0.5]:
				for jumps: bool in [false, true]:
					var start := house.frame * Vector3(1.2 + offset - slant * 0.6 * signf(from), 0.05, 4.8 + from)
					if from > 0.0:
						start.y = game.world.height_at(start.x, start.z) + 0.05
					var ahead := house.frame.basis * Vector3(slant, 0.0, -signf(from)).normalized()
					player.place_at(start, 0.0)
					player.camera_rig.yaw = atan2(-ahead.x, -ahead.z)
					player.survival.stamina = 100.0
					player.input.move = Vector2(0, -1)
					player.input.sprint = true
					for i in int(seconds_ * 60.0):
						player.input.jump = jumps and i % 30 > 15
						await tree.physics_frame
					player.input.clear()
					var end := house.frame.affine_inverse() * player.global_position
					if (end.z - 4.8) * from < 0.0 and end.x > -0.2 and end.x < 5.0:
						count += 1
	return count


## The deepest that the feet get below the floor on a walk through the house.
func _deepest(house: Building) -> float:
	var lowest := INF
	for start: Vector3 in [Vector3(1.2, 0.05, 1.2), Vector3(3.6, 0.05, 1.2), Vector3(1.2, 0.05, 3.6), Vector3(3.6, 0.05, 3.6)]:
		player.place_at(house.frame * start, 0.0)
		for k in 4:
			player.camera_rig.yaw = k * 1.3
			player.input.move = Vector2(0, -1)
			for i in 25:
				await tree.physics_frame
				lowest = minf(lowest, player.global_position.y - house.frame.origin.y)
	player.input.clear()
	return lowest


func _is_whole(house: Building, when: String) -> void:
	var door := house.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	check(door != null and not door.is_open, "%s: the door is shut" % when)
	equal(await _breaches(house), 0, "%s: nobody gets through the shut door" % when)
	var depth := await _deepest(house)
	check(depth > -0.02, "%s: the floor carries, deepest %.2f" % [when, depth])


func test_a_timber_house_holds_in_every_situation() -> void:
	await _live_in("")


func test_a_stone_house_holds_in_every_situation() -> void:
	await _live_in("stone_")


func _live_in(kind: String) -> void:
	for once in 1:
		var house := await _raise_hut(kind)
		await _is_whole(house, kind + "new")
		var door := house.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
		for side: float in [1.5, -1.5]:
			player.place_at(house.frame * Vector3(1.2, 0.05, 4.8 + side), 0.0)
			game.buildings.toggle_door(house, door, player.global_position)
			await seconds(1.2)
			game.buildings.toggle_door(house, door, player.global_position)
			await seconds(1.2)
		await _is_whole(house, kind + "opened and shut")
		# Far away and back.
		var home := player.global_position
		player.place_at(home + Vector3(90.0, 0.0, 0.0), 0.0)
		game._set_the_stage(player.global_position)
		await seconds(0.6)
		player.place_at(home, 0.0)
		game._set_the_stage(home)
		await seconds(0.6)
		await _is_whole(house, kind + "after a walk")
		var roof := house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.ROOF)[0] as PlacedPart
		game.buildings.take_down(house, roof)
		await seconds(0.2)
		await _is_whole(house, kind + "with a piece of the roof gone")
		equal(game.save_game(), "", "saved")
		await end_game()
		equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "read")
		await start_game()
		house = game.buildings.buildings[0]
		await _is_whole(house, kind + "after loading")
		game.buildings.load_data([])


func _look(x: float, z: float, pitch: float = 0.0) -> void:
	player.camera_rig.yaw = atan2(-x, -z)
	player.camera_rig.pitch = pitch


## Where the view is, in the house's own directions.
func _view_in(house: Building) -> Vector3:
	return house.frame.affine_inverse() * player.camera_rig.camera.global_position


## Read from something that hangs on the bone, for the engine takes back what was turned
## after the animation as soon as it is drawn.
func _body_turn(bone: String) -> float:
	var skeleton := player.animator.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hung := skeleton.get_node_or_null("Test" + bone) as BoneAttachment3D
	if hung == null:
		hung = BoneAttachment3D.new()
		hung.name = "Test" + bone
		hung.bone_name = bone
		skeleton.add_child(hung)
		await seconds(0.1)
	return atan2(hung.global_transform.basis.z.x, hung.global_transform.basis.z.z)


func test_the_view_goes_to_the_eyes_in_a_house() -> void:
	var house := await _raise_hut()
	_look(0.0, 1.0)
	check(await wait_until(player.camera_rig.is_own_view, 2.0), "seen through one's own eyes")
	await seconds(0.8)
	var eyes := player.camera_rig.camera.global_position - player.global_position
	check(eyes.y > 1.5 and eyes.y < 1.8 and Vector2(eyes.x, eyes.z).length() < 0.35, "from the height of the eyes: %s" % eyes)
	check(player.animator.visible, "the own body is there")
	player.input.crouch_pressed = true
	await seconds(0.8)
	check(player.camera_rig.camera.global_position.y - player.global_position.y < 1.25, "lower when crouching")
	player.input.crouch_pressed = true
	await seconds(0.5)
	# Out and in again.
	player.place_at(house.frame * Vector3(1.2, 0.3, 8.5), 0.0)
	await seconds(1.0)
	check(not player.camera_rig.is_own_view(), "from behind out in the open")
	check(_view_in(house).distance_to(house.frame.affine_inverse() * player.global_position) > 2.0, "and with some distance")
	player.place_at(house.frame * Vector3(3.6, 0.05, 1.2), 0.0)
	player.camera_rig.goes_inside = false
	await seconds(1.0)
	check(not player.camera_rig.is_own_view(), "or from behind when that is wished")


func test_the_view_never_leaves_the_house() -> void:
	for kind: String in ["", "stone_"]:
		var house := await _raise_hut(kind)
		for own: bool in [true, false]:
			player.camera_rig.goes_inside = own
			var outside := 0
			var furthest := Vector3.ZERO
			for spot: Vector2 in [Vector2(2.4, 2.4), Vector2(0.1, 0.1), Vector2(4.7, 0.1), Vector2(0.1, 4.7), Vector2(4.7, 4.7), Vector2(2.4, 0.1), Vector2(1.2, 4.7)]:
				player.place_at(house.frame * Vector3(clampf(spot.x, 0.45, 4.35), 0.05, clampf(spot.y, 0.45, 4.35)), 0.0)
				# Pressed into the corner while looking all around.
				for k in 12:
					var out := (Vector3(spot.x, 0.0, spot.y) - Vector3(2.4, 0.0, 2.4)).normalized()
					player.camera_rig.yaw = k * TAU / 12.0
					player.camera_rig.pitch = [-1.2, 0.0, 0.8][k % 3]
					var wish := Basis(Vector3.UP, player.camera_rig.yaw).inverse() * (house.frame.basis * out)
					player.input.move = Vector2(wish.x, wish.z)
					for i in 8:
						await tree.physics_frame
						await tree.process_frame
						var at := _view_in(house)
						if at.x < 0.02 or at.x > 4.78 or at.z < 0.02 or at.z > 4.78 or at.y < 0.05:
							outside += 1
							furthest = at
			player.input.clear()
			equal(outside, 0, "%shouse, %s: the view stays inside, else at %s" % [kind, "own eyes" if own else "from behind", furthest])
		game.buildings.load_data([])


func test_the_shoulders_turn_before_the_feet() -> void:
	await _raise_hut()
	_look(0.0, 1.0)
	await wait_until(player.camera_rig.is_own_view, 2.0)
	await seconds(1.5)
	var hips := await _body_turn("Hips")
	var chest := await _body_turn("UpperChest")
	player.camera_rig.yaw += 0.7
	await seconds(1.0)
	var moved := angle_difference(chest, await _body_turn("UpperChest"))
	check(moved > 0.3 and moved < 0.7, "the shoulders go with the look: %.2f" % moved)
	var stepped := angle_difference(hips, await _body_turn("Hips"))
	check(absf(stepped) < 0.12, "the feet stay: %.2f" % stepped)
	player.camera_rig.yaw += 0.9
	await seconds(1.5)
	moved = angle_difference(hips, await _body_turn("Hips"))
	check(moved > 1.2, "further round the feet come along: %.2f" % moved)
	# Backwards and sideways without turning round.
	var look := player.camera_rig.yaw
	player.input.move = Vector2(0.0, 1.0)
	await seconds(0.5)
	check(player.animator.is_backing, "walks backwards")
	check(absf(angle_difference(look, player.animator.rotation.y)) < 0.4, "and goes on looking ahead")
	player.input.clear()


func test_a_door_swings_away_and_falls_shut() -> void:
	var house := await _raise_hut()
	var door := house.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	var leaf := game.buildings.view_of(house).leaf_of(door)
	var mesh := leaf.get_child(0) as MeshInstance3D
	for side: float in [-1.0, 1.0]:
		var title := "from inside" if side < 0.0 else "from outside"
		player.place_at(house.frame * Vector3(1.2, 0.05, 4.8 + side * 0.9), 0.0)
		_look(0.0, -side, -0.2)
		await seconds(0.4)
		var target := player.actions.target
		check(target != null and target.kind == ActionTarget.Kind.DOOR, "%s: the door is in reach" % title)
		player.input.interact_held = true
		await seconds(0.12)
		check(door.is_open and absf(mesh.rotation.y) < 0.02, "%s: first the hand goes to the handle" % title)
		player.input.interact_held = false
		await seconds(0.45)
		check(absf(mesh.rotation.y) > 0.1 and absf(mesh.rotation.y) < DoorLeaf.ANGLE - 0.1, "%s: then it swings: %.2f" % [title, mesh.rotation.y])
		await seconds(0.8)
		near(absf(mesh.rotation.y), DoorLeaf.ANGLE, "%s: until it stands open" % title, 0.01)
		var edge := house.frame.affine_inverse() * (mesh.global_transform * Vector3(0.95, 1.0, 0.0))
		check((edge.z - 4.8) * side < -0.5, "%s: away from whoever opens it: %s" % [title, edge])
		player.input.interact_held = true
		await seconds(0.12)
		player.input.interact_held = false
		check(not door.is_open and not leaf.is_queued_for_deletion(), "%s: and shut again" % title)
		await seconds(1.0)
		near(mesh.rotation.y, 0.0, "%s: it stands in its frame" % title, 0.01)
		check(not leaf.is_moving(), "%s: at rest" % title)


## Whoever stands where the door comes round makes room for it.
func test_a_closing_door_does_not_go_through_anybody() -> void:
	var house := await _raise_hut()
	var door := house.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	# Opened from outside, so that it stands in the room.
	game.buildings.toggle_door(house, door, house.frame * Vector3(1.2, 0.0, 6.0))
	await seconds(1.3)
	player.place_at(house.frame * Vector3(1.0, 0.05, 4.05), 0.0)
	_look(0.0, 1.0, -0.2)
	await seconds(0.4)
	var target := player.actions.target
	check(target != null and target.kind == ActionTarget.Kind.DOOR, "the door is in reach")
	player.input.interact_held = true
	await seconds(0.12)
	player.input.interact_held = false
	await seconds(1.0)
	check(not door.is_open, "it is shut")
	var at := house.frame.affine_inverse() * player.global_position
	check(at.z < 3.85, "a step back: %s" % at)
