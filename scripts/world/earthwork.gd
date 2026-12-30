class_name Earthwork
extends RefCounted
## Ground that the player moved: new heights for single points of the one-metre grid, kept
## apart from the generated land and laid over it, like WorldChanges.

const SIDE := TerrainChunk.SIZE
## Ground can be raised or lowered by this much in all.
const MOST := 3.0
## Bare soil stays bare for so many days, and is grown over after so many.
const BARE_DAYS := 3.0
const GROWN_DAYS := 9.0
## No save has more points than this. A square kilometre of terraces.
const MOST_POINTS := 1000000

## Goes up with every change.
var revision: int = 0
## The lived minute that decides how much has grown over. Set by the world.
var now: float = 0.0

## Tile to its points. A point is z * SIDE + x, and holds its height and the lived minute it was
## last worked at. Inner tables are replaced and never changed, so worker threads may read them.
var _tiles: Dictionary[Vector2i, Dictionary] = {}
var _shared: Dictionary[Vector2i, Dictionary] = {}
var _shared_revision: int = 0
## Tile to the revision that last changed how it looks.
var _changed: Dictionary[Vector2i, int] = {}
var _lock := Mutex.new()


func is_empty() -> bool:
	return _tiles.is_empty()


func size() -> int:
	var count := 0
	for tile in _tiles:
		count += _tiles[tile].size()
	return count


## The height a point was given, or NAN where nobody dug.
func height_of(point: Vector2i) -> float:
	var tile := _tile_of(point)
	if not _tiles.has(tile):
		return NAN
	var known: Variant = _tiles[tile].get(_index_of(point, tile))
	return (known as Vector2).x if known != null else NAN


## Gives points new heights. Returns the tiles that look different now.
func work(heights: Dictionary[Vector2i, float], minute: float) -> Array[Vector2i]:
	var fresh: Dictionary[Vector2i, Dictionary] = {}
	for point in heights:
		var tile := _tile_of(point)
		if not fresh.has(tile):
			fresh[tile] = _tiles[tile].duplicate() if _tiles.has(tile) else _new_table()
		fresh[tile][_index_of(point, tile)] = Vector2(heights[point], minute)
	for tile in fresh:
		_tiles[tile] = fresh[tile]
	revision += 1
	var touched := tiles_showing(heights.keys())
	for tile in touched:
		_changed[tile] = revision
	_share()
	return touched


## Whether a tile that was worked out at a revision is out of date.
func has_changed(tile: Vector2i, since: int) -> bool:
	return _changed.get(tile, 0) > since


## Every worked point that a tile shows, one row beyond its border included, from its own
## corner. With the revision it belongs to. Safe on a worker thread.
func around(tile: Vector2i) -> Dictionary:
	_lock.lock()
	var tiles := _shared
	var known := _shared_revision
	_lock.unlock()
	var points: Dictionary[Vector2i, Vector2] = {}
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var table: Variant = tiles.get(tile + Vector2i(dx, dz))
			if table == null:
				continue
			for index: int in table:
				@warning_ignore("integer_division")
				var local := Vector2i(index % SIDE + dx * SIDE, index / SIDE + dz * SIDE)
				if local.x >= -1 and local.y >= -1 and local.x <= SIDE + 1 and local.y <= SIDE + 1:
					points[local] = table[index]
	return {"points": points, "revision": known}


## The tiles whose ground any of these points belongs to.
static func tiles_showing(points: Array) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for point: Vector2i in points:
		var home := _tile_of(point)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var tile := home + Vector2i(dx, dz)
				var local := point - tile * SIDE
				if local.x >= -1 and local.y >= -1 and local.x <= SIDE + 1 and local.y <= SIDE + 1 and tile not in found:
					found.append(tile)
	return found


## How bare soil still is, from 1 right after it was dug to 0 when it is grown over.
static func bareness(minutes: float) -> float:
	return 1.0 - smoothstep(BARE_DAYS, GROWN_DAYS, minutes / WorldClock.MINUTES_PER_DAY)


## Tiles where something is still growing over.
func bare_tiles() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for tile in _tiles:
		if _tiles[tile].values().any(func(point: Vector2) -> bool: return now - point.y > BARE_DAYS * WorldClock.MINUTES_PER_DAY and now - point.y < (GROWN_DAYS + 1.0) * WorldClock.MINUTES_PER_DAY):
			found.append(tile)
	return found


## Numbers in one row for every tile: point, height in millimetres, minute, and so on.
func to_data() -> Array:
	var data := []
	for tile in _tiles:
		var row := []
		for index: int in _tiles[tile]:
			var point: Vector2 = _tiles[tile][index]
			row.append_array([index, roundi(point.x * 1000.0), roundi(point.y)])
		data.append({"tile": [tile.x, tile.y], "points": row})
	return data


func load_data(data: Variant) -> void:
	_tiles.clear()
	_changed.clear()
	var count := 0
	for entry: Variant in data if data is Array else []:
		var where := Saved.numbers(entry.get("tile"), 2) if entry is Dictionary else PackedFloat64Array()
		var row: Variant = entry.get("points") if entry is Dictionary else null
		if where.is_empty() or not row is Array or maxf(absf(where[0]), absf(where[1])) > 1000.0:
			continue
		var table := _new_table()
		for i in range(0, (row as Array).size() - 2, 3):
			var point := Saved.numbers([row[i], row[i + 1], row[i + 2]], 3)
			if point.is_empty() or point[0] < 0.0 or point[0] >= SIDE * SIDE or absf(point[1]) > 1000000.0 or point[2] < 0.0 or point[2] > WorldClock.LATEST:
				continue
			table[int(point[0])] = Vector2(point[1] / 1000.0, point[2])
			count += 1
			if count > MOST_POINTS:
				break
		if not table.is_empty():
			_tiles[Vector2i(int(where[0]), int(where[1]))] = table
	revision += 1
	_share()


func _share() -> void:
	_lock.lock()
	_shared = _tiles.duplicate()
	_shared_revision = revision
	_lock.unlock()


static func _new_table() -> Dictionary:
	var table: Dictionary[int, Vector2] = {}
	return table


static func _tile_of(point: Vector2i) -> Vector2i:
	return Vector2i(floori(point.x / float(SIDE)), floori(point.y / float(SIDE)))


static func _index_of(point: Vector2i, tile: Vector2i) -> int:
	return (point.y - tile.y * SIDE) * SIDE + point.x - tile.x * SIDE
