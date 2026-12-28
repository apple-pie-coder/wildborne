class_name RouteFinder
extends RefCounted
## The easiest way over land the player already knows.

var _size: float
var _cell: float
var _grid := AStarGrid2D.new()
var _effort: PackedByteArray
var _known: ExploredLand
var _known_version: int = -1


func _init(world_size: float, effort: PackedByteArray, known: ExploredLand) -> void:
	_size = world_size
	_cell = world_size / ExploredLand.SIDE
	_effort = effort
	_known = known
	_grid.region = Rect2i(0, 0, ExploredLand.SIDE, ExploredLand.SIDE)
	_grid.cell_size = Vector2.ONE * _cell
	_grid.offset = Vector2.ONE * (_cell * 0.5 - world_size * 0.5)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


## Points from one place to the other, both included. Empty when no way is known.
func find(from: Vector2, to: Vector2) -> PackedVector2Array:
	_refresh()
	var start := _known.cell_at(from)
	var end := _known.cell_at(to)
	if not _known.knows_cell(end):
		return PackedVector2Array()
	# Whoever stands on a rock or in a stream still gets away from there.
	var opened: Array[Vector2i] = []
	for cell: Vector2i in [start, end]:
		if _grid.is_point_solid(cell):
			_grid.set_point_solid(cell, false)
			opened.append(cell)
	var points := _grid.get_point_path(start, end)
	for cell in opened:
		_grid.set_point_solid(cell, true)
	if points.is_empty():
		return points
	points[0] = from
	points[points.size() - 1] = to
	if points.size() == 1:
		points.append(to)
	return _straighten(points)


## Metres of walking that a way is worth: longer over steep or wet ground.
func effort_of(points: PackedVector2Array) -> float:
	var sum := 0.0
	for i in points.size() - 1:
		var gap := points[i].distance_to(points[i + 1])
		var parts := maxi(ceili(gap / _cell), 1)
		for part in parts:
			var cell := _known.cell_at(points[i].lerp(points[i + 1], (part + 0.5) / parts))
			sum += gap / parts * maxf(_effort[cell.x + cell.y * ExploredLand.SIDE] / 10.0, 1.0)
	return sum


func _refresh() -> void:
	if _known_version == _known.version:
		return
	_known_version = _known.version
	for i in _effort.size():
		var cell := Vector2i(i % ExploredLand.SIDE, i / ExploredLand.SIDE)
		var is_open := _effort[i] > 0 and _known.knows_cell(cell)
		_grid.set_point_solid(cell, not is_open)
		if is_open:
			_grid.set_point_weight_scale(cell, _effort[i] / 10.0)


## Takes out corners that only come from the grid.
func _straighten(points: PackedVector2Array) -> PackedVector2Array:
	var kept := PackedVector2Array([points[0]])
	var i := 0
	while i < points.size() - 1:
		var next := i + 1
		# The longest piece that can be walked straight. Trying every length would take long.
		for ahead: int in [96, 64, 48, 32, 24, 16, 12, 8, 6, 4, 3, 2]:
			var far := i + ahead
			if far < points.size() and _is_easy(points[i], points[far], points.slice(i, far + 1)):
				next = far
				break
		kept.append(points[next])
		i = next
	return kept


func _is_easy(from: Vector2, to: Vector2, around: PackedVector2Array) -> bool:
	var parts := maxi(ceili(from.distance_to(to) / (_cell * 0.5)), 1)
	# Looks to both sides as well, so that no corner is cut through the water.
	var aside := (to - from).normalized().orthogonal() * _cell * 0.3
	for part in range(1, parts):
		var spot := from.lerp(to, part / float(parts))
		if _grid.is_point_solid(_known.cell_at(spot + aside)) or _grid.is_point_solid(_known.cell_at(spot - aside)):
			return false
	return effort_of(PackedVector2Array([from, to])) <= effort_of(around) * 1.03
