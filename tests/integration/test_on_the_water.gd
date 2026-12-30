extends BuildTest
## Rafts: launching, paddling, mooring, climbing out of the water and what happens to all of
## that on loading.

const RAFT := preload("res://data/stations/raft.tres")

var said: Array[String] = []


func before_each() -> void:
	await super()
	said.clear()
	game.notified.connect(func(text: String) -> void: said.append(text))
	player.actions.notified.connect(func(text: String) -> void: said.append(text))


func _slot(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


## A raft launched by the player from the shore of the lake.
func _launch() -> Raft:
	await _go_to_the_lake()
	await seconds(0.4)
	_have(&"raft")
	var slot := _slot(&"raft")
	player.select_slot(slot)
	check(player.actions.place_slot(slot), "it goes into the water: %s" % player.actions.spot_for(RAFT).problem)
	await wait_until(func() -> bool: return not game.stations.rafts().is_empty(), 4.0)
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	return game.stations.rafts()[0] if not game.stations.rafts().is_empty() else null


## One out on the lake, with the player on it.
func _afloat() -> Raft:
	var lake := game.world.sampler.lake_centre
	var at := Vector3(lake.x, game.world.water_level_at(lake.x, lake.y), lake.y)
	game.world.focus_on(at)
	var raft := game.stations.place(RAFT, at, 0.0) as Raft
	player.place_at(raft.to_global(Vector3(0.3, Raft.DECK + 0.03, 0.8)), 0.0)
	await seconds(0.4)
	return raft


func _task(which: StringName) -> bool:
	return await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.task == which, 3.0)


func _press() -> void:
	player.input.interact_held = true
	await seconds(0.1)
	player.input.interact_held = false
	await seconds(0.1)


## Whether there is water under all of it.
func _is_afloat(raft: Raft) -> bool:
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var at := raft.to_global(Vector3(x * Raft.SIZE.x * 0.5, 0.0, z * Raft.SIZE.y * 0.5))
			if game.world.water_level_at(at.x, at.z) - game.world.height_at(at.x, at.z) < Raft.DRAUGHT - 0.03:
				return false
	return true


func test_launched_from_the_shore_and_boarded() -> void:
	var raft := await _launch()
	if raft == null:
		return
	equal(player.inventory.count_of(&"raft"), 0, "out of the pack")
	check(_is_afloat(raft), "water under all of it")
	near(raft.global_position.y, game.world.water_level_at(raft.global_position.x, raft.global_position.z), "at the height of the water", 0.03)
	look_at_point(raft.nearest_to(player.global_position))
	check(await _task(&"board"), "one can climb aboard: %s" % [player.actions.target.verb if player.actions.target != null else "no target"])
	await _press()
	check(await wait_until(func() -> bool: return raft.carries(player.global_position) and player.ledge == null, 3.0), "on the deck")
	await seconds(0.4)
	check(player.is_on_floor(), "stands")
	near(raft.to_local(player.global_position).y, Raft.DECK, "on the boards", 0.06)
	player.camera_rig.yaw = raft.rotation.y
	check(await _task(&"paddle"), "and could paddle, looking ahead")
	equal([player.actions.target.allowed, player.actions.target.reason], [false, "you need a paddle"], "with a paddle")
	await _press()
	check(not player.sailor.is_steering(), "not without one")


