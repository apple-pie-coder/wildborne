class_name WorldChanges
extends RefCounted
## What the player changed, kept apart from the generated world. The world is
## rebuilt from its seed and these changes are laid over it.
##
## Ids are unique in the whole world, so one list serves all chunks, loaded or not.

## Resource id to the in-game minute it was harvested.
var harvested: Dictionary[StringName, float] = {}
## Resource id to the effort already put into it.
var progress: Dictionary[StringName, float] = {}
## Garden beds dug so far.
var beds_dug: int = 0

## Worker threads read a copy that is replaced as a whole and never changed.
var _shared: Dictionary[StringName, float] = {}
var _lock := Mutex.new()


func mark(id: StringName, minute: float) -> void:
	progress.erase(id)
	harvested[id] = minute
	_share()


func restore(ids: Array[StringName]) -> void:
	for id in ids:
		harvested.erase(id)
	_share()


## What was harvested, safe to read on a worker thread.
func harvested_copy() -> Dictionary[StringName, float]:
	_lock.lock()
	var copy := _shared
	_lock.unlock()
	return copy


func to_data() -> Dictionary:
	var done := {}
	for id in harvested:
		done[String(id)] = harvested[id]
	var started := {}
	for id in progress:
		started[String(id)] = progress[id]
	return {"harvested": done, "progress": started, "beds_dug": beds_dug}


func load_data(data: Dictionary) -> void:
	harvested.clear()
	progress.clear()
	_read(data.get("harvested"), harvested)
	_read(data.get("progress"), progress)
	var beds: Variant = data.get("beds_dug")
	beds_dug = maxi(int(beds), 0) if beds is float or beds is int else 0
	_share()


func _share() -> void:
	var copy := harvested.duplicate()
	_lock.lock()
	_shared = copy
	_lock.unlock()


func _read(source: Variant, into: Dictionary[StringName, float]) -> void:
	if source is Dictionary:
		for id: Variant in source:
			if source[id] is float or source[id] is int:
				into[StringName(str(id))] = float(source[id])
