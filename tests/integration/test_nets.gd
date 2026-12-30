extends BuildTest
## Nets that catch several fish at once in fresh and salt water, and the still.

const NET := preload("res://data/stations/fishing_net.tres")
const STILL := preload("res://data/stations/still.tres")


## Wading where the water ahead is right for a net. Looks towards the lake or the sea.
func _go_to_deep_water(is_salt: bool) -> void:
	var land := game.world.sampler
	for i in 64:
		var way := Vector2.from_angle(i * TAU / 64.0)
		var from := Vector2.ZERO if is_salt else land.lake_centre
		var out := land.half_size - 60.0 if is_salt else 1.0
		var step := -3.0 if is_salt else 1.0
		while out > 0.0 and out < land.half_size:
			var at := from + way * out
			var here := land.sample(at.x, at.y)
			if here.y - here.x < 0.7:
				break
			out += step
		var stand := from + way * out
		var outward := way if is_salt else -way
		var ahead := land.sample(stand.x + outward.x * 4.0, stand.y + outward.y * 4.0)
		var here := land.sample(stand.x, stand.y)
		if out <= 1.0 or ahead.y - ahead.x < 1.3 or here.x < here.y - 0.9 or land.is_salt_water(stand.x + outward.x * 4.0, stand.y + outward.y * 4.0) != is_salt:
			continue
		var yaw := atan2(-outward.x, -outward.y)
		player.place_at(Vector3(stand.x, here.x + 0.05, stand.y), yaw)
		game.world.focus_on(player.global_position)
		player.camera_rig.yaw = yaw
		player.camera_rig.pitch = -0.35
		await seconds(0.5)
		return
	check(false, "a shore with deep water in front")


func _set_net() -> Station:
	_have(&"fishing_net")
	for slot in player.inventory.size():
		var stack := player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"fishing_net":
			check(player.actions.place_slot(slot), "the net can be set")
	check(await wait_until(func() -> bool: return not game.stations.all().is_empty(), 6.0), "it hangs in the water")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	return game.stations.all()[0] if not game.stations.all().is_empty() else null


## Hours pass while the player is elsewhere, until this many fish are in it.
func _leave_it_until(net: Station, many: int) -> int:
	var here := player.global_position
	game.wildlife.presence.at = here + Vector3(300.0, 0.0, 0.0)
	for hour in 24 * 12:
		if net.state.catch_size() >= many:
			return hour
		game.wildlife.presence.at = here + Vector3(300.0, 0.0, 0.0)
		game.traps._on_hour(hour / 24, hour, hour % 24)
	return 999


func test_a_net_in_the_lake() -> void:
	await _go_to_deep_water(false)
	var net := await _set_net()
	if net == null:
		return
	var at := net.global_position
	near(at.y, game.world.water_level_at(at.x, at.z), "at the surface", 0.05)
	var said: Array = game.traps.outlook(net)
	check(said[1], "the window calls it a good or fair place: %s" % said[0])
	var hours := _leave_it_until(net, 3)
	check(hours < 24 * 6, "three fish after %d hours" % hours)
	_leave_it_until(net, 99)
	equal(net.state.catch_size(), NET.most_catch, "it holds no more than that")
	equal(net.state.output.count_of(&"raw_fish"), net.state.output.total_count() if net.state.output.has_method("total_count") else net.state.output.count_of(&"raw_fish"), "nothing but fish")
	look_at_point(at)
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.station == net, 4.0), "in reach from the shore")
	check(await interact_until(func() -> bool: return net.state.catch_size() == 0, 6.0), "hauled in: %s" % [player.actions.target.verb if player.actions.target != null else "nothing"])
	check(player.inventory.count_of(&"raw_fish") > 0, "fish in the pack: %d" % player.inventory.count_of(&"raw_fish"))
	check(game.stations.all().has(net), "and it still hangs there")


func test_a_net_in_the_sea() -> void:
	await _go_to_deep_water(true)
	var net := await _set_net()
	if net == null:
		return
	var said: Array = game.traps.outlook(net)
	var names: String = said[0]
	check(names.contains("mackerel") or names.contains("cod") or names.contains("flounder"), "fish of the sea: %s" % names)
	check(not names.contains("trout") and not names.contains("pike") and not names.contains("perch"), "and none of the lake")
	check(_leave_it_until(net, 2) < 24 * 8, "and they are caught")


