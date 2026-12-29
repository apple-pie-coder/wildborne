extends Node
## Development aid: lives on an island for many days, much faster than real time and without a
## picture. Each day goes somewhere else, walks, crafts, builds, meets animals, opens every
## screen, sleeps and saves. Every few days the game is left and loaded again, which has to
## bring back the same things. Reports memory at that moment, so that a leak shows as growth.
##   tools/wb godot --headless --fixed-fps 60 res://tests/support/long_play.tscn -- SEED DAYS

const DAYS_PER_VISIT := 4
## Growth from the second visit to the last that still counts as none: seen land and lasting changes add up.
const MOST_GROWTH_MB := 60
const LANDS: PackedStringArray = ["forest", "grassland", "wetland", "mountains", "snow"]

var _game: Game
var _dice := RandomNumberGenerator.new()
var _failures: int = 0
var _deaths: int = 0
var _walked: float = 0.0
var _frames: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Scenes come and go, this one stays.
	await get_tree().process_frame
	get_tree().current_scene = null
	var arguments := OS.get_cmdline_user_args()
	var seed_ := int(arguments[0])
	var days := int(arguments[1])
	_dice.seed = seed_
	Session.store = SaveStore.new("user://long_play_%d" % OS.get_process_id())
	Session.start_new(1, "Long play", seed_, Session.DEFAULT_RULES, 10)
	await _wait_for_game()
	var began := Time.get_ticks_msec()
	var memory: Array[int] = []
	var saved := 0
	for day in days:
		await _live_a_day(day)
		if _game.player.survival.is_dead:
			_deaths += 1
			print("LONG day %d: %s. On from the last save" % [day + 1, _game.player.survival.cause_of_death])
			await _pass(120)
			await _load_again()
			continue
		var problem := _game.save_game()
		_check(problem.is_empty(), "day %d is saved: %s" % [day, problem])
		saved += 1
		if saved % DAYS_PER_VISIT == 0:
			await _leave_and_return()
			memory.append(OS.get_static_memory_usage() >> 20)
			print("LONG day %d, %.1f km walked: %d MB, %d objects, %d nodes, %d without a parent, save %d KB" % [day + 1, _walked / 1000.0, memory[-1],
					Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), _save_size() / 1024])
	if memory.size() > 2:
		_check(memory[-1] - memory[1] < MOST_GROWTH_MB, "memory grew by %d MB" % (memory[-1] - memory[1]))
	Session.store.delete(1)
	print("LONG %s: seed %d, %d days, %d deaths, %.1f hours of play in %.0f s" % ["PASS" if _failures == 0 else "FAIL", seed_, days, _deaths, _frames / 216000.0, (Time.get_ticks_msec() - began) / 1000.0])
	get_tree().quit(mini(_failures, 1))


