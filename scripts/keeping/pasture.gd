class_name Pasture
extends RefCounted
## The ground that animals can reach from a place without passing a wall, a fence or a gate that
## is shut. Small enough and closed all around, it is a pen.

const CELL := 1.2
## More than this is open country.
const MOST_CELLS := 1100
## A body that wants through: as wide as a hen and as tall as a wolf that would like to get in.
const BODY_RADIUS := 0.12
const BODY_HEIGHT := 0.9
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var middle := Vector3.ZERO
var cells: Dictionary[Vector2i, bool] = {}
## Nothing gets in and nothing gets out.
var is_closed: bool = false
## It would be closed, if only a gate or a door in it were shut.
var has_open_gate: bool = false
## Everything about it is known. Finding out takes a few frames, see `look_on`.
var is_done: bool = false

var _world: GameWorld
var _walls: Array[Building] = []
var _frames: Array[Transform3D] = []
var _open: Array[Vector2i] = []
var _heights: Dictionary[Vector2i, float] = {}
var _as_if_shut: bool = false


static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


## Looks at all of it at once.
static func measure(at: Vector3, world: GameWorld, buildings: BuildingField) -> Pasture:
	var found := Pasture.new()
	found.begin(at, world, buildings)
	while not found.is_done:
		found.look_on(1000)
	return found


func begin(at: Vector3, world: GameWorld, buildings: BuildingField) -> void:
	middle = at
	_world = world
	_walls = buildings.near(at, sqrt(MOST_CELLS) * CELL)
	for building in _walls:
		_frames.append(building.frame.affine_inverse())
	if _walls.is_empty():
		is_done = true
	else:
		_start()


## Goes on looking, so many cells further.
func look_on(count: int) -> void:
	while count > 0 and not is_done:
		count -= 1
		if _open.is_empty():
			_finish(true)
		else:
			_look_from(_open.pop_back())
			if cells.size() > MOST_CELLS:
				_finish(false)


func area() -> float:
	return cells.size() * CELL * CELL


## Whether a place lies in it, or right beside it.
func holds(at: Vector3) -> bool:
	var cell := cell_of(at)
	if cells.has(cell):
		return true
	return WAYS.any(func(way: Vector2i) -> bool: return cells.has(cell + way))


## Some place in it, or its middle.
func any_place(random: RandomNumberGenerator) -> Vector3:
	if cells.is_empty():
		return middle
	var cell: Vector2i = cells.keys()[random.randi() % cells.size()]
	return Vector3((cell.x + 0.5) * CELL, middle.y, (cell.y + 0.5) * CELL)


func _start() -> void:
	var first := cell_of(middle)
	_open = [first]
	_heights = {first: middle.y}
	cells = {first: true}


func _finish(found_an_end: bool) -> void:
	if _as_if_shut:
		has_open_gate = found_an_end
	else:
		is_closed = found_an_end
	if found_an_end or _as_if_shut:
		is_done = true
		if not found_an_end:
			cells.clear()
		_open.clear()
		_heights.clear()
		_walls = []
		return
	# Open country. Would it be a pen with every gate shut?
	_as_if_shut = true
	_start()


func _look_from(cell: Vector2i) -> void:
	var from := Vector3((cell.x + 0.5) * CELL, _heights[cell], (cell.y + 0.5) * CELL)
	if cell == cell_of(middle):
		from = middle
	for way in WAYS:
		var next := cell + way
		if cells.has(next):
			continue
		var to := Vector3((next.x + 0.5) * CELL, 0.0, (next.y + 0.5) * CELL)
		to.y = _world.height_at(to.x, to.z)
		if absf(to.y - from.y) > CELL * 1.6 or _world.water_level_at(to.x, to.z) - to.y > 0.6 or _is_stopped(from, to):
			continue
		cells[next] = true
		_heights[next] = to.y
		_open.append(next)


func _is_stopped(from: Vector3, to: Vector3) -> bool:
	for i in _walls.size():
		if _walls[i].stops(_frames[i] * from, _frames[i] * to, BODY_RADIUS, BODY_HEIGHT, _as_if_shut):
			return true
	return false
