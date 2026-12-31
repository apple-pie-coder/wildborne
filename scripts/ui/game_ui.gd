class_name GameUI
extends CanvasLayer
## Decides which screen is open during play and who gets the input.

enum Screen { LOADING, NONE, INVENTORY, PAUSE, SETTINGS, SLOTS, DEAD, CONSOLE, CRAFTING, BUILDING, STORAGE, RESTING, ASLEEP, TRAP, MAP, CONTROLS, GARDEN, GUIDE, WATER, JOURNAL, DIFFICULTY, ANIMAL, LOOKS }

## Open while the world goes on. Opening another one of them closes the first.
const AT_HAND: Array[Screen] = [Screen.INVENTORY, Screen.CRAFTING, Screen.BUILDING, Screen.STORAGE, Screen.RESTING, Screen.TRAP, Screen.MAP, Screen.GARDEN, Screen.WATER, Screen.JOURNAL, Screen.ANIMAL]

const MOUSE_SPEED := 0.0024

@export var game: Game

var screen := Screen.LOADING

var _root := Control.new()
var _hud := Hud.new()
var _touch := TouchControls.new()
var _shade := ColorRect.new()
var _inventory := InventoryPanel.new()
var _crafting := CraftingPanel.new()
var _building := BuildPanel.new()
var _storage := StoragePanel.new()
var _rest := RestPanel.new()
var _trap := TrapPanel.new()
var _map := MapPanel.new()
var _garden := GardenPanel.new()
var _water := WaterPanel.new()
var _animal := AnimalPanel.new()
var _sleep := SleepShade.new()
## The one that is being used, or null while crafting by hand.
var _station: Station
## The one that is looked after, or whose bags are open.
var _tended: KeptAnimal
var _pause := PanelContainer.new()
var _update := UpdateCard.new()
var _settings := SettingsPanel.new()
var _difficulty := DifficultyPanel.new()
var _looks := LooksPanel.new()
var _controls := ControlsPanel.new()
var _guide := GuidePanel.new()
var _journal := JournalPanel.new()
## Where closing the controls leads to: the pause menu, or back into the game.
var _before_controls := Screen.PAUSE
var _slots := SlotsPanel.new()
var _dead := VBoxContainer.new()
var _dead_cause := WildTheme.label("", 26, WildTheme.MUTED)
var _loading := ColorRect.new()
var _loading_bar := ProgressBar.new()
var _resume: Button
var _load_last: Button
## Debug builds only, null otherwise.
var _console: CheatConsole


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.theme = WildTheme.build()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.add_child(_hud)
	_hud.visible = false
	_root.add_child(_touch)
	_touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch.visible = false
	_shade.color = Color(0.02, 0.03, 0.02, 0.55)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shade)
	_root.add_child(_inventory)
	_root.add_child(_crafting)
	for panel: Control in [_building, _storage, _map]:
		_root.add_child(panel)
	for panel: Control in [_crafting, _building, _storage, _rest, _trap, _map, _garden, _water, _journal, _animal]:
		panel.visible = false
	_map.closed.connect(func() -> void: open(Screen.NONE))
	_building.closed.connect(func() -> void: open(Screen.NONE))
	_storage.closed.connect(func() -> void: open(Screen.NONE))
	_rest.closed.connect(func() -> void: open(Screen.NONE))
	_trap.closed.connect(func() -> void: open(Screen.NONE))
	_garden.closed.connect(func() -> void: open(Screen.NONE))
	_water.closed.connect(func() -> void: open(Screen.NONE))
	_animal.closed.connect(func() -> void: open(Screen.NONE))
	_animal.bags_wanted.connect(func(shown: KeptAnimal) -> void:
		open(Screen.STORAGE)
		_storage.open_bags(shown))
	_journal.closed.connect(func() -> void: open(Screen.NONE))
	_journal.map_wanted.connect(func(place: Place) -> void:
		open(Screen.MAP)
		_map.open_at(place))
	_rest.sleep_wanted.connect(func(station: Station) -> void: game.fall_asleep(station))
	_crafting.backpack_wanted.connect(func() -> void: open(Screen.INVENTORY))
	_crafting.closed.connect(func() -> void: open(Screen.NONE))
	_inventory.crafting_wanted.connect(func() -> void: open_crafting(null))
	_inventory.closed.connect(func() -> void: open(Screen.NONE))
	_build_pause()
	for panel: Control in [_pause, _settings, _difficulty, _looks, _controls, _guide, _slots, _dead, _rest, _trap, _garden, _water, _journal, _animal]:
		var centre := ScreenCentre.new()
		centre.add_child(panel)
		_root.add_child(centre)
	_settings.closed.connect(func() -> void: open(Screen.PAUSE))
	_difficulty.closed.connect(func() -> void: open(Screen.PAUSE))
	_looks.closed.connect(_close_looks)
	_difficulty.changed.connect(func() -> void: game.change_rules(_difficulty.rules_id, _difficulty.tuning))
	_controls.closed.connect(func() -> void: open(_before_controls))
	_controls.change_wanted.connect(func() -> void:
		open(Screen.SETTINGS)
		_settings.show_page(SettingsPanel.Page.TOUCH if InputActions.by_touch else SettingsPanel.Page.KEYS))
	_guide.closed.connect(func() -> void: open(_before_controls))
	_slots.closed.connect(func() -> void: open(Screen.PAUSE))
	_slots.picked.connect(_save_to)
	_build_death()
	_root.add_child(_sleep)
	_root.move_child(_sleep, _hud.get_index())
	_console = CheatConsole.new(game)
	_console.visible = false
	_console.closed.connect(func() -> void:
		Sounds.play_flat(&"ui_back")
		open(Screen.NONE))
	_root.add_child(_console)
	_build_loading()
	game.world.build_progressed.connect(func(fraction: float) -> void: _loading_bar.value = fraction)
	game.ready_to_play.connect(_on_ready_to_play)
	game.saved.connect(func(problem: String) -> void:
		_hud.show_message("Game saved" if problem.is_empty() else "Saving failed: " + problem, 1.8 if problem.is_empty() else 6.0))
	Settings.changed.connect(_apply_scale)
	Settings.changed.connect(_follow_device)
	_apply_scale()
	open(Screen.LOADING)


