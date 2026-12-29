class_name WayFinder
extends RefCounted
## Whether one can walk from the start to a spot. Rivers can be swum, the sea is left out.
## Remembers the ways it found, so that the next one only has to lead to one of them.

const STEP := 8.0
## Rise over run. The player manages a little more than this.
const TOO_STEEP := 0.85
const DEEPEST := -1.0

var _land: TerrainSampler
var _start: Vector2i
var _heights: Dictionary[Vector2i, float] = {}
var _connected: Dictionary[Vector2i, bool] = {}


func _init(land: TerrainSampler) -> void:
	_land = land
	_start = _cell(Vector2(land.spawn_point.x, land.spawn_point.z))
	_connected[_start] = true


func leads_to(at: Vector2) -> bool:
	var from := _cell(at)
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	# Cells by their distance to the start. The closest one is always looked at first.
	var rings: Array[Array] = []
	var nearest := _put(rings, from)
	while nearest < rings.size():
		if rings[nearest].is_empty():
			nearest += 1
			continue
		var cell: Vector2i = rings[nearest].pop_back()
		if _connected.has(cell):
			while came[cell] != cell:
				_connected[cell] = true
				cell = came[cell]
			_connected[cell] = true
			return true
		var here := _height(cell)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var next := cell + Vector2i(dx, dz)
				if came.has(next) or not _land.is_inside(next.x * STEP, next.y * STEP):
					continue
				var there := _height(next)
				if there > DEEPEST and absf(there - here) < TOO_STEEP * STEP * Vector2(dx, dz).length():
					came[next] = cell
					nearest = mini(nearest, _put(rings, next))
	return false


func _put(rings: Array[Array], cell: Vector2i) -> int:
	var far := int(Vector2(cell - _start).length())
	while rings.size() <= far:
		rings.append([])
	rings[far].append(cell)
	return far


func _height(cell: Vector2i) -> float:
	if not _heights.has(cell):
		_heights[cell] = _land.height(cell.x * STEP, cell.y * STEP)
	return _heights[cell]


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / STEP).round())
