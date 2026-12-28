class_name PlacedResource
extends RefCounted
## One tree, bush or stone standing in the world.

var id: StringName
var definition: ResourceDefinition
var variant: int
var transform: Transform3D
var scale: float
## Index inside the drawing batch of its chunk and variant.
var batch_index: int = -1
var shape_owner: int = -1


func focus_point() -> Vector3:
	return transform.origin + Vector3.UP * definition.focus_height * scale