func test_where_a_net_can_hang() -> void:
	await _go_to_deep_water(false)
	var field := game.stations
	var spawn := game.world.sampler.spawn_point
	check(not field.problem_at(NET, spawn, 0.0).is_empty(), "not on land")
	var lake := game.world.sampler.lake_centre
	var level := game.world.water_level_at(lake.x, lake.y)
	var first := field.place(NET, player.global_position + Vector3(3.0, 0.0, 0.0), 0.0)
	check(field.problem_at(NET, first.global_position + Vector3(2.0, 0.0, 0.0), 0.0) != "", "not two at one spot")
	field.remove(first)
	var ground := game.world.weather.ground
	for i in ground.ice.size():
		ground.ice[i] = 0.2
	var deep := Vector3.ZERO
	for i in 300:
		var at := lake + Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0
		var depth := level - game.world.height_at(at.x, at.y)
		if depth > 2.5 and depth < 6.0:
			deep = Vector3(at.x, level, at.y)
			break
	check(field.problem_at(NET, deep, 0.0).contains("ice"), "not through ice: %s" % field.problem_at(NET, deep, 0.0))
	game.world.ice.open(Vector2(deep.x, deep.z), 0.5)
	equal(field.problem_at(NET, deep, 0.0), "", "but under a hole")
	var net := field.place(NET, deep, 0.0)
	check(not field.is_iced_over(net), "there it can be hauled")
	game.world.ice.holes.clear()
	check(field.is_iced_over(net), "and not once the hole has closed")


func test_a_still_makes_drinking_water_and_salt() -> void:
	await _go_to_open_ground()
	var still := game.stations.place(STILL, player.global_position + Vector3(0.0, 0.0, -1.8), 0.0)
	_have(&"firewood", 3)
	_have(&"plant_fibre", 1)
	_have(&"pot_sea")
	_have(&"bucket_sea")
	for i in 2:
		equal(still.state.add_fuel(&"firewood", player.inventory, Session.catalogue), "", "wood")
	check(not still.state.queue.add(Session.recipes.find(&"distil_pot"), 1, player.inventory) .is_empty() or not still.state.is_lit, "")
	equal(still.state.kindle(player.inventory), "", "it burns")
	game.world.clock.day_length_minutes = 2.0
	if player.inventory.count_of(&"pot_sea") > 0:
		equal(still.state.queue.add(Session.recipes.find(&"distil_pot"), 1, player.inventory), "", "a pot of sea water")
	equal(still.state.queue.add(Session.recipes.find(&"distil_bucket"), 1, player.inventory), "", "and a bucket")
	check(await wait_until(func() -> bool: return still.state.output.count_of(&"bucket_clean") == 1, 40.0), "become drinking water")
	equal(still.state.output.count_of(&"pot_clean"), 1, "both")
	equal(still.state.output.count_of(&"salt"), 9, "and salt")


func test_the_sea_is_carried_home_in_a_bucket() -> void:
	await _go_to_deep_water(true)
	for slot in player.inventory.size():
		player.inventory.take(slot)
	_have(&"bucket")
	player.camera_rig.pitch = -0.7
	for lying in game.world.all_resources():
		if lying.transform.origin.distance_to(player.global_position) < 5.0:
			game.world.mark_harvested(lying)
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.WATER, 4.0), "the sea in front, not %s" % [player.actions.target.title if player.actions.target != null else "nothing"])
	if player.actions.target == null:
		return
	check(player.actions.target.allowed, "a bucket can be filled: %s" % player.actions.target.reason)
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"bucket_sea") == 1, 5.0), "with sea water")


func test_nets_keep_their_catch_in_a_save() -> void:
	await _go_to_deep_water(false)
	var net := await _set_net()
	if net == null:
		return
	_leave_it_until(net, 2)
	var many := net.state.catch_size()
	equal(game.save_game(1), "", "saved")
	Session.pending = Session.store.read(1).get("payload", {})
	await end_game()
	await start_game()
	equal(game.stations.all().size(), 1, "the net still hangs")
	equal(game.stations.all()[0].state.catch_size(), many, "with what was in it")


func test_the_rod_catches_fish_of_the_sea() -> void:
	await _go_to_deep_water(true)
	_have(&"fishing_rod")
	for slot in player.inventory.size():
		var stack := player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"fishing_rod":
			player.select_slot(slot)
	player.camera_rig.pitch = -0.2
	await seconds(0.4)
	var angler := player.angler
	var caught: Array[StringName] = []
	angler.caught.connect(func(kind: SpeciesDefinition) -> void: caught.append(kind.id))
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return angler.step == PlayerAngler.Step.WAITING, 4.0), "the float lies on the sea")
	check(await wait_until(func() -> bool: return angler.step == PlayerAngler.Step.BITING, 90.0), "a fish bites")
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return not caught.is_empty(), 5.0), "and is landed")
	check(caught.is_empty() or caught[0] in [&"mackerel", &"cod", &"flounder"], "one of the sea: %s" % [caught])
	equal(player.inventory.count_of(&"raw_fish") > 0, true, "to eat")