func open(wanted: Screen) -> void:
	screen = wanted
	var playing := screen in AT_HAND or screen in [Screen.NONE, Screen.CONSOLE, Screen.ASLEEP]
	get_tree().paused = not playing and screen not in [Screen.LOADING, Screen.DEAD]
	_loading.visible = screen == Screen.LOADING
	_hud.visible = playing
	_shade.visible = screen not in [Screen.NONE, Screen.LOADING, Screen.CONSOLE, Screen.ASLEEP]
	_pause.visible = screen == Screen.PAUSE
	_dead.visible = screen == Screen.DEAD
	_settings.visible = false
	_difficulty.visible = false
	_looks.visible = false
	_controls.visible = false
	_guide.visible = false
	_inventory.visible = false
	_crafting.close()
	_building.visible = false
	_storage.close()
	_rest.visible = false
	_trap.visible = false
	_garden.visible = false
	_water.visible = false
	_animal.visible = false
	_journal.visible = false
	_map.close()
	_slots.visible = false
	_console.visible = false
	game.guide.see_screen(screen)
	if playing:
		_hud.set_quiet(screen in AT_HAND or screen in [Screen.ASLEEP, Screen.CONSOLE])
	game.player.reads_devices = screen == Screen.NONE
	game.player.input.clear()
	match screen:
		Screen.INVENTORY:
			_inventory.open()
		Screen.CRAFTING:
			_crafting.open(_station, _wanted_recipe())
		Screen.BUILDING:
			_building.open(_hud.uses_gamepad())
		Screen.STORAGE:
			if _station != null:
				_storage.open(_station)
		Screen.ANIMAL:
			_animal.open(_tended)
		Screen.RESTING:
			_rest.open(_station)
		Screen.TRAP:
			_trap.open(_station)
		Screen.GARDEN:
			_garden.open(_station)
		Screen.WATER:
			_water.open(_station)
		Screen.JOURNAL:
			_journal.open()
		Screen.MAP:
			_map.open()
		Screen.CONSOLE:
			_console.open(_hud.uses_gamepad())
		Screen.PAUSE:
			_resume.grab_focus.call_deferred()
		Screen.SETTINGS:
			_settings.open()
		Screen.DIFFICULTY:
			_difficulty.open(Session.rules_id, Session.tuning)
		Screen.LOOKS:
			_looks.open(game.player.looks)
		Screen.CONTROLS:
			_controls.open(_hud.uses_gamepad())
		Screen.GUIDE:
			_guide.open(_hud.uses_gamepad())
		Screen.SLOTS:
			_slots.open(SlotsPanel.Purpose.SAVE)
		Screen.DEAD:
			_load_last.disabled = not Session.store.exists(Session.slot)
	_follow_device()


