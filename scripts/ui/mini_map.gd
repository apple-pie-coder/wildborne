class_name MiniMap
extends Control
## A round map of what is close by: the land, water, everything that can be gathered, your
## fires and houses and your marks. Up is where you look.

const SIDE := 236.0
## Metres from the middle to the rim.
const RANGES: PackedFloat32Array = [40.0, 75.0, 130.0]
const LOOK_SECONDS := 0.6
const MOST_ICONS := 70
const ICON := 19.0
const RIM := Color("33241a")
## Each kind has its colour, so that it can be told at a glance.
const COLOURS: Dictionary[StringName, Color] = {
	&"loose_stone": Color("a9adb3"), &"boulder": Color("6f757d"), &"fallen_branch": Color("c08a4d"), &"shrub": Color("8c7a3c"),
	&"berry_bush": Color("e8a5b4"), &"nettles": Color("86c25a"), &"reeds": Color("d8c873"), &"fern": Color("4f8f4a"),
	&"copper_vein": Color("4fae8c"), &"clay_bank": Color("b9a184"),
	&"driftwood": Color("e9dcc0"), &"mussel_bed": Color("6c7fc4"), &"seaweed": Color("a3a83a"),
}
const TREE := Color("2f4a28")
const DEAD_TREE := Color("7a4f2a")
const LEGEND_SECONDS := 6.0

var _game: Game
var _player: Player
var _sheet := ColorRect.new()
var _marks := Control.new()
var _look := ShaderMaterial.new()
var _hint := HBoxContainer.new()
var _hint_text := WildTheme.label("", 15, WildTheme.MUTED)
var _found: Array[PlacedResource] = []
var _lying: Array[ItemPickup] = []
var _look_wait: float = 0.0
var _legend := PanelContainer.new()
var _legend_rows := VBoxContainer.new()
var _legend_left: float = 0.0


func setup(game: Game) -> void:
	_game = game
	_player = game.player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	_look.shader = preload("res://shaders/map.gdshader")
	_look.set_shader_parameter(&"world_size", game.world.sampler.half_size * 2.0)
	_look.set_shader_parameter(&"view", size)
	_look.set_shader_parameter(&"is_small", true)
	_sheet.material = _look
	_sheet.size = size
	_sheet.pivot_offset = size * 0.5
	_marks.size = size
	for layer: Control in [_sheet, _marks]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_marks.draw.connect(_draw_marks)
	_hint.add_theme_constant_override("separation", 5)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint.position = Vector2(SIDE - 26.0, SIDE - 24.0)
	_hint.add_child(WildTheme.key_cap(InputActions.prompt(&"zoom_minimap", false), 13))
	_hint.add_child(WildTheme.over_world(_hint_text))
	_legend.add_theme_stylebox_override("panel", WildTheme.box(Color(0.04, 0.05, 0.04, 0.78), 6, WildTheme.LINE, 9, 14))
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend.position = Vector2(SIDE + 14.0, 0.0)
	_legend.visible = false
	_legend_rows.add_theme_constant_override("separation", 1)
	_legend.add_child(_legend_rows)
	add_child(_legend)
	game.atlas.survey.finished.connect(_take_survey)
	if game.atlas.survey.is_done:
		_take_survey()
	Settings.changed.connect(_refresh)
	_refresh()


## The key that changes the scale, for players who have keys.
func show_key(is_shown: bool) -> void:
	_hint.visible = is_shown


func reach() -> float:
	return RANGES[clampi(int(Settings.read(&"minimap_range")), 0, RANGES.size() - 1)]


## Near, further, far, away, and near again.
static func step_range() -> void:
	if not Settings.read(&"show_minimap"):
		Settings.write(&"minimap_range", 0)
		Settings.write(&"show_minimap", true)
	elif int(Settings.read(&"minimap_range")) >= RANGES.size() - 1:
		Settings.write(&"show_minimap", false)
	else:
		Settings.write(&"minimap_range", int(Settings.read(&"minimap_range")) + 1)


## Says for a moment what the colours mean, with the way to the nearest of each kind.
func explain() -> void:
	if not visible:
		_legend.visible = false
		return
	look_around()
	for child in _legend_rows.get_children():
		_legend_rows.remove_child(child)
		child.queue_free()
	var told: Dictionary[StringName, bool] = {}
	for one in _found:
		var kind := one.definition
		if told.has(kind.id):
			continue
		told[kind.id] = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var sign := Control.new()
		sign.custom_minimum_size = Vector2(22, 24)
		sign.draw.connect(_draw_kind.bind(sign, kind, Vector2(11, 12)))
		row.add_child(sign)
		var title := WildTheme.label(kind.display_name, 17)
		title.custom_minimum_size.x = 120
		row.add_child(title)
		row.add_child(WildTheme.label("%d m" % roundi(one.transform.origin.distance_to(_player.global_position)), 17, WildTheme.MUTED))
		_legend_rows.add_child(row)
	_legend.visible = not told.is_empty()
	_legend.size = Vector2.ZERO
	_legend_left = LEGEND_SECONDS


