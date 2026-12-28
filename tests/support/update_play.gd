extends Node
## Development aid for tools/update_test.sh: opens the real menu or a real game, waits until
## an update was installed, photographs what the player sees and presses Reload.

var _folder: String


func _ready() -> void:
	await get_tree().process_frame
	var arguments := OS.get_cmdline_user_args()
	_folder = arguments[0]
	# Stays while the scenes change.
	get_tree().current_scene = null
	Session.store = SaveStore.new()
	match arguments[1]:
		"menu":
			await _from_menu()
		"game":
			await _from_game()
		"looks":
			await _all_looks()
			get_tree().quit()


## Every state of the card, without a push. Also in a narrow window.
func _all_looks() -> void:
	Updates.version = "9.9.9"
	Updates.headline = "Deer, wolves and five other animals live on the island, with tracks to follow and a bow to hunt them with"
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 600)]:
		get_window().size = size
		get_tree().change_scene_to_file(Session.MENU_SCENE)
		await _seconds(0.5)
		get_viewport().disable_3d = true
		var menu := get_tree().current_scene as MainMenu
		# The menu starts the real service; here only its words are wanted.
		Updates._timer.stop()
		for look: String in ["ready", "reloading", "blocked", "greeting", "settings"]:
			Updates.problem = "A new version is waiting, but this folder was changed by hand (scripts/core/game.gd)." if look == "blocked" else ""
			Updates._enter({"ready": Updates.State.READY, "settings": Updates.State.READY, "reloading": Updates.State.RELOADING}.get(look, Updates.State.WAITING))
			Updates._ready_commit = look
			Updates.changed.emit()
			if look == "greeting":
				menu._update.greet("You now play version 9.9.9.")
			elif look == "settings":
				menu._open_settings()
			await _seconds(0.5)
			await _snap("look_%d_%s" % [size.x, look])


func _from_menu() -> void:
	get_tree().change_scene_to_file(Session.MENU_SCENE)
	get_viewport().disable_3d = true
	await _wait(func() -> bool: return Updates.has_news(), 70.0)
	get_viewport().disable_3d = false
	await _seconds(0.6)
	await _snap("menu")
	var menu := get_tree().current_scene as MainMenu
	menu._open_settings()
	await _seconds(0.3)
	(menu._settings.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).scroll_vertical = 10000
	await _seconds(0.3)
	await _snap("settings")
	menu.show_menu()
	_press("Reload", menu)


func _from_game() -> void:
	# Preparing the world for its first picture takes a minute without a graphics card.
	get_viewport().disable_3d = true
	Settings.write(&"quality", Settings.Quality.LOW)
	get_tree().change_scene_to_file(Session.MENU_SCENE)
	await _wait(func() -> bool: return get_viewport().gui_get_focus_owner() != null, 30.0)
	Session.start_new(2, "Alder Valley", 1234, Session.DEFAULT_RULES)
	await _wait(func() -> bool: return get_tree().current_scene is Game and (get_tree().current_scene as Game).is_running, 60.0)
	print("update_play: %d s, the game runs" % (Time.get_ticks_msec() / 1000))
	var game := get_tree().current_scene as Game
	var ui := game.get_node("GameUI") as GameUI
	game.player.inventory.add(Session.catalogue.find(&"stick"), 7)
	await _wait(func() -> bool: return Updates.has_news(), 70.0)
	print("update_play: %d s, the update is ready" % (Time.get_ticks_msec() / 1000))
	await _seconds(0.8)
	await _snap("playing")
	ui.open(GameUI.Screen.PAUSE)
	await _seconds(0.6)
	await _snap("paused")
	print("update_play: standing at %s" % str(game.player.global_position.round()))
	_press("Reload", ui)


func _press(text: String, where: Node) -> void:
	for button: Button in where.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			print("update_play: pressing ", text)
			button.pressed.emit()
			return
	print("update_play: FAIL there is no button called ", text)
	get_tree().quit(1)


func _snap(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	print("update_play: %d s, picture %s" % [Time.get_ticks_msec() / 1000, title])
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join("update_%s.jpg" % title), 0.92)


func _seconds(amount: float) -> void:
	await get_tree().create_timer(amount, true, false, true).timeout


func _wait(condition: Callable, limit: float) -> void:
	var give_up := Time.get_ticks_msec() + int(limit * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > give_up:
			print("update_play: FAIL waited too long, the updater is in state %d" % Updates.state)
			get_tree().quit(1)
			await get_tree().process_frame
			return
		await get_tree().process_frame