## Fingers, keys or a controller: who holds the view, and whether there are buttons on the screen.
func _follow_device() -> void:
	var plays := screen == Screen.NONE
	_touch.visible = plays and TouchControls.is_wanted()
	# On the screens a finger is a mouse. In the game its own events are enough.
	Input.emulate_mouse_from_touch = not plays or int(Settings.read(&"touch")) == InputActions.Touch.OFF
	if plays:
		# The click that closed a screen must not strike in the game.
		Input.action_release(&"use_item")
	InputActions.free_mouse(plays and TouchControls.uses_mouse())
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if screen in [Screen.NONE, Screen.ASLEEP] and not TouchControls.is_wanted() else Input.MOUSE_MODE_VISIBLE


## Shows every key, and goes back to where it was opened from.
func open_controls() -> void:
	_before_controls = screen
	open(Screen.CONTROLS)


## Offers to sleep right where the player stands.
func lie_down() -> void:
	open(Screen.NONE)
	var problem := game.ground_problem()
	if not problem.is_empty():
		game.notified.emit(problem)
		return
	_station = null
	open(Screen.RESTING)


func open_guide() -> void:
	_before_controls = screen
	open(Screen.GUIDE)


## Opens the recipes for a station, or for bare hands when it is null.
func open_crafting(station: Station) -> void:
	_station = station
	open(Screen.CRAFTING)


## What the guide asks to be made next. The list opens there.
func _wanted_recipe() -> RecipeDefinition:
	if not game.guide.is_wanted():
		return null
	var step := game.guide.current_step()
	var lack := game.guide.next_lack(step)
	if not lack.is_empty():
		return lack["recipe"] as RecipeDefinition
	return game.guide.recipe_for(step["make"]) if step.has("make") else null


## Shows what a station is for: sleeping, keeping things, or making them.
func use_station(station: Station) -> void:
	_station = station
	if station.state.definition.comfort > 0.0:
		open(Screen.RESTING)
	elif not station.state.definition.catches.is_empty():
		open(Screen.TRAP)
	elif station.state.garden != null:
		open(Screen.GARDEN)
	elif station.state.definition.most_water > 0 and not station.state.definition.is_for_animals:
		open(Screen.WATER)
	elif station.state.storage != null:
		Sounds.play_at(&"chest_open", station.global_position)
		open(Screen.STORAGE)
	else:
		open(Screen.CRAFTING)


## The mallet comes into the hand by itself when there is one.
func open_building() -> void:
	if game.player.builder.take_mallet():
		var parts: Dictionary = game.guide.current_step().get("parts", {}) if game.guide.is_wanted() else {}
		if not parts.is_empty():
			game.player.builder.choose(game.buildings.find_part(parts.keys()[0]))
		open(Screen.BUILDING)
	else:
		_hud.show_message("You need a mallet to build")


