class_name PlacedFind
extends RefCounted
## One find where it lies in the world.

var id: StringName
var place: Place
var find: PlaceFind
var transform: Transform3D
## Only for ore, which is worked on like any other rock.
var resource: PlacedResource


func focus_point() -> Vector3:
	return transform.origin + Vector3.UP * (0.35 if find.kind == PlaceFind.Kind.CONTAINER else 0.05)
