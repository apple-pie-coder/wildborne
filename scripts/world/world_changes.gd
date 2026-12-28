class_name WorldChanges
extends RefCounted
## What the player changed, kept apart from the generated world. The world is
## rebuilt from its seed and these changes are laid over it.

## Resource id to the in-game minute it was harvested.
var harvested: Dictionary[StringName, float] = {}
## Resource id to the effort already put into it.
var progress: Dictionary[StringName, float] = {}


func to_data() -> Dictionary:
	var done := {}
	for id in harvested:
		done[String(id)] = harvested[id]
	var started := {}
	for id in progress:
		started[String(id)] = progress[id]
	return {"harvested": done, "progress": started}


func load_data(data: Dictionary) -> void:
	harvested.clear()
	progress.clear()
	_read(data.get("harvested"), harvested)
	_read(data.get("progress"), progress)


func _read(source: Variant, into: Dictionary[StringName, float]) -> void:
	if source is Dictionary:
		for id: Variant in source:
			if source[id] is float or source[id] is int:
				into[StringName(str(id))] = float(source[id])