func _notification(what: int) -> void:
	# Alt-tabbing away or a phone call must not leave the player to the wolves.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and (screen in AT_HAND or screen in [Screen.NONE, Screen.ASLEEP]):
		# Nobody can pause half-way between two places.
		game.traveller.end("", false)
		open(Screen.PAUSE)
		if what == NOTIFICATION_APPLICATION_PAUSED:
			# A phone may end the game at any time from now on.
			game.save_game()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		# The same as leaving through the menu. In the middle of a journey it counts from here.
		game.traveller.end("", false)
		game.save_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _input(event: InputEvent) -> void:
	# What the keyboard on the screen of a phone writes says nothing about how one plays.
	if not (event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit) and InputActions.notice(event) and _hud.is_set_up():
		_hud.follow_device(InputActions.is_gamepad(event))
		_follow_device()
	if screen != Screen.NONE:
		return
	var motion := event as InputEventMouseMotion
	if motion != null and not TouchControls.is_wanted():
		game.player.camera_rig.look(motion.relative * MOUSE_SPEED)


func _process(_delta: float) -> void:
	if _hud.is_set_up():
		_hud.give_way(_touch.is_steering())


func _unhandled_input(event: InputEvent) -> void:
	if screen == Screen.ASLEEP:
		if event.is_pressed() and not event.is_echo():
			game.sleeper.end("You get up")
			get_viewport().set_input_as_handled()
		return
	if game.traveller.is_travelling:
		if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"map"):
			game.traveller.end("You stop on the way", false)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause") or (screen != Screen.NONE and event.is_action_pressed(&"ui_cancel")):
		_go_back()
	elif event.is_action_pressed(&"cheats") and screen in [Screen.NONE, Screen.PAUSE]:
		open(Screen.CONSOLE)
	elif event.is_action_pressed(&"inventory") and (screen == Screen.NONE or screen in AT_HAND):
		open(Screen.NONE if screen == Screen.INVENTORY else Screen.INVENTORY)
	elif event.is_action_pressed(&"map") and (screen == Screen.NONE or screen in AT_HAND):
		open(Screen.NONE if screen == Screen.MAP else Screen.MAP)
	elif event.is_action_pressed(&"journal") and (screen == Screen.NONE or screen in AT_HAND):
		open(Screen.NONE if screen == Screen.JOURNAL else Screen.JOURNAL)
	elif event.is_action_pressed(&"controls") and screen in [Screen.NONE, Screen.PAUSE, Screen.CONTROLS]:
		if screen == Screen.CONTROLS:
			open(_before_controls)
		else:
			open_controls()
	elif event.is_action_pressed(&"lie_down") and screen == Screen.NONE:
		lie_down()
	elif event.is_action_pressed(&"zoom_minimap") and screen == Screen.NONE:
		MiniMap.step_range()
		_hud.mini_map.explain()
		Sounds.play_flat(&"ui_move")
	elif event.is_action_pressed(&"guide") and screen in [Screen.NONE, Screen.PAUSE, Screen.GUIDE]:
		if screen == Screen.GUIDE:
			open(_before_controls)
		else:
			open_guide()
	elif event.is_action_pressed(&"mark_place") and screen == Screen.NONE:
		game.mark_here()
	elif event.is_action_pressed(&"build_menu") and (screen == Screen.NONE or screen == Screen.BUILDING):
		if screen == Screen.BUILDING:
			open(Screen.NONE)
		else:
			open_building()
	elif event.is_action_pressed(&"crafting") and (screen == Screen.NONE or screen in AT_HAND):
		if screen == Screen.CRAFTING:
			open(Screen.NONE)
		else:
			open_crafting(null)
	elif screen == Screen.NONE:
		_handle_quick_bar(event)
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _handle_quick_bar(event: InputEvent) -> void:
	var player := game.player
	if event.is_action_pressed(&"quick_next"):
		player.select_slot(player.held_slot + 1)
	elif event.is_action_pressed(&"quick_previous"):
		player.select_slot(player.held_slot - 1)
	elif event.is_action_pressed(&"drop_item"):
		player.actions.drop_slot(player.held_slot, 1)
	else:
		for i in Player.QUICK_SLOTS:
			if event.is_action_pressed("quick_%d" % (i + 1)):
				player.select_slot(i)