## What the map shows right now, nearest first.
func shown_resources() -> Array[PlacedResource]:
	return _found


func _refresh() -> void:
	visible = Settings.read(&"show_minimap")
	_look.set_shader_parameter(&"metres_per_pixel", reach() * 2.0 / SIDE)
	_hint_text.text = "%d m" % reach()
	_look_wait = 0.0


func _take_survey() -> void:
	MapView.show_survey(_game.atlas.survey, _look)


func _process(delta: float) -> void:
	if _game == null or not is_visible_in_tree():
		return
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_SECONDS
		look_around()
	_legend_left -= delta
	if _legend.visible and _legend_left <= 0.0:
		_legend.visible = false
	_sheet.rotation = _player.camera_rig.yaw
	_look.set_shader_parameter(&"centre", _here())
	_marks.queue_redraw()


func look_around() -> void:
	var at := _player.global_position
	var season := _game.world.clock.season()
	_found = _game.world.harvestable_near(at, reach()).filter(func(one: PlacedResource) -> bool: return not one.definition.is_bare_in(season))
	_found.sort_custom(func(a: PlacedResource, b: PlacedResource) -> bool: return a.transform.origin.distance_squared_to(at) < b.transform.origin.distance_squared_to(at))
	_lying.clear()
	for child in _game.pickups.get_children():
		if child is ItemPickup and (child as Node3D).global_position.distance_to(at) < reach():
			_lying.append(child)


func _here() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _pixel_of(at: Vector2) -> Vector2:
	return ((at - _here()) / (reach() * 2.0 / SIDE)).rotated(_player.camera_rig.yaw) + size * 0.5


func _draw_marks() -> void:
	var middle := size * 0.5
	var inside := SIDE * 0.5 - 9.0
	for building in _game.buildings.buildings:
		var at := _pixel_of(Vector2(building.frame.origin.x, building.frame.origin.z))
		if at.distance_to(middle) < inside:
			_marks.draw_set_transform(at, _player.camera_rig.yaw - building.frame.basis.get_euler().y)
			var box := Rect2(-7, -7, 14, 14)
			_marks.draw_rect(box, Color("7a4a26"))
			_marks.draw_rect(box, RIM, false, 1.6)
			_marks.draw_set_transform(Vector2.ZERO)
	# Trees are many. They stay small, so that the rest can be seen among them.
	var icons: Array[Array] = []
	var is_far := reach() > RANGES[1]
	var room := 9.0 if is_far else ICON * 0.9
	for resource in _found:
		var at := _pixel_of(Vector2(resource.transform.origin.x, resource.transform.origin.z))
		if at.distance_to(middle) > inside:
			continue
		if resource.definition.falls_over:
			_draw_kind(_marks, resource.definition, at)
		elif icons.size() < MOST_ICONS:
			var kind := resource.definition
			if not icons.any(func(other: Array) -> bool: return other[1].distance_to(at) < room * (_apart(kind) if other[0] == kind else 0.6)):
				icons.append([kind, at])
	# The nearest lie on top.
	icons.reverse()
	for one in icons:
		_draw_kind(_marks, one[0], one[1], is_far)
	for pickup in _lying:
		if is_instance_valid(pickup):
			var at := _pixel_of(Vector2(pickup.global_position.x, pickup.global_position.z))
			if at.distance_to(middle) < inside:
				_draw_icon(pickup.stack.item.icon, at, Color("e9b765"))
	for station in _game.stations.all():
		if station.state.definition.hangs_on_wall:
			continue
		var at := _pixel_of(Vector2(station.global_position.x, station.global_position.z))
		if at.distance_to(middle) < inside:
			_draw_station(station, at)
	var signs: Array[Vector2] = []
	for knows in _game.livestock.own():
		var at := _pixel_of(Vector2(knows.at.x, knows.at.z))
		if at.distance_to(middle) < inside and not signs.any(func(other: Vector2) -> bool: return other.distance_to(at) < 9.0):
			signs.append(at)
			_draw_icon(AnimalPanel.texture_of(knows), at, Color("8fbf7a"))
	_draw_rim(middle)
	_draw_goals(middle, inside)
	_draw_player(middle)


## Seaweed grows by the hundred. A few signs tell where.
static func _apart(kind: ResourceDefinition) -> float:
	return 2.6 if kind.only_in_the_sea else 1.0


