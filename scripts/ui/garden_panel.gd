class_name GardenPanel
extends PanelContainer
## A garden bed: what grows in it, how it is doing, and what can be done for it.

signal closed

const WIDTH := 480.0

var station: Station

var _player: Player
var _game: Game
var _title := WildTheme.heading("", 34)
var _state := WildTheme.label("", 21)
var _advice := WildTheme.label("", 19, WildTheme.EMBER)
var _bars: Dictionary[StringName, ProgressBar] = {}
var _bar_rows: Dictionary[StringName, Control] = {}
var _sow_title := WildTheme.label("Sow", 18, WildTheme.EMBER, WildTheme.BOLD_FONT)
var _seeds := VBoxContainer.new()
var _no_seeds := WildTheme.label("You have nothing to sow. Seeds turn up when you dig a new bed, and berries can be planted too.", 19, WildTheme.MUTED)
var _water: Button
var _feed: Button
var _clear: Button
var _remove: Button
var _back: Button
## Growth in the next day and night.
var _per_day: float = 0.0
var _problem := WildTheme.label("", 19, WildTheme.DANGER)


func setup(game: Game) -> void:
	_game = game
	_player = game.player
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	add_child(column)
	column.add_child(_title)
	for text: Label in [_state, _advice, _no_seeds, _problem]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = WIDTH
	column.add_child(_state)
	column.add_child(_advice)
	for bar: Array in [[&"growth", "Growth", WildTheme.MOSS], [&"water", "Water", WildTheme.WATER], [&"soil", "Rich soil", Color("a5794f")]]:
		column.add_child(_make_bar(bar[0], bar[1], bar[2]))
	column.add_child(_sow_title)
	_seeds.add_theme_constant_override("separation", 8)
	column.add_child(_seeds)
	column.add_child(_no_seeds)
	_water = WildTheme.button("", func() -> void: _do(_player.actions.water(station), &"drink"))
	_feed = WildTheme.button("", func() -> void: _do(_player.actions.feed(station), &"place"))
	_clear = WildTheme.button("Clear the bed", func() -> void:
		station.state.garden.clear()
		_do("", &"place"))
	_remove = WildTheme.button("Give up this bed", func() -> void:
		if _game.stations.pack_up(station, _player):
			closed.emit())
	_back = WildTheme.button("Leave it", func() -> void: closed.emit())
	for button: Button in [_water, _feed, _clear, _remove, _back]:
		column.add_child(button)
	column.add_child(_problem)
	_player.inventory.changed.connect(func() -> void: _refresh())


func open(shown: Station) -> void:
	station = shown
	visible = true
	_problem.text = ""
	_refresh()
	_first_choice().grab_focus()


func _process(_delta: float) -> void:
	# Water and growth move on while the screen is open.
	if visible and is_instance_valid(station):
		_show_state()


func _refresh() -> void:
	if not visible or not is_instance_valid(station) or station.state.garden == null:
		return
	var garden := station.state.garden
	for child in _seeds.get_children():
		_seeds.remove_child(child)
		child.queue_free()
	for crop in CropDefinition.all():
		var item := Session.catalogue.find(crop.seed_item)
		var have := _player.inventory.count_of(crop.seed_item)
		if have <= 0:
			continue
		var button := WildTheme.button("%s  ·  %d of %d" % [crop.display_name, crop.seeds_needed, have], func() -> void: _do(_player.actions.sow(station, crop), &"place"))
		button.icon = item.icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 34)
		button.disabled = have < crop.seeds_needed
		_seeds.add_child(button)
	_per_day = 0.0
	for i in 8:
		_per_day += garden.pace(_game.world.weather.air_c_at(_game.world.weather.warmth_of(station.global_position), _game.world.clock.total_minutes + i * 180.0)) / 8.0
	_sow_title.visible = garden.is_empty()
	_seeds.visible = garden.is_empty() and _seeds.get_child_count() > 0
	_no_seeds.visible = garden.is_empty() and _seeds.get_child_count() == 0
	_clear.visible = not garden.is_empty()
	_clear.text = "Clear the bed" if garden.is_dead() else "Pull it all out"
	_remove.disabled = not garden.is_empty()
	_remove.text = "Give up this bed" if garden.is_empty() else "Give up this bed: clear it first"
	var times := 0
	var compost := 0
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null:
			times += maxi(stack.durability, stack.count) if stack.item.waters > 0.0 else 0
			compost += stack.count if stack.item.is_compost else 0
	_water.text = "Water it  ·  %s" % ("enough for once" if times == 1 else "enough for %d times" % times) if times > 0 else "Water it  ·  bring a bowl or a bucket of water"
	_water.disabled = times == 0
	_feed.text = "Spread compost  ·  %d" % compost
	_feed.visible = compost > 0
	_show_state()


func _show_state() -> void:
	var garden := station.state.garden
	var words := garden.describe(_game.world.weather.air_c(station.global_position), _per_day)
	_title.text = station.title()
	_state.text = words[0]
	_advice.text = words[1]
	_advice.visible = not words[1].is_empty()
	_advice.add_theme_color_override("font_color", WildTheme.shown(WildTheme.MUTED if words[1].begins_with("About") else WildTheme.EMBER))
	_problem.visible = not _problem.text.is_empty()
	_bar_rows[&"growth"].visible = not garden.is_empty()
	_bars[&"growth"].value = garden.growth
	_bars[&"water"].value = garden.moisture
	_bars[&"soil"].value = garden.fertility


## Does not leave the keyboard without a place when the pressed button goes away.
func _do(problem: String, sound: StringName) -> void:
	_problem.text = problem
	if problem.is_empty():
		Sounds.play_flat(sound, -4.0)
	_refresh()
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not focused.is_visible_in_tree() or (focused is Button and (focused as Button).disabled):
		_first_choice().grab_focus()


func _first_choice() -> Button:
	if _seeds.visible:
		for child in _seeds.get_children():
			if not (child as Button).disabled:
				return child as Button
	return _water if not _water.disabled else _back


func _make_bar(id: StringName, title: String, colour: Color) -> Control:
	var row := HBoxContainer.new()
	var text := WildTheme.label(title, 19, WildTheme.MUTED)
	text.custom_minimum_size.x = 110
	row.add_child(text)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("fill", WildTheme.box(colour, 3, Color.TRANSPARENT, 0))
	row.add_child(bar)
	_bars[id] = bar
	_bar_rows[id] = row
	return row
