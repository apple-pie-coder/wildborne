class_name TileStreamer
extends RefCounted
## Keeps the square tiles around a point ready: works them out on worker threads,
## nearest first, puts them into the world a little per frame and takes them away
## again when they are far behind.

## Tiles stay until they are this much further away than needed, so walking back and
## forth over a border does not load them again and again.
const LINGER := 1.25

var tile_size: float
var radius: float
## Tiles being worked out at the same time.
var at_once: int = 3

## func(tile: Vector2i) -> Variant, called on a worker thread.
var _compute: Callable
## func(tile: Vector2i, result: Variant) -> Array[Callable], the steps that add it.
var _arrive: Callable
## func(tile: Vector2i) -> void
var _leave: Callable
## func(tile: Vector2i) -> bool, whether there is anything at all.
var _exists: Callable

var _centre := Vector2.INF
var _present: Dictionary[Vector2i, bool] = {}
var _tasks: Dictionary[Vector2i, int] = {}
var _wanted: Array[Vector2i] = []
var _arriving: Vector2i
var _steps: Array[Callable] = []
var _results: Dictionary[Vector2i, Variant] = {}
var _lock := Mutex.new()


func _init(p_tile_size: float, p_radius: float, compute: Callable, arrive: Callable, leave: Callable, exists: Callable) -> void:
	tile_size = p_tile_size
	radius = p_radius
	_compute = compute
	_arrive = arrive
	_leave = leave
	_exists = exists


## Decides what is needed around a position. Cheap enough to call a few times a second.
func focus(at: Vector2) -> void:
	_centre = at
	for tile: Vector2i in _present.keys():
		if distance_to(tile) > radius * LINGER + tile_size * 0.25:
			_present.erase(tile)
			_leave.call(tile)
	_wanted.clear()
	var low := ((at - Vector2.ONE * radius) / tile_size).floor()
	var high := ((at + Vector2.ONE * radius) / tile_size).floor()
	for z in range(int(low.y), int(high.y) + 1):
		for x in range(int(low.x), int(high.x) + 1):
			var tile := Vector2i(x, z)
			if not _present.has(tile) and distance_to(tile) <= radius and _exists.call(tile):
				_wanted.append(tile)
	_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return distance_to(a) < distance_to(b))


## Starts work and adds finished tiles until the time is used up. A single step may
## go over it, so steps are kept small.
func advance(budget_usec: int) -> void:
	var started := Time.get_ticks_usec()
	_start_tasks()
	while Time.get_ticks_usec() - started < budget_usec:
		if _steps.is_empty() and not _take_finished():
			return
		if not _steps.is_empty():
			(_steps.pop_front() as Callable).call()
			if _steps.is_empty():
				_present[_arriving] = true


## Makes every tile within a distance ready before returning. For loading and teleports.
func finish(within: float) -> void:
	_complete_arrival()
	var tasks: Dictionary[Vector2i, int] = {}
	for tile in _wanted:
		if distance_to(tile) > within or _present.has(tile):
			continue
		if not _tasks.has(tile):
			_begin(tile, true)
		tasks[tile] = _tasks[tile]
	for tile in tasks:
		_put(tile, _collect(tile))


## Forgets a tile, so that it is worked out again.
func refresh(tile: Vector2i) -> void:
	if _present.has(tile):
		_present.erase(tile)
		_leave.call(tile)
		_wanted.push_front(tile)


func is_present(tile: Vector2i) -> bool:
	return _present.has(tile)


## How far around the centre everything is ready.
func covered_radius() -> float:
	var covered := radius
	for tile in _wanted:
		if not _present.has(tile):
			covered = minf(covered, distance_to(tile))
	return covered


## 0 to 1 for everything within a distance.
func progress(within: float) -> float:
	var missing := 0
	for tile in _wanted:
		missing += int(not _present.has(tile) and distance_to(tile) <= within)
	var ready := 0
	for tile in _present:
		ready += int(distance_to(tile) <= within)
	return ready / float(maxi(ready + missing, 1))


## Waits for the worker threads. Must be called before the owner goes away.
func stop() -> void:
	for tile in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[tile])
	_tasks.clear()
	_results.clear()
	_steps.clear()
	_wanted.clear()


## From the centre to the closest point of a tile.
func distance_to(tile: Vector2i) -> float:
	var half := tile_size * 0.5
	var gap := (_centre - Vector2(tile) * tile_size - Vector2(half, half)).abs() - Vector2(half, half)
	return gap.max(Vector2.ZERO).length()


func _start_tasks() -> void:
	for tile in _wanted:
		if _tasks.size() >= at_once:
			return
		if not _present.has(tile) and not _tasks.has(tile) and not (_arriving == tile and not _steps.is_empty()):
			_begin(tile, false)


func _begin(tile: Vector2i, urgent: bool) -> void:
	_tasks[tile] = WorkerThreadPool.add_task(func() -> void:
		var result: Variant = _compute.call(tile)
		_lock.lock()
		_results[tile] = result
		_lock.unlock(), urgent, "Tile")


func _take_finished() -> bool:
	for tile in _tasks:
		if not WorkerThreadPool.is_task_completed(_tasks[tile]):
			continue
		var result: Variant = _collect(tile)
		# The player may have left in the meantime.
		if distance_to(tile) <= radius * LINGER and not _present.has(tile):
			_arriving = tile
			_steps = _arrive.call(tile, result)
			if _steps.is_empty():
				_present[tile] = true
		return true
	return false


func _collect(tile: Vector2i) -> Variant:
	WorkerThreadPool.wait_for_task_completion(_tasks[tile])
	_tasks.erase(tile)
	_lock.lock()
	var result: Variant = _results[tile]
	_results.erase(tile)
	_lock.unlock()
	return result


func _put(tile: Vector2i, result: Variant) -> void:
	for step: Callable in _arrive.call(tile, result):
		step.call()
	_present[tile] = true


func _complete_arrival() -> void:
	if _steps.is_empty():
		return
	for step in _steps:
		step.call()
	_steps.clear()
	_present[_arriving] = true
