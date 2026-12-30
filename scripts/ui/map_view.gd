class_name MapView
extends Control
## The sheet itself: draws the land, the player, the marks and the way, and can be moved
## and scaled with the mouse.

## Somebody clicked a mark, or null when it was empty land without one chosen.
signal marker_picked(marker: MapMarker)
## Somebody clicked empty land.
signal place_picked(at: Vector2)
## Somebody clicked a place that was found or heard of.
signal landmark_picked(place: Place)
signal marker_dropped(marker: MapMarker, at: Vector2)

const CLOSEST := 0.7
const ZOOM_STEP := 1.18
const DRAG_FROM := 6.0
const BADGE := 15.0
const PAPER := Color("d9c79f")
const INK := Color("33241a")

var chosen: MapMarker:
	set(value):
		chosen = value
		_marks.queue_redraw()
var route := PackedVector2Array():
	set(value):
		route = value
		_marks.queue_redraw()
## Where on the way a journey is now, or null.
var walker: Variant = null
## Shown while a controller moves the map.
var has_cross: bool = false
## Where rafts lie, so that nobody has to remember. Null leaves them out.
var stations: StationField
## The animals of the player's own. Null leaves them out.
var livestock: Livestock

var centre := Vector2.ZERO
var metres_per_pixel: float = 1.6

var _atlas: Atlas
var _player: Player
var _buildings: BuildingField
var _places: PlaceField
var _pointed: Place
var _size_m: float = 8192.0
var _sheet := ColorRect.new()
var _look := ShaderMaterial.new()
var _marks := Control.new()
var _seen: ImageTexture
var _seen_version: int = -1
var _seen_wait: float = 0.0
var _held: MapMarker
var _fingers: Dictionary[int, Vector2] = {}
var _press_at := Vector2.INF
var _is_dragging: bool = false
var _hovered: MapMarker


func setup(atlas: Atlas, player: Player, buildings: BuildingField, world_size: float, places: PlaceField = null) -> void:
	_places = places
	_atlas = atlas
	_player = player
	_buildings = buildings
	_size_m = world_size
	metres_per_pixel = minf(1.6, world_size / 700.0)
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	_look.shader = preload("res://shaders/map.gdshader")
	_look.set_shader_parameter(&"world_size", world_size)
	_sheet.material = _look
	for layer: Control in [_sheet, _marks]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	resized.connect(_refresh)
	atlas.markers.changed.connect(_marks.queue_redraw)
	atlas.survey.finished.connect(_take_survey)
	if atlas.survey.is_done:
		_take_survey()


func open() -> void:
	_atlas.survey.begin()
	look_at_place(Vector2(_player.global_position.x, _player.global_position.z))


func look_at_place(at: Vector2) -> void:
	centre = at
	_refresh()


func zoom(factor: float, around: Vector2 = size * 0.5) -> void:
	var before := place_at(around)
	metres_per_pixel = clampf(metres_per_pixel * factor, minf(CLOSEST, _size_m / 900.0), _size_m / maxf(minf(size.x, size.y), 1.0) * 1.05)
	centre += before - place_at(around)
	_refresh()


## Comes close enough to a way, or goes far enough away, to see all of it.
func frame_way(way: PackedVector2Array) -> void:
	var area := Rect2(way[0], Vector2.ZERO)
	for point in way:
		area = area.expand(point)
	metres_per_pixel = clampf(maxf(area.size.x / maxf(size.x - 220.0, 100.0), area.size.y / maxf(size.y - 220.0, 100.0)), minf(CLOSEST, _size_m / 900.0), 12.0)
	look_at_place(area.get_center())


func pan(pixels: Vector2) -> void:
	centre += pixels * metres_per_pixel
	_refresh()


func place_at(pixel: Vector2) -> Vector2:
	return centre + (pixel - size * 0.5) * metres_per_pixel


func pixel_of(at: Vector2) -> Vector2:
	return (at - centre) / metres_per_pixel + size * 0.5


func marker_at(pixel: Vector2) -> MapMarker:
	var best: MapMarker
	for marker in _atlas.markers.all:
		var gap := pixel_of(marker.at).distance_to(pixel)
		if gap < BADGE + 5.0 and (best == null or gap < pixel_of(best.at).distance_to(pixel)):
			best = marker
	return best


## The place whose sign is at a point of the sheet, or null.
func landmark_at(pixel: Vector2) -> Place:
	var best: Place
	for place in landmarks():
		var gap := pixel_of(place.at()).distance_to(pixel)
		if gap < BADGE + 2.0 and (best == null or gap < pixel_of(best.at()).distance_to(pixel)):
			best = place
	return best