func test_paddles_ahead_turns_and_stops() -> void:
	var raft := await _afloat()
	_have(&"paddle")
	check(await _task(&"paddle"), "on the deck")
	check(await wait_until(func() -> bool: return player.actions.target.allowed, 2.0), "and a paddle in the pack")
	await _press()
	check(player.sailor.is_steering(), "has the paddle")
	check(await _task(&"put_away"), "and could put it away")
	var from := raft.global_position
	player.input.move = Vector2(0.0, -1.0)
	await seconds(4.0)
	var way := raft.global_position - from
	check(way.dot(-raft.global_basis.z) > 5.0, "ahead by %.1f m" % way.length())
	near(player.sailor.speed, PlayerSailor.PACE, "at its pace", 0.4)
	near(player.global_position.distance_to(raft.to_global(Raft.PLACE)), 0.0, "and the player with it", 0.02)
	var course := raft.rotation.y
	player.input.move = Vector2(-1.0, 0.0)
	await seconds(2.0)
	check(angle_difference(course, raft.rotation.y) > 0.6, "to the left by %.2f" % angle_difference(course, raft.rotation.y))
	near(player.facing(), raft.rotation.y, "looks ahead", 0.05)
	player.input.move = Vector2.ZERO
	await seconds(5.0)
	check(absf(player.sailor.speed) < 0.3, "the water stops it")
	await _press()
	check(not player.sailor.is_steering(), "the paddle is put away")
	from = raft.global_position
	await seconds(1.0)
	near(raft.global_position.distance_to(from), 0.0, "and it lies still", 0.001)
	check(player.is_on_floor() and raft.carries(player.global_position), "still on the deck")
	# One can walk about on it, and off it.
	player.camera_rig.yaw = raft.rotation.y
	player.input.move = Vector2(0.0, 1.0)
	await seconds(1.6)
	player.input.move = Vector2.ZERO
	check(not raft.carries(player.global_position), "walks off the end")


func test_a_shore_stops_it_wherever_it_goes() -> void:
	var raft := await _afloat()
	_have(&"paddle")
	check(player.sailor.take_paddle(raft), "paddling")
	var bumps: Array[Vector3] = []
	player.sailor.bumped.connect(func(at: Vector3) -> void: bumps.append(at))
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var far := 0.0
	var from := raft.global_position
	for i in 26:
		player.input.move = Vector2(random.randf_range(-0.4, 0.4) if i > 6 else 0.0, -1.0)
		player.input.sprint = true
		player.survival.stamina = 100.0
		await seconds(2.0)
		far = maxf(far, raft.global_position.distance_to(from))
		if not _is_afloat(raft):
			check(false, "aground at %s" % raft.global_position)
			return
		if not player.sailor.is_steering():
			check(false, "fell off")
			return
	check(far > 15.0, "got around, %.0f m" % far)
	check(not bumps.is_empty(), "and ran into the shore")
	var ground := game.world.height_at(player.global_position.x, player.global_position.z)
	check(player.global_position.y > ground, "never below the ground")


func test_out_of_the_water_onto_the_raft() -> void:
	var raft := await _afloat()
	player.place_at(raft.to_global(Vector3(2.0, -1.2, 0.4)), raft.rotation.y + PI * 0.5)
	await seconds(1.5)
	equal(player.mode, PlayerMovement.Mode.SWIMMING, "swims")
	look_at_point(raft.global_position)
	check(await _task(&"board"), "beside the raft")
	await _press()
	check(player.ledge != null, "pulls up")
	check(await wait_until(func() -> bool: return player.ledge == null, 3.0), "in a second")
	await seconds(0.4)
	check(player.is_on_floor() and raft.carries(player.global_position), "stands on the deck at %s" % raft.to_local(player.global_position))
	equal(player.mode, PlayerMovement.Mode.GROUND, "on foot")
	# The jump button does the same.
	player.place_at(raft.to_global(Vector3(2.0, -1.2, 0.4)), raft.rotation.y + PI * 0.5)
	await seconds(1.5)
	look_at_point(raft.global_position)
	player.input.jump = true
	await seconds(0.2)
	player.input.jump = false
	check(await wait_until(func() -> bool: return raft.carries(player.global_position) and player.ledge == null, 3.0), "by jumping")


func test_no_paddling_through_a_jetty() -> void:
	var raft := await _afloat()
	var ahead := raft.to_global(Vector3(0.0, 0.42, -8.0))
	var jetty := Building.new(ahead - Vector3(1.2, 0.0, 1.2), 0.0)
	equal(Huts.add(jetty, &"jetty", 0, 0, 0), "", "a piece of a jetty")
	game.buildings.add(jetty)
	game.buildings.focus_on(ahead)
	_have(&"paddle")
	check(player.sailor.take_paddle(raft), "paddling")
	player.input.move = Vector2(0.0, -1.0)
	await seconds(8.0)
	player.input.move = Vector2.ZERO
	var gap := jetty.frame.affine_inverse() * raft.global_position
	check(absf(gap.x - 1.2) > 1.2 or absf(gap.z - 1.2) > 1.2 + Raft.SIZE.y * 0.4, "did not go under it: %s" % gap)
	check(player.sailor.is_steering(), "still on board")
	# Beside it the raft is tied up as soon as the paddle is away.
	said.clear()
	player.sailor.stop()
	await seconds(0.2)
	check(said.any(func(text: String) -> bool: return "jetty" in text), "tied up: %s" % [said])
	check(game.stations.tie_up(raft), "there is a post in reach")


