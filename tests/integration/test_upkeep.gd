extends BuildTest
## Keeping things going: mending tools, salt from the sea, water through sand, and grass
## that gives way to whatever stands on it.


func _slot_of(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


func _ui() -> GameUI:
	return game.get_node("GameUI") as GameUI


func test_a_tool_is_mended_in_the_pack() -> void:
	await _go_to_open_ground()
	var axe := Session.catalogue.find(&"stone_axe")
	player.inventory.add(axe, 1, 20)
	var slot := _slot_of(&"stone_axe")
	var ui := _ui()
	ui.open(GameUI.Screen.INVENTORY)
	ui._inventory._on_chosen(slot)
	check(ui._inventory._mend.disabled, "without stone and cord it cannot be mended")
	equal(player.actions.mending_problem(slot), "You need 1 stone", "and the pack says what is missing")
	_have(&"stone", 2)
	_have(&"cord", 2)
	ui._inventory._on_chosen(slot)
	check(not ui._inventory._mend.disabled, "now it can")
	var mended: Array[StringName] = []
	player.actions.mended.connect(func(item: ItemDefinition) -> void: mended.append(item.id))
	ui._inventory._mend.pressed.emit()
	check(await wait_until(func() -> bool: return not mended.is_empty(), 4.0), "it is mended by hand")
	equal(player.inventory.stack_at(slot).durability, 20 + ceili((axe.max_durability - 20) * 0.5), "by half of what was gone")
	equal(player.inventory.count_of(&"stone"), 1, "one stone went into it")
	equal(player.inventory.count_of(&"cord"), 1, "and one cord")
	var bench := _station("workbench", player.global_position + Vector3(1.6, 0.0, 0.0))
	check(bench != null and player.actions.is_at_bench(), "beside a workbench")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 2.0)
	check(player.actions.mend_slot(slot), "it is mended again")
	check(await wait_until(func() -> bool: return mended.size() == 2, 4.0), "done")
	equal(player.inventory.stack_at(slot).durability, axe.max_durability, "as good as new")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 2.0)
	check(not player.actions.mend_slot(slot), "a new one needs no mending")
	ui.open(GameUI.Screen.NONE)


func test_a_worn_tool_warns_before_it_breaks() -> void:
	var tree := nearest(&"fir")
	if tree == null:
		check(false, "there is a fir")
		return
	await stand_by(tree.transform.origin, 1.5)
	for slot in player.inventory.size():
		player.inventory.take(slot, 99)
	var axe := Session.catalogue.find(&"stone_axe")
	var limit := floori(axe.max_durability * Inventory.NEARLY_BROKEN)
	player.inventory.add(axe, 1, limit + 2)
	player.select_slot(_slot_of(&"stone_axe"))
	var said: Array[String] = []
	player.actions.notified.connect(func(text: String) -> void: said.append(text))
	await interact_until(func() -> bool: return player.inventory.stack_at(0) != null and player.inventory.stack_at(0).durability <= limit - 2, 14.0)
	var warnings := said.filter(func(text: String) -> bool: return text.contains("will not last much longer"))
	equal(warnings.size(), 1, "one warning, not one with every blow: %s" % [said])


func test_the_sea_fills_a_pot_for_salt() -> void:
	var sampler := game.world.sampler
	var start := sampler.spawn_point
	var shore := Vector3.INF
	for k in 24:
		var way := Vector2.from_angle(k * TAU / 24.0)
		for step in 1200:
			var at := Vector2(start.x, start.z) + way * step * 4.0
			if not sampler.is_salt_water(at.x, at.y) or game.world.water_depth(at.x, at.y) < 0.3:
				continue
			# Back to where one can stand dry.
			while game.world.water_depth(at.x, at.y) > 0.01:
				at -= way * 0.25
			var ahead := at + way
			if sampler.is_salt_water(ahead.x, ahead.y) and game.world.water_depth(ahead.x, ahead.y) > 0.05 and sampler.normal(at.x, at.y).y > 0.7:
				shore = Vector3(at.x, game.world.height_at(at.x, at.y), at.y)
				player.place_at(shore + Vector3.UP * 0.03, 0.0)
				player.camera_rig.yaw = atan2(-way.x, -way.y)
				player.camera_rig.pitch = -0.35
			break
		if shore != Vector3.INF:
			break
	if shore == Vector3.INF:
		check(false, "the island has a beach")
		return
	game.world.focus_on(player.global_position)
	await seconds(0.8)
	var target := player.actions.target
	check(target != null and target.kind == ActionTarget.Kind.WATER and not target.allowed, "the sea is no drink: %s" % (target.title if target != null else "no target"))
	_have(&"clay_pot")
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.fills != null, 2.0), "a clay pot can be filled")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"pot_sea") == 1, 4.0), "with sea water")
	equal(player.inventory.count_of(&"clay_pot"), 0, "it is the same pot")


func test_lake_water_comes_clean_out_of_a_filter() -> void:
	var at := await _go_to_open_ground()
	var filter := _station("sand_filter", at + Vector3(0.0, 0.0, -1.6))
	var ui := _ui()
	ui.use_station(filter)
	check(ui._water._pour.visible and ui._water._pour.disabled, "without water there is nothing to pour")
	_have(&"pot_raw")
	ui._water._refresh()
	check(not ui._water._pour.disabled, "a pot of lake water can go in")
	ui._water._pour.pressed.emit()
	await wait_until(func() -> bool: return filter.state.raw_water > 0.0 and not player.actions.is_busy(), 3.0)
	check(filter.state.raw_water > 0.0, "it is in the sand")
	equal(player.inventory.count_of(&"pot_raw"), 0, "the pot is empty")
	equal(player.inventory.count_of(&"clay_pot"), 1, "and kept")
	equal(filter.state.drinks(), 0, "nothing came through yet")
	var poured := roundi(filter.state.raw_water)
	filter.state.advance(1.0, 0.0, 15.0, filter.state.definition.drips_minutes * poured + 1.0)
	equal(filter.state.drinks(), poured, "in time all of it does")
	check(await wait_until(func() -> bool: return not ui._water._fill.disabled, 1.0), "the window follows")
	ui._water._fill.pressed.emit()
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"pot_clean") == 1, 4.0), "and fills the pot again, clean this time")
	ui.open(GameUI.Screen.NONE)


func test_grass_gives_way_to_what_stands_there() -> void:
	var at := await _go_to_open_ground() + Vector3(0.0, 0.0, -2.0)
	var spot := Vector2(at.x, at.z)
	check(not game.world.cover.covers(spot), "grass may grow")
	var fire := _station("campfire", at)
	check(game.world.cover.covers(spot), "not in a fire")
	check(not game.world.cover.covers(spot + Vector2(1.5, 0.0)), "but beside it")
	check(game.stations.pack_up(fire, player), "the fire is taken away")
	check(not game.world.cover.covers(spot), "and grass comes back")


func test_a_spear_warns_before_it_breaks_too() -> void:
	var spear := Session.catalogue.find(&"spear")
	check(not spear.mends_with.is_empty(), "a spear can be mended")
	var said: Array[String] = []
	player.actions.notified.connect(func(text: String) -> void: said.append(text))
	player.inventory.add(spear, 1, floori(spear.max_durability * Inventory.NEARLY_BROKEN) + 1)
	for i in 3:
		player.inventory.wear_factor = 1.0
		player.inventory.wear_tool(_slot_of(&"spear"), 1)
	equal(said.size(), 1, "once, not with every thrust: %s" % [said])