func landmarks() -> Array[Place]:
	if _places == null:
		return []
	return _places.world.places.places.filter(func(place: Place) -> bool: return _places.discoveries.has_found(place) or _places.discoveries.rumours.has(place.id))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_seen_wait -= delta
	if _atlas.explored.version != _seen_version and _seen_wait <= 0.0:
		_seen_wait = 0.15
		_seen_version = _atlas.explored.version
		var picture := _atlas.explored.picture()
		if _seen == null:
			_seen = ImageTexture.create_from_image(picture)
			_look.set_shader_parameter(&"seen", _seen)
		else:
			_seen.update(picture)
	# The player walks on while the map is open.
	_marks.queue_redraw()


func _take_survey() -> void:
	show_survey(_atlas.survey, _look)


## Hands the measured land to a material of the map shader. The pictures are made once.
static func show_survey(survey: MapSurvey, look: ShaderMaterial) -> void:
	for part: Array in [[&"land", survey.land], [&"water", survey.water], [&"tint", survey.tint]]:
		var picture := part[1] as Image
		# Smaller copies keep the drawing calm from far away.
		if not picture.has_mipmaps():
			picture.generate_mipmaps()
		if not picture.has_meta(&"drawn"):
			picture.set_meta(&"drawn", ImageTexture.create_from_image(picture))
		look.set_shader_parameter(part[0], picture.get_meta(&"drawn"))
	look.set_shader_parameter(&"is_measured", true)


func _refresh() -> void:
	# At least a part of the sheet stays in view.
	var half := Vector2.ONE * _size_m * 0.5
	centre = centre.clamp(-half, half)
	_look.set_shader_parameter(&"centre", centre)
	_look.set_shader_parameter(&"metres_per_pixel", metres_per_pixel)
	_look.set_shader_parameter(&"view", size)
	_marks.queue_redraw()


