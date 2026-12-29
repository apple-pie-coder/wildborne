class_name ExploredLand
extends RefCounted
## Which parts of the world the player has seen: one bit for each square of a fixed grid.

## Squares that were never seen before came into sight.
signal seen_more(squares: int)

const SIDE := 256
## How far one sees over level ground, and how much farther from every metre of height.
const SIGHT_M := 110.0
const FARTHER_PER_METRE := 1.1
const FARTHEST_M := 380.0

## Goes up with every change, so that pictures of it know when they are old.
var version: int = 0

var _size: float
var _cell: float
var _bits := PackedByteArray()
var _last := Vector2i(-1, -1)


func _init(world_size: float) -> void:
	_size = world_size
	_cell = world_size / SIDE
	_bits.resize(SIDE * SIDE / 8)


func cell_at(at: Vector2) -> Vector2i:
	return Vector2i(((at + Vector2.ONE * _size * 0.5) / _cell).floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (SIDE - 1))


func knows(at: Vector2) -> bool:
	return knows_cell(cell_at(at))


func knows_cell(cell: Vector2i) -> bool:
	var i := cell.x + cell.y * SIDE
	return _bits[i >> 3] & (1 << (i & 7)) != 0


## Somebody stands at this place, at this height above the sea. Cheap to call often.
## `sight` is more than one for eyes that know what to look for.
func look_from(at: Vector2, height: float, sight: float = 1.0) -> void:
	var here := cell_at(at)
	if here != _last:
		_last = here
		# Small old worlds would be known after ten steps, so sight shrinks with them.
		reveal(at.clamp(Vector2.ONE * _size * -0.5, Vector2.ONE * _size * 0.5), minf(SIGHT_M + maxf(height, 0.0) * FARTHER_PER_METRE, minf(FARTHEST_M, _size * 0.12)) * sight)


func reveal(at: Vector2, radius: float) -> void:
	var middle := (at + Vector2.ONE * _size * 0.5) / _cell
	var reach := radius / _cell
	var news := 0
	for row in range(maxi(floori(middle.y - reach), 0), mini(ceili(middle.y + reach), SIDE)):
		for column in range(maxi(floori(middle.x - reach), 0), mini(ceili(middle.x + reach), SIDE)):
			if Vector2(column + 0.5, row + 0.5).distance_to(middle) > reach:
				continue
			var i := column + row * SIDE
			if _bits[i >> 3] & (1 << (i & 7)) == 0:
				_bits[i >> 3] |= 1 << (i & 7)
				news += 1
	if news > 0:
		version += 1
		seen_more.emit(news)


## Share of the world, 0 to 1.
func share() -> float:
	var known := 0
	for part in _bits:
		while part != 0:
			known += part & 1
			part >>= 1
	return known / float(SIDE * SIDE)


## White where the land is known.
func picture() -> Image:
	var shades := PackedByteArray()
	shades.resize(SIDE * SIDE)
	for i in shades.size():
		if _bits[i >> 3] & (1 << (i & 7)) != 0:
			shades[i] = 255
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_L8, shades)


func to_data() -> String:
	return Marshalls.raw_to_base64(_bits.compress(FileAccess.COMPRESSION_ZSTD))


## Returns whether the data made sense. Otherwise nothing is known.
func load_data(data: Variant) -> bool:
	_bits.fill(0)
	_last = Vector2i(-1, -1)
	version += 1
	if not data is String or (data as String).is_empty() or (data as String).length() > 40000:
		return false
	if (data as String).length() % 4 != 0 or RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(data) == null:
		return false
	var packed := Marshalls.base64_to_raw(data)
	if packed.is_empty():
		return false
	var bits := packed.decompress(_bits.size(), FileAccess.COMPRESSION_ZSTD)
	if bits.size() != _bits.size():
		return false
	_bits = bits
	return true