func test_the_chest_and_packing_up() -> void:
	var raft := await _afloat()
	check(raft.state.storage != null, "has a chest")
	raft.state.storage.add(Session.catalogue.find(&"stone"), 3)
	player.place_at(raft.to_global(Vector3(0.0, Raft.DECK + 0.03, 0.4)), 0.0)
	look_at_point(raft.focus_point())
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.station == raft and player.actions.target.task == &"", 3.0), "the crate is in reach")
	equal(player.actions.target.verb, "Open", "and opens")
	equal(raft.state.kept_by(), "Empty it first", "a full one stays")
	raft.state.storage.remove(&"stone", 3)
	check(not player.builder._take_away(raft), "nor one with somebody on it")
	check(said.any(func(text: String) -> bool: return "ashore" in text), "says why: %s" % [said])
	await _go_to_the_lake()
	game.stations.remove(raft)
	raft = await _launch()
	if raft == null:
		return
	look_at_point(raft.nearest_to(player.global_position))
	await seconds(0.3)
	check(player.builder._take_away(raft), "from the shore")
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"log") == 8, 4.0), "its trunks are back in the pack")
	equal(player.inventory.count_of(&"raft"), 0, "and no raft fits in there")
	check(game.stations.rafts().is_empty(), "and off the water")


func test_saved_in_the_middle_of_the_lake() -> void:
	var raft := await _afloat()
	_have(&"paddle")
	raft.state.storage.add(Session.catalogue.find(&"stone"), 5)
	check(player.sailor.take_paddle(raft), "paddling")
	player.input.move = Vector2(0.4, -1.0)
	await seconds(3.0)
	var at := raft.global_position
	var course := raft.rotation.y
	check(game.is_safe_to_save(), "one may save here")
	equal(game.save_game(1), "", "saved")
	await end_game()
	Session.adopt(1, Session.store.read(1)["payload"])
	await start_game()
	await seconds(0.5)
	equal(game.stations.rafts().size(), 1, "one raft")
	raft = game.stations.rafts()[0]
	near(raft.global_position.distance_to(at), 0.0, "where it was", 0.15)
	near(angle_difference(raft.rotation.y, course), 0.0, "on the same course", 0.05)
	equal(raft.state.storage.count_of(&"stone"), 5, "with what was in it")
	check(raft.carries(player.global_position), "and the player on it at %s" % raft.to_local(player.global_position))
	check(player.is_on_floor(), "standing")
	equal(game.ground_problem(), "", "one could lie down there")


func test_what_is_dropped_goes_overboard() -> void:
	var raft := await _afloat()
	_have(&"stone", 2)
	player.actions.drop_slot(_slot(&"stone"))
	await seconds(0.5)
	var lying := game.pickups.all().filter(func(pickup: ItemPickup) -> bool: return pickup.stack.item.id == &"stone")
	equal(lying.size(), 1, "one thing lies there")
	if not lying.is_empty():
		check(not raft.carries((lying[0] as ItemPickup).global_position), "beside the raft")


func test_steering_leaves_the_hands_nothing_else() -> void:
	var raft := await _afloat()
	_have(&"paddle")
	_have(&"spear")
	player.select_slot(_slot(&"spear"))
	check(player.sailor.take_paddle(raft), "paddling")
	check(not player.can_work(), "no work")
	player.input.use_held = true
	await seconds(0.4)
	player.input.use_held = false
	equal(player.weapons.step, PlayerWeapons.Step.READY, "no throwing")
	equal(player.animator.pose.style, WeaponPose.Style.PADDLE, "both hands on the paddle")
	player.survival.damage(500.0, "a test")
	await seconds(0.3)
	check(not player.sailor.is_steering(), "the dead do not paddle")
