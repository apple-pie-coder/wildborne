class_name MapSurvey
extends RefCounted
## Measures the whole world for the map, on other threads while the game already runs, and
## keeps the result on disk. The shader turns it into a drawing.

signal finished

const FORMAT := 2
const PIXELS := 1024
const TINTS := 256
const STRIP := 32
const FOLDER := "user://maps"
const KEPT := 6
## Deeper than this has to be swum.
const DEEP := 1.0

## Red is the height of the ground, green the depth of the water, below zero on land.
var land: Image
## Half grey at the water's edge, white from two metres of depth. Mixing neighbours of this
## gives a clean coast at every scale.
var water: Image
## The colour of the country, and how wooded it is.
var tint: Image
## For finding a way: one byte per square of ExploredLand. 0 cannot be crossed, otherwise the
## effort, from 10 for level ground.
var effort := PackedByteArray()
var is_done: bool = false

var _sampler: TerrainSampler
var _task: int = -1
var _strips: Array[Dictionary] = []


func _init(sampler: TerrainSampler) -> void:
	_sampler = sampler


## Returns at once. `finished` follows, or already happened when the disk knew the land.
func begin() -> void:
	if is_done or _task >= 0:
		return
	if _load():
		is_done = true
		finished.emit()
		return
	_strips.resize(PIXELS / STRIP)
	_task = WorkerThreadPool.add_group_task(_measure_strip, _strips.size(), maxi(OS.get_processor_count() / 2, 1), false, "Draw the map")


## Call now and then until it is done.
func poll() -> void:
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		wait()


## Blocks until the threads are through. Needed before the world goes away.
func wait() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	_join()
	_strips.clear()
	is_done = true
	_save()
	finished.emit()


func _measure_strip(index: int) -> void:
	var step := _sampler.half_size * 2.0 / PIXELS
	var values := PackedFloat32Array()
	values.resize(STRIP * PIXELS * 2)
	var wet := PackedByteArray()
	wet.resize(STRIP * PIXELS)
	var i := 0
	for row in range(index * STRIP, (index + 1) * STRIP):
		var z := (row + 0.5) * step - _sampler.half_size
		for column in PIXELS:
			var here := _sampler.sample((column + 0.5) * step - _sampler.half_size, z)
			values[i] = here.x
			values[i + 1] = here.y - here.x
			wet[i / 2] = clampi(roundi(127.5 + (here.y - here.x) * 63.75), 0, 255)
			i += 2
	var colours := PackedByteArray()
	var each := PIXELS / TINTS
	for row in range(index * STRIP / each, (index + 1) * STRIP / each):
		for column in TINTS:
			var x := (column + 0.5) * step * each - _sampler.half_size
			var z := (row + 0.5) * step * each - _sampler.half_size
			var at := ((row * each) % STRIP + each / 2) * PIXELS + column * each + each / 2
			var ground := values[at * 2]
			var biome := _sampler.biome_at(x, z)
			var woods := _sampler.cover(x, z, ground).r if values[at * 2 + 1] < 0.0 else 0.0
			var colour := biome.map_colour if biome != null else Color(0.55, 0.60, 0.27).lerp(Color(0.17, 0.33, 0.16), woods)
			colours.append_array([roundi(colour.r * 255.0), roundi(colour.g * 255.0), roundi(colour.b * 255.0), roundi(clampf(woods, 0.0, 1.0) * 255.0)])
	_strips[index] = {"values": values, "wet": wet, "colours": colours, "effort": _effort_of(values, step)}


## How hard each square of 32 m is to cross.
func _effort_of(values: PackedFloat32Array, step: float) -> PackedByteArray:
	var found := PackedByteArray()
	var each := PIXELS / ExploredLand.SIDE
	for row in STRIP / each:
		for column in ExploredLand.SIDE:
			var wet := 0
			var climb := 0.0
			for part in each * each:
				var at := (row * each + part / each) * PIXELS + column * each + part % each
				if values[at * 2 + 1] > DEEP:
					wet += 1
				if part % each < each - 1:
					climb += absf(values[at * 2 + 2] - values[at * 2]) / step
			var share := wet / float(each * each)
			climb /= each * (each - 1)
			# A river can be swum, a lake or the sea has to be walked around.
			found.append(0 if share > 0.6 or climb > 1.3 else mini(roundi(10.0 * (1.0 + share * 2.0 + climb * 2.5)), 255))
	return found


func _join() -> void:
	var values := PackedFloat32Array()
	var wet := PackedByteArray()
	var colours := PackedByteArray()
	effort.clear()
	for strip in _strips:
		values.append_array(strip["values"])
		wet.append_array(strip["wet"])
		colours.append_array(strip["colours"])
		effort.append_array(strip["effort"])
	land = Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGF, values.to_byte_array())
	# Half as many bits can be smoothed by every graphics chip.
	land.convert(Image.FORMAT_RGH)
	water = Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_L8, wet)
	tint = Image.create_from_data(TINTS, TINTS, false, Image.FORMAT_RGBA8, colours)


func _path() -> String:
	return FOLDER.path_join("%d_%d_%d.map" % [_sampler.world_seed, _sampler.version, FORMAT])


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var half_done := _path() + ".part"
	var file := FileAccess.open_compressed(half_done, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return
	for part: PackedByteArray in [land.get_data(), water.get_data(), tint.get_data(), effort]:
		file.store_buffer(part)
	file.close()
	DirAccess.rename_absolute(half_done, _path())
	# It can always be measured again, so only the latest few are worth the space.
	var files := Array(DirAccess.get_files_at(FOLDER)).filter(func(name_: String) -> bool: return name_.ends_with(".map"))
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(FOLDER.path_join(a)) > FileAccess.get_modified_time(FOLDER.path_join(b)))
	for old: String in files.slice(KEPT):
		DirAccess.remove_absolute(FOLDER.path_join(old))


func _load() -> bool:
	if not FileAccess.file_exists(_path()):
		return false
	var file := FileAccess.open_compressed(_path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null or file.get_length() != PIXELS * PIXELS * 5 + TINTS * TINTS * 4 + ExploredLand.SIDE * ExploredLand.SIDE:
		return false
	land = Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGH, file.get_buffer(PIXELS * PIXELS * 4))
	water = Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_L8, file.get_buffer(PIXELS * PIXELS))
	tint = Image.create_from_data(TINTS, TINTS, false, Image.FORMAT_RGBA8, file.get_buffer(TINTS * TINTS * 4))
	effort = file.get_buffer(ExploredLand.SIDE * ExploredLand.SIDE)
	return true
