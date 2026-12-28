class_name PlacedResource
extends RefCounted
## One tree, bush or stone standing in the world.

var id: StringName
var definition: ResourceDefinition
var variant: int
var transform: Transform3D
var scale: float
## How much snow lies on it and how dry its surroundings are, from 0 to 1.
var snow: float = 0.0
var dryness: float = 0.0
## Index inside the drawing batch of its chunk and variant.
var batch_index: int = -1
var shape_owner: int = -1


func focus_point() -> Vector3:
	return transform.origin + Vector3.UP * definition.focus_height * scale
