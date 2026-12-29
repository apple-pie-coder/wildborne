class_name WaterPanel
extends PanelContainer
## A rain barrel or a well: how much is in it, and what to do with it.

signal closed

const WIDTH := 420.0

var station: Station

var _game: Game
var _player: Player
var _title := WildTheme.heading("")
var _amount := WildTheme.label("", 21)
var _bar := ProgressBar.new()
var _advice := WildTheme.label("", 19, WildTheme.MUTED)
var _drink: Button
var _fill: Button
var _remove: Button
var _back: Button


func setup(game: Game) -> void:
	_game = game
	_player = game.player
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	add_child(column)
	column.add_child(_title)
	column.add_child(_amount)
	_bar.show_percentage = false
	_bar.step = 0.0
	_bar.custom_minimum_size.y = 8
	_bar.add_theme_stylebox_override("fill", WildTheme.box(WildTheme.WATER, 3, Color.TRANSPARENT, 0))
	column.add_child(_bar)
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice.custom_minimum_size.x = WIDTH
	column.add_child(_advice)
	_drink = WildTheme.button("Drink", func() -> void:
		_player.actions.drink_from(station)
		_refresh())
	_fill = WildTheme.button("", func() -> void:
		var slot := _player.actions.vessel_for(true)
		if slot != Inventory.NO_SLOT:
			_player.actions.fill_vessel(Session.catalogue.find(_player.inventory.stack_at(slot).item.filled(true)), station)
		_refresh())
	_remove = WildTheme.button("Take it apart", func() -> void:
		if _game.stations.pack_up(station, _player):
			closed.emit())
	_back = WildTheme.button("Leave it", func() -> void: closed.emit())
	for button: Button in [_drink, _fill, _remove, _back]:
		column.add_child(button)


func open(shown: Station) -> void:
	station = shown
	visible = true
	_refresh()
	_first_choice().grab_focus()


func _process(_delta: float) -> void:
	# It fills while one looks at it.
	if visible and is_instance_valid(station) and station.state.drinks() != roundi(_bar.value):
		_refresh()


func _refresh() -> void:
	if not visible or not is_instance_valid(station):
		return
	var definition := station.state.definition
	var drinks := station.state.drinks()
	_title.text = definition.display_name
	_amount.text = "%d of %d drinks" % [drinks, definition.most_water] if drinks > 0 else "Empty"
	_bar.max_value = definition.most_water
	_bar.value = drinks
	if definition.catches_rain and _game.stations.open_sky(station) < 0.5:
		_advice.text = "No rain gets in here. Put it under the open sky."
	elif definition.catches_rain:
		_advice.text = "Fills when it rains or snows. The water is clean."
	else:
		_advice.text = "Fills by itself from the ground. The water is clean."
	var slot := _player.actions.vessel_for(true)
	var vessel := _player.inventory.stack_at(slot).item.display_name.to_lower() if slot != Inventory.NO_SLOT else ""
	_fill.text = "Fill your %s" % vessel if slot != Inventory.NO_SLOT else "Fill a bowl  ·  bring an empty one"
	_fill.disabled = slot == Inventory.NO_SLOT or drinks == 0
	_drink.disabled = drinks == 0 or _player.survival.thirst > 99.0
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and (focused as Button).disabled and is_ancestor_of(focused):
		_first_choice().grab_focus()


func _first_choice() -> Button:
	for button: Button in [_drink, _fill]:
		if not button.disabled:
			return button
	return _back
