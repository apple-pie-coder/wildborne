class_name SaveMigrator
extends RefCounted
## Brings saves from older schema versions up to date, one version at a time.

## Raise this whenever the shape of the payload changes, and add the step below.
const CURRENT_VERSION := 1

## Maps a version to the Callable(Dictionary) -> Dictionary that leads to the next.
var steps: Dictionary[int, Callable] = {}
var target_version: int = CURRENT_VERSION


## Returns {"payload"} or {"error"}. The input is never modified.
func migrate(payload: Dictionary, version: int) -> Dictionary:
	if version > target_version:
		return {"error": "this save was made by a newer version of the game"}
	if version < 1:
		return {"error": "this save has no valid version"}
	var data: Dictionary = payload.duplicate(true)
	for from in range(version, target_version):
		if not steps.has(from):
			return {"error": "saves from version %d can no longer be opened" % from}
		var result: Variant = steps[from].call(data)
		if not result is Dictionary:
			return {"error": "updating the save from version %d failed" % from}
		data = result
	return {"payload": data}