## Two fingers bring the map nearer, and push it along.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var to_here := get_global_transform_with_canvas().affine_inverse()
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if not touch.pressed:
			_fingers.erase(touch.index)
		elif Rect2(Vector2.ZERO, size).has_point(to_here * touch.position):
			_fingers[touch.index] = to_here * touch.position
		if _fingers.size() == 2:
			# What the first finger began no longer counts.
			_press_at = Vector2.INF
			_is_dragging = false
			_held = null
	elif event is InputEventScreenDrag and _fingers.has((event as InputEventScreenDrag).index):
		if _fingers.size() == 2:
			var before: Array = _fingers.values()
			_fingers[(event as InputEventScreenDrag).index] = to_here * (event as InputEventScreenDrag).position
			var now: Array = _fingers.values()
			var middle: Vector2 = (now[0] + now[1]) * 0.5
			pan((before[0] + before[1]) * 0.5 - middle)
			zoom((before[0] as Vector2).distance_to(before[1]) / maxf((now[0] as Vector2).distance_to(now[1]), 1.0), middle)
		else:
			_fingers[(event as InputEventScreenDrag).index] = to_here * (event as InputEventScreenDrag).position


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null:
		accept_event()
		match click.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				zoom(1.0 / ZOOM_STEP, click.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom(ZOOM_STEP, click.position)
			MOUSE_BUTTON_LEFT:
				if click.pressed:
					_press_at = click.position
					_held = marker_at(click.position) if walker == null else null
					_is_dragging = false
				elif _press_at != Vector2.INF:
					_release(click.position)
		return
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	if _press_at == Vector2.INF:
		var under := marker_at(motion.position)
		var sign := landmark_at(motion.position) if under == null else null
		if under != _hovered or sign != _pointed:
			_hovered = under
			_pointed = sign
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if under != null or sign != null else Control.CURSOR_ARROW
		return
	if not _is_dragging and motion.position.distance_to(_press_at) > DRAG_FROM:
		_is_dragging = true
	if _is_dragging and _held != null and _held == chosen:
		_held.at = place_at(motion.position)
	elif _is_dragging:
		pan(-motion.relative)


func _release(pixel: Vector2) -> void:
	_press_at = Vector2.INF
	if _is_dragging:
		if _held != null and _held == chosen:
			marker_dropped.emit(_held, place_at(pixel))
	elif walker == null:
		if _held != null:
			marker_picked.emit(_held)
		elif landmark_at(pixel) != null:
			landmark_picked.emit(landmark_at(pixel))
		else:
			place_picked.emit(place_at(pixel))
	_held = null
	_is_dragging = false


func _draw_marks() -> void:
	for building in _buildings.buildings:
		_draw_building(building)
	for raft: Raft in stations.rafts() if stations != null else []:
		_draw_raft(raft)
	_draw_animals()
	for place in landmarks():
		_draw_landmark(place)
	var followed := _atlas.markers.followed
	if route.size() > 1:
		_draw_way(route, INK.lerp(Color("8c2f1c"), 0.75))
	elif followed != null and walker == null:
		_draw_way(PackedVector2Array([_here(), followed.at]), Color(INK, 0.45))
	for marker in _atlas.markers.all:
		if marker != chosen:
			_draw_marker(marker, 1.0)
	if chosen != null:
		_draw_marker(chosen, 1.25)
	_draw_titles()
	_draw_player()
	_draw_scale()
	if has_cross:
		var middle := size * 0.5
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_marks.draw_line(middle + way * 7.0, middle + way * 20.0, PAPER, 5.0)
			_marks.draw_line(middle + way * 7.0, middle + way * 20.0, INK, 2.0, true)


func _here() -> Vector2:
	return walker if walker is Vector2 else Vector2(_player.global_position.x, _player.global_position.z)


func _draw_way(points: PackedVector2Array, colour: Color) -> void:
	var left := 0.0
	for i in points.size() - 1:
		var from := pixel_of(points[i])
		var to := pixel_of(points[i + 1])
		var length := from.distance_to(to)
		var at := left
		while at < length:
			var spot := from.lerp(to, at / maxf(length, 0.001))
			if Rect2(Vector2.ONE * -8.0, size + Vector2.ONE * 16.0).has_point(spot):
				_marks.draw_circle(spot, 2.4, colour, true, -1.0, true)
			at += 9.0
		left = at - length


func _draw_building(building: Building) -> void:
	var middle := pixel_of(Vector2(building.frame.origin.x, building.frame.origin.z))
	if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(middle):
		return
	var side := clampf(6.0 / metres_per_pixel, 7.0, 26.0)
	var box := Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side)
	_marks.draw_set_transform(middle, -building.frame.basis.get_euler().y)
	if building.parts().all(func(placed: PlacedPart) -> bool: return placed.part.over_water):
		# A jetty is no house: planks, seen from above.
		for i in 4:
			_marks.draw_rect(Rect2(Vector2(-0.28, -0.5 + i * 0.26) * side, Vector2(0.56, 0.2) * side), INK)
		_marks.draw_set_transform(Vector2.ZERO)
		return
	_marks.draw_rect(box, Color(INK, 0.35))
	_marks.draw_rect(box, INK, false, 1.8)
	_marks.draw_line(box.position + Vector2(0, side * 0.5), box.position + Vector2(side, side * 0.5), INK, 1.4)
	_marks.draw_set_transform(Vector2.ZERO)


## Those of a kind that stand together share one sign with their number.
func _draw_animals() -> void:
	var groups: Array[Dictionary] = []
	for knows in livestock.own() if livestock != null else []:
		var at := pixel_of(Vector2(knows.at.x, knows.at.z))
		var picture := AnimalPanel.texture_of(knows)
		var joined := false
		for group in groups:
			if group["picture"] == picture and (group["at"] as Vector2).distance_to(at) < 30.0:
				group["count"] += 1
				joined = true
				break
		if not joined:
			groups.append({"at": at, "picture": picture, "count": 1})
	var font := get_theme_default_font()
	for group in groups:
		var at: Vector2 = group["at"]
		if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(at):
			continue
		_marks.draw_circle(at, 15.0, Color(PAPER, 0.94), true, -1.0, true)
		_marks.draw_arc(at, 15.0, 0.0, TAU, 40, INK, 1.8, true)
		_marks.draw_texture_rect(group["picture"], Rect2(at - Vector2.ONE * 12.0, Vector2.ONE * 24.0), false)
		if group["count"] > 1:
			_marks.draw_circle(at + Vector2(12, 11), 8.5, INK, true, -1.0, true)
			_marks.draw_string(font, at + Vector2(4, 15.5), str(group["count"]), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 12, PAPER)