func _go_back() -> void:
	match screen:
		Screen.NONE when game.player.sites.is_choosing():
			Sounds.play_flat(&"ui_back")
			game.player.sites.cancel()
		Screen.NONE:
			open(Screen.PAUSE)
		Screen.INVENTORY, Screen.CRAFTING, Screen.BUILDING, Screen.STORAGE, Screen.RESTING, Screen.TRAP, Screen.MAP, Screen.GARDEN, Screen.WATER, Screen.JOURNAL, Screen.ANIMAL, Screen.PAUSE, Screen.CONSOLE:
			Sounds.play_flat(&"ui_back")
			open(Screen.NONE)
		Screen.CONTROLS, Screen.GUIDE:
			Sounds.play_flat(&"ui_back")
			open(_before_controls)
		Screen.LOOKS:
			Sounds.play_flat(&"ui_back")
			_close_looks()
		Screen.SETTINGS when _settings.step_back():
			Sounds.play_flat(&"ui_back")
		Screen.SETTINGS, Screen.SLOTS, Screen.DIFFICULTY:
			Sounds.play_flat(&"ui_back")
			open(Screen.PAUSE)


func _close_looks() -> void:
	if _looks.has_changed():
		game.player.become(_looks.looks)
	open(Screen.PAUSE)


func _on_ready_to_play() -> void:
	_hud.setup(game)
	_touch.setup(game.player)
	_touch.tappable = _hud.tappable()
	_inventory.setup(game.player)
	_crafting.setup(game.player, game.stations)
	_building.setup(game.player)
	_storage.setup(game.player, game.stations)
	_rest.setup(game.player, game.stations, game.sleeper)
	_trap.setup(game.player, game.stations, game.traps)
	_map.setup(game)
	_garden.setup(game)
	_water.setup(game)
	_animal.setup(game)
	game.player.actions.animal_opened.connect(func(shown: KeptAnimal) -> void:
		_tended = shown
		_station = null
		open(Screen.ANIMAL))
	_journal.setup(game)
	game.places.page_read.connect(func(page: JournalPage, about: Place) -> void:
		open(Screen.JOURNAL)
		_journal.open_page(page, about))
	_guide.setup(game.guide)
	_sleep.setup(game.world.clock)
	game.journey_ended.connect(func(reason: String) -> void:
		if screen == Screen.MAP:
			open(Screen.NONE)
		_sleep.cover(false, false)
		if not reason.is_empty():
			_hud.show_message(reason, 4.0))
	game.wildlife.person_bitten.connect(func(_bite: Bite) -> void:
		# The sheet covers everything, so it has to go when something bites.
		if screen == Screen.MAP:
			open(Screen.NONE))
	game.player.actions.station_opened.connect(use_station)
	game.sleeper.began.connect(func() -> void:
		open(Screen.ASLEEP)
		_sleep.cover(true))
	game.sleeper.ended.connect(func(reason: String) -> void:
		_sleep.cover(false)
		if screen == Screen.ASLEEP:
			open(Screen.NONE)
		if not reason.is_empty():
			_hud.show_message(reason, 4.0))
	game.player.died.connect(_on_died)
	open(Screen.NONE)
	if not Session.notice.is_empty():
		_hud.show_message(Session.notice, 7.0)
		Session.notice = ""
	elif game.played_seconds < 1.0:
		_hud.show_message("The lake is close. Drink, gather and find your feet.", 6.0)


