extends BuildTest
## Hands touch what they work on: handles, plants, stones and every piece that is built.

## Metres that may be left between a hand and its goal.
const TOUCHES := 0.06


func test_the_hand_is_on_the_handle() -> void:
	var house := await _raise_hut()
	var door := house.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	var leaf := game.buildings.view_of(house).leaf_of(door)
	for from: Vector2 in [Vector2(0.0, 0.9), Vector2(-0.4, 1.7), Vector2(0.6, 1.3), Vector2(0.0, -0.9), Vector2(0.5, -1.6)]:
		await _stand_at_door(house, from)
		var opened := await _least_gap_to(leaf)
		check(door.is_open and opened < TOUCHES, "opening from %s: %.3f m" % [from, opened])
		await seconds(1.2)
		var closed := await _least_gap_to(leaf)
		check(not door.is_open and closed < TOUCHES, "closing it from %s: %.3f m" % [from, closed])
		await seconds(0.9)
	# Opened by somebody else towards whoever closes it.
	game.buildings.toggle_door(house, door, house.frame * Vector3(1.2, 0.0, 6.4))
	await seconds(1.3)
	await _stand_at_door(house, Vector2(0.1, -0.95))
	var gap := await _least_gap_to(leaf)
	check(not door.is_open and gap < TOUCHES, "closing a door that stands in the room: %.3f m" % gap)


func test_fingers_touch_what_they_pick() -> void:
	for id: StringName in [&"loose_stone", &"berry_bush", &"fern", &"fallen_branch"]:
		var found := nearest(id)
		for far: float in [0.7, 1.5]:
			if game.world.is_harvested(found):
				found = nearest(id)
			await stand_by(found.transform.origin, far)
			if player.actions.target == null or player.actions.target.kind != ActionTarget.Kind.RESOURCE:
				continue
			var name_ := player.actions.target.resource.definition.id
			var gap := await _gap_at_the_hit()
			check(gap < TOUCHES, "%s from %.1f m: %.3f m" % [name_, far, gap])


func test_the_pieces_of_a_campfire_are_touched() -> void:
	await _build(&"campfire_kit")


func test_the_pieces_of_a_workbench_are_touched() -> void:
	await _build(&"workbench")


func test_the_pieces_of_a_kiln_are_touched() -> void:
	await _build(&"kiln")


## Builds something and measures at every blow how far the hand is from its piece.
func _build(id: StringName) -> void:
	var at := await _go_to_open_ground()
	var recipe := Session.recipes.find(id)
	for slot in player.inventory.size():
		player.inventory.take(slot, 999)
	for need in recipe.ingredients:
		_have(need, recipe.ingredients[need])
	player.knowledge.learn([id] as Array[StringName])
	_have(&"mallet")
	if recipe.station != &"":
		_station("workbench", at + Vector3(3.0, 0.0, 3.0))
	at.y = game.world.height_at(at.x, at.z)
	player.place_at(at, 0.0)
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = -0.6
	await seconds(0.3)
	equal(player.sites.choose(recipe), "", "%s: can be built" % id)
	check(player.sites.begin(), "%s: begun: %s %s" % [id, player.sites.spot.problem if player.sites.spot != null else "", player.sites.problem_with(recipe)])
	var gaps := PackedFloat32Array()
	var low := INF
	for i in 60 * 14:
		await game.get_tree().physics_frame
		if not player.sites.is_working():
			break
		if player.animator.touch.share > 0.98:
			low = minf(low, player.animator.touch.gap)
		elif low < INF:
			gaps.append(low)
			low = INF
	var near := 0
	for gap in gaps:
		near += 1 if gap < TOUCHES else 0
	check(near >= gaps.size() * 0.6 and gaps.size() > 2 and Array(gaps).max() < 0.35, "%s: %d of %d pieces are touched: %s" % [id, near, gaps.size(), ", ".join(Array(gaps).map(func(gap: float) -> String: return "%.2f" % gap))])
	player.sites.leave()


func _stand_at_door(house: Building, from: Vector2) -> void:
	player.place_at(house.frame * Vector3(1.2 + from.x, 0.05, 4.8 + from.y), 0.0)
	_look_from(player.global_position, house.frame * Vector3(1.4, 1.0, 4.8))
	await seconds(0.4)


## Uses a door and tells how near the fist came to its handle.
func _least_gap_to(leaf: DoorLeaf) -> float:
	check(player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.DOOR, "the door is in reach")
	player.input.interact_held = true
	var least := INF
	for i in 80:
		await game.get_tree().physics_frame
		player.input.interact_held = i < 5
		for fist in player.animator.fists():
			least = minf(least, fist.distance_to(leaf.handle_from(player.global_position + Vector3.UP)))
	return least


func _gap_at_the_hit() -> float:
	player.input.interact_held = true
	var least := INF
	for i in 150:
		await game.get_tree().physics_frame
		player.input.interact_held = i < 5
		if player.animator.touch.share > 0.95:
			least = minf(least, player.animator.touch.gap)
		if i > 10 and not player.actions.is_busy():
			break
	return least