## Trunks side by side, with the bow where it points.
func _draw_raft(raft: Raft) -> void:
	var at := pixel_of(Vector2(raft.global_position.x, raft.global_position.z))
	if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(at):
		return
	var side := clampf(6.0 / metres_per_pixel, 15.0, 26.0)
	_marks.draw_circle(at, side * 0.78, Color(PAPER, 0.92), true, -1.0, true)
	_marks.draw_arc(at, side * 0.78, 0.0, TAU, 40, INK, 1.8, true)
	_marks.draw_set_transform(at, -raft.global_rotation.y)
	for i in 4:
		_marks.draw_rect(Rect2(Vector2(-0.36 + i * 0.19, -0.46 + 0.05 * (i % 2)) * side, Vector2(0.15, 0.9) * side), INK)
	_marks.draw_rect(Rect2(Vector2(-0.42, -0.24) * side, Vector2(0.84, 0.09) * side), PAPER)
	_marks.draw_rect(Rect2(Vector2(-0.42, 0.18) * side, Vector2(0.84, 0.09) * side), PAPER)
	_marks.draw_set_transform(Vector2.ZERO)


## Drawn in ink, so that it is not taken for a mark of one's own. A place that was only read
## about has a broken ring.
func _draw_landmark(place: Place) -> void:
	var at := pixel_of(place.at())
	if not Rect2(Vector2.ZERO, size).grow(40.0).has_point(at) or _atlas.markers.all.any(func(marker: MapMarker) -> bool: return marker.at.distance_to(place.at()) < 3.0):
		return
	draw_sign(_marks, place, at, BADGE * (0.95 if metres_per_pixel < 4.0 else 0.72), _places.discoveries.has_found(place))


static func draw_sign(on: Control, place: Place, at: Vector2, radius: float, is_found: bool) -> void:
	on.draw_circle(at, radius, Color(PAPER, 0.92 if is_found else 0.7), true, -1.0, true)
	if is_found:
		on.draw_arc(at, radius, 0.0, TAU, 40, INK, 1.8, true)
	else:
		for i in 8:
			on.draw_arc(at, radius, i * TAU / 8.0, (i + 0.6) * TAU / 8.0, 6, Color(INK, 0.8), 1.8, true)
	var side := radius * 1.35
	on.draw_texture_rect(place.definition.map_sign, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(INK, 1.0 if is_found else 0.6))


func _draw_marker(marker: MapMarker, scale_: float) -> void:
	var at := pixel_of(marker.at)
	if not Rect2(Vector2.ZERO, size).grow(120.0).has_point(at):
		return
	var radius := BADGE * scale_
	if marker == _atlas.markers.followed:
		_marks.draw_arc(at, radius + 5.0, 0.0, TAU, 40, marker.tint(), 2.5, true)
	draw_badge(_marks, marker, at, radius)


