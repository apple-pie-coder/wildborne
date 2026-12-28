class_name SmokeTest
extends Node
## Plays an exported build for a moment and reports whether it works:
##   Wildborne -- --smoke-test [picture.png]
## Uses its own save folder, so real saves are never touched.

const FLAG := "--smoke-test"
const FOLDER := "user://smoke_test"

var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(150.0, true, false, true).timeout.connect(func() -> void:
		print("smoke: FAIL took too long")
		get_tree().quit(1))
	Session.store = SaveStore.new(FOLDER)
	print("smoke: %s, %s, %s" % [OS.get_name(), RenderingServer.get_video_adapter_name(), "debug" if OS.is_debug_build() else "release"])
	await get_tree().create_timer(0.5).timeout
	_check(get_tree().current_scene is MainMenu, "the main menu opened")
	Session.start_new(1, "Smoke Test", 1234, Session.DEFAULT_RULES)
	var game := await _wait_for_game()
	if game != null:
		await _play(game)
	Session.store.delete(1)
	print("smoke: %s" % ("PASS" if _failures == 0 else "FAIL"))
	get_tree().quit(mini(_failures, 1))


func _play(game: Game) -> void:
	var player := game.player
	player.reads_devices = false
	await get_tree().create_timer(1.0).timeout
	_check(player.is_on_floor(), "the player stands on the ground")
	var began_at := player.global_position
	player.input.move = Vector2(0, -1)
	await get_tree().create_timer(1.5).timeout
	player.input.clear()
	_check(player.global_position.distance_to(began_at) > 1.0, "the player walked")
	player.inventory.add(Session.catalogue.find(&"stick"), 5)
	var picture := OS.get_cmdline_user_args()[-1]
	if picture.ends_with(".png"):
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(picture) == OK, "a picture was saved")
	_check(game.save_game().is_empty(), "the game was saved")
	var saved_at := player.global_position
	_check(Session.start_saved(1).is_empty(), "the save was read")
	await get_tree().process_frame
	await get_tree().process_frame
	game = await _wait_for_game()
	if game != null:
		_check(game.player.global_position.distance_to(saved_at) < 1.0, "the player is where they were")
		_check(game.player.inventory.count_of(&"stick") == 5, "the backpack was kept")


func _wait_for_game() -> Game:
	var give_up := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
		var game := get_tree().current_scene as Game
		if game != null and game.is_running:
			_check(true, "the world was built")
			return game
	_check(false, "the world was built")
	return null


func _check(passed: bool, what: String) -> void:
	print("smoke: %s %s" % ["ok  " if passed else "FAIL", what])
	_failures += int(not passed)
