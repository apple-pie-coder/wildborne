class_name MainMenu
extends Control
## Continue, new game, load, settings and quit.

@export var backdrop: Texture2D

var _menu := VBoxContainer.new()
var _new_game := PanelContainer.new()
var _settings := SettingsPanel.new()
var _slots := SlotsPanel.new()
var _controls := ControlsPanel.new()
var _credits := CreditsPanel.new()
var _continue: Button
var _name := LineEdit.new()
var _seed := LineEdit.new()
var _rules := OptionButton.new()
var _rules_text := WildTheme.label("", 19, WildTheme.MUTED)
var _seasons := OptionButton.new()
var _seasons_text := WildTheme.label("", 19, WildTheme.MUTED)
var _new_slot: int = 1
var _update := UpdateCard.new()
var _problem := WildTheme.over_world(WildTheme.label("", 21, WildTheme.EMBER))


func _ready() -> void:
	theme = WildTheme.build()
	Updates.begin()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().content_scale_factor = Settings.read(&"hud_scale")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_backdrop()
	_build_menu()
	_build_new_game()
	for panel: Control in [_new_game, _settings, _slots, _controls, _credits]:
		var centre := ScreenCentre.new()
		centre.add_child(panel)
		add_child(centre)
	_settings.closed.connect(show_menu)
	_slots.closed.connect(show_menu)
	_controls.closed.connect(show_menu)
	_credits.closed.connect(show_menu)
	_slots.picked.connect(_on_slot_picked)
	show_menu()
	# Another scene can only follow once this one stands.
	_go_on_after_update.call_deferred()


## A reload brings the player back to where they were.
func _go_on_after_update() -> void:
	var slot := Updates.take_slot_to_continue()
	var news := "You now play version %s." % ProjectSettings.get_setting("application/config/version")
	if slot > 0 and Session.store.exists(slot):
		_load(slot)
		# A damaged save has something more important to say.
		if Session.notice.is_empty():
			Session.notice = "Updated. " + news
	elif Updates.was_just_updated():
		_update.greet(news)


func show_menu() -> void:
	_new_game.visible = false
	_settings.visible = false
	_slots.visible = false
	_controls.visible = false
	_credits.visible = false
	_menu.visible = true
	var latest := Session.latest_slot()
	_continue.visible = latest > 0
	_continue.text = "Continue" if latest == 0 else "Continue  ·  %s" % Session.describe(latest).get("name", "")
	(_continue if latest > 0 else _menu.get_child(1) as Button).grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _menu.visible:
		Sounds.play_flat(&"ui_back")
		show_menu()


func _build_backdrop() -> void:
	var picture := TextureRect.new()
	picture.texture = backdrop
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(picture)
	var shade := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color(0.02, 0.03, 0.025, 0.86), Color(0.02, 0.03, 0.025, 0.0)])
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.62])
	shade.texture = gradient
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)


func _build_menu() -> void:
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.offset_left = 110
	_menu.offset_right = 500
	var title := WildTheme.heading("Wildborne", 84)
	_continue = WildTheme.button("Continue", func() -> void: _load(Session.latest_slot()))
	_menu.add_child(_continue)
	_menu.add_child(WildTheme.button("New game", func() -> void: _open_slots(SlotsPanel.Purpose.NEW_GAME)))
	_menu.add_child(WildTheme.button("Load game", func() -> void: _open_slots(SlotsPanel.Purpose.LOAD)))
	_menu.add_child(WildTheme.button("Settings", _open_settings))
	_menu.add_child(WildTheme.button("Controls", _open_controls))
	_menu.add_child(WildTheme.button("Credits", _open_credits))
	if not OS.has_feature("web"):
		_menu.add_child(WildTheme.button("Quit", func() -> void: get_tree().quit()))
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu.add_child(_problem)
	add_child(title)
	# A panel needs the room.
	_menu.visibility_changed.connect(func() -> void: title.visible = _menu.visible)
	title.position = Vector2(106, 90)
	var version := WildTheme.over_world(WildTheme.label("Version %s" % ProjectSettings.get_setting("application/config/version"), 17, WildTheme.MUTED))
	add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.position += Vector2(110, -46)
	add_child(_update)
	_update.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_update.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_update.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_update.offset_right = -36
	_update.offset_bottom = -36
	_update.reload_wanted.connect(func() -> void: Updates.reload())


func _open_controls() -> void:
	_menu.visible = false
	_controls.open(not Input.get_connected_joypads().is_empty())


func _open_credits() -> void:
	_menu.visible = false
	_credits.open()


func _build_new_game() -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 520
	_new_game.add_child(column)
	column.add_child(WildTheme.heading("New game"))
	column.add_child(WildTheme.label("Name of this world", 19, WildTheme.MUTED))
	_name.max_length = 28
	_name.placeholder_text = "New World"
	column.add_child(_name)
	column.add_child(WildTheme.label("World seed", 19, WildTheme.MUTED))
	_seed.max_length = 40
	_seed.placeholder_text = "Leave empty for a surprise"
	column.add_child(_seed)
	column.add_child(WildTheme.label("Difficulty", 19, WildTheme.MUTED))
	for id in Session.rule_ids():
		_rules.add_item((load(Session.RULES_FOLDER.path_join(id + ".tres")) as SurvivalRules).difficulty_name)
	_rules.item_selected.connect(_describe_rules)
	column.add_child(_rules)
	_rules_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rules_text.custom_minimum_size = Vector2(520, 54)
	column.add_child(_rules_text)
	column.add_child(WildTheme.label("Seasons", 19, WildTheme.MUTED))
	for title: String in ["Short", "Usual", "Long"]:
		_seasons.add_item(title)
	_seasons.item_selected.connect(_describe_seasons)
	column.add_child(_seasons)
	_seasons_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_seasons_text.custom_minimum_size = Vector2(520, 28)
	column.add_child(_seasons_text)
	column.add_child(WildTheme.button("Begin", _begin))
	column.add_child(WildTheme.button("Back", show_menu))
	_rules.selected = Session.rule_ids().find(Session.DEFAULT_RULES)
	_describe_rules(_rules.selected)
	_seasons.selected = Calendar.LENGTHS.find(Calendar.USUAL_SEASON_DAYS)
	_describe_seasons(_seasons.selected)


func _describe_seasons(index: int) -> void:
	var days := Calendar.LENGTHS[index]
	_seasons_text.text = "%d days each. A year takes %d hours of play, less with sleep." % [days, roundi(days * 4.0 * WorldClock.DAY_LENGTH_MINUTES / 60.0)]


func _describe_rules(index: int) -> void:
	_rules_text.text = (load(Session.RULES_FOLDER.path_join(Session.rule_ids()[index] + ".tres")) as SurvivalRules).difficulty_description


func _open_slots(purpose: SlotsPanel.Purpose) -> void:
	_menu.visible = false
	_slots.open(purpose)


func _open_settings() -> void:
	_menu.visible = false
	_settings.open()


func _on_slot_picked(slot: int) -> void:
	if _slots.visible and _slots.purpose == SlotsPanel.Purpose.NEW_GAME:
		_new_slot = slot
		_slots.visible = false
		_new_game.visible = true
		_name.grab_focus()
	else:
		_load(slot)


func _load(slot: int) -> void:
	var problem := Session.start_saved(slot)
	if not problem.is_empty():
		show_menu()
		_problem.text = "That save cannot be opened: %s." % problem


func _begin() -> void:
	Session.start_new(_new_slot, _name.text, Session.seed_from_text(_seed.text), Session.rule_ids()[_rules.selected], Calendar.LENGTHS[_seasons.selected])
