class_name Meadow
extends RefCounted
## Grass that was cut, and how it grows again. The land itself never changes for it.

## Side of the squares that are cut, and of the pieces that are drawn anew together.
const CELL := 0.6
## What a knife cuts there.
const GIVES := &"cut_grass"
const PIECE := 14
## Lived days until it stands as high as before. In winter nothing grows.
const GROWS_DAYS := 6.0
const CUT_RADIUS := 0.85
## Tufts that a square metre needs to be worth cutting, 0 to 1.
const HIGH := 0.32
## So many squares are remembered. The oldest grow back first.
const MOST := 4000

## The lived minute at which each square was cut.
var cut_at: Dictionary[Vector2i, float] = {}

var _world: GameWorld


func setup(world: GameWorld) -> void:
	_world = world
	world.clock.hour_lived.connect(func(_day: int, hour: int, _clock_hour: int) -> void:
		if hour % 6 == 0:
			grow())


static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


## Whether there is anything to cut at a place.
func is_high(at: Vector3) -> bool:
	if cut_at.has(cell_of(at)) or _world.is_underground(at) or _world.cover.covers(Vector2(at.x, at.z)):
		return false
	if _world.weather.ground.snow_at(_world.weather.warmth_of(at)) > 0.06:
		return false
	return _world.grass_at(at.x, at.z) > HIGH


## Cuts all around a place. Returns how many bundles that makes.
func cut(at: Vector3) -> int:
	if not is_high(at):
		return 0
	var middle := cell_of(at)
	var reach := ceili(CUT_RADIUS / CELL)
	var many := 0
	var now := _world.clock.lived_minutes()
	for z in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, z)
			if Vector2(x, z).length() * CELL <= CUT_RADIUS and not cut_at.has(cell):
				cut_at[cell] = now
				many += 1
	while cut_at.size() > MOST:
		cut_at.erase(cut_at.keys()[0])
	_show(_pieces_around(middle, reach))
	return clampi(roundi(many / 3.0), 1, 2)


## What was cut long enough ago is high again.
func grow() -> void:
	if _world.clock.season() == Calendar.Season.WINTER or cut_at.is_empty():
		return
	var now := _world.clock.lived_minutes()
	var pieces: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cut_at.keys():
		if now - cut_at[cell] > GROWS_DAYS * WorldClock.MINUTES_PER_DAY:
			cut_at.erase(cell)
			pieces[_piece_of(cell)] = true
	_show(pieces)


static func _piece_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / PIECE), floori(float(cell.y) / PIECE))


static func _pieces_around(cell: Vector2i, reach: int) -> Dictionary[Vector2i, bool]:
	var pieces: Dictionary[Vector2i, bool] = {}
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		pieces[_piece_of(cell + corner * reach)] = true
	return pieces


func _show(pieces: Dictionary[Vector2i, bool]) -> void:
	for piece in pieces:
		var corner := piece * PIECE
		var cells: Dictionary[Vector2i, bool] = {}
		for z in PIECE:
			for x in PIECE:
				if cut_at.has(corner + Vector2i(x, z)):
					cells[Vector2i(x, z)] = true
		_world.mown.set_patch(hash(piece), Transform2D(0.0, Vector2(corner) * CELL), cells, CELL)


func to_data() -> Array:
	return cut_at.keys().map(func(cell: Vector2i) -> Array: return [cell.x, cell.y, roundi(cut_at[cell])])


func load_data(data: Variant) -> void:
	cut_at.clear()
	_world.mown.clear()
	if not data is Array:
		return
	var pieces: Dictionary[Vector2i, bool] = {}
	for entry: Variant in data:
		var numbers := Saved.numbers(entry, 3)
		if numbers.is_empty() or cut_at.size() >= MOST or absf(numbers[0]) > 1e6 or absf(numbers[1]) > 1e6:
			continue
		var cell := Vector2i(int(numbers[0]), int(numbers[1]))
		cut_at[cell] = minf(numbers[2], _world.clock.lived_minutes())
		pieces[_piece_of(cell)] = true
	_show(pieces)
