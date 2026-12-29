extends "res://tests/support/play_shot.gd"
## Development aid: photographs the places of the island.
## SHOT=place_shot tools/photos.sh SCENE


func _first(kind: StringName) -> Place:
	for place in _game.world.places.places:
		if place.definition.id == kind:
			return place
	return null


## Stands at a spot of a place and looks the given way, 0 is into a cave.
func _stand_in(place: Place, local: Vector3, turn: float = 0.0, pitch: float = -0.08) -> void:
	var at := place.on_ground(local, _game.world) + Vector3.UP * 0.05
	_game._set_the_stage(at)
	_player.place_at(at, place.yaw() + turn)
	_player.camera_rig.yaw = place.yaw() + turn
	_player.camera_rig.pitch = pitch
	_player.camera_rig._reach = 3.6
	await _frames(8)


func _views(kind: StringName, spots: Array) -> void:
	await _start()
	var place := _first(kind)
	for i in spots.size():
		await _stand_in(place, spots[i][0], spots[i][1], spots[i][2] if spots[i].size() > 2 else -0.08)
		_game.grass.update_around(_player.global_position, true)
		await _snap("%s_%d" % [kind, i])


func _scene_den() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	await _views(&"cave_den", [[Vector3(3.0, 0, 13.0), 0.2, 0.05], [Vector3(0.3, 0, 5.0), 0.0], [Vector3(0.0, -0.4, -2.6), 0.0]])


func _scene_den_torch() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	DebugCommands.new(_game).run("give torch 1")
	_hold(&"torch")
	await _views(&"cave_den", [[Vector3(0.3, -1.3, -7.6), 0.0], [Vector3(0.4, -1.5, -10.4), PI]])


func _torch_in(kind: StringName, spots: Array) -> void:
	await _start()
	if _player.held_stack() == null or _player.held_stack().item.id != &"torch":
		DebugCommands.new(_game).run("time 10:30")
		DebugCommands.new(_game).run("give torch 1")
		_hold(&"torch")
	await _views(kind, spots)


func _scene_hall() -> void:
	await _torch_in(&"cave_hall", [[Vector3(1.8, 0, -10.0), 0.0], [Vector3(-1.4, 0, -21.5), 0.1, 0.05], [Vector3(-7.0, 0, -28.6), PI * 1.25, 0.02]])


func _scene_mine() -> void:
	await _torch_in(&"mine", [[Vector3(0.0, 0, 6.0), 0.0, 0.0], [Vector3(0.0, 0, -9.0), 0.0], [Vector3(1.0, 0, -28.4), 0.0]])


func _scene_painted() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	DebugCommands.new(_game).run("give lantern 1")
	_hold(&"lantern")
	await _views(&"cave_painted", [[Vector3(0.0, 0, 5.0), 0.0], [Vector3(0.8, 0, -19.2), 0.0, 0.05], [Vector3(1.0, 0, -20.4), 1.35, 0.02], [Vector3(0.6, 0, -20.4), -1.35, 0.02]])


func _scene_fork() -> void:
	await _torch_in(&"cave_fork", [[Vector3(-0.3, 0, -7.4), 0.0], [Vector3(6.0, 0, -18.4), -0.3]])


## Stands in front of a place, or on it, and looks towards a spot.
func _face(place: Place, from: Vector3, to: Vector3, pitch: float = -0.1) -> void:
	var way := Vector2(to.x - from.x, to.z - from.z)
	await _stand_in(place, from, atan2(-way.x, -way.y), pitch)
	_game.grass.update_around(_player.global_position, true)
	await _frames(4)


func _tour(shots: Array) -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:00")
	_ui.visible = false
	for shot: Array in shots:
		await _face(_first(shot[0]), shot[1], shot[2], shot[3] if shot.size() > 3 else -0.1)
		await _snap("tour_%s" % shot[0])


func _scene_tour_a() -> void:
	await _tour([[&"fireplace", Vector3(-3.0, 0, 4.5), Vector3(0, 0, 0), -0.22], [&"cottage", Vector3(-4.0, 0, 8.0), Vector3(0, 0, 0)], [&"hunters_hide", Vector3(2.6, 0, 4.6), Vector3(0, 0, 0), -0.15]])


func _scene_tour_b() -> void:
	await _tour([[&"stone_circle", Vector3(2.0, 0, 11.5), Vector3(0, 0, 0), -0.05], [&"camp", Vector3(3.6, 0, 1.6), Vector3(-0.2, 0, -0.8), -0.2], [&"watchtower", Vector3(7.0, 0, 11.0), Vector3(0, 0, 0), 0.16], [&"wreck", Vector3(-5.0, 0, 11.0), Vector3(0, 0, 0)], [&"cairn", Vector3(2.0, 0, 4.4), Vector3(0, 0, 0)], [&"old_kiln", Vector3(3.0, 0, 6.6), Vector3(0, 0, 0), -0.14]])


## The journal before and after somebody has been around, and what is said on the way.
func _scene_journal() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:00")
	_ui.open(GameUI.Screen.JOURNAL)
	await _frames(3)
	await _snap("journal_skills_new")
	_ui._journal.show_tab(JournalPanel.Tab.PAGES)
	await _snap("journal_pages_new")
	_ui._journal.show_tab(JournalPanel.Tab.PLACES)
	await _snap("journal_places_new")
	_ui.open(GameUI.Screen.NONE)
	var camp := _first(&"camp")
	await _face(camp, Vector3(3.6, 0, 1.6), Vector3(-0.2, 0, -0.8), -0.2)
	_game.places.look_around(_player.global_position)
	await _frames(10)
	await _snap("notice_found")
	_player.skills.practise(&"gathering", 260.0)
	_player.skills.practise(&"hunting", 80.0)
	_player.skills.practise(&"crafting", 500.0)
	var pages := _game.places.finds_at(camp).filter(func(placed: PlacedFind) -> bool: return placed.find.kind == PlaceFind.Kind.PAGE)
	_game.places.read_page(pages[0])
	await _frames(4)
	await _snap("journal_page_first")