func _on_died(cause: String) -> void:
	if screen in AT_HAND or screen == Screen.ASLEEP:
		open(Screen.NONE)
	_dead_cause.text = "%s on day %d." % [cause, game.world.clock.day()]
	await get_tree().create_timer(2.2).timeout
	open(Screen.DEAD)
	_dead.modulate.a = 0.0
	create_tween().tween_property(_dead, "modulate:a", 1.0, 0.8)
	(_load_last if not _load_last.disabled else _dead.get_child(-1) as Button).grab_focus()


func _save_to(slot: int) -> void:
	var problem := game.save_game(slot)
	if problem.is_empty():
		open(Screen.NONE)
	else:
		_slots.show_problem("Saving failed: " + problem)


func _save_and_leave() -> void:
	# Leaving is always possible, but never by silently losing progress.
	var problem := game.save_game()
	if problem.is_empty():
		Session.leave()
	else:
		open(Screen.SLOTS)
		_slots.show_problem("Saving failed: " + problem)


## Saves, switches to the update and comes back to this game.
func _reload_with_update() -> void:
	var problem := game.save_game()
	if problem.is_empty():
		Updates.reload(Session.slot)
	else:
		open(Screen.SLOTS)
		_slots.show_problem("Saving failed: " + problem)


func _load_last_save() -> void:
	var problem := Session.start_saved(Session.slot)
	if not problem.is_empty():
		_dead_cause.text = "The last save cannot be opened: " + problem


func _build_pause() -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380
	_pause.add_child(column)
	column.add_child(WildTheme.heading("Paused"))
	_update.reload_wanted.connect(_reload_with_update)
	column.add_child(_update)
	_resume = WildTheme.button("Resume", func() -> void: open(Screen.NONE))
	column.add_child(_resume)
	column.add_child(WildTheme.button("Save game", func() -> void: _save_to(Session.slot)))
	column.add_child(WildTheme.button("Save in another slot", func() -> void: open(Screen.SLOTS)))
	column.add_child(WildTheme.button("Lie down", lie_down))
	column.add_child(WildTheme.button("Journal", func() -> void: open(Screen.JOURNAL)))
	column.add_child(WildTheme.button("Guide", open_guide))
	column.add_child(WildTheme.button("Controls", open_controls))
	column.add_child(WildTheme.button("Settings", func() -> void: open(Screen.SETTINGS)))
	column.add_child(WildTheme.button("Difficulty", func() -> void: open(Screen.DIFFICULTY)))
	column.add_child(WildTheme.button("Appearance", func() -> void: open(Screen.LOOKS)))
	column.add_child(WildTheme.button("Cheats", func() -> void: open(Screen.CONSOLE)))
	column.add_child(WildTheme.button("Save and return to menu", _save_and_leave))


func _build_death() -> void:
	_dead.custom_minimum_size.x = 460
	var title := WildTheme.heading("The wild has claimed you", 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dead.add_child(title)
	_dead_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dead.add_child(_dead_cause)
	_load_last = WildTheme.button("Return to the last save", _load_last_save)
	_dead.add_child(_load_last)
	_dead.add_child(WildTheme.button("Main menu", func() -> void: Session.leave()))


func _build_loading() -> void:
	_loading.color = Color("0d110d")
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_loading)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(centre)
	var column := VBoxContainer.new()
	centre.add_child(column)
	var title := WildTheme.heading(Session.world_name, 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_loading_bar.max_value = 1.0
	_loading_bar.show_percentage = false
	_loading_bar.custom_minimum_size = Vector2(420, 5)
	column.add_child(_loading_bar)
	var text := WildTheme.label("Raising mountains and planting forests", 20, WildTheme.MUTED)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)


func _apply_scale() -> void:
	get_window().content_scale_factor = Settings.read(&"hud_scale")
