extends BuildTest
## What makes a house a home: lights on its walls, a hearth with a chimney, a door with a
## bar, shutters, and names for chests.

## The middle of the solid west wall of the hut, on its inside, and a place to look from.
const WALL := Vector3(0.07, 1.6, 3.6)
const BEFORE_WALL := Vector3(1.5, 0.05, 3.6)


func _slot_of(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


func _hang(id: StringName, hut: Building, at: Vector3 = WALL, from: Vector3 = BEFORE_WALL) -> Station:
	_have(id)
	await _look_from(hut.frame * from, hut.frame * at)
	var before := game.stations.all().size()
	check(player.actions.use_slot(_slot_of(id)), "%s goes up: %s" % [id, player.actions.spot_for(Session.catalogue.find(id).places).problem])
	await wait_until(func() -> bool: return game.stations.all().size() > before and not player.actions.is_busy(), 3.0)
	return game.stations.all().back() if game.stations.all().size() > before else null


func _ui() -> GameUI:
	return game.get_node("GameUI") as GameUI


## On the ground before the door, not above it: whoever falls sees no door.
func _outside(hut: Building) -> Vector3:
	var at := hut.frame * Vector3(1.0, 0.0, 6.0)
	return Vector3(at.x, game.world.height_at(at.x, at.z) + 0.02, at.z)


func _press() -> void:
	player.input.interact_held = true
	await seconds(0.12)
	player.input.interact_held = false
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	await seconds(0.15)


func test_a_torch_burns_on_the_wall() -> void:
	var hut := await _raise_hut()
	var holder := await _hang(&"torch_holder", hut)
	if holder == null:
		return
	var at := hut.frame.affine_inverse() * holder.global_position
	near(at.x, 0.07, "it touches the wall", 0.02)
	check(at.y > 1.1 and at.y < 2.0, "at the height of a head (%.2f)" % at.y)
	check(holder.global_basis.z.dot(hut.frame.basis.x) > 0.98, "and stands out into the room")
	await _look_from(hut.frame * BEFORE_WALL, holder.focus_point())
	var target := player.actions.target
	check(target != null and target.station == holder and not target.allowed, "without a torch there is nothing to light: %s" % (target.reason if target != null else "no target"))
	_have(&"torch")
	player.inventory.wear(_slot_of(&"torch"), 100)
	await seconds(0.2)
	await _press()
	check(holder.state.is_lit, "one press puts the torch in, and it burns")
	near(holder.state.fuel_minutes, 400.0, "for as long as its rest gives", 2.0)
	equal(player.inventory.count_of(&"torch"), 0, "it is out of the pack")
	equal(holder.heat_at(holder.global_position), 0.0, "it gives light and no warmth")
	check(game.stations.heat_at(player.global_position, game.buildings.room_at(player.global_position)) < 0.1, "not to the room either")
	await _press()
	check(not holder.state.is_lit, "the next press puts it out")
	await _press()
	check(holder.state.is_lit, "and lights it again, without tinder")
	check(game.stations.pack_up(holder, player), "it comes off the wall while it burns")
	await seconds(0.1)
	equal(player.inventory.count_of(&"torch_holder"), 1, "the holder is back")
	check(absi(player.inventory.stack_at(_slot_of(&"torch")).durability - 200) <= 3, "and the torch with what is left of it")


func test_a_lamp_burns_tallow() -> void:
	var hut := await _raise_hut("stone_")
	var lamp := await _hang(&"clay_lamp", hut, Vector3(0.15, 1.5, 3.6))
	if lamp == null:
		return
	near((hut.frame.affine_inverse() * lamp.global_position).x, 0.15, "it hangs on the face of a stone wall", 0.02)
	_have(&"tallow", 4)
	await _look_from(hut.frame * BEFORE_WALL, lamp.focus_point())
	await _press()
	check(lamp.state.is_lit and is_equal_approx(lamp.state.fuel_minutes, 480.0) or lamp.state.fuel_minutes > 478.0, "a lump burns for eight hours")
	player.select_slot(_slot_of(&"tallow"))
	await seconds(0.2)
	await _press()
	await _press()
	check(lamp.state.fuel_minutes > 1430.0, "more goes in from the hand (%.0f)" % lamp.state.fuel_minutes)
	equal(player.inventory.count_of(&"tallow"), 1, "until it is full")
	await _press()
	check(not lamp.state.is_lit, "then a press puts it out")
	game.stations.pack_up(lamp, player)
	check(player.inventory.count_of(&"tallow") >= 3, "whole lumps come back")


func test_lights_need_solid_wall() -> void:
	var hut := await _raise_hut()
	_have(&"torch_holder", 2)
	var kind := load("res://data/stations/torch_holder.tres") as StationDefinition
	await _look_from(hut.frame * Vector3(2.0, 0.05, 1.2), hut.frame * Vector3(0.0, 1.4, 1.2))
	check(not player.actions.spot_for(kind).fits(), "not in the window")
	await _look_from(hut.frame * Vector3(1.2, 0.05, 2.6), hut.frame * Vector3(1.2, 1.3, 4.8))
	check(not player.actions.spot_for(kind).fits(), "not on the door")
	await _look_from(hut.frame * Vector3(2.4, 0.05, 2.4), hut.frame * Vector3(2.4, 0.0, 3.0))
	check(not player.actions.spot_for(kind).fits(), "not on the floor")
	var first := await _hang(&"torch_holder", hut)
	await _look_from(hut.frame * BEFORE_WALL, hut.frame * WALL)
	check(not player.actions.spot_for(kind).fits(), "not over another light")
	var wall := hut.find(BuildingPart.Layer.EDGE, Vector4i(0, 0, 1, 1))
	equal(game.stations.standing_on(hut, wall), first, "the wall knows what hangs on it")
	check(not Removal.of_part(hut, wall, Vector3.ZERO).problem(game.stations).is_empty(), "so it cannot be taken down under it")
	equal(game.stations.standing_on(hut, hut.find(BuildingPart.Layer.EDGE, Vector4i(0, 0, 0, 1))), null, "and the next wall is free")


func test_a_hearth_goes_to_the_wall_and_its_chimney_through_the_roof() -> void:
	var hut := await _raise_hut()
	_have(&"hearth")
	await _look_from(hut.frame * Vector3(2.6, 0.05, 2.0), hut.frame * Vector3(4.8, 1.0, 2.0))
	var spot := player.actions.spot_for(Session.catalogue.find(&"hearth").places)
	equal(spot.problem, "", "there is room for it")
	check(player.actions.use_slot(_slot_of(&"hearth")), "it goes up")
	await wait_until(func() -> bool: return not game.stations.all().is_empty() and not player.actions.is_busy(), 3.0)
	if game.stations.all().is_empty():
		return
	var hearth: Station = game.stations.all()[0]
	var at := hut.frame.affine_inverse() * hearth.global_position
	near(at.x, 4.8 - 0.07 - 0.46 - 0.02, "its back is at the wall", 0.03)
	check(hearth.global_basis.z.dot(hut.frame.basis.x) < -0.98, "it opens to the room")
	var over := hut.top_over(hut.frame.affine_inverse() * hearth.to_global(Vector3(0, 2.4, -0.2)))
	check(over > 2.4, "there is a roof over it (%.2f)" % over)
	check(hearth.chimney_height > over + 0.5, "and the chimney ends clear of it (%.2f)" % hearth.chimney_height)
	var before := hearth.chimney_height
	for roof in hut.parts().filter(func(part: PlacedPart) -> bool: return part.part.layer == BuildingPart.Layer.ROOF):
		game.buildings.take_down(hut, roof)
	await seconds(0.1)
	check(hearth.chimney_height < before, "without a roof it is short (%.2f)" % hearth.chimney_height)
	Huts.add(hut, &"roof", 1, 2, 1, 0, 0)
	Huts.add(hut, &"roof", 1, 2, 0, 0, 2)
	hut.changed.emit()
	game.stations._look_up()
	near(hearth.chimney_height, before, "and with one it grows again", 0.01)


func test_a_hearth_does_all_that_a_campfire_does() -> void:
	var hut := await _raise_hut()
	var hearth := _station("hearth", hut.frame * Vector3(4.2, 0.0, 2.0))
	_have(&"log", 3)
	_have(&"plant_fibre")
	_have(&"raw_meat", 2)
	equal(hearth.state.add_fuel(&"log", player.inventory, Session.catalogue), "", "wood goes in")
	hearth.state.add_fuel(&"log", player.inventory, Session.catalogue)
	check(is_equal_approx(hearth.state.fuel_minutes * 0.5, Session.catalogue.find(&"log").fuel_minutes * 1.6), "and lasts longer than in the open")
	equal(hearth.state.kindle(player.inventory), "", "it lights")
	var room := game.buildings.room_at(player.global_position)
	check(game.stations.heat_at(hut.frame * Vector3(0.4, 0.0, 0.4), room) > BuildingField.ROOM_FIRE_C * room.value(), "it warms the whole room more than a campfire")
	_ui().use_station(hearth)
	await seconds(0.2)
	equal(_ui().screen, GameUI.Screen.CRAFTING, "it opens like one")
	equal(_ui()._crafting._here(), &"campfire", "with the recipes of a campfire")
	_ui().open(GameUI.Screen.NONE)
	player.reads_devices = false
	equal(hearth.state.queue.add(Session.recipes.find(&"roasted_meat"), 2, player.inventory), "", "meat goes on it")
	equal(hearth.state.unburnt(Session.catalogue).size(), 1, "the fire has not reached the second log")
	hearth.state.put_out()
	hearth.state.queue.cancel(0)
	game.stations.pack_up(hearth, player)
	equal(player.inventory.count_of(&"log"), 2, "and comes back with the stones")


func test_a_barred_door_opens_only_from_inside() -> void:
	var hut := await _raise_hut()
	var where := Vector4i(0, 0, 2, 0)
	game.buildings.take_down(hut, hut.find(BuildingPart.Layer.DOOR, where))
	_have(&"boards", 10)
	_have(&"cord", 4)
	_have(&"stick", 4)
	await _hold_mallet()
	check(await _build_at(&"barred_door", hut.frame * Vector3(1.2, 0.05, 2.6), hut.frame * Vector3(1.2, 1.2, 4.8), where), "it goes into a doorway")
	player.select_slot(5)
	var door := hut.find(BuildingPart.Layer.DOOR, where)
	var inside := hut.frame * Vector3(1.2, 0.05, 3.6)
	var outside := _outside(hut)
	await _look_from(inside, hut.frame * Vector3(1.4, 1.0, 4.8))
	await _press()
	check(door.is_open, "it opens")
	await seconds(1.2)
	await _press()
	check(not door.is_open and door.is_barred, "shut from inside, the bar falls")
	await seconds(1.2)
	var refused := {}
	player.actions.notified.connect(func(text: String) -> void: refused["text"] = text)
	await _look_from(outside, hut.frame * Vector3(1.4, 1.0, 4.8))
	var seen := player.actions.target
	check(seen != null and not seen.allowed, "from outside it cannot be opened: %s, stands at %s" % [seen.verb + " " + seen.title if seen != null else "nothing", hut.frame.affine_inverse() * player.global_position])
	await _press()
	check(not door.is_open and door.is_barred, "however one pulls")
	check(String(refused.get("text", "")).contains("barred"), "and the game says why: %s" % refused)
	check(not game.buildings.force_door(hut, door, outside), "nothing breaks it open")
	# Kept in a save.
	game.save_game()
	await end_game()
	Session.adopt(1, Session.store.read(1)["payload"])
	await start_game()
	hut = game.buildings.buildings[0]
	door = hut.find(BuildingPart.Layer.DOOR, where)
	check(door.is_barred, "it is still barred after loading")
	await _look_from(hut.frame * Vector3(1.2, 0.05, 3.6), hut.frame * Vector3(1.4, 1.0, 4.8))
	await _press()
	check(door.is_open and not door.is_barred, "from inside it opens")
	await seconds(1.2)
	await _look_from(_outside(hut), hut.frame * Vector3(1.4, 1.0, 4.8))
	await _press()
	check(not door.is_open and not door.is_barred, "shut from outside, there is no bar")


func test_shutters_close_a_window() -> void:
	var hut := await _raise_hut()
	_have(&"boards", 10)
	_have(&"cord", 6)
	var where := Vector4i(0, 0, 0, 1)
	await _hold_mallet()
	player.builder.choose(game.buildings.find_part(&"shutters"))
	check(not hut.problem_with(PlacedPart.new(game.buildings.find_part(&"shutters"), Vector4i(0, 0, 1, 1))).is_empty(), "not on a wall without a window")
	check(not hut.problem_with(PlacedPart.new(game.buildings.find_part(&"door"), where)).is_empty(), "and no door in a window")
	var before := game.buildings.room_at(player.global_position).closed
	check(await _build_at(&"shutters", hut.frame * Vector3(2.0, 0.05, 1.2), hut.frame * Vector3(0.0, 1.4, 1.2), where), "they go before the window")
	player.select_slot(5)
	var shutters := hut.find(BuildingPart.Layer.DOOR, where)
	if shutters == null:
		return
	var after := game.buildings.room_at(player.global_position).closed
	check(after > before + 0.02, "shut, they close the room better (%.2f, %.2f before)" % [after, before])
	await _look_from(hut.frame * Vector3(1.2, 0.05, 1.2), hut.frame * Vector3(0.0, 1.4, 1.2))
	await _press()
	check(shutters.is_open, "one press opens them")
	near(game.buildings.room_at(player.global_position).closed, before, "then the wind comes in again")
	await seconds(1.2)
	var leaf := game.buildings.view_of(hut).leaf_of(shutters) as ShutterLeaves
	check(leaf != null, "two leaves hang there")
	for side in 2:
		var box := leaf._body.get_child(side) as CollisionShape3D
		var at := hut.frame.affine_inverse() * box.global_position
		check(at.x < -0.07 and at.x > -0.25 and absf(at.z - 1.2) > 0.5, "leaf %d lies outside, flat on the wall beside the window (%s)" % [side, at])
	game.buildings.toggle_door(hut, shutters, hut.frame * Vector3(-2.0, 0.0, 1.2))
	check(not shutters.is_open, "they can be shut from outside")
	game.buildings.toggle_door(hut, shutters, hut.frame * Vector3(-2.0, 0.0, 1.2))
	check(BuildingField.leaf_side(shutters) == -1.0 and shutters.swing == 1, "and never swing inwards")


func test_chests_have_names() -> void:
	var chest := _station("chest", player.global_position + Vector3(0, 0, -1.2))
	_ui().use_station(chest)
	await seconds(0.2)
	var panel: StoragePanel = _ui()._storage
	equal(panel._title.text, "Chest", "a new one is called what it is")
	panel._begin_naming()
	check(panel.is_naming(), "the name can be typed")
	panel._rename.text = "  Meat and fish for the long winter nights  "
	panel._rename.text_submitted.emit(panel._rename.text)
	check(not panel.is_naming(), "and is kept")
	equal(chest.title(), "Meat and fish for the", "without spaces around it and not too long")
	equal(panel._title.text, chest.title(), "the window shows it")
	panel._begin_naming()
	panel._rename.text = "Meat"
	_ui().open(GameUI.Screen.NONE)
	equal(chest.title(), "Meat", "closing the window keeps what was typed")
	game.save_game()
	await end_game()
	Session.adopt(1, Session.store.read(1)["payload"])
	await start_game()
	equal(game.stations.all()[0].title(), "Meat", "and a save knows it")
	game.stations.all()[0].state.label = ""
	equal(game.stations.all()[0].title(), "Chest", "an empty name brings the old one back")


func test_the_guide_follows_the_work_on_the_house() -> void:
	var hut := await _raise_hut()
	var guide := game.guide
	await _hang(&"torch_holder", hut)
	_have(&"stone_axe")
	player.inventory.wear(_slot_of(&"stone_axe"), 50)
	_have(&"stone")
	_have(&"cord")
	check(player.actions.mend_slot(_slot_of(&"stone_axe")), "an axe is mended")
	var chest := _station("chest", hut.frame * Vector3(3.6, 0.0, 0.8))
	chest.state.label = "Wood"
	check(await wait_until(func() -> bool: return guide.finished.has(&"mend") and guide.finished.has(&"wall_light") and guide.finished.has(&"label"), 5.0), "the guide ticks off the axe, the light and the name: %s" % [guide.finished.keys()])
	check(not guide.finished.has(&"hearth"), "but not what is still to do")


func test_home_is_the_same_after_loading() -> void:
	var hut := await _raise_hut()
	var holder := await _hang(&"torch_holder", hut)
	_have(&"torch")
	holder.state.feed(player.inventory, _slot_of(&"torch"))
	var hearth := _station("hearth", hut.frame * Vector3(4.2, 0.0, 2.0))
	var filter := _station("sand_filter", hut.frame * Vector3(1.0, 0.0, 0.8))
	filter.state.pour_raw(5)
	filter.state.advance(1.0, 0.0, 15.0, 24.0)
	var before := [holder.global_position, holder.state.fuel_minutes, hearth.chimney_height, filter.state.raw_water, filter.state.water]
	game.save_game()
	await end_game()
	Session.adopt(1, Session.store.read(1)["payload"])
	await start_game()
	var found := {}
	for station in game.stations.all():
		found[station.state.definition.id] = station
	equal(found.size(), 3, "all three are there")
	check((found[&"torch_holder"] as Station).global_position.distance_to(before[0]) < 0.01, "the light hangs where it was")
	check(found[&"torch_holder"].state.is_lit and absf(found[&"torch_holder"].state.fuel_minutes - before[1]) < 3.0, "and still burns")
	near(found[&"hearth"].chimney_height, before[2], "the chimney is as high as before", 0.01)
	near(found[&"sand_filter"].state.raw_water + found[&"sand_filter"].state.water, before[3] + before[4], "no water was lost", 0.01)
	check(found[&"sand_filter"].state.water >= before[4], "what was clean is clean")
