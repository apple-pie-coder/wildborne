class_name MapPanel
extends Control
## The map screen: the sheet on one side, the player's marks on the other.

signal closed

const EDGE := 28.0
const SIDE := 372.0
## The needs stay visible below, the clock above the marks.
const BELOW := 104.0
const CLOCK := 128.0
## Narrower than this the marks go below the sheet.
const NARROW := 1000.0
const PAN_SPEED := 620.0

var view := MapView.new()

var _player: Player
var _atlas: Atlas
var _traveller: Traveller
var _frame := PanelContainer.new()
var _side := PanelContainer.new()
var _title := WildTheme.heading("Map", 32)
var _known := WildTheme.label("", 18, WildTheme.MUTED)
var _list_page := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _empty := WildTheme.label("No markers yet. Touch the map where you want one, or mark the place where you stand.", 19, WildTheme.MUTED)
var _here: Button
var _card_scroll := ScrollContainer.new()
var _card := VBoxContainer.new()
var _name := LineEdit.new()
var _where := WildTheme.label("", 19, WildTheme.MUTED)
var _icons: Dictionary[StringName, Button] = {}
var _colours: Array[Button] = []
var _follow: Button
var _travel: Button
var _cost := WildTheme.label("", 18, WildTheme.MUTED)
var _done: Button
var _journey := VBoxContainer.new()
var _journey_title := WildTheme.label("", 24)
var _journey_text := WildTheme.label("", 19, WildTheme.MUTED)
var _journey_bar := ProgressBar.new()
var _stop: Button
var _hint := WildTheme.label("", 17, WildTheme.MUTED)
var _drawing := WildTheme.label("The map is being drawn", 24, MapView.INK)
var _uses_keys: bool = false
var _plan_wait: float = 0.0


func setup(game: Game) -> void:
	_player = game.player
	_atlas = game.atlas
	_traveller = game.traveller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", WildTheme.box(MapView.INK, 4, Color(MapView.PAPER, 0.35), 2))
	add_child(_frame)
	_frame.add_child(view)
	view.setup(_atlas, _player, game.buildings, game.world.sampler.half_size * 2.0, game.places)
	view.stations = game.stations
	view.livestock = game.livestock
	_drawing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drawing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_drawing)
	_side.add_theme_stylebox_override("panel", WildTheme.box(WildTheme.PANEL, 6, WildTheme.LINE, 20))
	add_child(_side)
	_build()
	resized.connect(_arrange)
	# Wrapped text asks for too much height before it knows its width.
	_side.minimum_size_changed.connect(func() -> void: _arrange.call_deferred())
	view.marker_picked.connect(choose)
	view.place_picked.connect(_on_place_picked)
	view.landmark_picked.connect(mark_landmark)
	view.marker_dropped.connect(func(marker: MapMarker, at: Vector2) -> void: _atlas.markers.move(marker, at))
	_atlas.markers.changed.connect(_refresh)
	_atlas.markers.followed_changed.connect(_refresh)
	_traveller.began.connect(func(_marker: MapMarker) -> void:
		view.route = _traveller.route
		view.walker = _traveller.place()
		view.frame_way(_traveller.route)
		_refresh()
		_stop.grab_focus())
	visible = false


func open() -> void:
	visible = true
	_arrange()
	view.route = PackedVector2Array()
	view.walker = null
	view.has_cross = false
	view.open()
	choose(null)


## Opens with a place in the middle and marked.
func open_at(place: Place) -> void:
	open()
	mark_landmark(place)
	view.look_at_place(place.at())


func close() -> void:
	visible = false
	view.walker = null


## Shows what can be done with a mark, or the list of all when it is null.
func choose(marker: MapMarker) -> void:
	_keep_name()
	view.chosen = marker
	view.route = PackedVector2Array()
	if marker != null:
		_name.text = marker.title
	_refresh()
	if marker != null:
		_card_scroll.scroll_vertical = 0
		_follow.grab_focus()
	else:
		_here.grab_focus()


func _on_place_picked(at: Vector2) -> void:
	if view.chosen != null:
		choose(null)
	else:
		_mark(at)