func _live_a_day(day: int) -> void:
	var console := CheatCommands.new(_game)
	var player := _game.player
	console.run("heal")
	console.run("empty")
	console.run("find " + LANDS[_dice.randi() % LANDS.size()])
	await _settle()
	# A closed screen gives the controls back to the keyboard, and nobody sits at it.
	player.reads_devices = false
	var set_out := _walked
	for i in 12:
		player.camera_rig.yaw = _dice.randf() * TAU
		player.input.move = Vector2(0, -1)
		player.input.sprint = _dice.randf() < 0.4
		for stretch in 8:
			var from := player.global_position
			await _pass(45)
			var length := from.distance_to(player.global_position)
			_walked += length
			# Blocked by a rock, a slope or a tree: try another way.
			if length < 1.0:
				player.camera_rig.yaw += _dice.randf_range(0.8, 2.4)
		player.input.clear()
		if _dice.randf() < 0.3:
			console.run("bring %s 2" % ["deer", "wolf", "boar", "hare"][_dice.randi() % 4])
	_check(player.survival.is_dead or _walked - set_out > 30.0, "day %d: got only %.0f m far" % [day, _walked - set_out])
	if player.survival.is_dead:
		return
	_check(is_finite(player.global_position.y) and player.global_position.y > _game.world.height_at(player.global_position.x, player.global_position.z) - 2.0, "day %d: still on the ground" % day)
	console.run("heal")
	# Work.
	for thing in ["stick 12", "plant_fibre 12", "log 2", "stone 6", "berries 3"]:
		console.run("give " + thing)
	for recipe: StringName in [&"cord", &"cord", &"torch"]:
		if Session.recipes.find(recipe) != null:
			player.crafting.add(Session.recipes.find(recipe), 1, player.inventory)
	if _game.world.water_depth_around(player.global_position) < 0.05:
		console.run("fire")
		if day % 3 == 0:
			console.run("build " + ["hut", "stone_hut"][_dice.randi() % 2])
	var ui := _game.get_node("GameUI") as GameUI
	for screen: GameUI.Screen in [GameUI.Screen.INVENTORY, GameUI.Screen.MAP, GameUI.Screen.JOURNAL, GameUI.Screen.GUIDE, GameUI.Screen.CONTROLS, GameUI.Screen.PAUSE, GameUI.Screen.SETTINGS]:
		ui.open(screen)
		await _pass(8)
		ui.open(GameUI.Screen.NONE)
		await _pass(4)
	ui.open_crafting(null)
	await _pass(30)
	ui.open(GameUI.Screen.NONE)
	console.run("weather " + ["rain", "storm", "fog", "clear", "off"][_dice.randi() % 5])
	await _pass(600)
	console.run("heal")
	console.run("set rest 20")
	if _game.sleeper.begin(1.0):
		var most := 20000
		while _game.sleeper.is_asleep and most > 0:
			await _pass(10)
			most -= 10
		_check(most > 0, "day %d: woke up again" % day)
	else:
		_game.world.clock.advance_minutes(720.0)
	await _pass(120)


func _leave_and_return() -> void:
	var before := _what_there_is()
	await _load_again()
	var after := _what_there_is()
	for key: String in before:
		_check(before[key] == after[key], "%s before %s and after loading %s" % [key, before[key], after[key]])


func _load_again() -> void:
	_game = null
	Session.leave()
	await _pass(30)
	_check(get_tree().current_scene is MainMenu, "back in the menu")
	var problem := Session.start_saved(1)
	_check(problem.is_empty() and Session.notice.is_empty(), "loaded again: %s %s" % [problem, Session.notice])
	await _pass(3)
	await _wait_for_game()
	await _settle()


func _what_there_is() -> Dictionary:
	var things: PackedStringArray = []
	for slot in _game.player.inventory.size():
		var stack := _game.player.inventory.stack_at(slot)
		if stack != null:
			things.append("%d %s" % [stack.count, stack.item.id])
	return {"day": _game.world.clock.day(), "pack": ", ".join(things), "houses": _game.buildings.buildings.map(func(house: Building) -> int: return house.size()),
			"stations": _game.stations.all().size(), "place": (_game.player.global_position * Vector3(1, 0, 1)).snapped(Vector3.ONE * 2.0)}


func _wait_for_game() -> void:
	var give_up := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
		_game = get_tree().current_scene as Game
		if _game != null and _game.is_running:
			_game.player.reads_devices = false
			return
	_check(false, "a game began")
	get_tree().quit(1)


func _settle() -> void:
	var give_up := Time.get_ticks_msec() + 20000
	while not _game.world.is_settled() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	await _pass(60)


func _pass(frames: int) -> void:
	_frames += frames
	for i in frames:
		await get_tree().process_frame


func _save_size() -> int:
	var most := 0
	for name_ in DirAccess.get_files_at(ProjectSettings.globalize_path("user://long_play_%d" % OS.get_process_id())):
		most = maxi(most, FileAccess.get_file_as_bytes("user://long_play_%d/%s" % [OS.get_process_id(), name_]).size())
	return most


func _check(passed: bool, what: String) -> void:
	if not passed:
		_failures += 1
		print("LONG FAIL ", what)