func _draw_kind(on: Control, kind: ResourceDefinition, at: Vector2, is_small: bool = false) -> void:
	if kind.falls_over:
		var colour := DEAD_TREE if kind.id == &"dead_tree" else TREE
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(6, 5), at + Vector2(-6, 5)]), Color(0.95, 0.92, 0.80, 0.35))
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(4.2, 3.5), at + Vector2(-4.2, 3.5)]), colour)
	elif is_small:
		on.draw_circle(at, 5.2, RIM, true, -1.0, true)
		on.draw_circle(at, 3.9, COLOURS.get(kind.id, Color.WHITE), true, -1.0, true)
	else:
		on.draw_circle(at, ICON * 0.56, RIM, true, -1.0, true)
		on.draw_circle(at, ICON * 0.47, COLOURS.get(kind.id, Color.WHITE), true, -1.0, true)
		on.draw_texture_rect((kind.yields[0] as HarvestYield).item.icon, Rect2(at - Vector2.ONE * ICON * 0.5, Vector2.ONE * ICON), false)


func _draw_icon(picture: Texture2D, at: Vector2, ground: Color) -> void:
	_marks.draw_circle(at, ICON * 0.58, Color(RIM, 0.55), true, -1.0, true)
	_marks.draw_circle(at, ICON * 0.50, ground, true, -1.0, true)
	if picture != null:
		_marks.draw_texture_rect(picture, Rect2(at - Vector2.ONE * ICON * 0.5, Vector2.ONE * ICON), false)


func _draw_station(station: Station, at: Vector2) -> void:
	var is_lit := station.state.is_lit
	_marks.draw_circle(at, 6.5, RIM, true, -1.0, true)
	_marks.draw_circle(at, 5.0, Color("ff8a2a") if is_lit else (Color("7fae52") if station.is_ripe() else Color("b98a55")), true, -1.0, true)
	if is_lit:
		_marks.draw_circle(at, 2.2, Color("fff0b0"), true, -1.0, true)


func _draw_rim(middle: Vector2) -> void:
	_marks.draw_arc(middle, SIDE * 0.5 - 2.0, 0.0, TAU, 96, Color(0, 0, 0, 0.45), 6.0, true)
	_marks.draw_arc(middle, SIDE * 0.5 - 2.5, 0.0, TAU, 96, Color("c9b182"), 2.0, true)
	var north := middle + Vector2.UP.rotated(_player.camera_rig.yaw) * (SIDE * 0.5 - 4.0)
	_marks.draw_circle(north, 9.5, RIM, true, -1.0, true)
	_marks.draw_string(WildTheme.BOLD_FONT, north + Vector2(-5.0, 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f1e4c4"))


## The player's marks, and what the guide points to. Those further away wait at the rim.
func _draw_goals(middle: Vector2, inside: float) -> void:
	var seen := _game.places.discoveries
	for place in _game.world.places.near(_here(), reach()):
		if seen.has_found(place) or seen.rumours.has(place.id):
			var spot := _pixel_of(place.at())
			if spot.distance_to(middle) < inside:
				MapView.draw_sign(_marks, place, spot, 9.5, seen.has_found(place))
	for marker in _game.atlas.markers.all:
		var away := _pixel_of(marker.at) - middle
		if away.length() < inside or marker == _game.atlas.markers.followed:
			MapView.draw_badge(_marks, marker, middle + away.limit_length(inside), 8.0)
	if _game.guide.is_wanted() and _game.guide.target != null:
		var goal: Vector3 = _game.guide.target
		var at := middle + (_pixel_of(Vector2(goal.x, goal.z)) - middle).limit_length(inside)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
		_marks.draw_arc(at, 12.0 + pulse * 3.0, 0.0, TAU, 32, Color(0, 0, 0, 0.4), 4.5, true)
		_marks.draw_arc(at, 12.0 + pulse * 3.0, 0.0, TAU, 32, WildTheme.EMBER, 2.5, true)


func _draw_player(at: Vector2) -> void:
	# It turns with the body, while the map turns with the view.
	var ahead := Vector2.UP.rotated(_player.camera_rig.yaw - _player.facing())
	var side := ahead.orthogonal()
	_marks.draw_colored_polygon(PackedVector2Array([at + ahead * 14.0, at - ahead * 9.0 + side * 9.5, at - ahead * 5.0, at - ahead * 9.0 - side * 9.5]), Color(0.98, 0.94, 0.84))
	_marks.draw_colored_polygon(PackedVector2Array([at + ahead * 10.0, at - ahead * 6.0 + side * 6.0, at - ahead * 3.0, at - ahead * 6.0 - side * 6.0]), Color("a3301c"))