## Puts a mark of one's own onto a place, so that it can be followed or travelled to.
func mark_landmark(place: Place) -> void:
	for marker in _atlas.markers.all:
		if marker.at.distance_to(place.at()) < 3.0:
			choose(marker)
			return
	if view.chosen != null:
		choose(null)
	var added := _atlas.markers.add(place.at(), place.definition.display_name)
	if added != null:
		Sounds.play_flat(&"ui_accept")
		choose(added)


func _mark(at: Vector2) -> void:
	var marker := _atlas.markers.add(at)
	if marker == null:
		Sounds.play_flat(&"ui_back")
		_hint.text = "There is no room for more than %d markers" % MapMarkers.MOST
		return
	Sounds.play_flat(&"ui_accept")
	choose(marker)
	# The name can be typed straight away.
	if not _uses_keys:
		_name.grab_focus()
		_name.edit()
		_name.select_all()


func _process(delta: float) -> void:
	if not visible or _player == null:
		return
	_drawing.visible = not _atlas.survey.is_done
	if _traveller.is_travelling:
		view.walker = _traveller.place()
		_journey_bar.value = _traveller.share()
		_journey_text.text = "%s of walking left" % hours_text((1.0 - _traveller.share()) * _traveller.minutes * WorldClock.RATE)
		return
	_move_view(delta)
	_plan_wait -= delta
	if _plan_wait <= 0.0:
		_plan_wait = 0.5
		_show_distances()


## Keys and the right stick move the sheet below a cross in the middle.
func _move_view(delta: float) -> void:
	if _name.is_editing():
		return
	var way := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	for pair: Array in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
		if Input.is_physical_key_pressed(pair[0]):
			way += pair[1]
	if way != Vector2.ZERO:
		_use_keys(true)
		view.pan(way.limit_length() * PAN_SPEED * delta)


func _use_keys(on: bool) -> void:
	if _uses_keys != on:
		_uses_keys = on
		view.has_cross = on
		_show_hint()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 1.5:
		_use_keys(false)
	elif event is InputEventJoypadButton and event.is_pressed():
		_use_keys(true)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _traveller.is_travelling:
		return
	# The wheel over the sheet never gets here, so these are the shoulder buttons.
	if event.is_action_pressed(&"quick_next") or (event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode in [KEY_PLUS, KEY_KP_ADD, KEY_EQUAL]):
		view.zoom(1.0 / MapView.ZOOM_STEP)
	elif event.is_action_pressed(&"quick_previous") or (event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode in [KEY_MINUS, KEY_KP_SUBTRACT]):
		view.zoom(MapView.ZOOM_STEP)
	elif event.is_action_pressed(&"interact"):
		_use_keys(true)
		var under := view.marker_at(view.size * 0.5)
		if under != null and under != view.chosen:
			choose(under)
		elif under == null and view.landmark_at(view.size * 0.5) != null:
			mark_landmark(view.landmark_at(view.size * 0.5))
		else:
			_on_place_picked(view.centre)
	else:
		return
	get_viewport().set_input_as_handled()


func _build() -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	_side.add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_known.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_known)
	top.add_child(WildTheme.button("Close", func() -> void: closed.emit(), false))
	_build_list()
	page.add_child(_list_page)
	_build_card()
	page.add_child(_card_scroll)
	_build_journey()
	page.add_child(_journey)
	for part: Control in [_list_page, _card_scroll, _journey]:
		part.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_hint)
	_show_hint()