func _scene_journal_full() -> void:
	await _start()
	for place: Place in _game.world.places.places.slice(0, 60):
		if place.definition.id not in [&"wreck", &"stone_circle"]:
			_game.places.discoveries.find_place(place)
			for placed in _game.places.finds_at(place):
				if placed.find.kind == PlaceFind.Kind.PAGE and _game.places.discoveries.read.size() < 14:
					_game.places.read_page(placed)
	await _frames(3)
	await _snap("journal_page_last")
	_ui._journal.show_tab(JournalPanel.Tab.PLACES)
	await _snap("journal_places")
	for skill in _player.skills.definitions:
		_player.skills.practise(skill.id, 90.0 * (skill.order + 1))
	_player.skills.practise(&"gathering", 5000.0)
	_ui._journal.show_tab(JournalPanel.Tab.SKILLS)
	await _snap("journal_skills")
	_ui.open(GameUI.Screen.MAP)
	await _frames(4)
	await _snap("journal_map")


func _scene_unknown() -> void:
	await _start()
	_ui.open_crafting(null)
	await _frames(3)
	await _snap("unknown_list")
	_ui._crafting._go_to(Session.recipes.find(&"lantern"))
	await _frames(3)
	await _snap("unknown_lantern")
	_ui.open(GameUI.Screen.NONE)
	var debug := DebugCommands.new(_game)
	for id in ["leather_jacket", "leather_boots", "leather_gloves", "reed_hat", "pack_basket", "lantern", "copper_axe", "clay_pot", "copper_ore", "clay", "tallow"]:
		debug.run("give %s 1" % id)
	for id: StringName in [&"leather_jacket", &"leather_boots", &"leather_gloves", &"reed_hat", &"pack_basket"]:
		for slot in _player.inventory.size():
			if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.id == id:
				_player.actions.use_slot(slot)
				break
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(3)
	await _snap("unknown_pack")


func _set_up(station: String, at: Vector3, turn: float = 0.0) -> Station:
	at.y = _game.world.height_at(at.x, at.z)
	return _game.stations.place(load("res://data/stations/%s.tres" % station) as StationDefinition, at, turn)


## New stations, deposits in the open land, and the last chapter of the guide.
func _scene_clay() -> void:
	await _start()
	DebugCommands.new(_game).run("time 18:40")
	_game.guide.follow(GuideBook.CHAPTERS.size() - 1)
	var bank := Vector3(-12.03, 8.64, -342.77)
	_game._set_the_stage(bank)
	_player.place_at(Vector3(-10.0, _game.world.height_at(-10.0, -339.0) + 0.05, -339.0), 0.0)
	await _frames(6)
	var kiln := _set_up("kiln", Vector3(-7.6, 0, -343.4), -0.4)
	_player.inventory.add(Session.catalogue.find(&"log"), 2)
	kiln.state.add_fuel(&"log", _player.inventory, Session.catalogue)
	kiln.state.light()
	_set_up("storage_jar", Vector3(-9.0, 0, -343.8))
	_player.camera_rig.yaw = 0.1
	_player.camera_rig.pitch = -0.2
	_game.grass.update_around(_player.global_position, true)
	await _frames(10)
	await _snap("clay")
	_ui.open(GameUI.Screen.JOURNAL)
	_game.notes = "Clay below the big fir, two minutes north of the lake.\n\nTake TWO torches into the forked cave.\nCopper: 3 ore + 2 charcoal"
	_ui._journal.show_tab(JournalPanel.Tab.NOTES)
	await _frames(3)
	await _snap("journal_notes")


func _scene_heights() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:00")
	var wreck := _first(&"wreck")
	_ui.visible = false
	await _face(wreck, Vector3(-7.0, 0, 8.5), Vector3(0.5, 0, 0), -0.08)
	await _snap("heights_wreck")
	await _face(wreck, Vector3(2.5, 0, 1.6), Vector3(-3, 0, -1), 0.0)
	await _snap("heights_wreck_in")
	var tower := _first(&"watchtower")
	_game._set_the_stage(tower.frame.origin)
	_player.place_at(tower.frame * Vector3(0.6, 8.5, -0.4), 0.0)
	_player.camera_rig.yaw = tower.yaw() + 0.6
	_player.camera_rig.pitch = -0.12
	await _frames(14)
	await _snap("heights_tower")


## Pictures for the documents.
func _scene_docs() -> void:
	await _start()
	_ui.visible = false
	DebugCommands.new(_game).run("time 17:40")
	await _face(_first(&"camp"), Vector3(3.6, 0, 1.6), Vector3(-0.2, 0, -0.8), -0.2)
	await _snap("docs_camp")
	DebugCommands.new(_game).run("give lantern 1")
	_hold(&"lantern")
	await _stand_in(_first(&"cave_painted"), Vector3(1.6, 0, -20.0), -0.15, 0.03)
	await _frames(6)
	await _snap("docs_painting")
