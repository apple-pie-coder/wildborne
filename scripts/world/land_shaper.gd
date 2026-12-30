class_name LandShaper
extends RefCounted
## Makes dug ground appear. Works the tiles out anew on worker threads and swaps all of them in
## one step, so that no gap ever opens between two.

var _world: GameWorld
## The slow part of a tile, which digging does not change.
var _surveys: Dictionary[Vector2i, Dictionary] = {}
var _due: Dictionary[Vector2i, bool] = {}
var _due_area := Rect2()
var _tasks: Dictionary[Vector2i, int] = {}
var _task_area := Rect2()
var _results: Dictionary[Vector2i, Dictionary] = {}
var _lock := Mutex.new()


func _init(world: GameWorld) -> void:
	_world = world


## Tiles that have to be made again, and where in them something changed.
func touch(tiles: Array[Vector2i], area: Rect2) -> void:
	for tile in tiles:
		_due[tile] = true
	_due_area = area if _due_area.size == Vector2.ZERO else _due_area.merge(area)


## Somebody holds a spade here. Does the slow part early.
func prepare(tile: Vector2i) -> void:
	if not _surveys.has(tile) and not _tasks.has(tile) and _world.terrain_at(tile) != null:
		_begin(tile, false)


func forget(tile: Vector2i) -> void:
	_surveys.erase(tile)


func is_busy() -> bool:
	return not _tasks.is_empty() or not _due.is_empty()


func advance() -> void:
	if not _tasks.is_empty():
		for tile in _tasks:
			if not WorkerThreadPool.is_task_completed(_tasks[tile]):
				return
		_swap()
	if _tasks.is_empty() and not _due.is_empty():
		_task_area = _due_area
		_due_area = Rect2()
		for tile in _due:
			if _world.terrain_at(tile) != null:
				_begin(tile, true)
		_due.clear()


## Everything that was dug is there on return.
func finish() -> void:
	while is_busy():
		for tile in _tasks:
			WorkerThreadPool.wait_for_task_completion(_tasks[tile])
			# So that it is not waited for twice.
			_tasks[tile] = -1
		_swap()
		advance()


## Waits for the worker threads. Must be called before the world goes away.
func stop() -> void:
	for tile in _tasks:
		if _tasks[tile] >= 0:
			WorkerThreadPool.wait_for_task_completion(_tasks[tile])
	_tasks.clear()
	_results.clear()
	_due.clear()


func _begin(tile: Vector2i, builds: bool) -> void:
	var known: Dictionary = _surveys.get(tile, {})
	var earth := _world.earth
	var sampler := _world.sampler
	_tasks[tile] = WorkerThreadPool.add_task(func() -> void:
		var survey := known if not known.is_empty() else TerrainChunk.survey(sampler, tile)
		var result := {"survey": survey}
		if builds:
			result["data"] = TerrainChunk.build(survey, earth.around(tile), earth.now)
		_lock.lock()
		_results[tile] = result
		_lock.unlock(), true, "Earthwork")


func _swap() -> void:
	var is_new := false
	for tile in _tasks:
		if _tasks[tile] >= 0:
			WorkerThreadPool.wait_for_task_completion(_tasks[tile])
		var result: Dictionary = _results[tile]
		if _world.terrain_at(tile) != null:
			_surveys[tile] = result["survey"]
			if result.has("data"):
				_world.reshape_tile(tile, result["data"])
				is_new = true
	_tasks.clear()
	_results.clear()
	if is_new:
		_world.ground_changed.emit(_task_area)