func _build_list() -> void:
	_here = WildTheme.button("Mark where I stand", func() -> void:
		view.look_at_place(_stands_at())
		_mark(_stands_at()))
	_list_page.add_child(_here)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_page.add_child(_empty)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_list_page.add_child(_scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	_scroll.add_child(_rows)


func _build_card() -> void:
	_card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card_scroll.follow_focus = true
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_theme_constant_override("separation", 10)
	_card_scroll.add_child(_card)
	_name.max_length = MapMarker.LONGEST_TITLE
	_name.placeholder_text = "Name"
	_name.text_submitted.connect(func(_text: String) -> void:
		_keep_name()
		_follow.grab_focus())
	_name.focus_exited.connect(_keep_name)
	_card.add_child(_name)
	_card.add_child(_where)
	var signs := GridContainer.new()
	signs.columns = 5
	for kind in MapMarker.ICONS:
		var choice := _small_button(MapMarker.ICON_NAMES[kind], func() -> void: _atlas.markers.dress(view.chosen, kind, view.chosen.colour))
		choice.icon = MapMarker.picture_of(kind)
		choice.expand_icon = true
		_icons[kind] = choice
		signs.add_child(choice)
	_card.add_child(signs)
	var tints := HBoxContainer.new()
	tints.add_theme_constant_override("separation", 4)
	for i in MapMarker.COLOURS.size():
		var choice := _small_button(MapMarker.COLOUR_NAMES[i], func() -> void: _atlas.markers.dress(view.chosen, view.chosen.icon, i))
		choice.custom_minimum_size.y = 36
		var paint := Panel.new()
		paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paint.add_theme_stylebox_override("panel", WildTheme.box(MapMarker.COLOURS[i], 3, Color(1, 1, 1, 0.25), 0))
		choice.add_child(paint)
		paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
		_colours.append(choice)
		tints.add_child(choice)
	_card.add_child(tints)
	_follow = WildTheme.button("", _toggle_follow)
	_card.add_child(_follow)
	_travel = WildTheme.button("Travel there", _set_out)
	_card.add_child(_travel)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(_cost)
	var last := HBoxContainer.new()
	_card.add_child(last)
	_done = WildTheme.button("Done", func() -> void: choose(null))
	last.add_child(_done)
	var gone := WildTheme.button("Remove", func() -> void:
		var marker := view.chosen
		view.chosen = null
		_atlas.markers.remove(marker)
		choose(null))
	last.add_child(gone)


func _small_button(title: String, action: Callable) -> Button:
	var choice := WildTheme.button("", action)
	choice.tooltip_text = title
	choice.accessibility_name = title
	choice.toggle_mode = true
	choice.custom_minimum_size = Vector2(44, 44)
	choice.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var base: String = "pressed" if state == "hover_pressed" else state
		var look := _side.get_theme_stylebox(base, "Button").duplicate() as StyleBox
		look.set_content_margin_all(8)
		choice.add_theme_stylebox_override(state, look)
	return choice


func _build_journey() -> void:
	_journey_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journey.add_child(_journey_title)
	_journey_bar.max_value = 1.0
	_journey_bar.show_percentage = false
	_journey_bar.custom_minimum_size.y = 6
	_journey.add_child(_journey_bar)
	_journey.add_child(_journey_text)
	_stop = WildTheme.button("Stop here", func() -> void: _traveller.end("You stop on the way", false))
	_journey.add_child(_stop)


func _arrange() -> void:
	if size.x <= 0.0:
		return
	var top := CLOCK if Settings.read(&"show_clock") else EDGE
	if size.x >= NARROW:
		_place(_frame, Rect2(EDGE, EDGE, size.x - SIDE - EDGE * 2.0 - 16.0, size.y - EDGE - BELOW))
		_place(_side, Rect2(size.x - SIDE - EDGE, top, SIDE, size.y - top - EDGE))
	else:
		var room := size.y - top - BELOW
		_place(_frame, Rect2(EDGE, top, size.x - EDGE * 2.0, room * 0.5 - 8.0))
		_place(_side, Rect2(EDGE, top + room * 0.5 + 8.0, size.x - EDGE * 2.0, room * 0.5 - 8.0))


func _place(control: Control, area: Rect2) -> void:
	control.position = area.position
	control.size = area.size


func _refresh() -> void:
	if not visible:
		return
	var marker := view.chosen
	var is_away := _traveller.is_travelling
	_list_page.visible = marker == null and not is_away
	_card_scroll.visible = marker != null and not is_away
	_journey.visible = is_away
	_hint.visible = not is_away
	_known.text = share_text(_atlas.explored.share())
	if is_away:
		_journey_title.text = "On the way to %s" % _traveller.marker.title
	elif marker != null:
		for kind in _icons:
			_icons[kind].set_pressed_no_signal(kind == marker.icon)
		for i in _colours.size():
			_colours[i].set_pressed_no_signal(i == marker.colour)
		_follow.text = "Stop following" if marker == _atlas.markers.followed else "Follow"
		_follow.tooltip_text = "The compass shows the way"
	else:
		_fill_list()
	_show_distances()
	_show_hint()


func _fill_list() -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	var from := _stands_at()
	var near := _atlas.markers.all.duplicate()
	near.sort_custom(func(a: MapMarker, b: MapMarker) -> bool: return a.at.distance_squared_to(from) < b.at.distance_squared_to(from))
	_empty.visible = near.is_empty()
	_scroll.visible = not near.is_empty()
	for marker: MapMarker in near:
		var row := WildTheme.button("", func() -> void:
			choose(marker)
			view.look_at_place(marker.at))
		row.custom_minimum_size.y = 54
		row.set_meta(&"marker", marker)
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(30, 30)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.draw.connect(func() -> void: MapView.draw_badge(badge, marker, badge.size * 0.5, 14.0))
		line.add_child(badge)
		var title := WildTheme.label(marker.title, 21, WildTheme.EMBER if marker == _atlas.markers.followed else WildTheme.TEXT)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.clip_text = true
		line.add_child(title)
		var gap := WildTheme.label("", 18, WildTheme.MUTED)
		gap.name = "Gap"
		line.add_child(gap)
		_rows.add_child(row)


## The world goes on, so what a journey costs changes while one looks.
func _show_distances() -> void:
	var from := _stands_at()
	var marker := view.chosen
	if marker == null:
		for row in _rows.get_children():
			var shown := row.get_meta(&"marker") as MapMarker
			(row.get_child(0).get_node("Gap") as Label).text = distance_text(shown.at.distance_to(from))
		return
	if _traveller.is_travelling:
		return
	var away := marker.at - from
	_where.text = "%s %s" % [distance_text(away.length()), CompassBar.direction_name(CompassBar.heading_to(away))] if away.length() > 4.0 else "You stand here"
	var plan := _traveller.plan_to(marker.at)
	_travel.disabled = not plan.problem.is_empty()
	view.route = plan.route
	if plan.route.is_empty():
		_cost.text = plan.problem
	else:
		var price := "%s on foot. Costs %d food and %d water" % [hours_text(plan.minutes), ceili(plan.hunger), ceili(plan.thirst)]
		_cost.text = price if plan.problem.is_empty() else "%s. %s" % [plan.problem, price]
	_cost.add_theme_color_override("font_color", WildTheme.shown(WildTheme.MUTED if plan.problem.is_empty() else WildTheme.EMBER))


func _show_hint() -> void:
	if _uses_keys:
		_hint.text = "The cross marks a place. Shoulder buttons or + and − change the scale."
	elif view.chosen != null:
		_hint.text = "Drag the marker to move it."
	else:
		_hint.text = "Tap the map to set a marker. Drag to look around, two fingers bring it nearer." if InputActions.by_touch \
				else "Click the map to set a marker. Drag to look around, turn the wheel to come closer."


func _keep_name() -> void:
	if view.chosen != null:
		_atlas.markers.rename(view.chosen, _name.text)
		_name.text = view.chosen.title


func _toggle_follow() -> void:
	_atlas.markers.followed = null if _atlas.markers.followed == view.chosen else view.chosen


func _set_out() -> void:
	_keep_name()
	var problem := _traveller.begin(view.chosen)
	if not problem.is_empty():
		_show_distances()


func _stands_at() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


static func distance_text(metres: float) -> String:
	return "%d m" % (roundi(metres) if metres < 100.0 else roundi(metres / 10.0) * 10) if metres < 995.0 else "%.1f km" % (metres / 1000.0)


static func hours_text(minutes: float) -> String:
	if minutes < 57.5:
		return "%d minutes" % maxi(roundi(minutes / 5.0) * 5, 5)
	var hours := roundf(minutes / 30.0) / 2.0
	return "1 hour" if hours == 1.0 else "%s hours" % str(hours).trim_suffix(".0")


static func share_text(share: float) -> String:
	return "%s%% seen" % (str(snappedf(share * 100.0, 0.1)) if share < 0.1 else str(roundi(share * 100.0)))
