class_name StationBox
extends VBoxContainer
## The right side of any station: what is ready there, and fuel and flames if it burns.

signal removed

const FUELS: Array[StringName] = [&"stick", &"firewood", &"log"]

var station: Station

var _player: Player
var _stations: StationField
var _status := WildTheme.label("", 20)
var _bar := ProgressBar.new()
var _feed: Array[Button] = []
## Only shown for things that burn.
var _fire_parts: Array[Control] = []
var _flame: Button
var _ready_grid := HBoxContainer.new()
var _ready_slots: Array[ItemSlot] = []
var _collect: Button
var _apart: Button


func setup(player: Player, stations: StationField) -> void:
	_player = player
	_stations = stations
	add_theme_constant_override("separation", 10)
	add_child(_status)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 7
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for id in FUELS:
		var item := Session.catalogue.find(id)
		var button := WildTheme.button("", func() -> void: _add_fuel(id), false)
		button.icon = item.icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 40)
		WildTheme.resize_text(button, 19)
		button.custom_minimum_size = Vector2(96, 56)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		_feed.append(button)
	_flame = WildTheme.button("", _toggle_flame)
	add_child(_flame)
	_fire_parts = [_status, _bar, row, _flame]
	add_child(WildTheme.label("Ready", 18, WildTheme.MUTED))
	_ready_grid.add_theme_constant_override("separation", 5)
	add_child(_ready_grid)
	_collect = WildTheme.button("Take all", _take_all)
	add_child(_collect)
	_apart = WildTheme.button("", _take_apart)
	add_child(_apart)
	_player.inventory.changed.connect(refresh)


func show_station(shown: Station) -> void:
	if is_instance_valid(station) and station.state.changed.is_connected(refresh):
		station.state.changed.disconnect(refresh)
	station = shown
	visible = station != null
	if station == null:
		return
	station.state.changed.connect(refresh)
	for part in _fire_parts:
		part.visible = station.state.definition.burns
	for slot in _ready_slots:
		slot.queue_free()
	_ready_slots.clear()
	for i in station.state.output.size():
		var slot := ItemSlot.new(i, true)
		slot.custom_minimum_size = Vector2.ONE * 48.0
		slot.is_movable = false
		slot.chosen.connect(func(_at: int) -> void: _take_all())
		_ready_grid.add_child(slot)
		_ready_slots.append(slot)
	refresh()


func refresh() -> void:
	if not is_instance_valid(station) or not is_visible_in_tree():
		return
	var state := station.state
	for i in FUELS.size():
		var have := _player.inventory.count_of(FUELS[i])
		_feed[i].text = str(have)
		_feed[i].disabled = have == 0
		var item := Session.catalogue.find(FUELS[i])
		_feed[i].tooltip_text = "Add %s: burns for %s" % [item.display_name.to_lower(), hours(state.definition.worth(item))]
		_feed[i].accessibility_name = _feed[i].tooltip_text
	_flame.text = "Put out the fire" if state.is_lit else "Light the fire"
	_flame.disabled = not state.is_lit and (state.fuel_minutes <= 0.0 or state.is_too_damp())
	for slot in _ready_slots:
		slot.show_stack(state.output.stack_at(slot.index))
	_collect.disabled = state.output.is_empty()
	var way := station.state.definition.way_apart()
	_apart.disabled = not state.is_empty()
	_apart.text = way if state.is_empty() else "%s: %s" % [way, state.kept_by().to_lower()]


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(station):
		return
	var state := station.state
	_bar.value = state.fuel_minutes / state.definition.most_fuel_minutes
	if state.fuel_minutes <= 0.0:
		_status.text = "Add wood to begin"
	elif state.is_too_damp():
		_status.text = "Too wet to light. Let it dry, or build a roof over it"
	else:
		_status.text = ("Burns for %s" if state.is_lit else "Not lit · wood for %s") % hours(state.fuel_minutes)
	if state.is_scorching():
		_status.text = "The food is about to burn. Take it off"
	elif state.is_lit and not state.definition.sheds_rain and _stations.rain_on(station) > 0.05:
		_status.text += " · rain is putting it out" if state.dampness > 0.5 else " · it rains into the fire"
	_status.add_theme_color_override("font_color", WildTheme.shown(WildTheme.WATER if state.is_too_damp() else (WildTheme.EMBER if state.is_lit else WildTheme.MUTED)))


func _add_fuel(id: StringName) -> void:
	var problem := station.state.add_fuel(id, _player.inventory, Session.catalogue)
	if problem.is_empty():
		Sounds.play_at(&"place", station.global_position, -8.0)
	else:
		_player.actions.notified.emit(problem)


func _toggle_flame() -> void:
	if station.state.is_lit:
		station.state.put_out()
		Sounds.play_at(&"extinguish", station.global_position)
		return
	var problem := station.state.kindle(_player.inventory)
	if problem.is_empty():
		Sounds.play_at(&"ignite", station.global_position)
	else:
		_player.actions.notified.emit(problem)


func _take_all() -> void:
	var taken := station.state.collect(_player.inventory)
	for item in taken:
		_player.actions.collected.emit(item, taken[item])
	if not taken.is_empty():
		Sounds.play_flat(&"pickup")
	if not station.state.output.is_empty():
		_player.actions.notified.emit("Your pack is full")


func _take_apart() -> void:
	if _stations.pack_up(station, _player):
		removed.emit()


static func hours(minutes: float) -> String:
	return "%d min" % ceili(minutes) if minutes < 60.0 else "%d h %02d min" % [floori(minutes / 60.0), int(minutes) % 60]