## A name stands below its mark, or above or beside it when something else is there: another
## name, a mark or the player. Without room anywhere it is left out. The one that matters now goes first.
func _draw_titles() -> void:
	var font := WildTheme.BOLD_FONT
	var window := Rect2(Vector2.ZERO, size).grow(60.0)
	var taken: Array[Rect2] = [Rect2(pixel_of(_here()) - Vector2.ONE * 16.0, Vector2.ONE * 32.0)]
	var order: Array[MapMarker] = []
	for marker in _atlas.markers.all:
		var at := pixel_of(marker.at)
		if window.has_point(at):
			taken.append(Rect2(at - Vector2.ONE * BADGE, Vector2.ONE * BADGE * 2.0))
			order.append(marker)
	var rank := func(marker: MapMarker) -> int: return 0 if marker == chosen else (1 if marker == _hovered else (2 if marker == _atlas.markers.followed else 3))
	order.sort_custom(func(a: MapMarker, b: MapMarker) -> bool: return rank.call(a) < rank.call(b) if rank.call(a) != rank.call(b) else a.id < b.id)
	for marker in order:
		var points := WildTheme.scaled(21 if marker == chosen else 19)
		var wide := font.get_string_size(marker.title, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var gap := BADGE * (1.25 if marker == chosen else 1.0) + 5.0
		var at := pixel_of(marker.at)
		var places: Array[Vector2] = [Vector2(-wide * 0.5, gap), Vector2(-wide * 0.5, -gap - points), Vector2(gap, -points * 0.5), Vector2(-gap - wide, -points * 0.5)]
		var free := places.filter(func(place: Vector2) -> bool: return not taken.any(func(other: Rect2) -> bool: return other.intersects(Rect2(at + place, Vector2(wide, points)))))
		if free.is_empty() and marker != chosen and marker != _hovered:
			continue
		var area := Rect2(at + (places[0] if free.is_empty() else free[0]), Vector2(wide, points))
		taken.append(area)
		var spot := area.position + Vector2(0.0, points - 3.0)
		_marks.draw_string_outline(font, spot, marker.title, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 7, PAPER)
		_marks.draw_string(font, spot, marker.title, HORIZONTAL_ALIGNMENT_LEFT, -1, points, INK)
	# Places say their name from close by, or below the pointer.
	var small := WildTheme.scaled(17)
	for place in landmarks():
		if metres_per_pixel > 1.3 and place != _pointed:
			continue
		var at := pixel_of(place.at())
		var title := place.definition.display_name if _places.discoveries.has_found(place) else place.definition.display_name + " (heard of)"
		var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var area := Rect2(at + Vector2(-wide * 0.5, BADGE + 3.0), Vector2(wide, small))
		if not window.has_point(at) or (place != _pointed and taken.any(func(other: Rect2) -> bool: return other.intersects(area))):
			continue
		taken.append(area)
		_marks.draw_string_outline(font, area.position + Vector2(0.0, small - 3.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 7, PAPER)
		_marks.draw_string(font, area.position + Vector2(0.0, small - 3.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(INK, 0.85))


## The round sign of a mark, used by the map, the list and the compass.
static func draw_badge(on: Control, marker: MapMarker, at: Vector2, radius: float, alpha: float = 1.0) -> void:
	on.draw_circle(at + Vector2(0, 1.5), radius + 1.5, Color(0, 0, 0, 0.30 * alpha), true, -1.0, true)
	on.draw_circle(at, radius, Color(marker.tint(), alpha), true, -1.0, true)
	on.draw_arc(at, radius, 0.0, TAU, 40, Color(0.97, 0.93, 0.82, alpha), 1.6, true)
	var side := radius * 1.16
	on.draw_texture_rect(MapMarker.picture_of(marker.icon), Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(0.99, 0.96, 0.88, alpha))


func _draw_player() -> void:
	var at := pixel_of(_here())
	var yaw := _player.facing()
	if walker is Vector2 and route.size() > 1:
		for i in route.size() - 1:
			if Geometry2D.get_closest_point_to_segment(walker, route[i], route[i + 1]).distance_to(walker) < 1.0:
				yaw = atan2(-(route[i + 1] - route[i]).x, -(route[i + 1] - route[i]).y)
				break
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var side := ahead.orthogonal()
	var arrow := PackedVector2Array([at + ahead * 15.0, at - ahead * 9.0 + side * 10.0, at - ahead * 4.0, at - ahead * 9.0 - side * 10.0])
	var edge := PackedVector2Array([at + ahead * 21.0, at - ahead * 14.0 + side * 15.0, at - ahead * 7.5, at - ahead * 14.0 - side * 15.0])
	_marks.draw_colored_polygon(edge, Color(0.98, 0.94, 0.84))
	_marks.draw_colored_polygon(arrow, Color("a3301c"))


func _draw_scale() -> void:
	var metres := 50.0
	while metres / metres_per_pixel < 90.0:
		metres *= 2.0 if str(int(metres)).begins_with("5") or str(int(metres)).begins_with("1") else 2.5
	var wide := metres / metres_per_pixel
	var from := Vector2(26.0, size.y - 28.0)
	var text := "%d m" % metres if metres < 1000.0 else "%s km" % str(snappedf(metres / 1000.0, 0.1)).trim_suffix(".0")
	for pass_: Array in [[PAPER, 6.0], [INK, 2.0]]:
		_marks.draw_line(from, from + Vector2(wide, 0), pass_[0], pass_[1])
		for end: float in [0.0, wide]:
			_marks.draw_line(from + Vector2(end, -6), from + Vector2(end, 0), pass_[0], pass_[1])
	_marks.draw_string_outline(WildTheme.BOLD_FONT, from + Vector2(6, -10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, PAPER)
	_marks.draw_string(WildTheme.BOLD_FONT, from + Vector2(6, -10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	# North is up, always.
	var top := Vector2(size.x - 34.0, 62.0)
	_marks.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -30), top + Vector2(11, 6), top + Vector2(0, -2), top + Vector2(-11, 6)]), PAPER)
	_marks.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -25), top + Vector2(7.5, 2), top + Vector2(0, -4), top + Vector2(-7.5, 2)]), INK)
	_marks.draw_string_outline(WildTheme.HEADING_FONT, top + Vector2(-7, 26), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 7, PAPER)
	_marks.draw_string(WildTheme.HEADING_FONT, top + Vector2(-7, 26), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
